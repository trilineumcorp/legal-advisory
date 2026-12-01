// Package logger builds the application's structured logger.
//
// Every logger produced here redacts sensitive attributes (passwords, OTPs,
// tokens, signatures, presigned URLs, ...) regardless of where they appear,
// so a careless log call cannot leak secrets. See docs/SECURITY.md §10.
package logger

import (
	"io"
	"log/slog"
	"os"
	"strings"
)

// Redacted is the placeholder written in place of sensitive values.
const Redacted = "[REDACTED]"

// Options configures New.
type Options struct {
	// Level is one of debug, info, warn, error. Defaults to info.
	Level string
	// Format is json or text. Defaults to json.
	Format string
	// Writer defaults to os.Stdout.
	Writer io.Writer
	// Attrs are added to every record (e.g. service, env).
	Attrs []slog.Attr
}

// New returns a slog.Logger configured with redaction.
func New(opts Options) *slog.Logger {
	w := opts.Writer
	if w == nil {
		w = os.Stdout
	}
	hopts := &slog.HandlerOptions{
		Level:       ParseLevel(opts.Level),
		ReplaceAttr: redactAttr,
	}
	var h slog.Handler
	if strings.EqualFold(opts.Format, "text") {
		h = slog.NewTextHandler(w, hopts)
	} else {
		h = slog.NewJSONHandler(w, hopts)
	}
	if len(opts.Attrs) > 0 {
		h = h.WithAttrs(opts.Attrs)
	}
	return slog.New(h)
}

// ParseLevel converts a level name to a slog.Level, defaulting to info.
func ParseLevel(s string) slog.Level {
	switch strings.ToLower(strings.TrimSpace(s)) {
	case "debug":
		return slog.LevelDebug
	case "warn", "warning":
		return slog.LevelWarn
	case "error":
		return slog.LevelError
	default:
		return slog.LevelInfo
	}
}

// sensitiveKeys are attribute keys (lower-case) whose values are never logged.
var sensitiveKeys = map[string]struct{}{
	"password":            {},
	"new_password":        {},
	"current_password":    {},
	"password_hash":       {},
	"otp":                 {},
	"otp_code":            {},
	"token":               {},
	"access_token":        {},
	"refresh_token":       {},
	"id_token":            {},
	"registration_token":  {},
	"authorization":       {},
	"cookie":              {},
	"set-cookie":          {},
	"secret":              {},
	"api_key":             {},
	"apikey":              {},
	"private_key":         {},
	"signature":           {},
	"x-client-secret":     {},
	"x-webhook-signature": {},
	"client_secret":       {},
	"secret_key":          {},
	"payment_session_id":  {},
	"card_number":         {},
	"cvv":                 {},
	"account_number":      {},
	"presigned_url":       {},
	"upload_url":          {},
	"download_url":        {},
	"mfa_secret":          {},
	"totp":                {},
}

var sensitiveSuffixes = []string{"_token", "_secret", "_password", "_signature", "_api_key"}

// IsSensitiveKey reports whether an attribute key must be redacted.
func IsSensitiveKey(key string) bool {
	k := strings.ToLower(key)
	if _, ok := sensitiveKeys[k]; ok {
		return true
	}
	for _, s := range sensitiveSuffixes {
		if strings.HasSuffix(k, s) {
			return true
		}
	}
	return false
}

func redactAttr(_ []string, a slog.Attr) slog.Attr {
	if a.Value.Kind() == slog.KindGroup {
		return a
	}
	if IsSensitiveKey(a.Key) {
		return slog.String(a.Key, Redacted)
	}
	return a
}

// Secret wraps a string so it always logs as [REDACTED], whatever its key.
type Secret string

// LogValue implements slog.LogValuer.
func (Secret) LogValue() slog.Value { return slog.StringValue(Redacted) }

// String prevents accidental formatting of the secret with %s / %v.
func (Secret) String() string { return Redacted }

// Reveal returns the underlying value. Use only at the point of use.
func (s Secret) Reveal() string { return string(s) }

// MaskPhone keeps a country prefix and the last four digits, e.g.
// "+919876543210" -> "+91******3210". Short inputs are fully masked.
func MaskPhone(phone string) string {
	if len(phone) < 8 {
		return strings.Repeat("*", len(phone))
	}
	return phone[:3] + strings.Repeat("*", len(phone)-7) + phone[len(phone)-4:]
}

// MaskEmail keeps the first character of the local part and the domain, e.g.
// "jane@example.com" -> "j***@example.com".
func MaskEmail(email string) string {
	at := strings.LastIndexByte(email, '@')
	if at <= 0 {
		return strings.Repeat("*", len(email))
	}
	return email[:1] + "***" + email[at:]
}
