package middleware

import (
	"math"
	"net/http"
	"strconv"

	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/logger"
	"github.com/trilineum/legaladvisory/backend/pkg/ratelimit"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
)

// RateLimitPolicy decides the bucket and limit for a request. Returning
// ok=false skips limiting for that request.
type RateLimitPolicy func(r *http.Request) (key string, limit ratelimit.Limit, ok bool)

// ByClientIP limits each client IP (resolved by ClientIP) under scope.
func ByClientIP(scope string, limit ratelimit.Limit) RateLimitPolicy {
	return func(r *http.Request) (string, ratelimit.Limit, bool) {
		ip := ClientIPFromContext(r.Context())
		if ip == "" {
			return "", limit, false
		}
		return scope + ":ip:" + ip, limit, true
	}
}

// ByUser limits each authenticated user under scope. Mount it after the
// authentication middleware; anonymous requests are not limited by it.
func ByUser(scope string, limit ratelimit.Limit) RateLimitPolicy {
	return func(r *http.Request) (string, ratelimit.Limit, bool) {
		p := authz.FromContext(r.Context())
		if p == nil {
			return "", limit, false
		}
		return scope + ":user:" + p.UserID.String(), limit, true
	}
}

// RateLimitOptions configures RateLimit.
type RateLimitOptions struct {
	// FailOpen lets requests through when the limiter (Redis) is unavailable.
	// Use true for general traffic so a Redis outage does not take the API
	// down; use false for abuse-sensitive endpoints such as OTP sending.
	FailOpen bool
}

// RateLimit enforces policy with limiter and sets RateLimit-* headers.
// Exceeded limits get 429 RATE_LIMITED with Retry-After.
func RateLimit(limiter ratelimit.Limiter, policy RateLimitPolicy, opts RateLimitOptions) func(http.Handler) http.Handler {
	return func(next http.Handler) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			key, limit, ok := policy(r)
			if !ok {
				next.ServeHTTP(w, r)
				return
			}
			res, err := limiter.Allow(r.Context(), key, limit)
			if err != nil {
				logger.FromContext(r.Context()).WarnContext(r.Context(), "rate limiter unavailable",
					"error", err, "fail_open", opts.FailOpen)
				if opts.FailOpen {
					next.ServeHTTP(w, r)
					return
				}
				response.WriteError(w, r, response.Unavailable("The service is temporarily unavailable. Please try again shortly."))
				return
			}

			h := w.Header()
			h.Set("RateLimit-Limit", strconv.Itoa(limit.Burst))
			h.Set("RateLimit-Remaining", strconv.Itoa(max(res.Remaining, 0)))
			h.Set("RateLimit-Reset", strconv.Itoa(int(math.Ceil(res.ResetAfter.Seconds()))))
			if !res.Allowed {
				response.WriteError(w, r, response.TooManyRequests(res.RetryAfter))
				return
			}
			next.ServeHTTP(w, r)
		})
	}
}
