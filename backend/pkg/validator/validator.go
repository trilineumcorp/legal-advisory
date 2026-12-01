// Package validator decodes JSON request bodies strictly, validates them with
// struct tags, and parses path and query parameters. Failures are returned as
// *response.Error values (400/415/413/422) in the standard error envelope.
package validator

import (
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"reflect"
	"regexp"
	"strings"

	"github.com/go-playground/validator/v10"

	"github.com/trilineum/legaladvisory/backend/pkg/response"
)

// DefaultMaxBodyBytes caps JSON request bodies.
const DefaultMaxBodyBytes int64 = 1 << 20 // 1 MiB

var e164 = regexp.MustCompile(`^\+[1-9]\d{7,14}$`)

// Validator wraps go-playground/validator with project conventions.
type Validator struct {
	v *validator.Validate
}

// New returns a Validator that reports JSON field names and knows the
// project's custom tags (e164).
func New() *Validator {
	v := validator.New(validator.WithRequiredStructEnabled())
	v.RegisterTagNameFunc(func(f reflect.StructField) string {
		name := strings.SplitN(f.Tag.Get("json"), ",", 2)[0]
		if name == "-" {
			return ""
		}
		if name == "" {
			return f.Name
		}
		return name
	})
	_ = v.RegisterValidation("e164", func(fl validator.FieldLevel) bool {
		return e164.MatchString(fl.Field().String())
	})
	return &Validator{v: v}
}

// Struct validates s and returns a 422 *response.Error listing bad fields.
func (val *Validator) Struct(s any) error {
	err := val.v.Struct(s)
	if err == nil {
		return nil
	}
	var verrs validator.ValidationErrors
	if !errors.As(err, &verrs) {
		return err
	}
	fields := make([]response.FieldError, 0, len(verrs))
	for _, fe := range verrs {
		fields = append(fields, response.FieldError{
			Field:   fieldPath(fe.Namespace()),
			Code:    fe.Tag(),
			Message: fieldMessage(fe),
		})
	}
	return response.Validation(fields)
}

// fieldMessage returns a short, safe, human-readable message for a failed tag.
// It never echoes the submitted value.
func fieldMessage(fe validator.FieldError) string {
	switch fe.Tag() {
	case "required":
		return "is required"
	case "email":
		return "must be a valid email address"
	case "e164":
		return "must be a phone number in international format, e.g. +919876543210"
	case "uuid", "uuid4", "uuid7":
		return "must be a valid ID"
	case "min":
		return "must be at least " + fe.Param()
	case "max":
		return "must be at most " + fe.Param()
	case "len":
		return "must have length " + fe.Param()
	case "oneof":
		return "must be one of: " + fe.Param()
	case "gte":
		return "must be greater than or equal to " + fe.Param()
	case "lte":
		return "must be less than or equal to " + fe.Param()
	case "gt":
		return "must be greater than " + fe.Param()
	case "lt":
		return "must be less than " + fe.Param()
	case "url", "http_url":
		return "must be a valid URL"
	default:
		return "is invalid"
	}
}

// fieldPath strips the root struct name: "CreateReq.items[0].name" -> "items[0].name".
func fieldPath(ns string) string {
	if i := strings.IndexByte(ns, '.'); i >= 0 {
		return ns[i+1:]
	}
	return ns
}

// DecodeJSON strictly decodes a single JSON object from r into dst.
// Unknown fields, trailing data and oversized bodies are rejected.
func DecodeJSON(w http.ResponseWriter, r *http.Request, dst any, maxBytes int64) error {
	if maxBytes <= 0 {
		maxBytes = DefaultMaxBodyBytes
	}
	if ct := r.Header.Get("Content-Type"); ct != "" && !strings.HasPrefix(strings.ToLower(ct), "application/json") {
		return response.NewError(http.StatusUnsupportedMediaType, response.CodeUnsupportedMedia, "Content-Type must be application/json.")
	}
	dec := json.NewDecoder(http.MaxBytesReader(w, r.Body, maxBytes))
	dec.DisallowUnknownFields()

	if err := dec.Decode(dst); err != nil {
		var maxErr *http.MaxBytesError
		var syntaxErr *json.SyntaxError
		var typeErr *json.UnmarshalTypeError
		switch {
		case errors.As(err, &maxErr):
			return response.NewError(http.StatusRequestEntityTooLarge, response.CodePayloadTooLarge, "Request body is too large.")
		case errors.Is(err, io.EOF):
			return response.BadRequest(response.CodeMalformedJSON, "Request body must not be empty.")
		case errors.As(err, &syntaxErr), errors.Is(err, io.ErrUnexpectedEOF):
			return response.BadRequest(response.CodeMalformedJSON, "Request body contains malformed JSON.")
		case errors.As(err, &typeErr):
			return response.Validation([]response.FieldError{{Field: typeErr.Field, Code: "type", Message: "has the wrong type"}})
		case strings.HasPrefix(err.Error(), "json: unknown field "):
			field := strings.Trim(strings.TrimPrefix(err.Error(), "json: unknown field "), `"`)
			return response.Validation([]response.FieldError{{Field: field, Code: "unknown_field", Message: "is not a recognised field"}})
		default:
			return response.BadRequest(response.CodeMalformedJSON, "Request body could not be decoded.")
		}
	}
	if dec.More() {
		return response.BadRequest(response.CodeMalformedJSON, "Request body must contain a single JSON object.")
	}
	return nil
}

// DecodeAndValidate decodes the body into dst and validates it.
func (val *Validator) DecodeAndValidate(w http.ResponseWriter, r *http.Request, dst any) error {
	if err := DecodeJSON(w, r, dst, DefaultMaxBodyBytes); err != nil {
		return err
	}
	if err := val.Struct(dst); err != nil {
		return fmt.Errorf("validate: %w", err)
	}
	return nil
}
