package users

import (
	"context"
	"errors"
	"fmt"
	"net/http"
	"regexp"
	"strings"
	"time"
	_ "time/tzdata" // embeds the IANA time zone database for validation on any host

	"github.com/google/uuid"
	"github.com/redis/go-redis/v9"

	"github.com/trilineum/legaladvisory/backend/internal/lawyers"
	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/database"
	"github.com/trilineum/legaladvisory/backend/pkg/logger"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/storage"
)

// DeletionGracePeriod is how long a deletion request can be cancelled before
// the account is anonymised.
const DeletionGracePeriod = 30 * 24 * time.Hour

const (
	avatarUploadTTL     = 10 * time.Minute
	avatarURLTTL        = 15 * time.Minute
	avatarUploadPrefix  = "users:avatar-upload:"
	revokeReasonDeleted = "ACCOUNT_DELETION_REQUESTED"
)

// Dependencies on other modules, defined by this consumer.

// Reauthenticator verifies passwords and revokes sessions (auth module).
type Reauthenticator interface {
	VerifyPassword(ctx context.Context, userID uuid.UUID, plain string) error
	RevokeAllSessions(ctx context.Context, userID uuid.UUID, reason string) (int, error)
}

// LawyerDirectory looks up a user's lawyer profile (lawyers module).
type LawyerDirectory interface {
	SummaryForUser(ctx context.Context, userID uuid.UUID) (*lawyers.Summary, error)
}

// BookingChecker reports unfinished bookings (bookings module).
type BookingChecker interface {
	HasOpenBookings(ctx context.Context, clientUserID uuid.UUID, lawyerProfileID *uuid.UUID) (bool, error)
}

// BalanceChecker reports unsettled lawyer earnings (payouts module).
type BalanceChecker interface {
	HasUnsettledBalance(ctx context.Context, lawyerProfileID uuid.UUID) (bool, error)
}

// Service implements the user profile use cases. Every method acts on the
// authenticated principal's own account; no method accepts a user ID from
// the request, which makes cross-user access (IDOR) impossible by design.
type Service struct {
	store    *store
	tx       *database.TxManager
	storage  storage.ObjectStorage
	rdb      redis.UniversalClient
	audit    auditlog.Recorder
	auth     Reauthenticator
	lawyers  LawyerDirectory
	bookings BookingChecker
	balances BalanceChecker
	now      func() time.Time
}

// ---------------------------------------------------------------------------
// GET /me
// ---------------------------------------------------------------------------

// Me returns the caller's profile and an ETag for optimistic concurrency.
func (s *Service) Me(ctx context.Context, p *authz.Principal) (*MeView, string, error) {
	rec, err := s.store.loadMe(ctx, p.UserID)
	if err != nil {
		return nil, "", err
	}
	if rec == nil {
		return nil, "", response.NotFound()
	}
	view := &MeView{
		ID: rec.ID, FullName: rec.FullName, Phone: rec.Phone, Email: rec.Email,
		AccountType: rec.AccountType, Roles: roleNames(p), Status: rec.Status,
		PhoneVerified: rec.PhoneVerifiedAt != nil, EmailVerified: rec.EmailVerifiedAt != nil,
		Locale: rec.Locale, Timezone: rec.Timezone, CreatedAt: rec.CreatedAt,
		NotificationPreferences: NotificationPrefs{
			Push: boolOr(rec.Push, true), Email: boolOr(rec.Email2, true),
			SMS: boolOr(rec.SMS, true), Marketing: boolOr(rec.Marketing, false),
		},
	}
	if rec.DeletionRequestedAt != nil {
		view.Deletion = &DeletionView{RequestedAt: *rec.DeletionRequestedAt, ScheduledFor: rec.DeletionRequestedAt.Add(DeletionGracePeriod)}
	}
	if rec.AccountType == string(authz.RoleClient) && rec.HasProfile {
		view.Profile = s.profileView(ctx, rec)
	}
	if rec.AccountType == string(authz.RoleLawyer) && s.lawyers != nil {
		if view.Lawyer, err = s.lawyers.SummaryForUser(ctx, rec.ID); err != nil {
			return nil, "", err
		}
	}
	pv := 0
	if rec.ProfileVersion != nil {
		pv = *rec.ProfileVersion
	}
	return view, fmt.Sprintf(`W/"%d.%d"`, rec.UserVersion, pv), nil
}

func (s *Service) profileView(ctx context.Context, rec *meRecord) *ProfileView {
	pv := &ProfileView{
		PreferredLanguages: rec.PreferredLanguages,
		Gender:             rec.Gender,
		Completed:          rec.ProfileCompletedAt != nil,
	}
	if pv.PreferredLanguages == nil {
		pv.PreferredLanguages = []string{}
	}
	if rec.DateOfBirth != nil {
		d := rec.DateOfBirth.Format("2006-01-02")
		pv.DateOfBirth = &d
	}
	if rec.City != nil && rec.State != nil {
		pv.Address = &AddressView{Line1: rec.Line1, Line2: rec.Line2, City: *rec.City, State: *rec.State,
			PostalCode: rec.PostalCode, Country: strOr(rec.Country, "IN")}
	}
	if rec.AvatarKey != nil && rec.AvatarUpdatedAt != nil && s.storage.Available() {
		req, err := s.storage.PresignDownload(ctx, storage.DownloadInput{Key: *rec.AvatarKey, Inline: true, TTL: avatarURLTTL})
		if err != nil {
			// A missing photo URL must not break the profile; log and omit it.
			logger.FromContext(ctx).WarnContext(ctx, "avatar presign failed", "error", err)
		} else {
			pv.Avatar = &AvatarView{URL: req.URL, ExpiresAt: req.ExpiresAt, UpdatedAt: *rec.AvatarUpdatedAt}
		}
	}
	return pv
}

// ---------------------------------------------------------------------------
// PUT /me
// ---------------------------------------------------------------------------

var postalIN = regexp.MustCompile(`^[1-9][0-9]{5}$`)

// UpdateMe replaces the editable profile. ifMatch, when non-empty, must equal
// the current ETag (412 otherwise).
func (s *Service) UpdateMe(ctx context.Context, p *authz.Principal, in updateMeRequest, ifMatch string) (*MeView, string, error) {
	fields := s.validateUpdate(p, &in)
	if len(fields) > 0 {
		return nil, "", response.Validation(fields)
	}
	fullName := strings.Join(strings.Fields(in.FullName), " ")

	err := s.tx.WithTx(ctx, func(ctx context.Context) error {
		if ifMatch != "" {
			_, etag, err := s.Me(ctx, p)
			if err != nil {
				return err
			}
			if etag != ifMatch {
				return errPreconditionFailed()
			}
		}
		if err := s.store.updateAccount(ctx, p.UserID, fullName, in.Locale, in.Timezone); err != nil {
			return err
		}
		changed := []string{"full_name", "locale", "timezone"}
		if in.Profile != nil {
			if err := s.store.replaceClientProfile(ctx, p.UserID, profileWriteFrom(in.Profile, fullName)); err != nil {
				return err
			}
			changed = append(changed, "profile")
		}
		// Field names only; values are personal data and stay out of the audit log.
		return s.audit.Record(ctx, auditlog.Entry{Action: "user.profile.updated", ActorID: auditlog.ID(p.UserID),
			ActorRoles: roleNames(p), ResourceType: "user", ResourceID: auditlog.ID(p.UserID),
			Changes: map[string]any{"fields": changed}})
	})
	if err != nil {
		return nil, "", err
	}
	return s.Me(ctx, p)
}

func (s *Service) validateUpdate(p *authz.Principal, in *updateMeRequest) []response.FieldError {
	var fields []response.FieldError
	add := func(field, code, msg string) {
		fields = append(fields, response.FieldError{Field: field, Code: code, Message: msg})
	}
	if _, err := time.LoadLocation(in.Timezone); err != nil || in.Timezone == "Local" || in.Timezone == "" {
		add("timezone", "timezone", "must be an IANA time zone such as Asia/Kolkata")
	}
	isClient := p.AccountType == string(authz.RoleClient)
	switch {
	case isClient && in.Profile == nil:
		add("profile", "required", "is required for client accounts")
	case !isClient && in.Profile != nil:
		add("profile", "not_allowed", "is only available to client accounts")
	}
	if in.Profile == nil {
		return fields
	}
	pr := in.Profile
	if pr.DateOfBirth != nil {
		if dob, err := time.Parse("2006-01-02", *pr.DateOfBirth); err == nil {
			if !dob.Before(s.now()) || dob.Year() < 1900 {
				add("profile.date_of_birth", "range", "must be a past date after 1900")
			}
		}
	}
	if a := pr.Address; a != nil {
		country := a.Country
		if country == "" {
			country = "IN"
		}
		if a.PostalCode != nil && country == "IN" && !postalIN.MatchString(*a.PostalCode) {
			add("profile.address.postal_code", "postal_code", "must be a 6-digit PIN code")
		}
		if a.Line2 != nil && a.Line1 == nil {
			add("profile.address.line2", "requires_line1", "requires line1")
		}
	}
	return fields
}

func profileWriteFrom(pr *profileInput, fullName string) profileWrite {
	w := profileWrite{Country: "IN", PreferredLanguages: pr.PreferredLanguages, Gender: pr.Gender}
	if w.PreferredLanguages == nil {
		w.PreferredLanguages = []string{}
	}
	if pr.DateOfBirth != nil {
		if d, err := time.Parse("2006-01-02", *pr.DateOfBirth); err == nil {
			w.DateOfBirth = &d
		}
	}
	if a := pr.Address; a != nil {
		city, state := strings.TrimSpace(a.City), strings.TrimSpace(a.State)
		w.City, w.State = &city, &state
		w.Line1, w.Line2, w.PostalCode = trimPtr(a.Line1), trimPtr(a.Line2), trimPtr(a.PostalCode)
		if a.Country != "" {
			w.Country = a.Country
		}
	}
	// Required before the first booking (PRD C-04): name and city.
	w.Complete = fullName != "" && w.City != nil
	return w
}

// ---------------------------------------------------------------------------
// Notification preferences
// ---------------------------------------------------------------------------

// UpdatePreferences replaces the caller's notification preferences.
func (s *Service) UpdatePreferences(ctx context.Context, p *authz.Principal, prefs NotificationPrefs) (NotificationPrefs, error) {
	err := s.tx.WithTx(ctx, func(ctx context.Context) error {
		if err := s.store.updatePreferences(ctx, p.UserID, prefs); err != nil {
			return err
		}
		return s.audit.Record(ctx, auditlog.Entry{Action: "user.notification_preferences.updated",
			ActorID: auditlog.ID(p.UserID), ActorRoles: roleNames(p), ResourceType: "user", ResourceID: auditlog.ID(p.UserID),
			Changes: map[string]any{"push": prefs.Push, "email": prefs.Email, "sms": prefs.SMS, "marketing": prefs.Marketing}})
	})
	return prefs, err
}

// ---------------------------------------------------------------------------
// Profile photo
// ---------------------------------------------------------------------------

// pendingAvatarKey is where the client uploads. It is derived from the
// caller's own user ID, so one user can never complete another's upload.
func pendingAvatarKey(userID, uploadID uuid.UUID) string {
	return "avatar-uploads/" + userID.String() + "/" + uploadID.String()
}

func uploadStateKey(userID, uploadID uuid.UUID) string {
	return avatarUploadPrefix + userID.String() + ":" + uploadID.String()
}

// StartAvatarUpload issues a presigned PUT for a new profile photo.
func (s *Service) StartAvatarUpload(ctx context.Context, p *authz.Principal, contentType string, size int64) (*AvatarUploadView, error) {
	if !s.storage.Available() {
		return nil, errStorageUnavailable()
	}
	uploadID, err := uuid.NewV7()
	if err != nil {
		return nil, err
	}
	req, err := s.storage.PresignUpload(ctx, storage.UploadInput{
		Key: pendingAvatarKey(p.UserID, uploadID), ContentType: contentType, SizeBytes: size,
		TTL: avatarUploadTTL, AllowedTypes: avatarTypeSet(), MaxBytes: avatarMaxUploadBytes,
	})
	if err != nil {
		return nil, err
	}
	if err := s.rdb.Set(ctx, uploadStateKey(p.UserID, uploadID), contentType, avatarUploadTTL).Err(); err != nil {
		return nil, err
	}
	headers := req.Headers
	if headers == nil {
		headers = map[string]string{}
	}
	return &AvatarUploadView{UploadID: uploadID, Upload: PresignedView{URL: req.URL, Method: req.Method, Headers: headers, ExpiresAt: req.ExpiresAt}}, nil
}

// CompleteAvatarUpload validates and re-encodes the uploaded photo and makes
// it the caller's avatar.
func (s *Service) CompleteAvatarUpload(ctx context.Context, p *authz.Principal, uploadID uuid.UUID) (*AvatarView, error) {
	if !s.storage.Available() {
		return nil, errStorageUnavailable()
	}
	// The upload record is scoped to the caller; another user's upload ID is
	// simply not found.
	contentType, err := s.rdb.GetDel(ctx, uploadStateKey(p.UserID, uploadID)).Result()
	if errors.Is(err, redis.Nil) {
		return nil, response.NotFound()
	}
	if err != nil {
		return nil, err
	}
	pending := pendingAvatarKey(p.UserID, uploadID)
	defer func() { _ = s.storage.Delete(context.WithoutCancel(ctx), pending) }()

	data, _, err := s.storage.Get(ctx, pending, avatarMaxUploadBytes)
	switch {
	case errors.Is(err, storage.ErrNotFound):
		return nil, errUploadMissing()
	case errors.Is(err, storage.ErrTooLarge):
		return nil, errInvalidImage("The image must be 5 MB or smaller.")
	case err != nil:
		return nil, err
	}
	clean, err := sanitizeAvatar(data, contentType)
	if err != nil {
		return nil, errInvalidImage(imageErrorMessage(err))
	}

	now := s.now().UTC()
	finalID, err := uuid.NewV7()
	if err != nil {
		return nil, err
	}
	finalKey := fmt.Sprintf("avatars/%04d/%02d/%s", now.Year(), int(now.Month()), finalID)
	if err := s.storage.Put(ctx, finalKey, "image/jpeg", clean); err != nil {
		return nil, err
	}

	var old *string
	err = s.tx.WithTx(ctx, func(ctx context.Context) error {
		var err error
		if old, err = s.store.setAvatar(ctx, p.UserID, &finalKey); err != nil {
			return err
		}
		return s.audit.Record(ctx, auditlog.Entry{Action: "user.avatar.updated", ActorID: auditlog.ID(p.UserID),
			ActorRoles: roleNames(p), ResourceType: "user", ResourceID: auditlog.ID(p.UserID)})
	})
	if err != nil {
		_ = s.storage.Delete(context.WithoutCancel(ctx), finalKey)
		if errors.Is(err, errNoClientProfile) {
			return nil, response.NotFound()
		}
		return nil, err
	}
	if old != nil {
		_ = s.storage.Delete(context.WithoutCancel(ctx), *old)
	}
	req, err := s.storage.PresignDownload(ctx, storage.DownloadInput{Key: finalKey, Inline: true, TTL: avatarURLTTL})
	if err != nil {
		return nil, err
	}
	return &AvatarView{URL: req.URL, ExpiresAt: req.ExpiresAt, UpdatedAt: now}, nil
}

// DeleteAvatar removes the caller's profile photo.
func (s *Service) DeleteAvatar(ctx context.Context, p *authz.Principal) error {
	var old *string
	err := s.tx.WithTx(ctx, func(ctx context.Context) error {
		var err error
		if old, err = s.store.setAvatar(ctx, p.UserID, nil); err != nil {
			return err
		}
		if old == nil {
			return response.NotFound()
		}
		return s.audit.Record(ctx, auditlog.Entry{Action: "user.avatar.removed", ActorID: auditlog.ID(p.UserID),
			ActorRoles: roleNames(p), ResourceType: "user", ResourceID: auditlog.ID(p.UserID)})
	})
	if errors.Is(err, errNoClientProfile) {
		return response.NotFound()
	}
	if err == nil && old != nil && s.storage.Available() {
		_ = s.storage.Delete(context.WithoutCancel(ctx), *old)
	}
	return err
}

// ---------------------------------------------------------------------------
// Account deletion
// ---------------------------------------------------------------------------

// RequestDeletion starts the 30-day deletion grace period after
// re-authentication, then signs the user out everywhere.
func (s *Service) RequestDeletion(ctx context.Context, p *authz.Principal, password, reason string) (*DeletionView, error) {
	if p.IsStaff() || p.AccountType == "STAFF" {
		return nil, response.NewError(http.StatusForbidden, response.CodeForbidden,
			"Staff accounts are closed by an administrator.")
	}
	// The account status is checked in the database (not the cached
	// principal), atomically with the update.
	if err := s.auth.VerifyPassword(ctx, p.UserID, password); err != nil {
		return nil, err
	}

	var lawyerProfile *uuid.UUID
	if p.AccountType == string(authz.RoleLawyer) && s.lawyers != nil {
		sum, err := s.lawyers.SummaryForUser(ctx, p.UserID)
		if err != nil {
			return nil, err
		}
		if sum != nil {
			lawyerProfile = &sum.ProfileID
		}
	}
	if s.bookings != nil {
		open, err := s.bookings.HasOpenBookings(ctx, p.UserID, lawyerProfile)
		if err != nil {
			return nil, err
		}
		if open {
			return nil, errOpenBookings()
		}
	}
	if lawyerProfile != nil && s.balances != nil {
		unsettled, err := s.balances.HasUnsettledBalance(ctx, *lawyerProfile)
		if err != nil {
			return nil, err
		}
		if unsettled {
			return nil, errUnsettledBalance()
		}
	}

	var requestedAt time.Time
	err := s.tx.WithTx(ctx, func(ctx context.Context) error {
		var err error
		if requestedAt, err = s.store.requestDeletion(ctx, p.UserID); err != nil {
			if errors.Is(err, errNotActive) {
				return errDeletionAlreadyRequested()
			}
			return err
		}
		changes := map[string]any{"grace_period_days": int(DeletionGracePeriod.Hours() / 24)}
		if reason != "" {
			changes["reason_provided"] = true // free text may contain personal data; not stored in the audit log
		}
		return s.audit.Record(ctx, auditlog.Entry{Action: "user.deletion.requested", ActorID: auditlog.ID(p.UserID),
			ActorRoles: roleNames(p), ResourceType: "user", ResourceID: auditlog.ID(p.UserID), Changes: changes})
	})
	if err != nil {
		return nil, err
	}
	if _, err := s.auth.RevokeAllSessions(ctx, p.UserID, revokeReasonDeleted); err != nil {
		logger.FromContext(ctx).ErrorContext(ctx, "revoking sessions after deletion request failed", "error", err)
	}
	return &DeletionView{RequestedAt: requestedAt, ScheduledFor: requestedAt.Add(DeletionGracePeriod)}, nil
}

// CancelDeletion withdraws a pending deletion request.
func (s *Service) CancelDeletion(ctx context.Context, p *authz.Principal) error {
	return s.tx.WithTx(ctx, func(ctx context.Context) error {
		ok, err := s.store.cancelDeletion(ctx, p.UserID)
		if err != nil {
			return err
		}
		if !ok {
			return errNoDeletionRequest()
		}
		return s.audit.Record(ctx, auditlog.Entry{Action: "user.deletion.cancelled", ActorID: auditlog.ID(p.UserID),
			ActorRoles: roleNames(p), ResourceType: "user", ResourceID: auditlog.ID(p.UserID)})
	})
}

// ---------------------------------------------------------------------------
// helpers
// ---------------------------------------------------------------------------

func roleNames(p *authz.Principal) []string {
	out := make([]string, len(p.Roles))
	for i, r := range p.Roles {
		out[i] = string(r)
	}
	return out
}

func boolOr(b *bool, def bool) bool {
	if b == nil {
		return def
	}
	return *b
}

func strOr(s *string, def string) string {
	if s == nil || *s == "" {
		return def
	}
	return *s
}

func trimPtr(s *string) *string {
	if s == nil {
		return nil
	}
	t := strings.TrimSpace(*s)
	if t == "" {
		return nil
	}
	return &t
}

func imageErrorMessage(err error) string {
	switch {
	case errors.Is(err, errTypeMismatch):
		return "The file content does not match its declared type."
	case errors.Is(err, errImageTooSmall):
		return "The image must be at least 64×64 pixels."
	case errors.Is(err, errImageTooLarge):
		return "The image dimensions are too large."
	default:
		return "The file is not a supported image (JPEG, PNG or WebP)."
	}
}
