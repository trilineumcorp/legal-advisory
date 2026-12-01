package response

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"log/slog"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"

	"github.com/trilineum/legaladvisory/backend/pkg/logger"
)

func decode[T any](t *testing.T, rec *httptest.ResponseRecorder) T {
	t.Helper()
	if ct := rec.Header().Get("Content-Type"); ct != ContentType {
		t.Fatalf("content-type = %q", ct)
	}
	var v T
	if err := json.Unmarshal(rec.Body.Bytes(), &v); err != nil {
		t.Fatalf("decode: %v (%s)", err, rec.Body.String())
	}
	return v
}

func requestWithLogger(buf *bytes.Buffer) *http.Request {
	r := httptest.NewRequest(http.MethodGet, "/", nil)
	log := slog.New(slog.NewJSONHandler(buf, nil)).With("request_id", "req-1")
	return r.WithContext(logger.WithContext(r.Context(), log))
}

func TestSuccessEnvelope(t *testing.T) {
	rec := httptest.NewRecorder()
	OK(rec, map[string]string{"a": "b"}, "Done.")
	if rec.Code != http.StatusOK {
		t.Fatalf("status = %d", rec.Code)
	}
	body := decode[map[string]any](t, rec)
	if body["success"] != true || body["message"] != "Done." {
		t.Fatalf("unexpected body: %v", body)
	}
	if data, _ := body["data"].(map[string]any); data["a"] != "b" {
		t.Fatalf("data = %v", body["data"])
	}
}

func TestNilDataBecomesEmptyObject(t *testing.T) {
	rec := httptest.NewRecorder()
	Created(rec, nil, "")
	if rec.Code != http.StatusCreated || !strings.Contains(rec.Body.String(), `"data":{}`) {
		t.Fatalf("got %d %s", rec.Code, rec.Body.String())
	}
	if strings.Contains(rec.Body.String(), "message") {
		t.Fatal("empty message should be omitted")
	}
}

func TestKnownErrorEnvelope(t *testing.T) {
	rec := httptest.NewRecorder()
	WriteError(rec, httptest.NewRequest(http.MethodGet, "/", nil),
		Validation([]FieldError{{Field: "email", Code: "email", Message: "must be a valid email"}}))

	if rec.Code != http.StatusUnprocessableEntity {
		t.Fatalf("status = %d", rec.Code)
	}
	body := decode[Failure](t, rec)
	if body.Success || body.Error.Code != CodeValidationFailed || body.Error.Message == "" {
		t.Fatalf("unexpected: %+v", body)
	}
	fields, _ := body.Error.Details["fields"].([]any)
	if len(fields) != 1 {
		t.Fatalf("details.fields = %v", body.Error.Details)
	}
}

func TestDetailsIsAlwaysAnObject(t *testing.T) {
	rec := httptest.NewRecorder()
	WriteError(rec, httptest.NewRequest(http.MethodGet, "/", nil), NotFound())
	if !strings.Contains(rec.Body.String(), `"details":{}`) {
		t.Fatalf("details must be {}: %s", rec.Body.String())
	}
}

func TestInternalErrorsAreHiddenButLogged(t *testing.T) {
	var logs bytes.Buffer
	rec := httptest.NewRecorder()
	WriteError(rec, requestWithLogger(&logs), fmt.Errorf("query users: %w", errors.New(`pq: relation "users" does not exist`)))

	if rec.Code != http.StatusInternalServerError {
		t.Fatalf("status = %d", rec.Code)
	}
	if strings.Contains(rec.Body.String(), "relation") || strings.Contains(rec.Body.String(), "query users") {
		t.Fatalf("internal error leaked: %s", rec.Body.String())
	}
	if body := decode[Failure](t, rec); body.Error.Code != CodeInternal {
		t.Fatalf("code = %q", body.Error.Code)
	}
	if !strings.Contains(logs.String(), "relation") || !strings.Contains(logs.String(), "req-1") {
		t.Fatalf("cause and request id must be logged: %s", logs.String())
	}
}

func TestFiveHundredCauseIsLoggedNotReturned(t *testing.T) {
	var logs bytes.Buffer
	rec := httptest.NewRecorder()
	WriteError(rec, requestWithLogger(&logs), Unavailable("Payments are temporarily unavailable.").WithCause(errors.New("cashfree timeout 10.1.2.3")))
	if strings.Contains(rec.Body.String(), "10.1.2.3") || !strings.Contains(logs.String(), "10.1.2.3") {
		t.Fatalf("body=%s logs=%s", rec.Body.String(), logs.String())
	}
}

func TestContextErrors(t *testing.T) {
	rec := httptest.NewRecorder()
	WriteError(rec, httptest.NewRequest(http.MethodGet, "/", nil), fmt.Errorf("db: %w", context.DeadlineExceeded))
	if rec.Code != http.StatusServiceUnavailable || decode[Failure](t, rec).Error.Code != CodeRequestTimeout {
		t.Fatalf("deadline: %d %s", rec.Code, rec.Body.String())
	}
	rec = httptest.NewRecorder()
	WriteError(rec, httptest.NewRequest(http.MethodGet, "/", nil), context.Canceled)
	if rec.Code != StatusClientClosedRequest {
		t.Fatalf("cancelled: %d", rec.Code)
	}
}

func TestTooManyRequestsSetsRetryAfter(t *testing.T) {
	rec := httptest.NewRecorder()
	WriteError(rec, httptest.NewRequest(http.MethodGet, "/", nil), TooManyRequests(1500*time.Millisecond))
	if rec.Code != http.StatusTooManyRequests || rec.Header().Get("Retry-After") != "2" {
		t.Fatalf("status=%d retry-after=%q", rec.Code, rec.Header().Get("Retry-After"))
	}
}

func TestWrap(t *testing.T) {
	h := Wrap(func(http.ResponseWriter, *http.Request) error { return Forbidden() })
	rec := httptest.NewRecorder()
	h(rec, httptest.NewRequest(http.MethodGet, "/", nil))
	if rec.Code != http.StatusForbidden {
		t.Fatalf("status = %d", rec.Code)
	}
}

func TestWithDetailsDoesNotMutateOriginal(t *testing.T) {
	base := NotFound()
	_ = base.WithDetails("resource", "booking")
	if base.Details != nil {
		t.Fatal("WithDetails must copy")
	}
}
