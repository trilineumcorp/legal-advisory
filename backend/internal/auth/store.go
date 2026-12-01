package auth

import (
	"context"
	"errors"
	"net/netip"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/pkg/database"
)

// store holds the auth module's SQL. It only touches tables the auth and
// users modules own (users, roles, user_roles, refresh_tokens, permissions,
// client_profiles, user_settings) plus the initial lawyer_profiles row
// created at lawyer registration.
type store struct {
	tx *database.TxManager
	// sessions, when set, hears about ended sessions (push devices).
	sessions SessionListener
}

type userRecord struct {
	ID                uuid.UUID
	Phone             *string
	Email             *string
	PasswordHash      *string
	FullName          string
	AccountType       string
	Status            string
	FailedLoginCount  int
	LockedUntil       *time.Time
	PhoneVerifiedAt   *time.Time
	EmailVerifiedAt   *time.Time
	Locale            string
	Timezone          string
	CreatedAt         time.Time
	PasswordChangedAt *time.Time
}

const userColumns = `id, phone_e164, email::text, password_hash, full_name, account_type, status,
	failed_login_count, locked_until, phone_verified_at, email_verified_at, locale, timezone, created_at, password_changed_at`

func scanUser(row pgx.Row) (*userRecord, error) {
	var u userRecord
	err := row.Scan(&u.ID, &u.Phone, &u.Email, &u.PasswordHash, &u.FullName, &u.AccountType, &u.Status,
		&u.FailedLoginCount, &u.LockedUntil, &u.PhoneVerifiedAt, &u.EmailVerifiedAt, &u.Locale, &u.Timezone,
		&u.CreatedAt, &u.PasswordChangedAt)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, nil
	}
	return &u, err
}

func (s *store) userByPhone(ctx context.Context, phone string) (*userRecord, error) {
	return scanUser(s.tx.Conn(ctx).QueryRow(ctx,
		`SELECT `+userColumns+` FROM users WHERE phone_e164 = $1 AND deleted_at IS NULL`, phone))
}

func (s *store) userByEmail(ctx context.Context, email string) (*userRecord, error) {
	return scanUser(s.tx.Conn(ctx).QueryRow(ctx,
		`SELECT `+userColumns+` FROM users WHERE email = $1 AND deleted_at IS NULL`, email))
}

func (s *store) userByID(ctx context.Context, id uuid.UUID) (*userRecord, error) {
	return scanUser(s.tx.Conn(ctx).QueryRow(ctx,
		`SELECT `+userColumns+` FROM users WHERE id = $1 AND deleted_at IS NULL`, id))
}

func (s *store) emailTaken(ctx context.Context, email string) (bool, error) {
	var exists bool
	err := s.tx.Conn(ctx).QueryRow(ctx,
		`SELECT EXISTS (SELECT 1 FROM users WHERE email = $1 AND deleted_at IS NULL)`, email).Scan(&exists)
	return exists, err
}

type newUser struct {
	AccountType  string
	Phone        string
	Email        *string
	PasswordHash string
	FullName     string
	TermsVersion string
}

// createUser inserts the user, its role, profile rows and settings.
func (s *store) createUser(ctx context.Context, u newUser) (uuid.UUID, error) {
	id, err := uuid.NewV7()
	if err != nil {
		return uuid.Nil, err
	}
	db := s.tx.Conn(ctx)
	_, err = db.Exec(ctx, `
		INSERT INTO users (id, phone_e164, phone_verified_at, email, password_hash, password_changed_at,
		                   full_name, account_type, terms_version, terms_accepted_at)
		VALUES ($1, $2, now(), $3, $4, now(), $5, $6, $7, now())`,
		id, u.Phone, u.Email, u.PasswordHash, u.FullName, u.AccountType, u.TermsVersion)
	if err != nil {
		return uuid.Nil, err
	}
	// The role is derived from the endpoint used (client or lawyer
	// registration), never from client input.
	if _, err := db.Exec(ctx, `
		INSERT INTO user_roles (user_id, role_id) SELECT $1, id FROM roles WHERE code = $2`, id, u.AccountType); err != nil {
		return uuid.Nil, err
	}
	if _, err := db.Exec(ctx, `INSERT INTO user_settings (user_id) VALUES ($1)`, id); err != nil {
		return uuid.Nil, err
	}
	return id, nil
}

func (s *store) createClientProfile(ctx context.Context, userID uuid.UUID) error {
	_, err := s.tx.Conn(ctx).Exec(ctx, `INSERT INTO client_profiles (user_id) VALUES ($1)`, userID)
	return err
}

func (s *store) createLawyerProfile(ctx context.Context, userID uuid.UUID, displayName, slug string) (uuid.UUID, error) {
	id, err := uuid.NewV7()
	if err != nil {
		return uuid.Nil, err
	}
	_, err = s.tx.Conn(ctx).Exec(ctx, `
		INSERT INTO lawyer_profiles (id, user_id, display_name, slug) VALUES ($1, $2, $3, $4)`,
		id, userID, displayName, slug)
	return id, err
}

type lawyerSummary struct {
	ProfileID          uuid.UUID `json:"profile_id"`
	VerificationStatus string    `json:"verification_status"`
	OnboardingStep     string    `json:"onboarding_step"`
}

func (s *store) lawyerSummary(ctx context.Context, userID uuid.UUID) (*lawyerSummary, error) {
	var l lawyerSummary
	err := s.tx.Conn(ctx).QueryRow(ctx, `
		SELECT id, verification_status, onboarding_step FROM lawyer_profiles
		 WHERE user_id = $1 AND deleted_at IS NULL`, userID).Scan(&l.ProfileID, &l.VerificationStatus, &l.OnboardingStep)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, nil
	}
	return &l, err
}

// Brute-force protection: after lockThreshold consecutive failures the
// account is locked for 15 minutes, doubling per further failure, capped at 24h.
const lockThreshold = 5

func (s *store) recordLoginFailure(ctx context.Context, id uuid.UUID) error {
	_, err := s.tx.Conn(ctx).Exec(ctx, `
		UPDATE users
		   SET failed_login_count = failed_login_count + 1,
		       locked_until = CASE WHEN failed_login_count + 1 >= $2
		           THEN now() + LEAST(interval '15 minutes' * power(2, failed_login_count + 1 - $2), interval '24 hours')
		           ELSE locked_until END
		 WHERE id = $1`, id, lockThreshold)
	return err
}

func (s *store) recordLoginSuccess(ctx context.Context, id uuid.UUID, newHash *string) error {
	_, err := s.tx.Conn(ctx).Exec(ctx, `
		UPDATE users
		   SET failed_login_count = 0, locked_until = NULL, last_login_at = now(),
		       password_hash = COALESCE($2, password_hash)
		 WHERE id = $1`, id, newHash)
	return err
}

func (s *store) setPassword(ctx context.Context, id uuid.UUID, hash string) error {
	_, err := s.tx.Conn(ctx).Exec(ctx, `
		UPDATE users SET password_hash = $2, password_changed_at = now(), failed_login_count = 0, locked_until = NULL
		 WHERE id = $1`, id, hash)
	return err
}

// ---------------------------------------------------------------------------
// Sessions (refresh token families)
// ---------------------------------------------------------------------------

type sessionMeta struct {
	DeviceID  *string
	UserAgent *string
	IP        *netip.Addr
}

type refreshRecord struct {
	ID        uuid.UUID
	UserID    uuid.UUID
	FamilyID  uuid.UUID
	ExpiresAt time.Time
	UsedAt    *time.Time
	RevokedAt *time.Time
}

func (s *store) insertRefreshToken(ctx context.Context, userID, familyID uuid.UUID, parentID *uuid.UUID,
	hash []byte, expires time.Time, meta sessionMeta) error {
	id, err := uuid.NewV7()
	if err != nil {
		return err
	}
	_, err = s.tx.Conn(ctx).Exec(ctx, `
		INSERT INTO refresh_tokens (id, user_id, family_id, parent_id, token_hash, device_id, user_agent, ip, expires_at)
		VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)`,
		id, userID, familyID, parentID, hash, meta.DeviceID, meta.UserAgent, meta.IP, expires)
	return err
}

// refreshForUpdate locks the token row so concurrent refreshes serialise.
func (s *store) refreshForUpdate(ctx context.Context, hash []byte) (*refreshRecord, error) {
	var r refreshRecord
	err := s.tx.Conn(ctx).QueryRow(ctx, `
		SELECT id, user_id, family_id, expires_at, used_at, revoked_at
		  FROM refresh_tokens WHERE token_hash = $1 FOR UPDATE`, hash).
		Scan(&r.ID, &r.UserID, &r.FamilyID, &r.ExpiresAt, &r.UsedAt, &r.RevokedAt)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, nil
	}
	return &r, err
}

func (s *store) markUsed(ctx context.Context, id uuid.UUID) error {
	_, err := s.tx.Conn(ctx).Exec(ctx, `UPDATE refresh_tokens SET used_at = now() WHERE id = $1`, id)
	return err
}

func (s *store) familyStartedAt(ctx context.Context, familyID uuid.UUID) (time.Time, error) {
	var t time.Time
	err := s.tx.Conn(ctx).QueryRow(ctx, `SELECT min(issued_at) FROM refresh_tokens WHERE family_id = $1`, familyID).Scan(&t)
	return t, err
}

// revokeFamily revokes every token of a session. userID scopes the update so
// a caller can never revoke another user's session (IDOR protection).
func (s *store) revokeFamily(ctx context.Context, userID, familyID uuid.UUID, reason string) (int64, error) {
	tag, err := s.tx.Conn(ctx).Exec(ctx, `
		UPDATE refresh_tokens SET revoked_at = now(), revoke_reason = $3
		 WHERE family_id = $1 AND user_id = $2 AND revoked_at IS NULL`, familyID, userID, reason)
	if err != nil {
		return 0, err
	}
	if s.sessions != nil {
		if err := s.sessions.SessionEnded(ctx, userID, familyID); err != nil {
			return 0, err
		}
	}
	return tag.RowsAffected(), nil
}

// revokeAllForUser revokes all sessions of a user, returning the session IDs.
func (s *store) revokeAllForUser(ctx context.Context, userID uuid.UUID, reason string) ([]uuid.UUID, error) {
	rows, err := s.tx.Conn(ctx).Query(ctx, `
		UPDATE refresh_tokens SET revoked_at = now(), revoke_reason = $2
		 WHERE user_id = $1 AND revoked_at IS NULL
		RETURNING family_id`, userID, reason)
	if err != nil {
		return nil, err
	}
	ids, err := pgx.CollectRows(rows, pgx.RowTo[uuid.UUID])
	if err != nil {
		return nil, err
	}
	if s.sessions != nil {
		if err := s.sessions.AllSessionsEnded(ctx, userID); err != nil {
			return nil, err
		}
	}
	seen := map[uuid.UUID]bool{}
	out := ids[:0]
	for _, id := range ids {
		if !seen[id] {
			seen[id] = true
			out = append(out, id)
		}
	}
	return out, nil
}

// SessionView describes an active session for GET /me/sessions.
type SessionView struct {
	ID         uuid.UUID `json:"id"`
	DeviceID   *string   `json:"device_id"`
	UserAgent  *string   `json:"user_agent"`
	IP         *string   `json:"ip"`
	StartedAt  time.Time `json:"started_at"`
	LastUsedAt time.Time `json:"last_used_at"`
	ExpiresAt  time.Time `json:"expires_at"`
	Current    bool      `json:"current"`
}

func (s *store) activeSessions(ctx context.Context, userID uuid.UUID) ([]SessionView, error) {
	rows, err := s.tx.Conn(ctx).Query(ctx, `
		SELECT family_id,
		       (array_agg(device_id ORDER BY issued_at DESC))[1],
		       (array_agg(user_agent ORDER BY issued_at DESC))[1],
		       (array_agg(host(ip) ORDER BY issued_at DESC))[1],
		       min(issued_at), max(issued_at), max(expires_at)
		  FROM refresh_tokens
		 WHERE user_id = $1 AND revoked_at IS NULL
		 GROUP BY family_id
		HAVING max(expires_at) > now()
		 ORDER BY max(issued_at) DESC`, userID)
	if err != nil {
		return nil, err
	}
	return pgx.CollectRows(rows, func(row pgx.CollectableRow) (SessionView, error) {
		var v SessionView
		err := row.Scan(&v.ID, &v.DeviceID, &v.UserAgent, &v.IP, &v.StartedAt, &v.LastUsedAt, &v.ExpiresAt)
		return v, err
	})
}

// principalRow loads the server-side identity for an access token: the user
// must exist and the session must still be active (not revoked or expired).
type principalRow struct {
	AccountType string
	Status      string
	Roles       []string
	Permissions []string
	// MustChangePassword: a staff account still on its temporary password.
	MustChangePassword bool
}

func (s *store) loadPrincipal(ctx context.Context, userID, sessionID uuid.UUID) (*principalRow, error) {
	var p principalRow
	err := s.tx.Conn(ctx).QueryRow(ctx, `
		SELECT u.account_type, u.status,
		       COALESCE(array_agg(DISTINCT r.code) FILTER (WHERE r.code IS NOT NULL), '{}'),
		       COALESCE(array_agg(DISTINCT p.code) FILTER (WHERE p.code IS NOT NULL), '{}'),
		       COALESCE((SELECT a.must_change_password FROM admin_users a WHERE a.user_id = u.id), false)
		  FROM users u
		  LEFT JOIN user_roles ur ON ur.user_id = u.id
		  LEFT JOIN roles r ON r.id = ur.role_id
		  LEFT JOIN role_permissions rp ON rp.role_id = r.id
		  LEFT JOIN permissions p ON p.id = rp.permission_id
		 WHERE u.id = $1 AND u.deleted_at IS NULL
		   AND EXISTS (SELECT 1 FROM refresh_tokens t
		                WHERE t.family_id = $2 AND t.user_id = u.id
		                  AND t.revoked_at IS NULL AND t.expires_at > now())
		 GROUP BY u.id`, userID, sessionID).Scan(&p.AccountType, &p.Status, &p.Roles, &p.Permissions, &p.MustChangePassword)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, nil
	}
	return &p, err
}

func (s *store) userRoles(ctx context.Context, userID uuid.UUID) ([]string, error) {
	rows, err := s.tx.Conn(ctx).Query(ctx, `
		SELECT r.code FROM user_roles ur JOIN roles r ON r.id = ur.role_id WHERE ur.user_id = $1 ORDER BY r.code`, userID)
	if err != nil {
		return nil, err
	}
	return pgx.CollectRows(rows, pgx.RowTo[string])
}
