// Package middleware contains cross-cutting HTTP middleware: request IDs,
// client IP resolution, request-scoped logging, panic recovery, access logs,
// security headers, body limits, request timeouts, CORS and rate limiting.
//
// Recommended order (see internal/server):
//
//	RequestID → ClientIP → RequestLogger → Recoverer → AccessLog →
//	SecurityHeaders → CORS → BodyLimit → Timeout → RateLimit (per route group)
package middleware

import (
	"context"
	"log/slog"
	"net"
	"net/http"
	"regexp"
	"runtime/debug"
	"strconv"
	"strings"
	"time"

	chimw "github.com/go-chi/chi/v5/middleware"
	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/pkg/logger"
	"github.com/trilineum/legaladvisory/backend/pkg/requestid"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
)

var validRequestID = regexp.MustCompile(`^[A-Za-z0-9._-]{8,64}$`)

// RequestID accepts a well-formed incoming X-Request-Id or generates a UUIDv7,
// stores it in the context and echoes it in the response.
func RequestID(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		id := r.Header.Get(requestid.Header)
		if !validRequestID.MatchString(id) {
			if v7, err := uuid.NewV7(); err == nil {
				id = v7.String()
			} else {
				id = uuid.NewString()
			}
		}
		w.Header().Set(requestid.Header, id)
		next.ServeHTTP(w, r.WithContext(requestid.WithID(r.Context(), id)))
	})
}

type clientIPKey struct{}

// ClientIP resolves the caller's IP. When trustedHops > 0 the request is
// assumed to pass through that many trusted proxies (e.g. 1 for a load
// balancer), and the address that many entries from the right of
// X-Forwarded-For is used. Client-supplied entries further left are
// ignored, so the header cannot be spoofed. With trustedHops == 0 only
// RemoteAddr is used.
func ClientIP(trustedHops int) func(http.Handler) http.Handler {
	return ClientIPWithHeader("", trustedHops)
}

// ClientIPWithHeader is ClientIP for platforms whose edge proxy puts the
// client address in a header of its own and overwrites any value the client
// sent (Railway: X-Real-IP). Only set it when every request reaches the
// service through that proxy or a trusted private network; a valid IP in
// the header wins, otherwise ClientIP's rules apply.
func ClientIPWithHeader(header string, trustedHops int) func(http.Handler) http.Handler {
	return func(next http.Handler) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			ip := remoteHost(r.RemoteAddr)
			if header != "" {
				if cand := strings.TrimSpace(r.Header.Get(header)); net.ParseIP(cand) != nil {
					next.ServeHTTP(w, r.WithContext(context.WithValue(r.Context(), clientIPKey{}, cand)))
					return
				}
			}
			if trustedHops > 0 {
				if xff := r.Header.Get("X-Forwarded-For"); xff != "" {
					parts := strings.Split(xff, ",")
					if idx := len(parts) - trustedHops; idx >= 0 {
						if cand := strings.TrimSpace(parts[idx]); net.ParseIP(cand) != nil {
							ip = cand
						}
					}
				}
			}
			next.ServeHTTP(w, r.WithContext(context.WithValue(r.Context(), clientIPKey{}, ip)))
		})
	}
}

// ClientIPFromContext returns the IP resolved by ClientIP.
func ClientIPFromContext(ctx context.Context) string {
	ip, _ := ctx.Value(clientIPKey{}).(string)
	return ip
}

func remoteHost(addr string) string {
	if host, _, err := net.SplitHostPort(addr); err == nil {
		return host
	}
	return addr
}

// RequestLogger stores a logger tagged with the request ID in the context,
// so handlers and response.WriteError log correlated lines.
func RequestLogger(base *slog.Logger) func(http.Handler) http.Handler {
	return func(next http.Handler) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			log := base.With("request_id", requestid.FromContext(r.Context()))
			next.ServeHTTP(w, r.WithContext(logger.WithContext(r.Context(), log)))
		})
	}
}

// Recoverer converts panics into a generic 500 response and logs the stack.
func Recoverer(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		defer func() {
			rec := recover()
			if rec == nil {
				return
			}
			if rec == http.ErrAbortHandler { //nolint:errorlint // sentinel comparison by design
				panic(rec)
			}
			logger.FromContext(r.Context()).ErrorContext(r.Context(), "panic recovered",
				"panic", rec, "stack", string(debug.Stack()))
			response.WriteError(w, r, response.Internal())
		}()
		next.ServeHTTP(w, r)
	})
}

// AccessLog writes one structured line per request. Only the path is logged,
// never the query string, headers or body, which may carry secrets or PII.
func AccessLog(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		start := time.Now()
		ww := chimw.NewWrapResponseWriter(w, r.ProtoMajor)
		next.ServeHTTP(ww, r)

		status := ww.Status()
		if status == 0 {
			status = http.StatusOK
		}
		level := slog.LevelInfo
		switch {
		case status >= 500:
			level = slog.LevelError
		case status >= 400:
			level = slog.LevelWarn
		}
		logger.FromContext(r.Context()).LogAttrs(r.Context(), level, "http_request",
			slog.String("method", r.Method),
			slog.String("path", r.URL.Path),
			slog.Int("status", status),
			slog.Int("bytes", ww.BytesWritten()),
			slog.Int64("duration_ms", time.Since(start).Milliseconds()),
			slog.String("client_ip", ClientIPFromContext(r.Context())),
		)
	})
}

// SecurityHeaders sets defensive headers. Responses are not cacheable by
// default; handlers serving public cacheable data may override Cache-Control.
func SecurityHeaders(hsts bool) func(http.Handler) http.Handler {
	return func(next http.Handler) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			h := w.Header()
			h.Set("X-Content-Type-Options", "nosniff")
			h.Set("X-Frame-Options", "DENY")
			h.Set("Referrer-Policy", "no-referrer")
			h.Set("Content-Security-Policy", "default-src 'none'; frame-ancestors 'none'")
			h.Set("Cross-Origin-Resource-Policy", "same-site")
			h.Set("Cache-Control", "no-store")
			if hsts {
				h.Set("Strict-Transport-Security", "max-age=63072000; includeSubDomains")
			}
			next.ServeHTTP(w, r)
		})
	}
}

// BodyLimit caps request bodies at maxBytes.
func BodyLimit(maxBytes int64) func(http.Handler) http.Handler {
	return func(next http.Handler) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			if r.ContentLength > maxBytes {
				response.WriteError(w, r, response.NewError(http.StatusRequestEntityTooLarge,
					response.CodePayloadTooLarge, "Request body is too large."))
				return
			}
			if r.Body != nil {
				r.Body = http.MaxBytesReader(w, r.Body, maxBytes)
			}
			next.ServeHTTP(w, r)
		})
	}
}

// Timeout gives every request a deadline. Handlers and database calls that
// honour the context stop when it expires and response.WriteError reports
// 503 REQUEST_TIMEOUT. Long-lived connections (WebSockets) are mounted
// outside this middleware.
func Timeout(d time.Duration) func(http.Handler) http.Handler {
	return func(next http.Handler) http.Handler {
		if d <= 0 {
			return next
		}
		return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			ctx, cancel := context.WithTimeout(r.Context(), d)
			defer cancel()
			next.ServeHTTP(w, r.WithContext(ctx))
		})
	}
}

// CORS allows browser calls from an explicit origin allowlist only. The
// mobile app does not need CORS; the admin console calls the API from its
// server (BFF), so the list is usually empty outside local development.
// Credentials are never allowed cross-origin.
func CORS(allowedOrigins []string) func(http.Handler) http.Handler {
	allowed := make(map[string]struct{}, len(allowedOrigins))
	for _, o := range allowedOrigins {
		if o = strings.TrimRight(strings.TrimSpace(o), "/"); o != "" && o != "*" {
			allowed[o] = struct{}{}
		}
	}
	const (
		methods = "GET, POST, PUT, PATCH, DELETE, OPTIONS"
		headers = "Authorization, Content-Type, Idempotency-Key, If-Match, X-Request-Id, X-App-Version"
		expose  = "X-Request-Id, Retry-After, ETag, RateLimit-Limit, RateLimit-Remaining, RateLimit-Reset"
	)
	return func(next http.Handler) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			origin := r.Header.Get("Origin")
			if origin == "" {
				next.ServeHTTP(w, r)
				return
			}
			w.Header().Add("Vary", "Origin")
			_, ok := allowed[origin]
			preflight := r.Method == http.MethodOptions && r.Header.Get("Access-Control-Request-Method") != ""
			if !ok {
				if preflight {
					response.WriteError(w, r, response.NewError(http.StatusForbidden, response.CodeForbidden, "Origin not allowed."))
					return
				}
				next.ServeHTTP(w, r)
				return
			}
			w.Header().Set("Access-Control-Allow-Origin", origin)
			w.Header().Set("Access-Control-Expose-Headers", expose)
			if preflight {
				w.Header().Set("Access-Control-Allow-Methods", methods)
				w.Header().Set("Access-Control-Allow-Headers", headers)
				w.Header().Set("Access-Control-Max-Age", strconv.Itoa(600))
				w.WriteHeader(http.StatusNoContent)
				return
			}
			next.ServeHTTP(w, r)
		})
	}
}
