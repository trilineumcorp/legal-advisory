package users

import (
	"context"
	"errors"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/pkg/database"
)

// store holds the users module's SQL: profile fields of users, plus
// client_profiles and user_settings. Every query is keyed by the caller's
// user ID taken from the authenticated principal, never from request input.
type store struct {
	tx *database.TxManager
}

type meRecord struct {
	ID                  uuid.UUID
	FullName            string
	Phone, Email        *string
	AccountType, Status string
	PhoneVerifiedAt     *time.Time
	EmailVerifiedAt     *time.Time
	Locale, Timezone    string
	CreatedAt           time.Time
	DeletionRequestedAt *time.Time
	UserVersion         int

	HasProfile         bool
	Line1, Line2       *string
	City, State        *string
	PostalCode         *string
	Country            *string
	PreferredLanguages []string
	DateOfBirth        *time.Time
	Gender             *string
	AvatarKey          *string
	AvatarUpdatedAt    *time.Time
	ProfileCompletedAt *time.Time
	ProfileVersion     *int

	Push, Email2, SMS, Marketing *bool
}

func (s *store) loadMe(ctx context.Context, userID uuid.UUID) (*meRecord, error) {
	var m meRecord
	var profileUser *uuid.UUID
	err := s.tx.Conn(ctx).QueryRow(ctx, `
		SELECT u.id, u.full_name, u.phone_e164, u.email::text, u.account_type, u.status,
		       u.phone_verified_at, u.email_verified_at, u.locale, u.timezone, u.created_at,
		       u.deletion_requested_at, u.version,
		       cp.user_id, cp.address_line1, cp.address_line2, cp.city, cp.state, cp.postal_code, cp.country,
		       cp.preferred_languages, cp.date_of_birth, cp.gender, cp.avatar_object_key, cp.avatar_updated_at,
		       cp.profile_completed_at, cp.version,
		       us.notify_push, us.notify_email, us.notify_sms, us.marketing_opt_in
		  FROM users u
		  LEFT JOIN client_profiles cp ON cp.user_id = u.id
		  LEFT JOIN user_settings us ON us.user_id = u.id
		 WHERE u.id = $1 AND u.deleted_at IS NULL`, userID).Scan(
		&m.ID, &m.FullName, &m.Phone, &m.Email, &m.AccountType, &m.Status,
		&m.PhoneVerifiedAt, &m.EmailVerifiedAt, &m.Locale, &m.Timezone, &m.CreatedAt,
		&m.DeletionRequestedAt, &m.UserVersion,
		&profileUser, &m.Line1, &m.Line2, &m.City, &m.State, &m.PostalCode, &m.Country,
		&m.PreferredLanguages, &m.DateOfBirth, &m.Gender, &m.AvatarKey, &m.AvatarUpdatedAt,
		&m.ProfileCompletedAt, &m.ProfileVersion,
		&m.Push, &m.Email2, &m.SMS, &m.Marketing)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, nil
	}
	m.HasProfile = profileUser != nil
	return &m, err
}

// updateAccount changes the account-level profile fields and bumps version.
func (s *store) updateAccount(ctx context.Context, userID uuid.UUID, fullName, locale, tz string) error {
	_, err := s.tx.Conn(ctx).Exec(ctx, `
		UPDATE users SET full_name = $2, locale = $3, timezone = $4, version = version + 1
		 WHERE id = $1 AND deleted_at IS NULL`, userID, fullName, locale, tz)
	return err
}

type profileWrite struct {
	Line1, Line2, City, State, PostalCode *string
	Country                               string
	PreferredLanguages                    []string
	DateOfBirth                           *time.Time
	Gender                                *string
	Complete                              bool
}

// replaceClientProfile overwrites the editable client profile fields
// (creating the row if a legacy account lacks one). profile_completed_at is
// kept from the first completion and cleared if the profile becomes incomplete.
func (s *store) replaceClientProfile(ctx context.Context, userID uuid.UUID, p profileWrite) error {
	_, err := s.tx.Conn(ctx).Exec(ctx, `
		INSERT INTO client_profiles (user_id, address_line1, address_line2, city, state, postal_code, country,
		                             preferred_languages, date_of_birth, gender, profile_completed_at)
		VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, CASE WHEN $11 THEN now() END)
		ON CONFLICT (user_id) DO UPDATE SET
		    address_line1 = EXCLUDED.address_line1, address_line2 = EXCLUDED.address_line2,
		    city = EXCLUDED.city, state = EXCLUDED.state, postal_code = EXCLUDED.postal_code,
		    country = EXCLUDED.country, preferred_languages = EXCLUDED.preferred_languages,
		    date_of_birth = EXCLUDED.date_of_birth, gender = EXCLUDED.gender,
		    profile_completed_at = CASE WHEN $11 THEN COALESCE(client_profiles.profile_completed_at, now()) END,
		    version = client_profiles.version + 1`,
		userID, p.Line1, p.Line2, p.City, p.State, p.PostalCode, p.Country,
		p.PreferredLanguages, p.DateOfBirth, p.Gender, p.Complete)
	return err
}

func (s *store) updatePreferences(ctx context.Context, userID uuid.UUID, p NotificationPrefs) error {
	_, err := s.tx.Conn(ctx).Exec(ctx, `
		INSERT INTO user_settings (user_id, notify_push, notify_email, notify_sms, marketing_opt_in, marketing_opt_in_at)
		VALUES ($1, $2, $3, $4, $5, CASE WHEN $5 THEN now() END)
		ON CONFLICT (user_id) DO UPDATE SET
		    notify_push = EXCLUDED.notify_push, notify_email = EXCLUDED.notify_email,
		    notify_sms = EXCLUDED.notify_sms, marketing_opt_in = EXCLUDED.marketing_opt_in,
		    marketing_opt_in_at = CASE
		        WHEN NOT EXCLUDED.marketing_opt_in THEN NULL
		        WHEN user_settings.marketing_opt_in THEN user_settings.marketing_opt_in_at
		        ELSE now() END`,
		userID, p.Push, p.Email, p.SMS, p.Marketing)
	return err
}

// setAvatar stores the new avatar key and returns the previous one. It must
// run inside a transaction: the row is locked first so the returned old key
// is exactly the one being replaced.
func (s *store) setAvatar(ctx context.Context, userID uuid.UUID, key *string) (*string, error) {
	db := s.tx.Conn(ctx)
	var old *string
	err := db.QueryRow(ctx, `SELECT avatar_object_key FROM client_profiles WHERE user_id = $1 FOR UPDATE`, userID).Scan(&old)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, errNoClientProfile
	}
	if err != nil {
		return nil, err
	}
	_, err = db.Exec(ctx, `
		UPDATE client_profiles
		   SET avatar_object_key = $2, avatar_updated_at = CASE WHEN $2::text IS NULL THEN NULL ELSE now() END,
		       version = version + 1
		 WHERE user_id = $1`, userID, key)
	return old, err
}

var errNoClientProfile = errors.New("users: client profile missing")

func (s *store) requestDeletion(ctx context.Context, userID uuid.UUID) (time.Time, error) {
	var at time.Time
	err := s.tx.Conn(ctx).QueryRow(ctx, `
		UPDATE users SET status = 'PENDING_DELETION', deletion_requested_at = now(), version = version + 1
		 WHERE id = $1 AND status = 'ACTIVE'
		RETURNING deletion_requested_at`, userID).Scan(&at)
	if errors.Is(err, pgx.ErrNoRows) {
		return time.Time{}, errNotActive
	}
	return at, err
}

var errNotActive = errors.New("users: account is not active")

func (s *store) cancelDeletion(ctx context.Context, userID uuid.UUID) (bool, error) {
	tag, err := s.tx.Conn(ctx).Exec(ctx, `
		UPDATE users SET status = 'ACTIVE', deletion_requested_at = NULL, version = version + 1
		 WHERE id = $1 AND status = 'PENDING_DELETION'`, userID)
	return tag.RowsAffected() == 1, err
}
