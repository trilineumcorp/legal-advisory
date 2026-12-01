package auth

import (
	"context"
	"crypto/rand"
	"crypto/sha256"
	"encoding/base64"
	"encoding/hex"
	"encoding/json"
	"errors"
	"net/http"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/redis/go-redis/v9"

	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/password"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/totp"
)

// Staff sign-in is email + password, then a TOTP code (docs/ADMIN_CONSOLE.md).
// The password step returns a short-lived challenge; the code step turns it
// into a session. A staff account without MFA enrols at its first sign-in.

const (
	challengePrefix   = "auth:staff-challenge:"
	challengeTTL      = 5 * time.Minute
	challengeAttempts = 5
	mfaIssuer         = "Legal Advisory"
)

// MFA steps.
const (
	MFASetup  = "SETUP"
	MFAVerify = "VERIFY"
)

// Error codes of staff sign-in.
const (
	CodeChallengeInvalid = "MFA_CHALLENGE_INVALID"
	CodeMFACodeInvalid   = "MFA_CODE_INVALID"
)

type challenge struct {
	UserID   uuid.UUID `json:"user_id"`
	Attempts int       `json:"attempts"`
}

func challengeKey(token string) string {
	sum := sha256.Sum256([]byte(token))
	return challengePrefix + hex.EncodeToString(sum[:])
}

func errChallenge() error {
	return response.NewError(http.StatusUnauthorized, CodeChallengeInvalid, "Your sign-in expired. Please start again.")
}

// StaffChallenge is the password step's answer.
type StaffChallenge struct {
	Challenge string    `json:"challenge"`
	MFA       string    `json:"mfa"` // SETUP or VERIFY
	ExpiresAt time.Time `json:"expires_at"`
}

// staffRecord is the admin_users row of a staff member.
type staffRecord struct {
	MFASecret          []byte
	MFAEnabledAt       *time.Time
	MFALastStep        int64
	MustChangePassword bool
	DeactivatedAt      *time.Time
}

func (s *store) staff(ctx context.Context, userID uuid.UUID, lock bool) (*staffRecord, error) {
	q := `SELECT mfa_secret_enc, mfa_enabled_at, mfa_last_step, must_change_password, deactivated_at FROM admin_users WHERE user_id = $1`
	if lock {
		q += ` FOR UPDATE`
	}
	var r staffRecord
	err := s.tx.Conn(ctx).QueryRow(ctx, q, userID).Scan(&r.MFASecret, &r.MFAEnabledAt, &r.MFALastStep, &r.MustChangePassword, &r.DeactivatedAt)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, nil
	}
	return &r, err
}

// StaffLogin checks a staff member's email and password and starts the MFA
// step. Every other account gets the same answer as a wrong password, so the
// console reveals nothing about client and lawyer accounts.
func (s *Service) StaffLogin(ctx context.Context, email, plain string) (*StaffChallenge, error) {
	if strings.HasPrefix(strings.TrimSpace(email), "+") {
		return nil, errInvalidCredentials()
	}
	u, _, err := s.checkPassword(ctx, email, plain)
	if err != nil {
		return nil, err
	}
	if u.AccountType != "STAFF" {
		s.record(ctx, auditlog.Entry{Action: "auth.staff_login.denied", Outcome: auditlog.Denied,
			ResourceType: "user", ResourceID: auditlog.ID(u.ID), Reason: "not_staff"})
		return nil, errInvalidCredentials()
	}
	staff, err := s.store.staff(ctx, u.ID, false)
	if err != nil {
		return nil, err
	}
	if staff == nil || staff.DeactivatedAt != nil || u.Status == "SUSPENDED" || u.Status == "DELETED" {
		s.record(ctx, auditlog.Entry{Action: "auth.staff_login.denied", Outcome: auditlog.Denied,
			ResourceType: "user", ResourceID: auditlog.ID(u.ID), Reason: "deactivated"})
		return nil, errSuspended()
	}
	raw := make([]byte, 32)
	if _, err := rand.Read(raw); err != nil {
		return nil, err
	}
	token := base64.RawURLEncoding.EncodeToString(raw)
	data, _ := json.Marshal(challenge{UserID: u.ID})
	if err := s.rdb.Set(ctx, challengeKey(token), data, challengeTTL).Err(); err != nil {
		return nil, err
	}
	step := MFAVerify
	if staff.MFAEnabledAt == nil {
		step = MFASetup
	}
	return &StaffChallenge{Challenge: token, MFA: step, ExpiresAt: s.now().Add(challengeTTL)}, nil
}

// readChallenge returns the challenge's user, counting an attempt when asked.
// Too many attempts end the challenge.
func (s *Service) readChallenge(ctx context.Context, token string, attempt bool) (uuid.UUID, error) {
	key := challengeKey(token)
	raw, err := s.rdb.Get(ctx, key).Bytes()
	if errors.Is(err, redis.Nil) {
		return uuid.Nil, errChallenge()
	}
	if err != nil {
		return uuid.Nil, err
	}
	var c challenge
	if json.Unmarshal(raw, &c) != nil {
		return uuid.Nil, errChallenge()
	}
	if attempt {
		c.Attempts++
		if c.Attempts > challengeAttempts {
			_ = s.rdb.Del(ctx, key).Err()
			return uuid.Nil, errChallenge()
		}
		data, _ := json.Marshal(c)
		if err := s.rdb.Set(ctx, key, data, redis.KeepTTL).Err(); err != nil {
			return uuid.Nil, err
		}
	}
	return c.UserID, nil
}

// MFAEnrolment is shown once, to set up an authenticator app.
type MFAEnrolment struct {
	Secret     string `json:"secret"`
	OTPAuthURI string `json:"otpauth_uri"`
}

// StaffMFASetup gives a staff member without MFA a new secret to enrol. It
// replaces any secret not yet confirmed; an enabled secret cannot be replaced
// here (an administrator resets it).
func (s *Service) StaffMFASetup(ctx context.Context, token string) (*MFAEnrolment, error) {
	userID, err := s.readChallenge(ctx, token, false)
	if err != nil {
		return nil, err
	}
	var out *MFAEnrolment
	err = s.tx.WithTx(ctx, func(ctx context.Context) error {
		staff, err := s.store.staff(ctx, userID, true)
		if err != nil {
			return err
		}
		if staff == nil || staff.MFAEnabledAt != nil {
			return errChallenge()
		}
		secret, err := totp.NewSecret()
		if err != nil {
			return err
		}
		sealed, err := s.mfa.Seal(secret, []byte(userID.String()))
		if err != nil {
			return err
		}
		if _, err := s.tx.Conn(ctx).Exec(ctx, `UPDATE admin_users SET mfa_secret_enc = $2 WHERE user_id = $1`, userID, sealed); err != nil {
			return err
		}
		u, err := s.store.userByID(ctx, userID)
		if err != nil || u == nil {
			return errors.Join(err, errChallenge())
		}
		out = &MFAEnrolment{Secret: totp.Encode(secret), OTPAuthURI: totp.URI(secret, mfaIssuer, deref(u.Email))}
		return nil
	})
	return out, err
}

// StaffResult is a staff session.
type StaffResult struct {
	Result
	PasswordChangeRequired bool `json:"password_change_required"`
}

// StaffMFAVerify checks a TOTP code and signs the staff member in. The first
// valid code after setup enables MFA and activates the account. A code is
// accepted once only.
func (s *Service) StaffMFAVerify(ctx context.Context, token, code string, meta RequestMeta) (*StaffResult, error) {
	userID, err := s.readChallenge(ctx, token, true)
	if err != nil {
		return nil, err
	}
	var mustChange bool
	err = s.tx.WithTx(ctx, func(ctx context.Context) error {
		staff, err := s.store.staff(ctx, userID, true)
		if err != nil {
			return err
		}
		if staff == nil || staff.MFASecret == nil || staff.DeactivatedAt != nil {
			return errChallenge()
		}
		secret, err := s.mfa.Open(staff.MFASecret, []byte(userID.String()))
		if err != nil {
			return errChallenge()
		}
		step, ok := totp.Verify(secret, code, s.now(), staff.MFALastStep)
		if !ok {
			s.record(ctx, auditlog.Entry{Action: "auth.staff_login.mfa_failed", Outcome: auditlog.Failure,
				ResourceType: "user", ResourceID: auditlog.ID(userID)})
			return response.NewError(http.StatusUnauthorized, CodeMFACodeInvalid, "That code is not right. Check your authenticator app and try again.")
		}
		enabling := staff.MFAEnabledAt == nil
		if _, err := s.tx.Conn(ctx).Exec(ctx, `UPDATE admin_users SET mfa_last_step = $2,
			mfa_enabled_at = coalesce(mfa_enabled_at, $3), activated_at = coalesce(activated_at, $3) WHERE user_id = $1`,
			userID, step, s.now()); err != nil {
			return err
		}
		if enabling {
			s.record(ctx, auditlog.Entry{Action: "auth.staff_mfa.enabled", ActorID: auditlog.ID(userID),
				ResourceType: "user", ResourceID: auditlog.ID(userID)})
		}
		mustChange = staff.MustChangePassword
		return nil
	})
	// A wrong code keeps the challenge (with one attempt fewer); anything
	// else ends it.
	var apiErr *response.Error
	if err != nil && (!errors.As(err, &apiErr) || apiErr.Code != CodeMFACodeInvalid) {
		_ = s.rdb.Del(ctx, challengeKey(token)).Err()
	}
	if err != nil {
		return nil, err
	}
	_ = s.rdb.Del(ctx, challengeKey(token)).Err()
	u, err := s.store.userByID(ctx, userID)
	if err != nil {
		return nil, err
	}
	if u == nil {
		return nil, errChallenge()
	}
	res, err := s.signIn(ctx, u, nil, "password+totp", meta)
	if err != nil {
		return nil, err
	}
	return &StaffResult{Result: *res, PasswordChangeRequired: mustChange}, nil
}

// StaffChangePassword replaces a staff member's password after checking the
// current one. Every session ends, this one included: the console signs in
// again.
func (s *Service) StaffChangePassword(ctx context.Context, p *authz.Principal, current, next string) error {
	u, err := s.store.userByID(ctx, p.UserID)
	if err != nil {
		return err
	}
	if u == nil || u.Email == nil {
		return response.NotFound()
	}
	if _, _, err := s.checkPassword(ctx, *u.Email, current); err != nil {
		return err
	}
	if current == next {
		return response.Validation([]response.FieldError{{Field: "new_password", Code: "different", Message: "must be different from the current password"}})
	}
	if err := password.Validate(next, emailLocal(deref(u.Email)), u.FullName); err != nil {
		var pe *password.PolicyError
		if errors.As(err, &pe) {
			return errWeakPassword(pe.Code, pe.Message)
		}
		return err
	}
	hash, err := s.hasher.Hash(next)
	if err != nil {
		return err
	}
	var revoked []uuid.UUID
	err = s.tx.WithTx(ctx, func(ctx context.Context) error {
		if err := s.store.setPassword(ctx, p.UserID, hash); err != nil {
			return err
		}
		if _, err := s.tx.Conn(ctx).Exec(ctx, `UPDATE admin_users SET must_change_password = false WHERE user_id = $1`, p.UserID); err != nil {
			return err
		}
		if revoked, err = s.store.revokeAllForUser(ctx, p.UserID, "PASSWORD_CHANGE"); err != nil {
			return err
		}
		return s.audit.Record(ctx, auditlog.Entry{Action: "auth.password.changed", ActorID: auditlog.ID(p.UserID), ActorRoles: rolesOf(p),
			ResourceType: "user", ResourceID: auditlog.ID(p.UserID)})
	})
	if err == nil {
		s.invalidatePrincipal(ctx, revoked...)
	}
	return err
}
