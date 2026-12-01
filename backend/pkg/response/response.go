// Package response writes every API response in the standard envelope.
//
//	success: {"success": true,  "data": {...}, "message": "..."}
//	error:   {"success": false, "error": {"code": "...", "message": "...", "details": {...}}}
//
// Handlers return *Error values for expected failures. Anything else is an
// internal error: the client receives a generic message and the real cause
// goes only to the (redacted) log, with the request ID for correlation.
package response

import (
	"context"
	"encoding/json"
	"errors"
	"log/slog"
	"net/http"
	"strconv"
	"time"

	"github.com/trilineum/legaladvisory/backend/pkg/logger"
)

// Stable, machine-readable error codes. Clients branch on these, never on
// messages. Modules add their own codes (documented in api/openapi.yaml).
const (
	CodeBadRequest       = "BAD_REQUEST"
	CodeValidationFailed = "VALIDATION_FAILED"
	CodeMalformedJSON    = "MALFORMED_JSON"
	CodeUnsupportedMedia = "UNSUPPORTED_MEDIA_TYPE"
	CodePayloadTooLarge  = "PAYLOAD_TOO_LARGE"
	CodeUnauthenticated  = "UNAUTHENTICATED"
	CodeForbidden        = "FORBIDDEN"
	// CodePasswordChangeRequired: a staff member on a temporary password.
	CodePasswordChangeRequired = "PASSWORD_CHANGE_REQUIRED"
	CodeNotFound               = "NOT_FOUND"
	CodeMethodNotAllowed       = "METHOD_NOT_ALLOWED"
	CodeConflict               = "CONFLICT"
	CodeRateLimited            = "RATE_LIMITED"
	CodeRequestTimeout         = "REQUEST_TIMEOUT"
	CodeRequestCancelled       = "REQUEST_CANCELLED"
	CodeServiceUnavailable     = "SERVICE_UNAVAILABLE"
	CodeInternal               = "INTERNAL_ERROR"
)

// Codes lists every error code defined in this package. A test checks that
// each one is documented in api/openapi.yaml.
var Codes = []string{
	CodeBadRequest, CodeValidationFailed, CodeMalformedJSON, CodeUnsupportedMedia,
	CodePayloadTooLarge, CodeUnauthenticated, CodeForbidden, CodeNotFound,
	CodeMethodNotAllowed, CodeConflict, CodeRateLimited, CodeRequestTimeout,
	CodeRequestCancelled, CodeServiceUnavailable, CodeInternal,
	CodePasswordChangeRequired,
}

// StatusClientClosedRequest is the conventional status for a request the
// client abandoned. It is only ever seen in logs.
const StatusClientClosedRequest = 499

// ContentType is used for every JSON response.
const ContentType = "application/json; charset=utf-8"

// Success is the body of every successful response.
type Success struct {
	Success bool   `json:"success"`
	Data    any    `json:"data"`
	Message string `json:"message,omitempty"`
}

// Failure is the body of every error response.
type Failure struct {
	Success bool      `json:"success"`
	Error   ErrorBody `json:"error"`
}

// ErrorBody describes an error to the client.
type ErrorBody struct {
	Code    string         `json:"code"`
	Message string         `json:"message"`
	Details map[string]any `json:"details"`
}

// FieldError describes one invalid input field (inside details.fields).
type FieldError struct {
	Field   string `json:"field"`
	Code    string `json:"code"`
	Message string `json:"message,omitempty"`
}

// Error is an expected, client-facing error.
type Error struct {
	Status  int
	Code    string
	Message string
	Details map[string]any
	// Header is copied onto the response (e.g. Retry-After).
	Header http.Header
	// Err is an optional internal cause. It is logged for 5xx, never returned.
	Err error
}

func (e *Error) Error() string {
	if e.Err != nil {
		return e.Code + ": " + e.Err.Error()
	}
	return e.Code + ": " + e.Message
}

func (e *Error) Unwrap() error { return e.Err }

// WithDetails returns a copy of e with a detail added.
func (e *Error) WithDetails(key string, value any) *Error {
	c := *e
	c.Details = make(map[string]any, len(e.Details)+1)
	for k, v := range e.Details {
		c.Details[k] = v
	}
	c.Details[key] = value
	return &c
}

// WithCause returns a copy of e carrying an internal cause for the logs.
func (e *Error) WithCause(err error) *Error {
	c := *e
	c.Err = err
	return &c
}

// NewError builds an *Error.
func NewError(status int, code, message string) *Error {
	return &Error{Status: status, Code: code, Message: message}
}

// BadRequest returns a 400 error.
func BadRequest(code, message string) *Error {
	return NewError(http.StatusBadRequest, code, message)
}

// Validation returns a 422 error listing invalid fields in details.fields.
func Validation(fields []FieldError) *Error {
	e := NewError(http.StatusUnprocessableEntity, CodeValidationFailed, "One or more fields are invalid.")
	e.Details = map[string]any{"fields": fields}
	return e
}

// Unauthenticated returns a 401 error.
func Unauthenticated() *Error {
	return NewError(http.StatusUnauthorized, CodeUnauthenticated, "Authentication is required.")
}

// Forbidden returns a 403 error.
func Forbidden() *Error {
	return NewError(http.StatusForbidden, CodeForbidden, "You do not have permission to perform this action.")
}

// NotFound returns a 404 error. It is also used instead of 403 for resources
// the caller may not know exist, to prevent ID enumeration.
func NotFound() *Error {
	return NewError(http.StatusNotFound, CodeNotFound, "The requested resource was not found.")
}

// Conflict returns a 409 error with a specific code.
func Conflict(code, message string) *Error {
	return NewError(http.StatusConflict, code, message)
}

// TooManyRequests returns a 429 error with a Retry-After header.
func TooManyRequests(retryAfter time.Duration) *Error {
	e := NewError(http.StatusTooManyRequests, CodeRateLimited, "Too many requests. Please try again later.")
	secs := int((retryAfter + time.Second - 1) / time.Second)
	if secs < 1 {
		secs = 1
	}
	e.Header = http.Header{"Retry-After": []string{strconv.Itoa(secs)}}
	e.Details = map[string]any{"retry_after_seconds": secs}
	return e
}

// Unavailable returns a 503 error.
func Unavailable(message string) *Error {
	return NewError(http.StatusServiceUnavailable, CodeServiceUnavailable, message)
}

// Internal returns the generic 500 error shown for any unexpected failure.
func Internal() *Error {
	return NewError(http.StatusInternalServerError, CodeInternal, "An unexpected error occurred. Please try again later.")
}

// JSON writes a success envelope with the given status. A nil data becomes {}.
func JSON(w http.ResponseWriter, status int, data any, message string) {
	if data == nil {
		data = struct{}{}
	}
	write(w, status, Success{Success: true, Data: data, Message: message})
}

// OK writes 200 with a success envelope.
func OK(w http.ResponseWriter, data any, message string) { JSON(w, http.StatusOK, data, message) }

// Created writes 201 with a success envelope.
func Created(w http.ResponseWriter, data any, message string) {
	JSON(w, http.StatusCreated, data, message)
}

// NoContent writes 204 with no body.
func NoContent(w http.ResponseWriter) { w.WriteHeader(http.StatusNoContent) }

// WriteError writes err as an error envelope.
//
//   - *Error values are returned as they are; causes of 5xx errors are logged.
//   - context.DeadlineExceeded becomes 503 REQUEST_TIMEOUT.
//   - context.Canceled (the client went away) is logged at info level.
//   - Anything else becomes a generic 500 and is logged with the request ID.
func WriteError(w http.ResponseWriter, r *http.Request, err error) {
	ctx := r.Context()
	log := logger.FromContext(ctx)

	var e *Error
	switch {
	case errors.As(err, &e):
		if e.Status >= http.StatusInternalServerError && e.Err != nil {
			log.ErrorContext(ctx, "request failed", "code", e.Code, "error", e.Err)
		}
	case errors.Is(err, context.DeadlineExceeded):
		log.WarnContext(ctx, "request timed out", "error", err)
		e = NewError(http.StatusServiceUnavailable, CodeRequestTimeout, "The request took too long. Please try again.")
	case errors.Is(err, context.Canceled):
		log.InfoContext(ctx, "request cancelled by client")
		e = NewError(StatusClientClosedRequest, CodeRequestCancelled, "The request was cancelled.")
	default:
		log.ErrorContext(ctx, "unhandled error", "error", err)
		e = Internal()
	}

	for k, vs := range e.Header {
		for _, v := range vs {
			w.Header().Add(k, v)
		}
	}
	details := e.Details
	if details == nil {
		details = map[string]any{}
	}
	write(w, e.Status, Failure{Success: false, Error: ErrorBody{Code: e.Code, Message: e.Message, Details: details}})
}

// Handler is an HTTP handler that returns an error instead of writing one.
type Handler func(w http.ResponseWriter, r *http.Request) error

// Wrap adapts a Handler: a returned error is written with WriteError.
func Wrap(h Handler) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		if err := h(w, r); err != nil {
			WriteError(w, r, err)
		}
	}
}

func write(w http.ResponseWriter, status int, body any) {
	w.Header().Set("Content-Type", ContentType)
	if w.Header().Get("Cache-Control") == "" {
		w.Header().Set("Cache-Control", "no-store")
	}
	w.WriteHeader(status)
	if err := json.NewEncoder(w).Encode(body); err != nil {
		slog.Default().Error("response encode failed", "error", err)
	}
}
