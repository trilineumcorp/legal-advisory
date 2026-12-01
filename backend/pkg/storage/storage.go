// Package storage defines private object storage (AWS S3) access through
// short-lived presigned URLs. Objects are never public; see docs/SECURITY.md §6.
//
// The S3 implementation lives in s3.go (AWS S3 in deployed environments,
// MinIO locally); Unconfigured is used when no storage is configured.
package storage

import (
	"context"
	"errors"
	"fmt"
	"path"
	"regexp"
	"strings"
	"time"

	"github.com/google/uuid"
)

// Limits shared by all implementations.
const (
	MaxPresignTTL     = 15 * time.Minute
	DefaultPresignTTL = 5 * time.Minute
	MaxUploadBytes    = 20 << 20 // 20 MiB
)

// Errors.
var (
	ErrNotConfigured = errors.New("storage: object storage is not configured")
	ErrNotFound      = errors.New("storage: object not found")
	ErrTooLarge      = errors.New("storage: object exceeds the size limit")
)

// AllowedUploadTypes is the MIME allowlist for user documents.
var AllowedUploadTypes = map[string]struct{}{
	"application/pdf": {},
	"image/jpeg":      {},
	"image/png":       {},
	"application/vnd.openxmlformats-officedocument.wordprocessingml.document": {},
}

// PresignedRequest is what a client needs to perform the upload/download.
type PresignedRequest struct {
	URL       string            `json:"url"`
	Method    string            `json:"method"`
	Headers   map[string]string `json:"headers,omitempty"`
	ExpiresAt time.Time         `json:"expires_at"`
}

// UploadInput describes an upload to presign.
type UploadInput struct {
	Key         string
	ContentType string
	SizeBytes   int64
	TTL         time.Duration
	// AllowedTypes overrides AllowedUploadTypes (e.g. images only for avatars).
	AllowedTypes map[string]struct{}
	// MaxBytes overrides MaxUploadBytes when smaller than it.
	MaxBytes int64
}

// DownloadInput describes a download to presign.
type DownloadInput struct {
	Key string
	// Filename sets Content-Disposition: attachment; filename="...".
	Filename string
	// Inline serves the object for display (images) instead of as an attachment.
	Inline bool
	// ContentType, when set, is the Content-Type the download is served
	// with, whatever the object was stored with (the type the server
	// verified, so browsers do not sniff something else).
	ContentType string
	TTL         time.Duration
}

// ObjectInfo is metadata returned by Head.
type ObjectInfo struct {
	Key         string
	SizeBytes   int64
	ContentType string
}

// ObjectStorage is implemented by the S3 adapter (and test fakes).
type ObjectStorage interface {
	PresignUpload(ctx context.Context, in UploadInput) (PresignedRequest, error)
	PresignDownload(ctx context.Context, in DownloadInput) (PresignedRequest, error)
	Head(ctx context.Context, key string) (ObjectInfo, error)
	// Get reads an object of at most maxBytes (ErrTooLarge otherwise).
	Get(ctx context.Context, key string, maxBytes int64) ([]byte, ObjectInfo, error)
	// Put writes an object from the server (e.g. a re-encoded image).
	Put(ctx context.Context, key, contentType string, data []byte) error
	Delete(ctx context.Context, key string) error
	// Available reports whether storage is configured.
	Available() bool
}

var keyPattern = regexp.MustCompile(`^[a-z0-9][a-z0-9/_-]*[a-z0-9]$`)

// ValidateKey rejects keys that could escape their prefix or carry user input.
func ValidateKey(key string) error {
	if len(key) > 512 || !keyPattern.MatchString(key) || strings.Contains(key, "//") || path.Clean(key) != key {
		return fmt.Errorf("storage: invalid object key")
	}
	return nil
}

func validateTTL(ttl time.Duration) error {
	if ttl < 0 || ttl > MaxPresignTTL {
		return fmt.Errorf("storage: presign ttl must be between 0 and %s", MaxPresignTTL)
	}
	return nil
}

// Validate checks an upload request against platform limits.
func (in UploadInput) Validate() error {
	if err := ValidateKey(in.Key); err != nil {
		return err
	}
	allowed := in.AllowedTypes
	if allowed == nil {
		allowed = AllowedUploadTypes
	}
	if _, ok := allowed[in.ContentType]; !ok {
		return fmt.Errorf("storage: content type %q is not allowed", in.ContentType)
	}
	limit := int64(MaxUploadBytes)
	if in.MaxBytes > 0 && in.MaxBytes < limit {
		limit = in.MaxBytes
	}
	if in.SizeBytes <= 0 || in.SizeBytes > limit {
		return fmt.Errorf("storage: size must be between 1 and %d bytes", limit)
	}
	return validateTTL(in.TTL)
}

// Validate checks a download request.
func (in DownloadInput) Validate() error {
	if err := ValidateKey(in.Key); err != nil {
		return err
	}
	return validateTTL(in.TTL)
}

// NewObjectKey builds an opaque key "<prefix>/<yyyy>/<mm>/<uuid>". User-supplied
// filenames never appear in keys.
func NewObjectKey(prefix string, now time.Time) (string, error) {
	id, err := uuid.NewV7()
	if err != nil {
		return "", err
	}
	key := fmt.Sprintf("%s/%04d/%02d/%s", prefix, now.UTC().Year(), int(now.UTC().Month()), id)
	if err := ValidateKey(key); err != nil {
		return "", err
	}
	return key, nil
}

// Unconfigured is a placeholder ObjectStorage that always fails. It lets the
// application start in environments where storage is not yet wired.
type Unconfigured struct{}

// PresignUpload implements ObjectStorage.
func (Unconfigured) PresignUpload(context.Context, UploadInput) (PresignedRequest, error) {
	return PresignedRequest{}, ErrNotConfigured
}

// PresignDownload implements ObjectStorage.
func (Unconfigured) PresignDownload(context.Context, DownloadInput) (PresignedRequest, error) {
	return PresignedRequest{}, ErrNotConfigured
}

// Head implements ObjectStorage.
func (Unconfigured) Head(context.Context, string) (ObjectInfo, error) {
	return ObjectInfo{}, ErrNotConfigured
}

// Get implements ObjectStorage.
func (Unconfigured) Get(context.Context, string, int64) ([]byte, ObjectInfo, error) {
	return nil, ObjectInfo{}, ErrNotConfigured
}

// Put implements ObjectStorage.
func (Unconfigured) Put(context.Context, string, string, []byte) error { return ErrNotConfigured }

// Available implements ObjectStorage.
func (Unconfigured) Available() bool { return false }

// Delete implements ObjectStorage.
func (Unconfigured) Delete(context.Context, string) error { return ErrNotConfigured }

var _ ObjectStorage = Unconfigured{}
