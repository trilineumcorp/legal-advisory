package users

import (
	"time"

	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/internal/lawyers"
)

// ---------------------------------------------------------------------------
// Responses. Every field is listed explicitly: internal columns such as
// password_hash, failed_login_count, locked_until, terms metadata, version
// counters or storage object keys are never serialised.
// ---------------------------------------------------------------------------

// MeView is the response of GET/PUT /me.
type MeView struct {
	ID                      uuid.UUID         `json:"id"`
	FullName                string            `json:"full_name"`
	Phone                   *string           `json:"phone"`
	Email                   *string           `json:"email"`
	AccountType             string            `json:"account_type"`
	Roles                   []string          `json:"roles"`
	Status                  string            `json:"status"`
	PhoneVerified           bool              `json:"phone_verified"`
	EmailVerified           bool              `json:"email_verified"`
	Locale                  string            `json:"locale"`
	Timezone                string            `json:"timezone"`
	CreatedAt               time.Time         `json:"created_at"`
	Profile                 *ProfileView      `json:"profile"`
	Lawyer                  *lawyers.Summary  `json:"lawyer"`
	NotificationPreferences NotificationPrefs `json:"notification_preferences"`
	Deletion                *DeletionView     `json:"deletion"`
}

// ProfileView is the client profile (clients only).
type ProfileView struct {
	Address            *AddressView `json:"address"`
	PreferredLanguages []string     `json:"preferred_languages"`
	DateOfBirth        *string      `json:"date_of_birth"`
	Gender             *string      `json:"gender"`
	Avatar             *AvatarView  `json:"avatar"`
	Completed          bool         `json:"completed"`
}

// AddressView is the client's postal address.
type AddressView struct {
	Line1      *string `json:"line1"`
	Line2      *string `json:"line2"`
	City       string  `json:"city"`
	State      string  `json:"state"`
	PostalCode *string `json:"postal_code"`
	Country    string  `json:"country"`
}

// AvatarView is a short-lived URL for the profile photo. The storage key is
// never exposed.
type AvatarView struct {
	URL       string    `json:"url"`
	ExpiresAt time.Time `json:"expires_at"`
	UpdatedAt time.Time `json:"updated_at"`
}

// NotificationPrefs are the user's channel preferences.
type NotificationPrefs struct {
	Push      bool `json:"push"`
	Email     bool `json:"email"`
	SMS       bool `json:"sms"`
	Marketing bool `json:"marketing"`
}

// DeletionView describes a pending account deletion.
type DeletionView struct {
	RequestedAt  time.Time `json:"requested_at"`
	ScheduledFor time.Time `json:"scheduled_for"`
}

// AvatarUploadView is returned when an avatar upload is started.
type AvatarUploadView struct {
	UploadID uuid.UUID     `json:"upload_id"`
	Upload   PresignedView `json:"upload"`
}

// PresignedView tells the client how to upload directly to storage.
type PresignedView struct {
	URL       string            `json:"url"`
	Method    string            `json:"method"`
	Headers   map[string]string `json:"headers"`
	ExpiresAt time.Time         `json:"expires_at"`
}

// ---------------------------------------------------------------------------
// Requests. The decoder rejects unknown fields, so identifiers ("id",
// "user_id"), roles or status cannot be smuggled in.
// ---------------------------------------------------------------------------

// updateMeRequest is the full replacement of the editable profile (PUT).
type updateMeRequest struct {
	FullName string `json:"full_name" validate:"required,min=2,max=200"`
	// Supported app languages (UI locale).
	Locale   string        `json:"locale" validate:"required,oneof=en-IN hi-IN bn-IN mr-IN ta-IN te-IN kn-IN gu-IN ml-IN pa-IN or-IN"`
	Timezone string        `json:"timezone" validate:"required,max=64"`
	Profile  *profileInput `json:"profile"`
}

type profileInput struct {
	Address            *addressInput `json:"address"`
	PreferredLanguages []string      `json:"preferred_languages" validate:"max=10,unique,dive,min=2,max=3,lowercase,alpha"`
	DateOfBirth        *string       `json:"date_of_birth" validate:"omitempty,datetime=2006-01-02"`
	Gender             *string       `json:"gender" validate:"omitempty,oneof=FEMALE MALE NON_BINARY UNDISCLOSED"`
}

type addressInput struct {
	Line1      *string `json:"line1" validate:"omitempty,min=1,max=200"`
	Line2      *string `json:"line2" validate:"omitempty,max=200"`
	City       string  `json:"city" validate:"required,min=1,max=100"`
	State      string  `json:"state" validate:"required,min=1,max=100"`
	PostalCode *string `json:"postal_code" validate:"omitempty,min=3,max=10"`
	Country    string  `json:"country" validate:"omitempty,len=2,uppercase,alpha"`
}

type notificationPrefsRequest struct {
	Push      *bool `json:"push" validate:"required"`
	Email     *bool `json:"email" validate:"required"`
	SMS       *bool `json:"sms" validate:"required"`
	Marketing *bool `json:"marketing" validate:"required"`
}

type avatarUploadRequest struct {
	ContentType string `json:"content_type" validate:"required,oneof=image/jpeg image/png image/webp"`
	SizeBytes   int64  `json:"size_bytes" validate:"required,min=1,max=5242880"`
}

type avatarCompleteRequest struct {
	UploadID string `json:"upload_id" validate:"required,uuid"`
}

type deletionRequest struct {
	CurrentPassword string `json:"current_password" validate:"required,max=128"`
	Reason          string `json:"reason" validate:"omitempty,max=500"`
}
