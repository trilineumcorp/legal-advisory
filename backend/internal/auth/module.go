// Package auth is the authentication module: registration, OTP
// verification, password and OTP sign-in, JWT access tokens, rotating
// refresh tokens (sessions), logout and session revocation, password reset,
// the current-user endpoints, and the authentication middleware used by
// every protected route.
//
// Owned tables: users (credentials and status), roles, permissions,
// role_permissions, user_roles, refresh_tokens, admin_users. At registration
// it also creates the initial client_profiles / user_settings rows (users
// module) and the DRAFT lawyer_profiles row (lawyers module).
package auth

import (
	"context"
	"crypto/rand"
	"fmt"
	"net/http"
	"time"

	"github.com/go-chi/chi/v5"

	"github.com/trilineum/legaladvisory/backend/internal/module"
	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/middleware"
	"github.com/trilineum/legaladvisory/backend/pkg/password"
	"github.com/trilineum/legaladvisory/backend/pkg/ratelimit"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/sealbox"
)

// Name is the module's stable identifier.
const Name = "auth"

// Per-IP limits for auth endpoints. They fail closed.
var (
	limitIPOTPSend  = ratelimit.Limit{Rate: 20, Burst: 20, Period: time.Hour}
	limitIPOTPCheck = ratelimit.Limit{Rate: 30, Burst: 30, Period: 15 * time.Minute}
	limitIPRegister = ratelimit.Limit{Rate: 10, Burst: 10, Period: time.Hour}
	limitIPLogin    = ratelimit.Limit{Rate: 20, Burst: 20, Period: 15 * time.Minute}
	limitIPRefresh  = ratelimit.Limit{Rate: 60, Burst: 60, Period: time.Minute}
	limitIPReset    = ratelimit.Limit{Rate: 10, Burst: 10, Period: time.Hour}
)

// Options customise the module (tests inject a sender, clock or faster hasher).
type Options struct {
	Sender         Sender
	Now            func() time.Time
	PasswordParams *password.Params
	Audit          auditlog.Recorder
}

// Module is the auth module.
type Module struct {
	svc      *Service
	handlers *handlers
	limiter  ratelimit.Limiter
}

// New constructs the module.
func New(deps module.Deps, opts Options) *Module {
	cfg := deps.Config.Auth
	now := opts.Now
	if now == nil {
		now = time.Now
	}
	sender := opts.Sender
	if sender == nil {
		if cfg.OTPDevLog {
			sender = DevLogSender{}
		} else {
			sender = UnavailableSender{}
		}
	}
	params := password.DefaultParams
	if opts.PasswordParams != nil {
		params = *opts.PasswordParams
	}
	rec := opts.Audit
	if rec == nil {
		rec = deps.Audit
	}
	if rec == nil {
		rec = auditlog.Discard{}
	}
	mfaKey := cfg.MFAKey
	if mfaKey == nil {
		// Tests that build the module directly; configuration always sets it.
		mfaKey = make([]byte, 32)
		_, _ = rand.Read(mfaKey)
	}
	mfaBox, err := sealbox.New(sealbox.Key{ID: "mfa1", Secret: mfaKey})
	if err != nil {
		panic(fmt.Sprintf("auth: MFA key: %v", err))
	}
	svc := &Service{
		store:       &store{tx: deps.Tx},
		tx:          deps.Tx,
		tokens:      NewTokenService(cfg.JWTSigningKey, cfg.JWTKeyID, cfg.JWTIssuer, cfg.JWTAudience, cfg.AccessTokenTTL, now),
		otp:         NewOTPStore(deps.Redis, cfg.OTPKey, cfg.OTPTTL),
		sender:      sender,
		hasher:      password.NewHasher(params),
		limiter:     deps.Limiter,
		audit:       rec,
		rdb:         deps.Redis,
		now:         now,
		refreshTTL:  cfg.RefreshTokenTTL,
		maxLifetime: cfg.SessionMaxLifetime,
		mfa:         mfaBox,
	}
	return &Module{svc: svc, handlers: &handlers{svc: svc, v: deps.Validator}, limiter: deps.Limiter}
}

// Name implements module.Module.
func (m *Module) Name() string { return Name }

// Authenticate is the authentication middleware other modules mount on
// protected routes (exposed to them through module.Deps.Authenticate).
func (m *Module) Authenticate(next http.Handler) http.Handler { return m.svc.Authenticate(next) }

// AuthenticateToken verifies a raw access token outside an HTTP request's
// Authorization header (the WebSocket sends it in its first message). It
// returns the principal and when the token expires.
func (m *Module) AuthenticateToken(ctx context.Context, raw string) (*authz.Principal, time.Time, error) {
	return m.svc.AuthenticateToken(ctx, raw)
}

func (m *Module) ipLimit(scope string, l ratelimit.Limit) func(http.Handler) http.Handler {
	if m.limiter == nil {
		return func(next http.Handler) http.Handler { return next }
	}
	return middleware.RateLimit(m.limiter, middleware.ByClientIP(scope, l), middleware.RateLimitOptions{FailOpen: false})
}

// RegisterRoutes implements module.Module.
func (m *Module) RegisterRoutes(r chi.Router) {
	h := m.handlers
	w := response.Wrap

	r.Route("/auth", func(r chi.Router) {
		r.With(m.ipLimit("auth-otp-send", limitIPOTPSend)).Post("/otp/send", w(h.sendOTP))
		r.With(m.ipLimit("auth-otp-verify", limitIPOTPCheck)).Post("/otp/verify", w(h.verifyOTP))
		r.With(m.ipLimit("auth-register", limitIPRegister)).Post("/register/client", w(h.registerClient))
		r.With(m.ipLimit("auth-register", limitIPRegister)).Post("/register/lawyer", w(h.registerLawyer))
		r.With(m.ipLimit("auth-login", limitIPLogin)).Post("/login", w(h.login))
		r.With(m.ipLimit("auth-login", limitIPLogin)).Post("/login/otp", w(h.loginOTP))
		r.With(m.ipLimit("auth-refresh", limitIPRefresh)).Post("/refresh", w(h.refresh))
		r.With(m.ipLimit("auth-password", limitIPReset)).Post("/password/forgot", w(h.forgotPassword))
		r.With(m.ipLimit("auth-password", limitIPReset)).Post("/password/reset", w(h.resetPassword))

		// Staff sign-in for the admin console: password, then TOTP.
		r.With(m.ipLimit("auth-login", limitIPLogin)).Post("/staff/login", w(h.staffLogin))
		r.With(m.ipLimit("auth-login", limitIPLogin)).Post("/staff/mfa/setup", w(h.staffMFASetup))
		r.With(m.ipLimit("auth-login", limitIPLogin)).Post("/staff/mfa/verify", w(h.staffMFAVerify))
		r.With(m.Authenticate, authz.RequireStaffPendingPasswordChange()).Post("/staff/password", w(h.staffChangePassword))

		r.With(m.Authenticate).Post("/logout", w(h.logout))
		r.With(m.Authenticate).Post("/logout-all", w(h.logoutAll))
	})

	// GET/PUT /me are served by the users module.
	r.With(m.Authenticate).Get("/me/sessions", w(h.sessions))
	r.With(m.Authenticate).Delete("/me/sessions/{sessionID}", w(h.revokeSession))

	// Staff identity for the admin console; the role check happens here, on
	// the server, from the principal's database roles.
	r.With(m.Authenticate, authz.RequireStaffPendingPasswordChange()).Get("/admin/me", w(h.adminMe))
	r.Group(func(r chi.Router) {
		r.Use(m.Authenticate, authz.RequirePermission("admin_user.manage"))
		r.Get("/admin/staff", w(h.listStaff))
		r.Get("/admin/staff/roles", w(h.staffRoles))
		r.Post("/admin/staff", w(h.createStaff))
		r.Put("/admin/staff/{staffID}/roles", w(h.setStaffRoles))
		r.Post("/admin/staff/{staffID}/deactivate", w(h.deactivateStaff))
		r.Post("/admin/staff/{staffID}/reactivate", w(h.reactivateStaff))
		r.Post("/admin/staff/{staffID}/reset-mfa", w(h.resetStaffMFA))
	})
}

var _ module.Module = (*Module)(nil)
