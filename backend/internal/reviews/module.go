// Package reviews is the reviews module: ratings, reviews, reports,
// moderation and rating aggregation (docs/REVIEWS.md).
//
// Owned tables: reviews, review_reports.
//
// Only the client of a paid, completed booking can review it, once. The
// database enforces that independently of this code: a unique booking, a
// foreign key to the booking's parties, and triggers for completion, payment,
// self-reviews and changes after the edit window. lawyer_profiles.rating_avg
// and rating_count follow the visible reviews through a trigger.
package reviews

import (
	"context"
	"log/slog"
	"net/http"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/internal/bookings"
	"github.com/trilineum/legaladvisory/backend/internal/module"
	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/middleware"
	"github.com/trilineum/legaladvisory/backend/pkg/ratelimit"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// Name is the module's stable identifier.
const Name = "reviews"

// PermissionModerate lets staff see and moderate reviews.
const PermissionModerate = "review.moderate"

// Error codes owned by the module.
const (
	CodeBookingNotCompleted = "BOOKING_NOT_COMPLETED"
	CodeWindowClosed        = "REVIEW_WINDOW_CLOSED"
	CodeExists              = "REVIEW_EXISTS"
	CodeEditWindowClosed    = "REVIEW_EDIT_WINDOW_CLOSED"
	CodeNotEditable         = "REVIEW_NOT_EDITABLE"
	CodeAlreadyReported     = "REVIEW_ALREADY_REPORTED"
)

// Codes lists the module's error codes.
var Codes = []string{CodeBookingNotCompleted, CodeWindowClosed, CodeExists, CodeEditWindowClosed, CodeNotEditable, CodeAlreadyReported}

// Bookings provides booking facts (bookings module).
type Bookings interface {
	FactsFor(ctx context.Context, ids []uuid.UUID) (map[uuid.UUID]*bookings.Facts, error)
	HasCompletedBooking(ctx context.Context, clientUserID uuid.UUID) (bool, error)
	CompletedBetween(ctx context.Context, from, to time.Time, after uuid.UUID, limit int) ([]bookings.Completed, error)
}

// Lawyers identifies lawyers (lawyers module).
type Lawyers interface {
	ProfileIDForUser(ctx context.Context, userID uuid.UUID) (*uuid.UUID, error)
	DisplayNames(ctx context.Context, profileIDs []uuid.UUID) (map[uuid.UUID]string, error)
	UserIDsForProfiles(ctx context.Context, profileIDs []uuid.UUID) (map[uuid.UUID]uuid.UUID, error)
}

// People provides client names for moderators (users module).
type People interface {
	DisplayNames(ctx context.Context, userIDs []uuid.UUID) (map[uuid.UUID]string, error)
}

// Attendance says whether a client attended (consultations module). It is
// evidence for moderators, not a condition for reviewing: a client whose
// lawyer never appeared must still be able to say so.
type Attendance interface {
	ClientAttendance(ctx context.Context, bookingID uuid.UUID) (attended bool, seconds int, err error)
}

// Module is the reviews module.
type Module struct {
	deps       module.Deps
	v          *validator.Validator
	audit      auditlog.Recorder
	log        *slog.Logger
	bookings   Bookings
	lawyers    Lawyers
	people     People
	attendance Attendance
	now        func() time.Time
}

// New constructs the module. Collaborators are attached with SetCollaborators
// because the lawyers module depends on this one.
func New(deps module.Deps) *Module {
	rec := deps.Audit
	if rec == nil {
		rec = auditlog.Discard{}
	}
	log := deps.Logger
	if log == nil {
		log = slog.New(slog.DiscardHandler)
	}
	return &Module{deps: deps, v: deps.Validator, audit: rec, log: log, now: time.Now}
}

// SetCollaborators attaches the modules this one calls.
func (m *Module) SetCollaborators(b Bookings, l Lawyers, p People, a Attendance) {
	m.bookings, m.lawyers, m.people, m.attendance = b, l, p, a
}

// Name implements module.Module.
func (m *Module) Name() string { return Name }

var (
	limitCreatePerUser = ratelimit.Limit{Rate: 20, Burst: 20, Period: time.Hour}
	limitReportPerUser = ratelimit.Limit{Rate: 20, Burst: 20, Period: time.Hour}
)

func (m *Module) limit(scope string, l ratelimit.Limit) func(http.Handler) http.Handler {
	if m.deps.Limiter == nil {
		return func(next http.Handler) http.Handler { return next }
	}
	return middleware.RateLimit(m.deps.Limiter, middleware.ByUser(scope, l), middleware.RateLimitOptions{FailOpen: false})
}

// RegisterRoutes implements module.Module. The public list is served by the
// lawyers module (GET /lawyers/{id}/reviews) through this module's API.
func (m *Module) RegisterRoutes(r chi.Router) {
	if m.deps.Authenticate == nil || m.bookings == nil {
		return
	}
	w := response.Wrap
	r.Group(func(r chi.Router) {
		r.Use(m.deps.Authenticate)
		r.Group(func(r chi.Router) {
			r.Use(authz.RequireRoles(authz.RoleClient))
			r.Get("/bookings/{bookingID}/review", w(m.forBooking))
			r.With(m.limit("reviews-create", limitCreatePerUser)).Post("/bookings/{bookingID}/review", w(m.create))
			r.Patch("/reviews/{reviewID}", w(m.edit))
		})
		r.With(authz.RequireRoles(authz.RoleClient, authz.RoleLawyer), m.limit("reviews-report", limitReportPerUser)).
			Post("/reviews/{reviewID}/reports", w(m.report))
		r.Group(func(r chi.Router) {
			r.Use(authz.RequirePermission(PermissionModerate))
			r.Get("/admin/reviews", w(m.adminList))
			r.Get("/admin/reviews/{reviewID}", w(m.adminGet))
			r.Post("/admin/reviews/{reviewID}/moderate", w(m.adminModerate))
		})
	})
}

// SetNow replaces the module's clock (tests only).
func (m *Module) SetNow(now func() time.Time) { m.now = now }

var (
	_ module.Module     = (*Module)(nil)
	_ module.Background = (*Module)(nil)
)

// RunBackground implements module.Background: sends review reminders.
func (m *Module) RunBackground(ctx context.Context) {
	if m.bookings == nil {
		return
	}
	t := time.NewTicker(reminderInterval)
	defer t.Stop()
	for {
		select {
		case <-ctx.Done():
			return
		case <-t.C:
			if err := m.SendReminders(ctx); err != nil && ctx.Err() == nil {
				m.log.ErrorContext(ctx, "review reminders failed", "error", err)
			}
		}
	}
}
