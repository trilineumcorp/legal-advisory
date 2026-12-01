// Package consultations is the consultations module: who may join a
// consultation and when, LiveKit room access, attendance tracking and closing
// consultations that are over (docs/CONSULTATIONS.md).
//
// Owned tables: consultation_sessions, consultation_events.
//
// Video and audio run in a LiveKit room. The API secret stays here: apps only
// receive tokens limited to one room and to what the mode may publish. Chat
// consultations happen in the booking's chat, and in-person ones at the
// lawyer's office with a check-in. Status comes from the booking; attendance
// comes from signed LiveKit webhooks (rooms) or from the app (chat, in person).
package consultations

import (
	"context"
	"log/slog"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/internal/bookings"
	"github.com/trilineum/legaladvisory/backend/internal/lawyers"
	"github.com/trilineum/legaladvisory/backend/internal/module"
	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/livekit"
	"github.com/trilineum/legaladvisory/backend/pkg/middleware"
	"github.com/trilineum/legaladvisory/backend/pkg/ratelimit"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// Name is the module's stable identifier.
const Name = "consultations"

// Error codes owned by the module.
const (
	// CodeNotAvailable: the booking was never paid.
	CodeNotAvailable = "CONSULTATION_NOT_AVAILABLE"
	// CodeNotOpen: too early, or the lawyer has not accepted yet.
	CodeNotOpen = "CONSULTATION_NOT_OPEN"
	// CodeEnded: the time has passed, or it was completed or cancelled.
	CodeEnded = "CONSULTATION_ENDED"
	// CodeInvalidWebhook: a LiveKit webhook failed verification.
	CodeInvalidWebhook = "INVALID_WEBHOOK_SIGNATURE"
)

// Codes lists the module's error codes.
var Codes = []string{CodeNotAvailable, CodeNotOpen, CodeEnded, CodeInvalidWebhook}

// Bookings provides booking facts and transitions (bookings module).
type Bookings interface {
	FactsFor(ctx context.Context, ids []uuid.UUID) (map[uuid.UUID]*bookings.Facts, error)
	StartConsultation(ctx context.Context, bookingID, lawyerUserID uuid.UUID) error
	CompleteConsultation(ctx context.Context, bookingID, lawyerUserID uuid.UUID) error
	AutoComplete(ctx context.Context, bookingID uuid.UUID) error
	EndedUnfinished(ctx context.Context, endedBy time.Time, after uuid.UUID, limit int) ([]uuid.UUID, error)
}

// Lawyers maps lawyer profiles to users, names and offices (lawyers module).
type Lawyers interface {
	ProfileIDForUser(ctx context.Context, userID uuid.UUID) (*uuid.UUID, error)
	UserIDsForProfiles(ctx context.Context, profileIDs []uuid.UUID) (map[uuid.UUID]uuid.UUID, error)
	DisplayNames(ctx context.Context, profileIDs []uuid.UUID) (map[uuid.UUID]string, error)
	OfficeOf(ctx context.Context, profileID uuid.UUID) (*lawyers.Office, error)
}

// People provides client names (users module).
type People interface {
	DisplayNames(ctx context.Context, userIDs []uuid.UUID) (map[uuid.UUID]string, error)
}

// Options are the module's collaborators.
type Options struct {
	Bookings Bookings
	Lawyers  Lawyers
	People   People
}

// Module is the consultations module.
type Module struct {
	deps   module.Deps
	opts   Options
	v      *validator.Validator
	audit  auditlog.Recorder
	log    *slog.Logger
	rooms  *livekit.Client // nil when LiveKit is not configured
	window Window
	after  time.Duration // auto-complete/flag this long after the scheduled end
	now    func() time.Time
}

// New constructs the module.
func New(deps module.Deps, opts Options) *Module {
	rec := deps.Audit
	if rec == nil {
		rec = auditlog.Discard{}
	}
	log := deps.Logger
	if log == nil {
		log = slog.New(slog.DiscardHandler)
	}
	c := deps.Config.Consult
	m := &Module{deps: deps, opts: opts, v: deps.Validator, audit: rec, log: log, now: time.Now,
		window: Window{Early: c.JoinEarly, Grace: c.JoinGrace}, after: c.AutoCompleteAfter}
	if c.LiveKitConfigured() {
		m.rooms = livekit.New(c.LiveKitURL, c.LiveKitAPIKey, c.LiveKitAPISecret)
	}
	return m
}

// Name implements module.Module.
func (m *Module) Name() string { return Name }

var (
	limitJoinPerUser    = ratelimit.Limit{Rate: 120, Burst: 30, Period: time.Hour}
	limitWebhooksPerIP  = ratelimit.Limit{Rate: 1200, Burst: 300, Period: time.Minute}
	sweepInterval       = time.Minute
	maxWebhookBodyBytes = int64(1 << 20)
)

// RegisterRoutes implements module.Module.
func (m *Module) RegisterRoutes(r chi.Router) {
	w := response.Wrap
	// LiveKit calls this; it is authenticated by its signature, not a token.
	webhook := r.With()
	if m.deps.Limiter != nil {
		webhook = r.With(middleware.RateLimit(m.deps.Limiter, middleware.ByClientIP("consultations-webhook", limitWebhooksPerIP),
			middleware.RateLimitOptions{FailOpen: true}))
	}
	webhook.Post("/webhooks/livekit", w(m.webhook))
	if m.deps.Authenticate == nil || m.opts.Bookings == nil {
		return
	}
	r.Group(func(r chi.Router) {
		r.Use(m.deps.Authenticate, authz.RequireRoles(authz.RoleClient, authz.RoleLawyer))
		join := r.With()
		if m.deps.Limiter != nil {
			join = r.With(middleware.RateLimit(m.deps.Limiter, middleware.ByUser("consultation-join", limitJoinPerUser),
				middleware.RateLimitOptions{FailOpen: false}))
		}
		r.Get("/bookings/{bookingID}/consultation", w(m.get))
		join.Post("/bookings/{bookingID}/consultation/join", w(m.join))
		r.Post("/bookings/{bookingID}/consultation/leave", w(m.leave))
		r.Post("/bookings/{bookingID}/consultation/end", w(m.end))
	})
}

// RunBackground implements module.Background: closes rooms that are over,
// auto-completes attended consultations and flags the rest.
func (m *Module) RunBackground(ctx context.Context) {
	t := time.NewTicker(sweepInterval)
	defer t.Stop()
	for {
		select {
		case <-ctx.Done():
			return
		case <-t.C:
			res, err := m.Sweep(ctx)
			switch {
			case err != nil && ctx.Err() == nil:
				m.log.ErrorContext(ctx, "consultation sweep failed", "error", err)
			case res.Closed+res.Completed+res.Flagged > 0:
				m.log.InfoContext(ctx, "consultation sweep", "closed", res.Closed, "completed", res.Completed, "flagged", res.Flagged)
			}
		}
	}
}

// SetNow replaces the module's clock (tests only).
func (m *Module) SetNow(now func() time.Time) { m.now = now }

func errEnded(msg string) *response.Error { return response.Conflict(CodeEnded, msg) }

var (
	_ module.Module     = (*Module)(nil)
	_ module.Background = (*Module)(nil)
)
