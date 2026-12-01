// Package bookings is the bookings module: the booking lifecycle, state
// machine, holds, cancellation policy and price calculation.
//
// Owned tables: bookings, booking_status_history, cancellation_policies.
//
// The booking engine: holds (POST /bookings), the state machine
// (docs/BOOKINGS.md), cancellation with policy refunds, rescheduling, lawyer
// decisions, expiry (Sweep), payment hooks for the payments module, and the
// busy-period API used by slot computation.
package bookings

import (
	"context"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/internal/module"
	"github.com/trilineum/legaladvisory/backend/internal/services"
	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/middleware"
	"github.com/trilineum/legaladvisory/backend/pkg/pricing"
	"github.com/trilineum/legaladvisory/backend/pkg/ratelimit"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// Name is the module's stable identifier.
const Name = "bookings"

// HoldDuration is how long an unpaid booking keeps its slot.
const HoldDuration = 15 * time.Minute

// SlotDecision is the availability module's answer for a requested time.
type SlotDecision struct {
	Bookable bool
	Buffer   time.Duration // kept free after the consultation
}

// SlotChecker decides whether a time can be booked (availability module).
// except is a booking whose own time is ignored (rescheduling); uuid.Nil for none.
type SlotChecker interface {
	CheckSlot(ctx context.Context, lawyerID uuid.UUID, start time.Time, duration time.Duration, except uuid.UUID) (SlotDecision, error)
}

// ServiceCatalog provides lawyer services and server prices (services module).
type ServiceCatalog interface {
	BookableService(ctx context.Context, lawyerServiceID uuid.UUID) (*services.BookableService, error)
	Quote(ctx context.Context, lawyerServiceID uuid.UUID) (*pricing.LawyerPrice, error)
}

// LawyerDirectory provides lawyer visibility and identity (lawyers module).
type LawyerDirectory interface {
	IsDiscoverable(ctx context.Context, profileID uuid.UUID) (bool, error)
	IsApproved(ctx context.Context, profileID uuid.UUID) (bool, error)
	ProfileIDForUser(ctx context.Context, userID uuid.UUID) (*uuid.UUID, error)
	DisplayNames(ctx context.Context, profileIDs []uuid.UUID) (map[uuid.UUID]string, error)
	Timezone(ctx context.Context, profileID uuid.UUID) (string, error)
	UserIDsForProfiles(ctx context.Context, profileIDs []uuid.UUID) (map[uuid.UUID]uuid.UUID, error)
}

// PeopleDirectory provides client names (users module).
type PeopleDirectory interface {
	DisplayNames(ctx context.Context, userIDs []uuid.UUID) (map[uuid.UUID]string, error)
}

// Module is the bookings module.
type Module struct {
	deps     module.Deps
	v        *validator.Validator
	audit    auditlog.Recorder
	slots    SlotChecker
	services ServiceCatalog
	lawyers  LawyerDirectory
	people   PeopleDirectory
	now      func() time.Time
}

// New constructs the module. Collaborators are attached with SetCollaborators
// because the availability module depends on this one.
func New(deps module.Deps) *Module {
	rec := deps.Audit
	if rec == nil {
		rec = auditlog.Discard{}
	}
	return &Module{deps: deps, v: deps.Validator, audit: rec, now: time.Now}
}

// SetCollaborators attaches the modules this one calls.
func (m *Module) SetCollaborators(s SlotChecker, svc ServiceCatalog, l LawyerDirectory) {
	m.slots, m.services, m.lawyers = s, svc, l
}

// SetPeople attaches the users module (built after this one).
func (m *Module) SetPeople(p PeopleDirectory) { m.people = p }

// Name implements module.Module.
func (m *Module) Name() string { return Name }

var limitCreatePerUser = ratelimit.Limit{Rate: 10, Burst: 10, Period: time.Hour}

// RegisterRoutes implements module.Module.
func (m *Module) RegisterRoutes(r chi.Router) {
	if m.deps.Authenticate == nil || m.slots == nil {
		return
	}
	w := response.Wrap
	r.Group(func(r chi.Router) {
		r.Use(m.deps.Authenticate)
		limited := r.With(authz.RequireRoles(authz.RoleClient))
		if m.deps.Limiter != nil {
			limited = limited.With(middleware.RateLimit(m.deps.Limiter, middleware.ByUser("bookings-create", limitCreatePerUser),
				middleware.RateLimitOptions{FailOpen: false}))
		}
		limited.Post("/bookings", w(m.create))
		r.Group(func(r chi.Router) {
			r.Use(authz.RequireRoles(authz.RoleClient, authz.RoleLawyer))
			r.Get("/bookings", w(m.list))
			r.Get("/bookings/{bookingID}", w(m.get))
			r.Post("/bookings/{bookingID}/cancel", w(m.cancel))
			r.Post("/bookings/{bookingID}/reschedule", w(m.reschedule))
			r.Post("/bookings/{bookingID}/accept", w(m.accept))
			r.Post("/bookings/{bookingID}/reject", w(m.reject))
			r.Post("/bookings/{bookingID}/start", w(m.start))
			r.Post("/bookings/{bookingID}/complete", w(m.complete))
		})
		r.Group(func(r chi.Router) {
			r.Use(authz.RequirePermission("booking.read"))
			r.Get("/admin/bookings", w(m.adminListBookings))
			r.Get("/admin/bookings/{bookingID}", w(m.adminGetBooking))
		})
	})
}

// Error codes owned by the bookings module.
const (
	CodeSlotUnavailable   = "BOOKING_SLOT_UNAVAILABLE"
	CodeIdempotencyKey    = "IDEMPOTENCY_KEY_REUSED"
	CodeInvalidTransition = "INVALID_BOOKING_TRANSITION"
	CodeTimeWindow        = "BOOKING_TIME_WINDOW"
	CodeRescheduleLimit   = "RESCHEDULE_LIMIT_REACHED"
	CodeLawyerUnavailable = "LAWYER_UNAVAILABLE"
)

// Codes lists the module's error codes.
var Codes = []string{CodeSlotUnavailable, CodeIdempotencyKey, CodeInvalidTransition, CodeTimeWindow, CodeRescheduleLimit,
	CodeLawyerUnavailable}

func errSlotUnavailable() *response.Error {
	return response.Conflict(CodeSlotUnavailable, "This time is no longer available. Please choose another slot.")
}

// requireApprovedLawyer refuses to book a new time with a lawyer who is not
// approved (rejected, suspended or back in review).
func (m *Module) requireApprovedLawyer(ctx context.Context, lawyerID uuid.UUID) error {
	ok, err := m.lawyers.IsApproved(ctx, lawyerID)
	if err != nil {
		return err
	}
	if !ok {
		return response.Conflict(CodeLawyerUnavailable, "This lawyer is not taking bookings at the moment, so the booking cannot be moved.")
	}
	return nil
}

// UpcomingForLawyer counts a lawyer's consultations that are booked and paid
// and have not started yet.
func (m *Module) UpcomingForLawyer(ctx context.Context, lawyerID uuid.UUID) (int, error) {
	var n int
	err := m.deps.Tx.Conn(ctx).QueryRow(ctx, `SELECT count(*) FROM bookings
		WHERE lawyer_id = $1 AND status IN ('CONFIRMED', 'ACCEPTED', 'RESCHEDULE_REQUESTED') AND lower(scheduled_period) > now()`,
		lawyerID).Scan(&n)
	return n, err
}

var (
	_ module.Module     = (*Module)(nil)
	_ module.Background = (*Module)(nil)
)

// SetNow replaces the module's clock (tests and tools; never used in serving).
func (m *Module) SetNow(now func() time.Time) { m.now = now }
