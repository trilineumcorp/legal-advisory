// Package admin is the admin module: the console dashboard, reports and
// platform settings.
//
// Owned tables: platform_settings. Dashboard and report figures come from the
// modules that own the data, through the interfaces in Sources.
package admin

import (
	"context"
	"time"

	"github.com/go-chi/chi/v5"

	"github.com/trilineum/legaladvisory/backend/internal/module"
	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/cache"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// Name is the module's stable identifier.
const Name = "admin"

// Sources provide the figures of the dashboard and reports.
type Sources struct {
	Users interface {
		CountUsers(ctx context.Context, from, to *time.Time) (int, error)
	}
	Lawyers interface {
		LawyerCounts(ctx context.Context) (total, pending int, err error)
	}
	Bookings interface {
		BookingsStarting(ctx context.Context, from, to time.Time) (int, error)
		BookingsByStatus(ctx context.Context, from, to *time.Time) (map[string]int, error)
	}
	Refunds interface {
		RefundTotals(ctx context.Context, from, to *time.Time) (amount int64, count int, err error)
	}
	Ledger interface {
		PlatformMoney(ctx context.Context, from, to *time.Time) (gmv, revenue, paidOut int64, err error)
	}
	Support interface {
		OpenTickets(ctx context.Context) (int, error)
	}
}

// Module is the admin module.
type Module struct {
	deps    module.Deps
	v       *validator.Validator
	audit   auditlog.Recorder
	sources *Sources
	cache   *cache.Cache // nil without Redis
	now     func() time.Time
}

// DashboardCacheKey and DashboardCacheTTL: the dashboard sums the whole
// ledger and counts every booking, so it is computed at most once a minute
// and shared by all staff (the page shows when the figures are from).
const (
	dashboardKey      = "dashboard:v1"
	DashboardCacheKey = "la:" + dashboardKey // the full Redis key
	DashboardCacheTTL = time.Minute
)

// New constructs the module.
func New(deps module.Deps) *Module {
	rec := deps.Audit
	if rec == nil {
		rec = auditlog.Discard{}
	}
	m := &Module{deps: deps, v: deps.Validator, audit: rec, now: time.Now}
	if deps.Redis != nil {
		m.cache = cache.New(deps.Redis, "la")
	}
	return m
}

// SetSources attaches the modules the dashboard and reports read from.
func (m *Module) SetSources(s Sources) { m.sources = &s }

// SetNow replaces the module's clock (tests only).
func (m *Module) SetNow(now func() time.Time) { m.now = now }

// Name implements module.Module.
func (m *Module) Name() string { return Name }

// RegisterRoutes implements module.Module.
func (m *Module) RegisterRoutes(r chi.Router) {
	if m.deps.Authenticate == nil {
		return
	}
	w := response.Wrap
	r.Group(func(r chi.Router) {
		r.Use(m.deps.Authenticate)
		if m.sources != nil {
			r.With(authz.RequirePermission("dashboard.read")).Get("/admin/dashboard", w(m.dashboard))
			r.With(authz.RequirePermission("report.read")).Get("/admin/reports/summary", w(m.report))
		}
		r.With(authz.RequirePermission("settings.read")).Get("/admin/settings", w(m.listSettings))
		// Which update permission applies depends on the setting; checked in the handler.
		r.With(authz.RequireStaff()).Put("/admin/settings/{key}", w(m.updateSetting))
	})
}

var _ module.Module = (*Module)(nil)
