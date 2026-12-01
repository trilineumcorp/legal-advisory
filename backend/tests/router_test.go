// Package tests holds black-box tests that exercise the assembled HTTP
// router. Tests that need real PostgreSQL/Redis carry the "integration"
// build tag (see integration_test.go and schema_test.go).
package tests

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/go-chi/chi/v5"

	"github.com/trilineum/legaladvisory/backend/internal/app"
	"github.com/trilineum/legaladvisory/backend/internal/auth"
	"github.com/trilineum/legaladvisory/backend/internal/module"
	"github.com/trilineum/legaladvisory/backend/internal/server"
	"github.com/trilineum/legaladvisory/backend/pkg/ratelimit"
	"github.com/trilineum/legaladvisory/backend/pkg/requestid"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// probeModule mounts test-only routes under /v1 to exercise the pipeline.
type probeModule struct{}

func (probeModule) Name() string { return "probe" }

func (probeModule) RegisterRoutes(r chi.Router) {
	v := validator.New()
	r.Get("/probe/ok", func(w http.ResponseWriter, _ *http.Request) {
		response.OK(w, map[string]int{"n": 1}, "fine")
	})
	r.Get("/probe/panic", func(http.ResponseWriter, *http.Request) { panic("secret panic detail") })
	r.Get("/probe/internal", response.Wrap(func(http.ResponseWriter, *http.Request) error {
		return errors.New(`dial tcp 10.0.3.7:5432: password authentication failed for user "app"`)
	}))
	r.Get("/probe/slow", response.Wrap(func(_ http.ResponseWriter, r *http.Request) error {
		select {
		case <-r.Context().Done():
			return r.Context().Err()
		case <-time.After(2 * time.Second):
			return nil
		}
	}))
	r.Post("/probe/validate", response.Wrap(func(w http.ResponseWriter, r *http.Request) error {
		var in struct {
			Email string `json:"email" validate:"required,email"`
		}
		if err := v.DecodeAndValidate(w, r, &in); err != nil {
			return err
		}
		response.Created(w, in, "created")
		return nil
	}))
}

type countingLimiter struct {
	mu    sync.Mutex
	allow int
	seen  map[string]int
}

func (c *countingLimiter) Allow(_ context.Context, key string, l ratelimit.Limit) (ratelimit.Result, error) {
	c.mu.Lock()
	defer c.mu.Unlock()
	if c.seen == nil {
		c.seen = map[string]int{}
	}
	c.seen[key]++
	if c.seen[key] > c.allow {
		return ratelimit.Result{Allowed: false, Limit: l, RetryAfter: 10 * time.Second, ResetAfter: time.Minute}, nil
	}
	return ratelimit.Result{Allowed: true, Limit: l, Remaining: c.allow - c.seen[key], ResetAfter: time.Minute}, nil
}

type routerOpts struct {
	checks  []server.Checker
	limiter ratelimit.Limiter
	docs    bool
	release string
}

func newRouter(o routerOpts) http.Handler {
	mods := append(app.Modules(module.Deps{}, auth.Options{}), probeModule{})
	return server.NewRouter(server.Options{
		MaxBodyBytes:     1 << 20,
		RequestTimeout:   50 * time.Millisecond,
		ReadinessTimeout: time.Second,
		Checkers:         o.checks,
		Limiter:          o.limiter,
		RateLimit:        ratelimit.PerMinute(3),
		APIDocs:          o.docs,
		Release:          o.release,
		Modules:          mods,
	})
}

func do(t *testing.T, h http.Handler, method, path, body string) *httptest.ResponseRecorder {
	t.Helper()
	var req *http.Request
	if body != "" {
		req = httptest.NewRequest(method, path, strings.NewReader(body))
		req.Header.Set("Content-Type", "application/json")
	} else {
		req = httptest.NewRequest(method, path, nil)
	}
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, req)
	return rec
}

func success(t *testing.T, rec *httptest.ResponseRecorder) map[string]any {
	t.Helper()
	var body map[string]any
	if err := json.Unmarshal(rec.Body.Bytes(), &body); err != nil {
		t.Fatalf("invalid JSON: %s", rec.Body.String())
	}
	if body["success"] != true {
		t.Fatalf("expected success envelope: %s", rec.Body.String())
	}
	if _, ok := body["data"]; !ok {
		t.Fatalf("success envelope must contain data: %s", rec.Body.String())
	}
	return body
}

func failure(t *testing.T, rec *httptest.ResponseRecorder) response.ErrorBody {
	t.Helper()
	var raw map[string]json.RawMessage
	if err := json.Unmarshal(rec.Body.Bytes(), &raw); err != nil {
		t.Fatalf("invalid JSON: %s", rec.Body.String())
	}
	if string(raw["success"]) != "false" || raw["error"] == nil || raw["data"] != nil {
		t.Fatalf("expected error envelope: %s", rec.Body.String())
	}
	var body response.Failure
	_ = json.Unmarshal(rec.Body.Bytes(), &body)
	if body.Error.Code == "" || body.Error.Message == "" || body.Error.Details == nil {
		t.Fatalf("error must have code, message and details: %s", rec.Body.String())
	}
	return body.Error
}

func TestHealth(t *testing.T) {
	rec := do(t, newRouter(routerOpts{}), http.MethodGet, "/health", "")
	if rec.Code != http.StatusOK {
		t.Fatalf("status = %d", rec.Code)
	}
	body := success(t, rec)
	if data, _ := body["data"].(map[string]any); data["status"] != "ok" {
		t.Fatalf("data = %v", body["data"])
	}
	if rec.Header().Get(requestid.Header) == "" || rec.Header().Get("X-Content-Type-Options") != "nosniff" {
		t.Fatal("missing request id or security headers")
	}
	if data, _ := body["data"].(map[string]any); data["release"] != nil {
		t.Fatalf("no release configured, but /health reports %v", data["release"])
	}

	// On Railway /health names the deployed commit, which the deploy workflow checks.
	rec = do(t, newRouter(routerOpts{release: "0123abc"}), http.MethodGet, "/health", "")
	if data, _ := success(t, rec)["data"].(map[string]any); data["release"] != "0123abc" {
		t.Fatalf("release = %v", data["release"])
	}
}

func TestReady(t *testing.T) {
	okCheck := server.Checker{Name: "postgres", Check: func(context.Context) error { return nil }}
	badCheck := server.Checker{Name: "redis", Check: func(context.Context) error { return errors.New("dial tcp 10.0.3.7:6379: refused") }}

	rec := do(t, newRouter(routerOpts{checks: []server.Checker{okCheck}}), http.MethodGet, "/ready", "")
	if rec.Code != http.StatusOK {
		t.Fatalf("healthy: status = %d", rec.Code)
	}
	if data, _ := success(t, rec)["data"].(map[string]any); data["status"] != "ready" {
		t.Fatalf("data = %v", data)
	}

	rec = do(t, newRouter(routerOpts{checks: []server.Checker{okCheck, badCheck}}), http.MethodGet, "/ready", "")
	if rec.Code != http.StatusServiceUnavailable {
		t.Fatalf("unhealthy: status = %d", rec.Code)
	}
	e := failure(t, rec)
	if e.Code != response.CodeServiceUnavailable {
		t.Fatalf("code = %q", e.Code)
	}
	checks, _ := e.Details["checks"].([]any)
	if len(checks) != 2 {
		t.Fatalf("details.checks = %v", e.Details)
	}
	if strings.Contains(rec.Body.String(), "10.0.3.7") || strings.Contains(rec.Body.String(), "refused") {
		t.Fatal("readiness must not leak dependency error details")
	}
}

func TestReadyRespectsTimeout(t *testing.T) {
	hang := server.Checker{Name: "postgres", Check: func(ctx context.Context) error { <-ctx.Done(); return ctx.Err() }}
	h := server.NewRouter(server.Options{MaxBodyBytes: 1024, ReadinessTimeout: 30 * time.Millisecond, Checkers: []server.Checker{hang}})
	start := time.Now()
	rec := do(t, h, http.MethodGet, "/ready", "")
	if rec.Code != http.StatusServiceUnavailable || time.Since(start) > time.Second {
		t.Fatalf("status=%d after %v", rec.Code, time.Since(start))
	}
}

func TestErrorEnvelopes(t *testing.T) {
	h := newRouter(routerOpts{})
	cases := []struct {
		name, method, path, body string
		status                   int
		code                     string
	}{
		{"unknown route", http.MethodGet, "/api/v1/does-not-exist", "", http.StatusNotFound, response.CodeNotFound},
		{"wrong method", http.MethodPost, "/health", "", http.StatusMethodNotAllowed, response.CodeMethodNotAllowed},
		{"panic", http.MethodGet, "/api/v1/probe/panic", "", http.StatusInternalServerError, response.CodeInternal},
		{"internal error", http.MethodGet, "/api/v1/probe/internal", "", http.StatusInternalServerError, response.CodeInternal},
		{"timeout", http.MethodGet, "/api/v1/probe/slow", "", http.StatusServiceUnavailable, response.CodeRequestTimeout},
		{"malformed json", http.MethodPost, "/api/v1/probe/validate", `{"email":`, http.StatusBadRequest, response.CodeMalformedJSON},
		{"validation", http.MethodPost, "/api/v1/probe/validate", `{"email":"not-an-email"}`, http.StatusUnprocessableEntity, response.CodeValidationFailed},
		{"unknown field", http.MethodPost, "/api/v1/probe/validate", `{"email":"a@b.co","role":"ADMIN"}`, http.StatusUnprocessableEntity, response.CodeValidationFailed},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			rec := do(t, h, tc.method, tc.path, tc.body)
			if rec.Code != tc.status {
				t.Fatalf("status = %d, want %d (%s)", rec.Code, tc.status, rec.Body.String())
			}
			if e := failure(t, rec); e.Code != tc.code {
				t.Fatalf("code = %q, want %q", e.Code, tc.code)
			}
			for _, secret := range []string{"secret panic", "10.0.3.7", "password authentication", "goroutine"} {
				if strings.Contains(rec.Body.String(), secret) {
					t.Fatalf("internal detail %q leaked: %s", secret, rec.Body.String())
				}
			}
		})
	}
}

func TestValidationDetailsListFields(t *testing.T) {
	rec := do(t, newRouter(routerOpts{}), http.MethodPost, "/api/v1/probe/validate", `{"email":"nope"}`)
	fields, _ := failure(t, rec).Details["fields"].([]any)
	if len(fields) != 1 {
		t.Fatalf("details.fields = %v", fields)
	}
	f, _ := fields[0].(map[string]any)
	if f["field"] != "email" || f["code"] != "email" || f["message"] == "" {
		t.Fatalf("field error = %v", f)
	}

	rec = do(t, newRouter(routerOpts{}), http.MethodPost, "/api/v1/probe/validate", `{"email":"asha@example.com"}`)
	if rec.Code != http.StatusCreated || success(t, rec)["message"] != "created" {
		t.Fatalf("valid request: %d %s", rec.Code, rec.Body.String())
	}
}

func TestRateLimitAppliesToAPIButNotProbes(t *testing.T) {
	h := newRouter(routerOpts{limiter: &countingLimiter{allow: 2}})
	for i := 0; i < 2; i++ {
		if rec := do(t, h, http.MethodGet, "/api/v1/probe/ok", ""); rec.Code != http.StatusOK {
			t.Fatalf("request %d: %d", i, rec.Code)
		}
	}
	rec := do(t, h, http.MethodGet, "/api/v1/probe/ok", "")
	if rec.Code != http.StatusTooManyRequests || failure(t, rec).Code != response.CodeRateLimited || rec.Header().Get("Retry-After") == "" {
		t.Fatalf("expected 429: %d %v", rec.Code, rec.Header())
	}
	for i := 0; i < 5; i++ {
		if rec := do(t, h, http.MethodGet, "/health", ""); rec.Code != http.StatusOK {
			t.Fatalf("/health must never be rate limited: %d", rec.Code)
		}
	}
}

func TestOpenAPIDocumentServing(t *testing.T) {
	rec := do(t, newRouter(routerOpts{docs: true}), http.MethodGet, "/openapi.yaml", "")
	if rec.Code != http.StatusOK || !strings.HasPrefix(rec.Body.String(), "openapi: 3.1") {
		t.Fatalf("docs enabled: %d", rec.Code)
	}
	rec = do(t, newRouter(routerOpts{docs: false}), http.MethodGet, "/openapi.yaml", "")
	if rec.Code != http.StatusNotFound {
		t.Fatalf("docs disabled must 404, got %d", rec.Code)
	}
}

// Regression: with no module routes under /v1 (the real application today),
// chi would skip /v1 sub-router middleware. Unknown /v1 paths must still be
// rate limited and carry RateLimit headers.
func TestRateLimitAppliesWithoutAnyV1Routes(t *testing.T) {
	h := server.NewRouter(server.Options{
		MaxBodyBytes: 1024,
		Limiter:      &countingLimiter{allow: 1},
		RateLimit:    ratelimit.PerMinute(1),
		Modules:      app.Modules(module.Deps{}, auth.Options{}),
	})
	first := do(t, h, http.MethodGet, "/api/v1/unknown", "")
	if first.Code != http.StatusNotFound || first.Header().Get("RateLimit-Limit") == "" {
		t.Fatalf("first: %d headers=%v", first.Code, first.Header())
	}
	second := do(t, h, http.MethodGet, "/api/v1/unknown", "")
	if second.Code != http.StatusTooManyRequests || second.Header().Get(requestid.Header) == "" {
		t.Fatalf("second: %d headers=%v", second.Code, second.Header())
	}
	// Paths outside /v1 that merely start with the same letters are not limited.
	if rec := do(t, h, http.MethodGet, "/api/v1x", ""); rec.Header().Get("RateLimit-Limit") != "" {
		t.Fatal("/v1x must not be treated as part of the API prefix")
	}
}
