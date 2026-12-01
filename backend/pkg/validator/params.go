package validator

import (
	"net/http"
	"regexp"
	"strconv"
	"strings"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/pkg/response"
)

// Pagination defaults (docs/API_DESIGN.md §1).
const (
	DefaultPageLimit = 20
	MaxPageLimit     = 100
	maxCursorLength  = 512
)

var cursorPattern = regexp.MustCompile(`^[A-Za-z0-9_-]+={0,2}$`)

// PathUUID parses a UUID path parameter. A malformed ID returns 404 rather
// than 400, so callers cannot distinguish "bad ID" from "no such resource".
func PathUUID(r *http.Request, name string) (uuid.UUID, error) {
	id, err := uuid.Parse(chi.URLParam(r, name))
	if err != nil {
		return uuid.Nil, response.NotFound()
	}
	return id, nil
}

// Page is a parsed cursor-pagination request.
type Page struct {
	Limit  int
	Cursor string // opaque, base64url; empty for the first page
}

// ParsePage reads ?limit= and ?cursor= with defaults and bounds.
func ParsePage(r *http.Request) (Page, error) {
	q := r.URL.Query()
	page := Page{Limit: DefaultPageLimit, Cursor: q.Get("cursor")}
	var fields []response.FieldError

	if raw := q.Get("limit"); raw != "" {
		n, err := strconv.Atoi(raw)
		if err != nil || n < 1 || n > MaxPageLimit {
			fields = append(fields, response.FieldError{
				Field: "limit", Code: "range", Message: "must be between 1 and " + strconv.Itoa(MaxPageLimit),
			})
		} else {
			page.Limit = n
		}
	}
	if page.Cursor != "" && (len(page.Cursor) > maxCursorLength || !cursorPattern.MatchString(page.Cursor)) {
		fields = append(fields, response.FieldError{Field: "cursor", Code: "invalid", Message: "is not a valid cursor"})
	}
	if len(fields) > 0 {
		return Page{}, response.Validation(fields)
	}
	return page, nil
}

// QueryEnum reads an optional query parameter restricted to allowed values
// (used for sort orders and filters, so values never reach SQL unchecked).
func QueryEnum(r *http.Request, name string, allowed ...string) (string, error) {
	v := r.URL.Query().Get(name)
	if v == "" {
		return "", nil
	}
	for _, a := range allowed {
		if v == a {
			return v, nil
		}
	}
	return "", response.Validation([]response.FieldError{{
		Field: name, Code: "oneof", Message: "must be one of: " + strings.Join(allowed, ", "),
	}})
}
