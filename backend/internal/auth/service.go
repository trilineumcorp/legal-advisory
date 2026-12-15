package auth

import (
	"context"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"log/slog"
	"net/netip"
	"regexp"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5/pgconn"
	"github.com/redis/go-redis/v9"

	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/database"
	"github.com/trilineum/legaladvisory/backend/pkg/logger"
	"github.com/trilineum/legaladvisory/backend/pkg/password"
	"github.com/trilineum/legaladvisory/backend/pkg/ratelimit"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/sealbox"
)

// Per-subject limits (per-IP limits are applied by route middleware). All
// fail closed: if Redis is unavailable these endpoints refuse requests rather
// than lose brute-force protection.
var (
	limitOTPSendPerPhone   = ratelimit.Limit{Rate: 5, Burst: 5, Period: time.Hour}
	limitOTPVerifyPerPhone = ratelimit.Limit{Rate: 10, Burst: 10, Period: time.Hour}
	limitLoginPerAccount   = ratelimit.Limit{Rate: lockThreshold, Burst: lockThreshold, Period: 15 * time.Minute} // same threshold as the DB lockout, so existing and unknown accounts behave alike
)

const (
	principalCacheTTL = 60 * time.Second
	principalPrefix   = "auth:principal:"
)

// Service implements authentication use cases.
type Service struct {
	store   *store
	tx      *database.TxManager
	tokens  *TokenService
	otp     *OTPStore
	sender  Sender
	hasher  *password.Hasher
	limiter ratelimit.Limiter
	audit   auditlog.Recorder
	rdb     redis.UniversalClient
	now     func() time.Time
	// mfa seals staff TOTP secrets.
	mfa *sealbox.Box

	refreshTTL  time.Duration
	maxLifetime time.Duration
}

// RequestMeta describes the client making a request (stored with sessions).
type RequestMeta struct {
	IP        string
	UserAgent string
	DeviceID  string
}

func (m RequestMeta) session() sessionMeta {
	var out sessionMeta
	if m.DeviceID != "" {
		out.DeviceID = &m.DeviceID
	}
	if ua := truncate(m.UserAgent, 512); ua != "" {
		out.UserAgent = &ua
	}
	if a, err := netip.ParseAddr(m.IP); err == nil {
		out.IP = &a
	}
	return out
}

// TokenPair is returned by sign-in, registration and refresh.
type TokenPair struct {
	AccessToken      string    `json:"access_token"`
	TokenType        string    `json:"token_type"`
	ExpiresIn        int       `json:"expires_in"`
	ExpiresAt        time.Time `json:"expires_at"`
	RefreshToken     string    `json:"refresh_token"`
	RefreshExpiresAt time.Time `json:"refresh_expires_at"`
	SessionID        uuid.UUID `json:"session_id"`
}

// Result is a token pair plus the signed-in user.
type Result struct {
	TokenPair
	User *UserView `json:"user"`
}

// UserView is the current user as returned by GET /me.
type UserView struct {
	ID            uuid.UUID      `json:"id"`
	FullName      string         `json:"full_name"`
	Phone         *string        `json:"phone"`
	Email         *string        `json:"email"`
	AccountType   string         `json:"account_type"`
	Roles         []string       `json:"roles"`
	Status        string         `json:"status"`
	PhoneVerified bool           `json:"phone_verified"`
	EmailVerified bool           `json:"email_verified"`
	Locale        string         `json:"locale"`
	Timezone      string         `json:"timezone"`
	CreatedAt     time.Time      `json:"created_at"`
	Lawyer        *lawyerSummary `json:"lawyer,omitempty"`
}

// ---------------------------------------------------------------------------
// OTP
// ---------------------------------------------------------------------------

// SendOTP sends a code for registration or OTP sign-in. For LOGIN the code is
// only delivered when an active account exists, but the response is the
// same either way.
func (s *Service) SendOTP(ctx context.Context, phone string, purpose Purpose) error {
	return s.sendCode(ctx, phone, purpose, func(ctx context.Context) (bool, error) {
		if purpose == PurposeRegister {
			return true, nil
		}
		u, err := s.store.userByPhone(ctx, phone)
		return u != nil && u.Status != "SUSPENDED", err
	})
}

// ForgotPassword sends a PASSWORD_RESET code when an active account exists.
// The response never reveals whether it does.
func (s *Service) ForgotPassword(ctx context.Context, phone string) error {
	return s.sendCode(ctx, phone, PurposePasswordReset, func(ctx context.Context) (bool, error) {
		u, err := s.store.userByPhone(ctx, phone)
		return u != nil && u.Status != "SUSPENDED", err
	})
}

func (s *Service) sendCode(ctx context.Context, phone string, purpose Purpose, shouldSend func(context.Context) (bool, error)) error {
	if !s.sender.Available() {
		return errSMSUnavailable()
	}
	if err := s.allow(ctx, "otp-send:"+phone, limitOTPSendPerPhone); err != nil {
		return err
	}
	// The cooldown applies to every request so it reveals nothing.
	if wait, err := s.otp.Reserve(ctx, phone); err != nil {
		if errors.Is(err, ErrOTPCooldown) {
			return response.TooManyRequests(wait)
		}
		return err
	}
	send, err := shouldSend(ctx)
	if err != nil {
		return err
	}
	if !send {
		// In local development, OTP_DEV_LOG is an intentional delivery
		// substitute. Issue a code even for an unregistered phone so the
		// emulator can exercise the OTP flow before account creation. This
		// branch is unreachable in deployed environments because config rejects
		// OTP_DEV_LOG outside development/test.
		if _, devLog := s.sender.(DevLogSender); !devLog {
			return nil
		}
	}
	code, err := s.otp.Issue(ctx, phone, purpose)
	if err != nil {
		return err
	}
	// Deliver asynchronously so response timing does not depend on whether
	// an account exists (only existing accounts get a code for LOGIN/RESET).
	sendCtx, cancel := context.WithTimeout(context.WithoutCancel(ctx), 15*time.Second)
	go func() {
		defer cancel()
		if err := s.sender.SendOTP(sendCtx, phone, code, purpose); err != nil {
			logger.FromContext(sendCtx).ErrorContext(sendCtx, "otp delivery failed",
				"phone", logger.MaskPhone(phone), "purpose", purpose, "error", err)
		}
	}()
	return nil
}

// VerifyOTP checks a code and returns a single-use verification token.
func (s *Service) VerifyOTP(ctx context.Context, phone string, purpose Purpose, code string) (string, error) {
	if err := s.allow(ctx, "otp-verify:"+phone, limitOTPVerifyPerPhone); err != nil {
		return "", err
	}
	if err := s.otp.Verify(ctx, phone, purpose, code); err != nil {
		if errors.Is(err, ErrOTPInvalid) {
			s.record(ctx, auditlog.Entry{Action: "auth.otp.failed", Outcome: auditlog.Failure,
				Changes: map[string]any{"purpose": purpose, "phone": logger.MaskPhone(phone)}})
			return "", errInvalidOTP()
		}
		return "", err
	}
	return s.otp.CreateVerification(ctx, phone, purpose)
}

// ---------------------------------------------------------------------------
// Registration
// ---------------------------------------------------------------------------

// RegisterInput is shared by client and lawyer registration.
type RegisterInput struct {
	VerificationToken string
	FullName          string
	Email             string
	Password          string
	TermsVersion      string
}

// Register creates a CLIENT or LAWYER account. accountType comes from the
// endpoint, never from the request body.
func (s *Service) Register(ctx context.Context, accountType string, in RegisterInput, meta RequestMeta) (*Result, error) {
	phone, err := s.otp.PeekVerification(ctx, in.VerificationToken, PurposeRegister)
	if err != nil {
		if errors.Is(err, ErrVerificationBad) {
			return nil, errInvalidVerification()
		}
		return nil, err
	}
	fullName := strings.Join(strings.Fields(in.FullName), " ")
	email := strings.ToLower(strings.TrimSpace(in.Email))
	if err := password.Validate(in.Password, phone, strings.TrimPrefix(phone, "+91"), emailLocal(email), fullName); err != nil {
		var pe *password.PolicyError
		if errors.As(err, &pe) {
			return nil, errWeakPassword(pe.Code, pe.Message)
		}
		return nil, err
	}
	if existing, err := s.store.userByPhone(ctx, phone); err != nil {
		return nil, err
	} else if existing != nil {
		return nil, errAccountExists()
	}
	if email != "" {
		if taken, err := s.store.emailTaken(ctx, email); err != nil {
			return nil, err
		} else if taken {
			return nil, errEmailTaken()
		}
	}
	hash, err := s.hasher.Hash(in.Password)
	if err != nil {
		return nil, err
	}
	// The phone proof is single-use: consume it only once the request is valid.
	if _, err := s.otp.ConsumeVerification(ctx, in.VerificationToken, PurposeRegister); err != nil {
		return nil, errInvalidVerification()
	}

	var result *Result
	err = s.tx.WithTx(ctx, func(ctx context.Context) error {
		var emailPtr *string
		if email != "" {
			emailPtr = &email
		}
		userID, err := s.store.createUser(ctx, newUser{
			AccountType: accountType, Phone: phone, Email: emailPtr, PasswordHash: hash,
			FullName: fullName, TermsVersion: in.TermsVersion,
		})
		if err != nil {
			return mapUniqueViolation(err)
		}
		switch accountType {
		case string(authz.RoleClient):
			err = s.store.createClientProfile(ctx, userID)
		case string(authz.RoleLawyer):
			_, err = s.store.createLawyerProfile(ctx, userID, fullName, lawyerSlug(fullName))
		}
		if err != nil {
			return err
		}
		pair, err := s.createSession(ctx, userID, meta)
		if err != nil {
			return err
		}
		if err := s.audit.Record(ctx, auditlog.Entry{
			Action: "auth.register", ActorID: auditlog.ID(userID), ActorRoles: []string{accountType},
			ResourceType: "user", ResourceID: auditlog.ID(userID),
			Changes: map[string]any{"account_type": accountType, "session_id": pair.SessionID},
		}); err != nil {
			return err
		}
		user, err := s.userView(ctx, userID)
		if err != nil {
			return err
		}
		result = &Result{TokenPair: *pair, User: user}
		return nil
	})
	return result, err
}

// ---------------------------------------------------------------------------
// Sign-in
// ---------------------------------------------------------------------------

// Login signs in with phone or email plus password.
func (s *Service) Login(ctx context.Context, identifier, plain string, meta RequestMeta) (*Result, error) {
	u, newHash, err := s.checkPassword(ctx, identifier, plain)
	if err != nil {
		return nil, err
	}
	// The password is correct from here on, so account state may be revealed.
	if err := s.checkCanSignIn(ctx, u); err != nil {
		return nil, err
	}
	return s.signIn(ctx, u, newHash, "password", meta)
}

// checkPassword finds the account and checks its password, with the
// per-account rate limit, lockout and audit. newHash is set when the stored
// hash should be upgraded.
func (s *Service) checkPassword(ctx context.Context, identifier, plain string) (*userRecord, *string, error) {
	identifier = strings.TrimSpace(identifier)
	if !strings.HasPrefix(identifier, "+") {
		identifier = strings.ToLower(identifier)
	}
	// Per-account limit, keyed by a hash of the identifier so it also covers
	// accounts that do not exist (no enumeration through rate limits).
	sum := sha256.Sum256([]byte(identifier))
	if err := s.allow(ctx, "login:"+hex.EncodeToString(sum[:16]), limitLoginPerAccount); err != nil {
		return nil, nil, err
	}

	var u *userRecord
	var err error
	if strings.HasPrefix(identifier, "+") {
		u, err = s.store.userByPhone(ctx, identifier)
	} else {
		u, err = s.store.userByEmail(ctx, identifier)
	}
	if err != nil {
		return nil, nil, err
	}
	if u == nil || u.PasswordHash == nil {
		s.hasher.VerifyDummy(plain)
		s.record(ctx, auditlog.Entry{Action: "auth.login.failed", Outcome: auditlog.Failure, Reason: "unknown_account"})
		return nil, nil, errInvalidCredentials()
	}
	if u.LockedUntil != nil && u.LockedUntil.After(s.now()) {
		s.record(ctx, auditlog.Entry{Action: "auth.login.locked", Outcome: auditlog.Denied,
			ResourceType: "user", ResourceID: auditlog.ID(u.ID)})
		return nil, nil, errTooManyAttempts(u.LockedUntil.Sub(s.now()))
	}
	rehash, err := s.hasher.Verify(plain, *u.PasswordHash)
	if err != nil {
		if errors.Is(err, password.ErrMismatch) || errors.Is(err, password.ErrInvalidHash) {
			if ferr := s.store.recordLoginFailure(ctx, u.ID); ferr != nil {
				return nil, nil, ferr
			}
			s.record(ctx, auditlog.Entry{Action: "auth.login.failed", Outcome: auditlog.Failure,
				ResourceType: "user", ResourceID: auditlog.ID(u.ID), Reason: "bad_password"})
			return nil, nil, errInvalidCredentials()
		}
		return nil, nil, err
	}
	var newHash *string
	if rehash {
		if h, err := s.hasher.Hash(plain); err == nil {
			newHash = &h
		}
	}
	return u, newHash, nil
}

// LoginWithOTP signs in with a LOGIN verification token.
func (s *Service) LoginWithOTP(ctx context.Context, verificationToken string, meta RequestMeta) (*Result, error) {
	phone, err := s.otp.ConsumeVerification(ctx, verificationToken, PurposeLogin)
	if err != nil {
		if errors.Is(err, ErrVerificationBad) {
			return nil, errInvalidVerification()
		}
		return nil, err
	}
	u, err := s.store.userByPhone(ctx, phone)
	if err != nil {
		return nil, err
	}
	if u == nil {
		return nil, errAccountNotFound()
	}
	if err := s.checkCanSignIn(ctx, u); err != nil {
		return nil, err
	}
	return s.signIn(ctx, u, nil, "otp", meta)
}

func (s *Service) checkCanSignIn(ctx context.Context, u *userRecord) error {
	switch {
	case u.Status == "SUSPENDED" || u.Status == "DELETED":
		s.record(ctx, auditlog.Entry{Action: "auth.login.denied", Outcome: auditlog.Denied,
			ResourceType: "user", ResourceID: auditlog.ID(u.ID), Reason: "account_suspended"})
		return errSuspended()
	case u.AccountType == "STAFF":
		// Staff sign-in requires TOTP MFA (delivered with the admin console).
		s.record(ctx, auditlog.Entry{Action: "auth.login.denied", Outcome: auditlog.Denied,
			ResourceType: "user", ResourceID: auditlog.ID(u.ID), Reason: "mfa_required"})
		return errMFARequired()
	}
	return nil
}

func (s *Service) signIn(ctx context.Context, u *userRecord, newHash *string, method string, meta RequestMeta) (*Result, error) {
	var result *Result
	err := s.tx.WithTx(ctx, func(ctx context.Context) error {
		if err := s.store.recordLoginSuccess(ctx, u.ID, newHash); err != nil {
			return err
		}
		pair, err := s.createSession(ctx, u.ID, meta)
		if err != nil {
			return err
		}
		roles, _ := s.store.userRoles(ctx, u.ID)
		if err := s.audit.Record(ctx, auditlog.Entry{
			Action: "auth.login.succeeded", ActorID: auditlog.ID(u.ID), ActorRoles: roles,
			ResourceType: "session", ResourceID: auditlog.ID(pair.SessionID),
			Changes: map[string]any{"method": method},
		}); err != nil {
			return err
		}
		user, err := s.userView(ctx, u.ID)
		if err != nil {
			return err
		}
		result = &Result{TokenPair: *pair, User: user}
		return nil
	})
	return result, err
}

// ---------------------------------------------------------------------------
// Sessions
// ---------------------------------------------------------------------------

// createSession starts a new refresh-token family. Must run inside a transaction.
func (s *Service) createSession(ctx context.Context, userID uuid.UUID, meta RequestMeta) (*TokenPair, error) {
	familyID, err := uuid.NewV7()
	if err != nil {
		return nil, err
	}
	return s.issuePair(ctx, userID, familyID, nil, s.now().Add(s.refreshTTL), meta)
}

func (s *Service) issuePair(ctx context.Context, userID, familyID uuid.UUID, parent *uuid.UUID, refreshExp time.Time, meta RequestMeta) (*TokenPair, error) {
	plain, hash, err := newOpaqueToken()
	if err != nil {
		return nil, err
	}
	if err := s.store.insertRefreshToken(ctx, userID, familyID, parent, hash, refreshExp, meta.session()); err != nil {
		return nil, err
	}
	access, exp, err := s.tokens.IssueAccess(userID, familyID)
	if err != nil {
		return nil, err
	}
	return &TokenPair{
		AccessToken: access, TokenType: "Bearer", ExpiresIn: int(s.tokens.TTL().Seconds()), ExpiresAt: exp,
		RefreshToken: plain, RefreshExpiresAt: refreshExp, SessionID: familyID,
	}, nil
}

// Refresh rotates a refresh token. Presenting a token that was already used
// means it was copied: the whole session is revoked.
func (s *Service) Refresh(ctx context.Context, refreshToken string, meta RequestMeta) (*TokenPair, error) {
	var pair *TokenPair
	var revokedFamily *uuid.UUID
	err := s.tx.WithTx(ctx, func(ctx context.Context) error {
		rec, err := s.store.refreshForUpdate(ctx, hashToken(refreshToken))
		if err != nil {
			return err
		}
		if rec == nil || rec.RevokedAt != nil || !rec.ExpiresAt.After(s.now()) {
			return errInvalidRefresh()
		}
		if rec.UsedAt != nil {
			if _, err := s.store.revokeFamily(ctx, rec.UserID, rec.FamilyID, "REUSE_DETECTED"); err != nil {
				return err
			}
			revokedFamily = &rec.FamilyID
			return s.audit.Record(ctx, auditlog.Entry{
				Action: "auth.refresh.reuse_detected", Outcome: auditlog.Denied,
				ResourceType: "session", ResourceID: auditlog.ID(rec.FamilyID),
				Changes: map[string]any{"user_id": rec.UserID},
			})
		}
		u, err := s.store.userByID(ctx, rec.UserID)
		if err != nil {
			return err
		}
		if u == nil || u.Status == "SUSPENDED" || u.Status == "DELETED" {
			return errInvalidRefresh()
		}
		started, err := s.store.familyStartedAt(ctx, rec.FamilyID)
		if err != nil {
			return err
		}
		absolute := started.Add(s.maxLifetime)
		if !absolute.After(s.now()) {
			return errInvalidRefresh()
		}
		exp := s.now().Add(s.refreshTTL)
		if exp.After(absolute) {
			exp = absolute
		}
		if err := s.store.markUsed(ctx, rec.ID); err != nil {
			return err
		}
		pair, err = s.issuePair(ctx, rec.UserID, rec.FamilyID, &rec.ID, exp, meta)
		return err
	})
	if revokedFamily != nil {
		// The revocation committed (the closure returned nil); report failure.
		s.invalidatePrincipal(ctx, *revokedFamily)
		return nil, errInvalidRefresh()
	}
	return pair, err
}

// Logout ends the caller's current session.
func (s *Service) Logout(ctx context.Context, p *authz.Principal) error {
	return s.revokeSession(ctx, p, p.SessionID, "LOGOUT", "auth.logout")
}

// RevokeSession ends one of the caller's sessions. Sessions of other users
// are reported as not found.
func (s *Service) RevokeSession(ctx context.Context, p *authz.Principal, sessionID uuid.UUID) error {
	return s.revokeSession(ctx, p, sessionID, "LOGOUT", "auth.session.revoked")
}

func (s *Service) revokeSession(ctx context.Context, p *authz.Principal, sessionID uuid.UUID, reason, action string) error {
	err := s.tx.WithTx(ctx, func(ctx context.Context) error {
		n, err := s.store.revokeFamily(ctx, p.UserID, sessionID, reason)
		if err != nil {
			return err
		}
		if n == 0 {
			return response.NotFound()
		}
		return s.audit.Record(ctx, auditlog.Entry{Action: action, ActorID: auditlog.ID(p.UserID),
			ActorRoles: rolesOf(p), ResourceType: "session", ResourceID: auditlog.ID(sessionID)})
	})
	if err == nil {
		s.invalidatePrincipal(ctx, sessionID)
	}
	return err
}

// LogoutAll ends every session of the caller.
func (s *Service) LogoutAll(ctx context.Context, p *authz.Principal) (int, error) {
	var ids []uuid.UUID
	err := s.tx.WithTx(ctx, func(ctx context.Context) error {
		var err error
		if ids, err = s.store.revokeAllForUser(ctx, p.UserID, "LOGOUT_ALL"); err != nil {
			return err
		}
		return s.audit.Record(ctx, auditlog.Entry{Action: "auth.logout_all", ActorID: auditlog.ID(p.UserID),
			ActorRoles: rolesOf(p), ResourceType: "user", ResourceID: auditlog.ID(p.UserID),
			Changes: map[string]any{"sessions_revoked": len(ids)}})
	})
	if err == nil {
		s.invalidatePrincipal(ctx, ids...)
	}
	return len(ids), err
}

// Sessions lists the caller's active sessions.
func (s *Service) Sessions(ctx context.Context, p *authz.Principal) ([]SessionView, error) {
	views, err := s.store.activeSessions(ctx, p.UserID)
	for i := range views {
		views[i].Current = views[i].ID == p.SessionID
	}
	if views == nil {
		views = []SessionView{}
	}
	return views, err
}

// ---------------------------------------------------------------------------
// Password reset
// ---------------------------------------------------------------------------

// ResetPassword sets a new password using a PASSWORD_RESET verification token
// and signs the user out everywhere.
func (s *Service) ResetPassword(ctx context.Context, verificationToken, newPassword string) error {
	phone, err := s.otp.PeekVerification(ctx, verificationToken, PurposePasswordReset)
	if err != nil {
		if errors.Is(err, ErrVerificationBad) {
			return errInvalidVerification()
		}
		return err
	}
	u, err := s.store.userByPhone(ctx, phone)
	if err != nil {
		return err
	}
	if u == nil || u.Status == "SUSPENDED" {
		return errInvalidVerification()
	}
	if err := password.Validate(newPassword, phone, strings.TrimPrefix(phone, "+91"), emailLocal(deref(u.Email)), u.FullName); err != nil {
		var pe *password.PolicyError
		if errors.As(err, &pe) {
			return errWeakPassword(pe.Code, pe.Message)
		}
		return err
	}
	hash, err := s.hasher.Hash(newPassword)
	if err != nil {
		return err
	}
	if _, err := s.otp.ConsumeVerification(ctx, verificationToken, PurposePasswordReset); err != nil {
		return errInvalidVerification()
	}
	var revoked []uuid.UUID
	err = s.tx.WithTx(ctx, func(ctx context.Context) error {
		if err := s.store.setPassword(ctx, u.ID, hash); err != nil {
			return err
		}
		if revoked, err = s.store.revokeAllForUser(ctx, u.ID, "PASSWORD_CHANGE"); err != nil {
			return err
		}
		return s.audit.Record(ctx, auditlog.Entry{Action: "auth.password.reset", ActorID: auditlog.ID(u.ID),
			ResourceType: "user", ResourceID: auditlog.ID(u.ID),
			Changes: map[string]any{"sessions_revoked": len(revoked)}})
	})
	if err == nil {
		s.invalidatePrincipal(ctx, revoked...)
	}
	return err
}

// ---------------------------------------------------------------------------
// Current user / principal
// ---------------------------------------------------------------------------

// Me returns the caller's profile.
func (s *Service) Me(ctx context.Context, p *authz.Principal) (*UserView, error) {
	return s.userView(ctx, p.UserID)
}

func (s *Service) userView(ctx context.Context, userID uuid.UUID) (*UserView, error) {
	u, err := s.store.userByID(ctx, userID)
	if err != nil {
		return nil, err
	}
	if u == nil {
		return nil, response.NotFound()
	}
	roles, err := s.store.userRoles(ctx, userID)
	if err != nil {
		return nil, err
	}
	v := &UserView{
		ID: u.ID, FullName: u.FullName, Phone: u.Phone, Email: u.Email, AccountType: u.AccountType,
		Roles: roles, Status: u.Status, PhoneVerified: u.PhoneVerifiedAt != nil, EmailVerified: u.EmailVerifiedAt != nil,
		Locale: u.Locale, Timezone: u.Timezone, CreatedAt: u.CreatedAt,
	}
	if u.AccountType == string(authz.RoleLawyer) {
		if v.Lawyer, err = s.store.lawyerSummary(ctx, userID); err != nil {
			return nil, err
		}
	}
	return v, nil
}

// AdminView is returned by GET /admin/me for staff.
type AdminView struct {
	ID          uuid.UUID `json:"id"`
	FullName    string    `json:"full_name"`
	Email       string    `json:"email"`
	Roles       []string  `json:"roles"`
	Permissions []string  `json:"permissions"`
	// PasswordChangeRequired is set while the account has its temporary
	// password; the console asks for a new one before anything else.
	PasswordChangeRequired bool `json:"password_change_required"`
}

// AdminMe returns the staff member's identity and effective permissions.
func (s *Service) AdminMe(ctx context.Context, p *authz.Principal) (*AdminView, error) {
	u, err := s.store.userByID(ctx, p.UserID)
	if err != nil {
		return nil, err
	}
	if u == nil {
		return nil, response.NotFound()
	}
	perms := append([]string{}, p.Permissions...)
	staff, err := s.store.staff(ctx, p.UserID, false)
	if err != nil {
		return nil, err
	}
	return &AdminView{ID: u.ID, FullName: u.FullName, Email: deref(u.Email), Roles: rolesOf(p), Permissions: perms,
		PasswordChangeRequired: staff != nil && staff.MustChangePassword}, nil
}

// errors returned by principal resolution, mapped by the middleware.
var (
	errPrincipalRevoked   = errors.New("auth: session revoked")
	errPrincipalSuspended = errors.New("auth: account suspended")
)

// principal resolves the server-side identity for a verified access token,
// with a short Redis cache that revocation invalidates immediately.
func (s *Service) principal(ctx context.Context, userID, sessionID uuid.UUID) (*authz.Principal, error) {
	key := principalPrefix + sessionID.String()
	if raw, err := s.rdb.Get(ctx, key).Bytes(); err == nil {
		var p authz.Principal
		if json.Unmarshal(raw, &p) == nil && p.UserID == userID {
			return &p, nil
		}
	}
	row, err := s.store.loadPrincipal(ctx, userID, sessionID)
	if err != nil {
		return nil, err
	}
	if row == nil {
		return nil, errPrincipalRevoked
	}
	if row.Status == "SUSPENDED" || row.Status == "DELETED" {
		return nil, errPrincipalSuspended
	}
	p := &authz.Principal{UserID: userID, SessionID: sessionID, AccountType: row.AccountType, Status: row.Status,
		Roles: make([]authz.Role, 0, len(row.Roles)), Permissions: row.Permissions,
		PasswordChangeRequired: row.MustChangePassword}
	for _, r := range row.Roles {
		p.Roles = append(p.Roles, authz.Role(r))
	}
	if b, err := json.Marshal(p); err == nil {
		_ = s.rdb.Set(ctx, key, b, principalCacheTTL).Err()
	}
	return p, nil
}

func (s *Service) invalidatePrincipal(ctx context.Context, sessionIDs ...uuid.UUID) {
	if len(sessionIDs) == 0 {
		return
	}
	keys := make([]string, len(sessionIDs))
	for i, id := range sessionIDs {
		keys[i] = principalPrefix + id.String()
	}
	del := func(ctx context.Context) {
		if err := s.rdb.Del(context.WithoutCancel(ctx), keys...).Err(); err != nil {
			// Without the cache entry removal a revoked session could survive for
			// up to principalCacheTTL; make that visible.
			logger.FromContext(ctx).ErrorContext(ctx, "principal cache invalidation failed", "error", err)
		}
	}
	del(ctx)
	// Inside a transaction a concurrent request can still read the session as
	// active and cache it again before the revocation commits, so clear the
	// entry once more after the commit.
	if database.InTx(ctx) {
		database.AfterCommit(ctx, del)
	}
}

// ---------------------------------------------------------------------------
// helpers
// ---------------------------------------------------------------------------

func (s *Service) allow(ctx context.Context, key string, limit ratelimit.Limit) error {
	res, err := s.limiter.Allow(ctx, key, limit)
	if err != nil {
		// Fail closed: brute-force protection must not silently disappear.
		logger.FromContext(ctx).ErrorContext(ctx, "auth rate limiter unavailable", "error", err)
		return response.Unavailable("Please try again shortly.")
	}
	if !res.Allowed {
		return errTooManyAttempts(res.RetryAfter)
	}
	return nil
}

// record writes a best-effort audit entry outside any transaction (used for
// failures that roll nothing back). Errors are logged, not returned.
func (s *Service) record(ctx context.Context, e auditlog.Entry) {
	if err := s.audit.Record(ctx, e); err != nil {
		logger.FromContext(ctx).ErrorContext(ctx, "audit write failed", slog.String("action", e.Action), "error", err)
	}
}

func mapUniqueViolation(err error) error {
	var pgErr *pgconn.PgError
	if errors.As(err, &pgErr) && pgErr.Code == database.SQLStateUniqueViolation {
		switch pgErr.ConstraintName {
		case "ux_users_phone":
			return errAccountExists()
		case "ux_users_email":
			return errEmailTaken()
		}
	}
	return err
}

func rolesOf(p *authz.Principal) []string {
	out := make([]string, len(p.Roles))
	for i, r := range p.Roles {
		out[i] = string(r)
	}
	return out
}

func emailLocal(email string) string {
	local, _, _ := strings.Cut(email, "@")
	return local
}

func deref(s *string) string {
	if s == nil {
		return ""
	}
	return *s
}

func truncate(s string, n int) string {
	if len(s) <= n {
		return s
	}
	return s[:n]
}

var nonSlug = regexp.MustCompile(`[^a-z0-9]+`)

// lawyerSlug builds a URL handle such as "asha-rao-k7m2qp".
func lawyerSlug(name string) string {
	base := strings.Trim(nonSlug.ReplaceAllString(strings.ToLower(name), "-"), "-")
	if len(base) > 60 {
		base = strings.Trim(base[:60], "-")
	}
	if base == "" {
		base = "lawyer"
	}
	suffix := strings.ToLower(strings.ReplaceAll(uuid.NewString(), "-", "")[:6])
	return fmt.Sprintf("%s-%s", base, suffix)
}
