// Package availability is the availability module: lawyers' working hours
// and the slot engine.
//
// Owned tables: lawyer_availability (weekly rules), lawyer_date_overrides
// (custom hours or blocked dates), lawyer_time_slots (blocked and extra
// periods), public_holidays.
//
// Lawyer endpoints: /lawyer/availability (settings, weekly rules, dates,
// blocked slots, slot preview). Admin endpoints: /admin/holidays. Public:
// /holidays. Public slot lists are served by the lawyers module through
// Calendars; the bookings module checks a requested time with IsBookable.
//
// The algorithm is documented in docs/AVAILABILITY.md.
package availability

import (
	"context"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/internal/module"
	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/database"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// Name is the module's stable identifier.
const Name = "availability"

// SectionAvailability is the onboarding section this module serves.
const SectionAvailability = "AVAILABILITY"

// BookingSettings are the lawyer's booking rules (stored by the lawyers module).
type BookingSettings struct {
	Timezone              string   `json:"timezone"`
	MinNoticeMinutes      int      `json:"min_notice_minutes"`
	BookingHorizonDays    int      `json:"booking_horizon_days"`
	BufferMinutes         int      `json:"buffer_minutes"`
	SlotIntervalMinutes   int      `json:"slot_interval_minutes"`
	ObservePublicHolidays bool     `json:"observe_public_holidays"`
	PracticeStates        []string `json:"-"` // regional holidays apply for these IN-XX states
}

// LawyerDirectory is what this module needs from the lawyers module.
type LawyerDirectory interface {
	EditableProfile(ctx context.Context, userID uuid.UUID, section string) (uuid.UUID, []string, error)
	OnboardingChanged(ctx context.Context, profileID uuid.UUID) error
	GetBookingSettings(ctx context.Context, profileID uuid.UUID) (BookingSettings, error)
	SetBookingSettings(ctx context.Context, profileID uuid.UUID, s BookingSettings) error
}

// Options wires dependencies.
type Options struct {
	Lawyers LawyerDirectory
}

// Module is the availability module.
type Module struct {
	deps     module.Deps
	lawyers  LawyerDirectory
	bookings BookingCalendar
	v        *validator.Validator
	audit    auditlog.Recorder
	now      func() time.Time
}

// New constructs the module.
func New(deps module.Deps, opts Options) *Module {
	rec := deps.Audit
	if rec == nil {
		rec = auditlog.Discard{}
	}
	return &Module{deps: deps, lawyers: opts.Lawyers, v: deps.Validator, audit: rec, now: time.Now}
}

// Name implements module.Module.
func (m *Module) Name() string { return Name }

// permissionHolidays is required to manage public holidays.
const permissionHolidays = "settings.update"

// RegisterRoutes implements module.Module.
func (m *Module) RegisterRoutes(r chi.Router) {
	w := response.Wrap
	r.Get("/holidays", w(m.publicHolidays))
	if m.deps.Authenticate == nil || m.lawyers == nil {
		return
	}
	r.Group(func(r chi.Router) {
		r.Use(m.deps.Authenticate, authz.RequireRoles(authz.RoleLawyer))
		r.Get("/lawyer/availability", w(m.get))
		r.Put("/lawyer/availability", w(m.put))
		r.Put("/lawyer/availability/settings", w(m.putSettings))
		r.Post("/lawyer/availability/rules", w(m.createRule))
		r.Patch("/lawyer/availability/rules/{ruleID}", w(m.updateRule))
		r.Delete("/lawyer/availability/rules/{ruleID}", w(m.deleteRule))
		r.Get("/lawyer/availability/dates", w(m.listDates))
		r.Put("/lawyer/availability/dates/{date}", w(m.setCustomHours))
		r.Post("/lawyer/availability/dates/{date}/block", w(m.blockDate))
		r.Delete("/lawyer/availability/dates/{date}", w(m.clearDate))
		r.Get("/lawyer/availability/blocks", w(m.listBlocks))
		r.Post("/lawyer/availability/blocks", w(m.blockSlot))
		r.Delete("/lawyer/availability/blocks/{blockID}", w(m.unblockSlot))
		r.Get("/lawyer/availability/slots", w(m.previewSlots))
	})
	r.Group(func(r chi.Router) {
		r.Use(m.deps.Authenticate, authz.RequireStaff())
		r.Get("/admin/holidays", w(m.publicHolidays))
		r.Group(func(r chi.Router) {
			r.Use(authz.RequirePermission(permissionHolidays))
			r.Post("/admin/holidays", w(m.createHoliday))
			r.Delete("/admin/holidays/{holidayID}", w(m.deleteHoliday))
		})
	})
}

func (m *Module) db(ctx context.Context) database.DBTX { return m.deps.Tx.Conn(ctx) }

// caller is the lawyer making a request: profile, settings and principal.
type caller struct {
	p         *authz.Principal
	profileID uuid.UUID
	settings  BookingSettings
	loc       *time.Location
}

// lawyer resolves the caller. section "" is read access; writes pass
// SectionAvailability and are refused while the profile is locked.
func (m *Module) lawyer(ctx context.Context, section string) (*caller, error) {
	p, err := authz.MustPrincipal(ctx)
	if err != nil {
		return nil, err
	}
	id, _, err := m.lawyers.EditableProfile(ctx, p.UserID, section)
	if err != nil {
		return nil, err
	}
	s, err := m.lawyers.GetBookingSettings(ctx, id)
	if err != nil {
		return nil, err
	}
	loc, err := time.LoadLocation(s.Timezone)
	if err != nil {
		loc = defaultLocation
	}
	return &caller{p: p, profileID: id, settings: s, loc: loc}, nil
}

func (m *Module) record(ctx context.Context, c *caller, action string, changes map[string]any) error {
	return m.audit.Record(ctx, auditlog.Entry{Action: action, ActorID: auditlog.ID(c.p.UserID), ActorRoles: c.p.RoleNames(),
		ResourceType: "lawyer_profile", ResourceID: auditlog.ID(c.profileID), Changes: changes})
}

// Error codes owned by the availability module.
const (
	CodeOverlappingHours = "OVERLAPPING_HOURS"
	CodeBookingsInPeriod = "BOOKINGS_IN_PERIOD"
	CodeBlockOverlaps    = "BLOCK_OVERLAPS"
	CodeHolidayExists    = "HOLIDAY_EXISTS"
)

// Codes lists the module's error codes.
var Codes = []string{CodeOverlappingHours, CodeBookingsInPeriod, CodeBlockOverlaps, CodeHolidayExists}

func fieldErr(field, code, msg string) *response.Error {
	return response.Validation([]response.FieldError{{Field: field, Code: code, Message: msg}})
}

var _ module.Module = (*Module)(nil)
