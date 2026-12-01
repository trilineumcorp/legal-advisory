// Package notifications is the notifications module: the in-app inbox, push
// devices and preferences, and push delivery through Firebase Cloud Messaging
// (docs/NOTIFICATIONS.md).
//
// Owned tables: notifications, notification_devices, notification_deliveries,
// notification_preferences, notification_templates (unused until templates
// can be managed by staff).
//
// Other modules call Notify inside their own transaction. A notification and
// its queued deliveries commit with the change they report, and the
// background dispatcher sends them.
package notifications

import (
	"context"
	"log/slog"
	"net/http"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/internal/module"
	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/fcm"
	"github.com/trilineum/legaladvisory/backend/pkg/middleware"
	"github.com/trilineum/legaladvisory/backend/pkg/notify"
	"github.com/trilineum/legaladvisory/backend/pkg/ratelimit"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// Name is the module's stable identifier.
const Name = "notifications"

// DispatchInterval is how often queued pushes are sent.
var DispatchInterval = 5 * time.Second

// People says whether a user has push turned on (users module).
type People interface {
	PushEnabled(ctx context.Context, userID uuid.UUID) (bool, error)
}

// Module is the notifications module.
type Module struct {
	deps   module.Deps
	v      *validator.Validator
	log    *slog.Logger
	sender fcm.Sender
	people People
	now    func() time.Time
}

var (
	_ module.Module     = (*Module)(nil)
	_ module.Background = (*Module)(nil)
	_ notify.Notifier   = (*Module)(nil)
)

// New constructs the module. A nil sender means push is not configured: the
// inbox still works and nothing is queued.
func New(deps module.Deps, sender fcm.Sender) *Module {
	log := deps.Logger
	if log == nil {
		log = slog.New(slog.DiscardHandler)
	}
	return &Module{deps: deps, v: deps.Validator, log: log, sender: sender, now: time.Now}
}

// SetPeople attaches the users module, which is built after this one.
func (m *Module) SetPeople(p People) { m.people = p }

// SetNow replaces the module's clock (tests only).
func (m *Module) SetNow(now func() time.Time) { m.now = now }

// Name implements module.Module.
func (m *Module) Name() string { return Name }

var limitDevicesPerUser = ratelimit.Limit{Rate: 30, Burst: 30, Period: time.Hour}

// RegisterRoutes implements module.Module.
func (m *Module) RegisterRoutes(r chi.Router) {
	if m.deps.Authenticate == nil {
		return
	}
	w := response.Wrap
	register := func(next http.Handler) http.Handler { return next }
	if m.deps.Limiter != nil {
		register = middleware.RateLimit(m.deps.Limiter, middleware.ByUser("devices-register", limitDevicesPerUser), middleware.RateLimitOptions{FailOpen: false})
	}
	r.Group(func(r chi.Router) {
		r.Use(m.deps.Authenticate, authz.RequireRoles(authz.RoleClient, authz.RoleLawyer))
		r.Get("/notifications", w(m.list))
		r.Get("/notifications/unread-count", w(m.unreadCount))
		r.Post("/notifications/read", w(m.markRead))
		r.Get("/notifications/preferences", w(m.getPreferences))
		r.Put("/notifications/preferences", w(m.putPreferences))
		r.With(register).Post("/devices", w(m.registerDevice))
		r.Delete("/devices/{deviceID}", w(m.deleteDevice))
	})
	r.With(m.deps.Authenticate, authz.RequirePermission("notification.manage")).Get("/admin/notifications/deliveries", w(m.adminListDeliveries))
}

// RunBackground implements module.Background: sends queued pushes.
func (m *Module) RunBackground(ctx context.Context) {
	if m.sender == nil {
		return
	}
	t := time.NewTicker(DispatchInterval)
	defer t.Stop()
	for {
		select {
		case <-ctx.Done():
			return
		case <-t.C:
			res, err := m.Dispatch(ctx)
			switch {
			case err != nil && ctx.Err() == nil:
				m.log.ErrorContext(ctx, "push dispatch failed", "error", err)
			case res.Failed > 0:
				m.log.WarnContext(ctx, "push dispatch", "sent", res.Sent, "retried", res.Retried, "failed", res.Failed)
			}
		}
	}
}
