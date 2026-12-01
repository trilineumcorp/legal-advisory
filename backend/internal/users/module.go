// Package users is the users module: the signed-in user's own profile
// (GET/PUT /me), address, languages, profile photo, notification
// preferences and account deletion requests.
//
// Owned tables: client_profiles, user_settings, and the profile columns of
// users (full_name, locale, timezone, status/deletion fields). Credentials
// belong to the auth module.
//
// Security model: no route takes a user ID. Every operation acts on the
// authenticated principal, so one user cannot address another user's data.
package users

import (
	"net/http"
	"strings"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/internal/module"
	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/middleware"
	"github.com/trilineum/legaladvisory/backend/pkg/ratelimit"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/storage"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// Name is the module's stable identifier.
const Name = "users"

var (
	limitAvatarPerUser   = ratelimit.Limit{Rate: 20, Burst: 20, Period: time.Hour}
	limitDeletionPerUser = ratelimit.Limit{Rate: 5, Burst: 5, Period: time.Hour}
	limitUpdatesPerUser  = ratelimit.Limit{Rate: 60, Burst: 60, Period: time.Hour}
)

// Options wires the module's dependencies on other modules.
type Options struct {
	Auth     Reauthenticator
	Lawyers  LawyerDirectory
	Bookings BookingChecker
	Balances BalanceChecker
	Now      func() time.Time
}

// Module is the users module.
type Module struct {
	svc  *Service
	deps module.Deps
	v    *validator.Validator
}

// New constructs the module.
func New(deps module.Deps, opts Options) *Module {
	st := deps.Storage
	if st == nil {
		st = storage.Unconfigured{}
	}
	rec := deps.Audit
	if rec == nil {
		rec = auditlog.Discard{}
	}
	now := opts.Now
	if now == nil {
		now = time.Now
	}
	return &Module{
		deps: deps,
		v:    deps.Validator,
		svc: &Service{
			store: &store{tx: deps.Tx}, tx: deps.Tx, storage: st, rdb: deps.Redis, audit: rec,
			auth: opts.Auth, lawyers: opts.Lawyers, bookings: opts.Bookings, balances: opts.Balances, now: now,
		},
	}
}

// Name implements module.Module.
func (m *Module) Name() string { return Name }

func (m *Module) userLimit(scope string, l ratelimit.Limit) func(http.Handler) http.Handler {
	if m.deps.Limiter == nil {
		return func(next http.Handler) http.Handler { return next }
	}
	return middleware.RateLimit(m.deps.Limiter, middleware.ByUser(scope, l), middleware.RateLimitOptions{FailOpen: false})
}

// RegisterRoutes implements module.Module.
func (m *Module) RegisterRoutes(r chi.Router) {
	if m.deps.Authenticate == nil {
		return // routes require authentication; nothing to mount without it
	}
	w := response.Wrap
	r.Group(func(r chi.Router) {
		r.Use(m.deps.Authenticate)

		r.Get("/me", w(m.getMe))
		r.With(m.userLimit("users-update", limitUpdatesPerUser)).Put("/me", w(m.putMe))
		r.With(m.userLimit("users-update", limitUpdatesPerUser)).Put("/me/notification-preferences", w(m.putPreferences))

		// Profile photos belong to client profiles; lawyers manage theirs in
		// their professional profile.
		r.Group(func(r chi.Router) {
			r.Use(authz.RequireRoles(authz.RoleClient), m.userLimit("users-avatar", limitAvatarPerUser))
			r.Post("/me/avatar/upload-url", w(m.startAvatar))
			r.Post("/me/avatar/complete", w(m.completeAvatar))
			r.Delete("/me/avatar", w(m.deleteAvatar))
		})

		r.Group(func(r chi.Router) {
			r.Use(authz.RequireRoles(authz.RoleClient, authz.RoleLawyer))
			// Requests re-check the password, so they are limited per user;
			// cancelling is harmless and shares the general update limit.
			r.With(m.userLimit("users-deletion", limitDeletionPerUser)).Post("/me/deletion-request", w(m.requestDeletion))
			r.With(m.userLimit("users-update", limitUpdatesPerUser)).Delete("/me/deletion-request", w(m.cancelDeletion))
		})

		// Admin console (docs/ADMIN_CONSOLE.md).
		r.With(authz.RequirePermission("user.read")).Get("/admin/users", w(m.adminListUsers))
		r.With(authz.RequirePermission("user.read")).Get("/admin/users/{userID}", w(m.adminGetUser))
		r.With(authz.RequirePermission("user.manage")).Post("/admin/users/{userID}/suspend", w(m.adminSuspendUser))
		r.With(authz.RequirePermission("user.manage")).Post("/admin/users/{userID}/reinstate", w(m.adminReinstateUser))
	})
}

// ---------------------------------------------------------------------------
// Handlers
// ---------------------------------------------------------------------------

func (m *Module) getMe(w http.ResponseWriter, r *http.Request) error {
	p, err := authz.MustPrincipal(r.Context())
	if err != nil {
		return err
	}
	view, etag, err := m.svc.Me(r.Context(), p)
	if err != nil {
		return err
	}
	w.Header().Set("ETag", etag)
	response.OK(w, view, "")
	return nil
}

func (m *Module) putMe(w http.ResponseWriter, r *http.Request) error {
	p, err := authz.MustPrincipal(r.Context())
	if err != nil {
		return err
	}
	var in updateMeRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	view, etag, err := m.svc.UpdateMe(r.Context(), p, in, strings.TrimSpace(r.Header.Get("If-Match")))
	if err != nil {
		return err
	}
	w.Header().Set("ETag", etag)
	response.OK(w, view, "Profile updated.")
	return nil
}

func (m *Module) putPreferences(w http.ResponseWriter, r *http.Request) error {
	p, err := authz.MustPrincipal(r.Context())
	if err != nil {
		return err
	}
	var in notificationPrefsRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	prefs, err := m.svc.UpdatePreferences(r.Context(), p, NotificationPrefs{
		Push: *in.Push, Email: *in.Email, SMS: *in.SMS, Marketing: *in.Marketing,
	})
	if err != nil {
		return err
	}
	response.OK(w, prefs, "Notification preferences updated.")
	return nil
}

func (m *Module) startAvatar(w http.ResponseWriter, r *http.Request) error {
	p, err := authz.MustPrincipal(r.Context())
	if err != nil {
		return err
	}
	var in avatarUploadRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	view, err := m.svc.StartAvatarUpload(r.Context(), p, in.ContentType, in.SizeBytes)
	if err != nil {
		return err
	}
	response.Created(w, view, "Upload the image with the returned URL, then call /me/avatar/complete.")
	return nil
}

func (m *Module) completeAvatar(w http.ResponseWriter, r *http.Request) error {
	p, err := authz.MustPrincipal(r.Context())
	if err != nil {
		return err
	}
	var in avatarCompleteRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	id, err := uuid.Parse(in.UploadID)
	if err != nil {
		return response.NotFound()
	}
	view, err := m.svc.CompleteAvatarUpload(r.Context(), p, id)
	if err != nil {
		return err
	}
	response.OK(w, view, "Profile photo updated.")
	return nil
}

func (m *Module) deleteAvatar(w http.ResponseWriter, r *http.Request) error {
	p, err := authz.MustPrincipal(r.Context())
	if err != nil {
		return err
	}
	if err := m.svc.DeleteAvatar(r.Context(), p); err != nil {
		return err
	}
	response.OK(w, nil, "Profile photo removed.")
	return nil
}

func (m *Module) requestDeletion(w http.ResponseWriter, r *http.Request) error {
	p, err := authz.MustPrincipal(r.Context())
	if err != nil {
		return err
	}
	var in deletionRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	view, err := m.svc.RequestDeletion(r.Context(), p, in.CurrentPassword, in.Reason)
	if err != nil {
		return err
	}
	response.JSON(w, http.StatusAccepted, view,
		"Account deletion requested. You have been signed out. Sign in before the scheduled date to cancel.")
	return nil
}

func (m *Module) cancelDeletion(w http.ResponseWriter, r *http.Request) error {
	p, err := authz.MustPrincipal(r.Context())
	if err != nil {
		return err
	}
	if err := m.svc.CancelDeletion(r.Context(), p); err != nil {
		return err
	}
	response.OK(w, nil, "Account deletion cancelled.")
	return nil
}

var _ module.Module = (*Module)(nil)
