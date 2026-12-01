package middleware

import (
	"bytes"
	"encoding/json"
	"io"
	"log/slog"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"

	"github.com/trilineum/legaladvisory/backend/pkg/logger"
	"github.com/trilineum/legaladvisory/backend/pkg/requestid"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
)

var ok = http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) { w.WriteHeader(http.StatusOK) })

// withLogs wraps h with RequestID + RequestLogger writing JSON into buf.
func withLogs(buf *bytes.Buffer, h http.Handler) http.Handler {
	return RequestID(RequestLogger(slog.New(slog.NewJSONHandler(buf, nil)))(h))
}

func errorCode(t *testing.T, rec *httptest.ResponseRecorder) string {
	t.Helper()
	var body response.Failure
	if err := json.Unmarshal(rec.Body.Bytes(), &body); err != nil {
		t.Fatalf("not an error envelope: %s", rec.Body.String())
	}
	if body.Success {
		t.Fatal("success must be false")
	}
	return body.Error.Code
}

func TestRequestIDGeneratesAndPropagates(t *testing.T) {
	var seen string
	h := RequestID(http.HandlerFunc(func(_ http.ResponseWriter, r *http.Request) {
		seen = requestid.FromContext(r.Context())
	}))

	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, httptest.NewRequest(http.MethodGet, "/", nil))
	if seen == "" || rec.Header().Get(requestid.Header) != seen {
		t.Fatalf("generated id not propagated: ctx=%q header=%q", seen, rec.Header().Get(requestid.Header))
	}

	req := httptest.NewRequest(http.MethodGet, "/", nil)
	req.Header.Set(requestid.Header, "client-supplied-1234")
	h.ServeHTTP(httptest.NewRecorder(), req)
	if seen != "client-supplied-1234" {
		t.Fatalf("valid incoming id should be kept, got %q", seen)
	}

	req = httptest.NewRequest(http.MethodGet, "/", nil)
	req.Header.Set(requestid.Header, "<script>alert(1)</script>")
	h.ServeHTTP(httptest.NewRecorder(), req)
	if strings.Contains(seen, "script") {
		t.Fatalf("invalid incoming id must be replaced, got %q", seen)
	}
}

func TestRequestLoggerTagsRequestID(t *testing.T) {
	var logs bytes.Buffer
	h := withLogs(&logs, http.HandlerFunc(func(_ http.ResponseWriter, r *http.Request) {
		logger.FromContext(r.Context()).Info("inside handler")
	}))
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, httptest.NewRequest(http.MethodGet, "/", nil))
	if !strings.Contains(logs.String(), rec.Header().Get(requestid.Header)) {
		t.Fatalf("log line missing request id: %s", logs.String())
	}
}

func TestClientIP(t *testing.T) {
	var got string
	capture := http.HandlerFunc(func(_ http.ResponseWriter, r *http.Request) { got = ClientIPFromContext(r.Context()) })

	req := httptest.NewRequest(http.MethodGet, "/", nil)
	req.RemoteAddr = "10.0.0.5:1234"
	req.Header.Set("X-Forwarded-For", "1.1.1.1, 203.0.113.9")

	ClientIP(0)(capture).ServeHTTP(httptest.NewRecorder(), req)
	if got != "10.0.0.5" {
		t.Fatalf("no trusted hops: got %q", got)
	}
	ClientIP(1)(capture).ServeHTTP(httptest.NewRecorder(), req)
	if got != "203.0.113.9" {
		t.Fatalf("one trusted hop: got %q (spoofed left-most entry must be ignored)", got)
	}

	// Railway's edge sets X-Real-IP.
	req.Header.Set("X-Real-IP", "198.51.100.7")
	ClientIPWithHeader("X-Real-IP", 0)(capture).ServeHTTP(httptest.NewRecorder(), req)
	if got != "198.51.100.7" {
		t.Fatalf("edge header: got %q", got)
	}
	// Not configured: the header is ignored.
	ClientIP(0)(capture).ServeHTTP(httptest.NewRecorder(), req)
	if got != "10.0.0.5" {
		t.Fatalf("unconfigured header must be ignored: got %q", got)
	}
	// Configured but missing or not an IP: the usual rules apply.
	req.Header.Set("X-Real-IP", "not-an-ip")
	ClientIPWithHeader("X-Real-IP", 1)(capture).ServeHTTP(httptest.NewRecorder(), req)
	if got != "203.0.113.9" {
		t.Fatalf("invalid edge header: got %q", got)
	}
}

func TestRecoverer(t *testing.T) {
	var logs bytes.Buffer
	h := withLogs(&logs, Recoverer(http.HandlerFunc(func(http.ResponseWriter, *http.Request) { panic("kaboom secret") })))

	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, httptest.NewRequest(http.MethodGet, "/", nil))
	if rec.Code != http.StatusInternalServerError || errorCode(t, rec) != response.CodeInternal {
		t.Fatalf("status = %d body = %s", rec.Code, rec.Body.String())
	}
	if strings.Contains(rec.Body.String(), "kaboom") {
		t.Fatal("panic value leaked to client")
	}
	if !strings.Contains(logs.String(), "kaboom") {
		t.Fatal("panic should be logged")
	}
}

func TestAccessLogOmitsQueryString(t *testing.T) {
	var logs bytes.Buffer
	withLogs(&logs, AccessLog(ok)).ServeHTTP(httptest.NewRecorder(), httptest.NewRequest(http.MethodGet, "/v1/x?token=abc", nil))
	if strings.Contains(logs.String(), "token=abc") || !strings.Contains(logs.String(), `"path":"/v1/x"`) {
		t.Fatalf("unexpected access log: %s", logs.String())
	}
}

func TestSecurityHeaders(t *testing.T) {
	rec := httptest.NewRecorder()
	SecurityHeaders(true)(ok).ServeHTTP(rec, httptest.NewRequest(http.MethodGet, "/", nil))
	for _, h := range []string{"X-Content-Type-Options", "X-Frame-Options", "Strict-Transport-Security", "Cache-Control"} {
		if rec.Header().Get(h) == "" {
			t.Errorf("missing header %s", h)
		}
	}
}

func TestBodyLimit(t *testing.T) {
	read := http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if _, err := io.ReadAll(r.Body); err != nil {
			w.WriteHeader(http.StatusRequestEntityTooLarge)
		}
	})
	// Declared length over the limit: rejected before the handler runs.
	rec := httptest.NewRecorder()
	BodyLimit(4)(read).ServeHTTP(rec, httptest.NewRequest(http.MethodPost, "/", strings.NewReader("too long")))
	if rec.Code != http.StatusRequestEntityTooLarge || errorCode(t, rec) != response.CodePayloadTooLarge {
		t.Fatalf("status = %d", rec.Code)
	}
	// Unknown length: the reader stops at the limit.
	req := httptest.NewRequest(http.MethodPost, "/", io.NopCloser(strings.NewReader("too long")))
	req.ContentLength = -1
	rec = httptest.NewRecorder()
	BodyLimit(4)(read).ServeHTTP(rec, req)
	if rec.Code != http.StatusRequestEntityTooLarge {
		t.Fatalf("streamed body: status = %d", rec.Code)
	}
}

func TestTimeoutSetsDeadline(t *testing.T) {
	var deadline time.Time
	var has bool
	h := Timeout(50 * time.Millisecond)(http.HandlerFunc(func(_ http.ResponseWriter, r *http.Request) {
		deadline, has = r.Context().Deadline()
	}))
	h.ServeHTTP(httptest.NewRecorder(), httptest.NewRequest(http.MethodGet, "/", nil))
	if !has || time.Until(deadline) > 50*time.Millisecond {
		t.Fatalf("deadline not set correctly: %v %v", has, deadline)
	}

	// A handler that respects the context reports REQUEST_TIMEOUT.
	slow := Timeout(10 * time.Millisecond)(response.Wrap(func(_ http.ResponseWriter, r *http.Request) error {
		<-r.Context().Done()
		return r.Context().Err()
	}))
	rec := httptest.NewRecorder()
	slow.ServeHTTP(rec, httptest.NewRequest(http.MethodGet, "/", nil))
	if rec.Code != http.StatusServiceUnavailable || errorCode(t, rec) != response.CodeRequestTimeout {
		t.Fatalf("status = %d body = %s", rec.Code, rec.Body.String())
	}
}

func TestCORS(t *testing.T) {
	h := CORS([]string{"http://localhost:3000", "*"})(ok)

	pre := httptest.NewRequest(http.MethodOptions, "/", nil)
	pre.Header.Set("Origin", "http://localhost:3000")
	pre.Header.Set("Access-Control-Request-Method", "POST")
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, pre)
	if rec.Code != http.StatusNoContent || rec.Header().Get("Access-Control-Allow-Origin") != "http://localhost:3000" {
		t.Fatalf("allowed preflight failed: %d %v", rec.Code, rec.Header())
	}
	if rec.Header().Get("Access-Control-Allow-Credentials") != "" {
		t.Fatal("credentials must not be allowed")
	}

	evil := httptest.NewRequest(http.MethodOptions, "/", nil)
	evil.Header.Set("Origin", "https://evil.example")
	evil.Header.Set("Access-Control-Request-Method", "POST")
	rec = httptest.NewRecorder()
	h.ServeHTTP(rec, evil)
	if rec.Code != http.StatusForbidden || rec.Header().Get("Access-Control-Allow-Origin") != "" {
		t.Fatalf("disallowed origin should be rejected (wildcard ignored): %d", rec.Code)
	}

	simple := httptest.NewRequest(http.MethodGet, "/", nil)
	simple.Header.Set("Origin", "https://evil.example")
	rec = httptest.NewRecorder()
	h.ServeHTTP(rec, simple)
	if rec.Header().Get("Access-Control-Allow-Origin") != "" {
		t.Fatal("disallowed origin must not receive CORS headers")
	}
}
