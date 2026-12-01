package validator

import (
	"bytes"
	"encoding/json"
	"regexp"
	"strings"
	"unicode"

	"golang.org/x/text/unicode/norm"
)

// Optional distinguishes an absent JSON field from an explicit null in
// partial updates (PATCH): Set is false when the field was absent, Null is
// true for `null`, otherwise Value holds the decoded value.
type Optional[T any] struct {
	Set   bool
	Null  bool
	Value T
}

// UnmarshalJSON implements json.Unmarshaler.
func (o *Optional[T]) UnmarshalJSON(b []byte) error {
	o.Set = true
	if bytes.Equal(bytes.TrimSpace(b), []byte("null")) {
		o.Null = true
		return nil
	}
	return json.Unmarshal(b, &o.Value)
}

var (
	slugPattern = regexp.MustCompile(`^[a-z0-9]+(-[a-z0-9]+)*$`)
	nonSlug     = regexp.MustCompile(`[^a-z0-9]+`)
)

// MaxSlugLength matches the database constraint on catalogue slugs.
const MaxSlugLength = 80

// IsSlug reports whether s is a valid URL slug (lowercase words joined by '-').
func IsSlug(s string) bool { return len(s) <= MaxSlugLength && slugPattern.MatchString(s) }

// Slugify derives a slug from a display name: accents are removed, anything
// that is not a letter or digit becomes a hyphen. It may return "" for names
// without Latin letters or digits; callers then require an explicit slug.
func Slugify(name string) string {
	var b strings.Builder
	for _, r := range norm.NFD.String(strings.ToLower(name)) {
		if unicode.Is(unicode.Mn, r) {
			continue // combining accent
		}
		b.WriteRune(r)
	}
	s := strings.Trim(nonSlug.ReplaceAllString(strings.ReplaceAll(b.String(), "&", " and "), "-"), "-")
	if len(s) > MaxSlugLength {
		s = strings.TrimRight(s[:MaxSlugLength], "-")
	}
	return s
}
