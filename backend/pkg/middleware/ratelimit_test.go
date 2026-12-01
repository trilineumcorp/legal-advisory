package middleware

import (
	"context"
	"errors"
	"net/http"
	"net/http/httptest"
	"sync"
	"testing"
	"time"

	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/ratelimit"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
)

// fakeLimiter allows `allow` events per key, then refuses.
type fakeLimiter struct {
	mu     sync.Mutex
	allow  int
	counts map[string]int
	err    error
}

func (f *fakeLimiter) Allow(_ context.Context, key string, limit ratelimit.Limit) (ratelimit.Result, error) {
	if f.err != nil {
		return ratelimit.Result{}, f.err
	}
	f.mu.Lock()
	defer f.mu.Unlock()
	if f.counts == nil {
		f.counts = map[string]int{}
	}
	f.counts[key]++
	n := f.counts[key]
	if n > f.allow {
		return ratelimit.Result{Allowed: false, Limit: limit, RetryAfter: 30 * time.Second, ResetAfter: time.Minute}, nil
	}
	return ratelimit.Result{Allowed: true, Limit: limit, Remaining: f.allow - n, ResetAfter: time.Minute}, nil
}

func serve(h http.Handler, ip string) *httptest.ResponseRecorder {
	req := httptest.NewRequest(http.MethodGet, "/v1/x", nil)
	req.RemoteAddr = ip + ":5555"
	rec := httptest.NewRecorder()
	ClientIP(0)(h).ServeHTTP(rec, req)
	return rec
}

func TestRateLimitAllowsThenRejects(t *testing.T) {
	lim := &fakeLimiter{allow: 2}
	h := RateLimit(lim, ByClientIP("api", ratelimit.PerMinute(2)), RateLimitOptions{FailOpen: true})(ok)

	for i := 0; i < 2; i++ {
		rec := serve(h, "198.51.100.7")
		if rec.Code != http.StatusOK {
			t.Fatalf("request %d: status %d", i, rec.Code)
		}
		if rec.Header().Get("RateLimit-Limit") != "2" || rec.Header().Get("RateLimit-Remaining") == "" {
			t.Fatalf("missing RateLimit headers: %v", rec.Header())
		}
	}
	rec := serve(h, "198.51.100.7")
	if rec.Code != http.StatusTooManyRequests || errorCode(t, rec) != response.CodeRateLimited || rec.Header().Get("Retry-After") != "30" {
		t.Fatalf("expected 429 with Retry-After, got %d %v %s", rec.Code, rec.Header(), rec.Body.String())
	}

	// Another client is unaffected.
	if rec := serve(h, "198.51.100.8"); rec.Code != http.StatusOK {
		t.Fatalf("other IP limited: %d", rec.Code)
	}
}

func TestRateLimitFailureModes(t *testing.T) {
	broken := &fakeLimiter{err: errors.New("redis: connection refused")}

	open := RateLimit(broken, ByClientIP("api", ratelimit.PerMinute(1)), RateLimitOptions{FailOpen: true})(ok)
	if rec := serve(open, "198.51.100.9"); rec.Code != http.StatusOK {
		t.Fatalf("fail-open should pass the request, got %d", rec.Code)
	}

	closed := RateLimit(broken, ByClientIP("otp", ratelimit.PerMinute(1)), RateLimitOptions{FailOpen: false})(ok)
	rec := serve(closed, "198.51.100.9")
	if rec.Code != http.StatusServiceUnavailable || errorCode(t, rec) != response.CodeServiceUnavailable {
		t.Fatalf("fail-closed should reject, got %d", rec.Code)
	}
}

func TestRateLimitSkipsWhenPolicyDeclines(t *testing.T) {
	lim := &fakeLimiter{allow: 0}
	skip := func(*http.Request) (string, ratelimit.Limit, bool) { return "", ratelimit.Limit{}, false }
	rec := httptest.NewRecorder()
	RateLimit(lim, skip, RateLimitOptions{})(ok).ServeHTTP(rec, httptest.NewRequest(http.MethodGet, "/", nil))
	if rec.Code != http.StatusOK {
		t.Fatalf("status = %d", rec.Code)
	}
}

func TestByUserKeysOnPrincipal(t *testing.T) {
	lim := &fakeLimiter{allow: 1}
	h := RateLimit(lim, ByUser("avatar", ratelimit.PerMinute(1)), RateLimitOptions{})(ok)
	alice := &authz.Principal{UserID: uuid.New()}
	bob := &authz.Principal{UserID: uuid.New()}
	serveAs := func(p *authz.Principal) int {
		req := httptest.NewRequest(http.MethodGet, "/", nil)
		if p != nil {
			req = req.WithContext(authz.WithPrincipal(req.Context(), p))
		}
		rec := httptest.NewRecorder()
		h.ServeHTTP(rec, req)
		return rec.Code
	}
	if serveAs(alice) != http.StatusOK || serveAs(alice) != http.StatusTooManyRequests {
		t.Fatal("alice should be limited after one request")
	}
	if serveAs(bob) != http.StatusOK {
		t.Fatal("bob has his own budget")
	}
	if serveAs(nil) != http.StatusOK {
		t.Fatal("anonymous requests are not limited by ByUser")
	}
}
