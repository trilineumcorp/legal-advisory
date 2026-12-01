// Package server assembles the HTTP router: global middleware, operational
// endpoints, and the versioned API surface contributed by modules.
package server

import (
	"context"
	"log/slog"
	"net/http"
	"strings"
	"sync"
	"time"

	"github.com/go-chi/chi/v5"

	"github.com/trilineum/legaladvisory/backend/api"
	"github.com/trilineum/legaladvisory/backend/internal/module"
	"github.com/trilineum/legaladvisory/backend/pkg/logger"
	"github.com/trilineum/legaladvisory/backend/pkg/middleware"
	"github.com/trilineum/legaladvisory/backend/pkg/ratelimit"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
)

// Checker is a named readiness dependency check (database, cache, ...).
type Checker struct {
	Name  string
	Check func(ctx context.Context) error
}

// Options configures the router.
type Options struct {
	Logger             *slog.Logger
	MaxBodyBytes       int64
	CORSAllowedOrigins []string
	TrustedProxyHops   int
	// ClientIPHeader is the edge proxy's client-IP header (Railway: X-Real-IP).
	ClientIPHeader   string
	EnableHSTS       bool
	RequestTimeout   time.Duration
	ReadinessTimeout time.Duration
	Checkers         []Checker
	// Limiter enables the default per-IP rate limit on /api/v1 when non-nil.
	Limiter   ratelimit.Limiter
	RateLimit ratelimit.Limit
	// APIDocs serves the OpenAPI document at GET /openapi.yaml.
	APIDocs bool
	// Release (a commit SHA) is reported by GET /health when set, so
	// deployments can be verified to serve the expected code.
	Release string
	Modules []module.Module
}

// NewRouter returns the root HTTP handler.
func NewRouter(opts Options) http.Handler {
	log := opts.Logger
	if log == nil {
		log = slog.New(slog.DiscardHandler)
	}
	r := chi.NewRouter()

	r.Use(
		middleware.RequestID,
		middleware.ClientIPWithHeader(opts.ClientIPHeader, opts.TrustedProxyHops),
		middleware.RequestLogger(log),
		middleware.Recoverer,
		middleware.AccessLog,
		middleware.SecurityHeaders(opts.EnableHSTS),
		middleware.CORS(opts.CORSAllowedOrigins),
		middleware.BodyLimit(opts.MaxBodyBytes),
		underPrefix(APIPrefix, except(WebSocketPath, middleware.Timeout(opts.RequestTimeout))),
	)
	if opts.Limiter != nil {
		r.Use(underPrefix(APIPrefix, middleware.RateLimit(opts.Limiter,
			middleware.ByClientIP("api", opts.RateLimit), middleware.RateLimitOptions{FailOpen: true})))
	}

	r.NotFound(func(w http.ResponseWriter, req *http.Request) {
		response.WriteError(w, req, response.NotFound())
	})
	r.MethodNotAllowed(func(w http.ResponseWriter, req *http.Request) {
		response.WriteError(w, req, response.NewError(http.StatusMethodNotAllowed, response.CodeMethodNotAllowed,
			"This method is not allowed for this resource."))
	})

	// Operational endpoints: no rate limit, so load balancer probes always work.
	r.Get("/health", health(opts.Release))
	r.Get("/ready", readiness(opts.Checkers, opts.ReadinessTimeout))
	if opts.APIDocs {
		r.Get("/openapi.yaml", openAPIDocument)
	}

	r.Route(APIPrefix, func(v1 chi.Router) {
		for _, m := range opts.Modules {
			m.RegisterRoutes(v1)
		}
	})
	return r
}

// APIPrefix is the versioned API root.
const APIPrefix = "/api/v1"

// WebSocketPath is the realtime endpoint (chat module). Its connection
// outlives any request timeout, so the timeout middleware skips it; the
// socket has its own heartbeat and per-write deadlines.
const WebSocketPath = APIPrefix + "/ws"

// except skips mw for one exact path.
func except(path string, mw func(http.Handler) http.Handler) func(http.Handler) http.Handler {
	return func(next http.Handler) http.Handler {
		wrapped := mw(next)
		return http.HandlerFunc(func(w http.ResponseWriter, req *http.Request) {
			if req.URL.Path == path {
				next.ServeHTTP(w, req)
				return
			}
			wrapped.ServeHTTP(w, req)
		})
	}
}

// underPrefix applies mw only to requests whose path is prefix or below it.
//
// API-only middleware is attached to the root router this way rather than
// inside the /v1 sub-router: chi skips a sub-router's middleware while it has
// no routes, and unknown /v1 paths (what scanners probe) must be limited too.
// Running in the root chain also means request ID, client IP and the request
// logger are already in place.
func underPrefix(prefix string, mw func(http.Handler) http.Handler) func(http.Handler) http.Handler {
	return func(next http.Handler) http.Handler {
		wrapped := mw(next)
		return http.HandlerFunc(func(w http.ResponseWriter, req *http.Request) {
			p := req.URL.Path
			if p == prefix || strings.HasPrefix(p, prefix+"/") {
				wrapped.ServeHTTP(w, req)
				return
			}
			next.ServeHTTP(w, req)
		})
	}
}

func health(release string) http.HandlerFunc {
	body := map[string]string{"status": "ok"}
	if release != "" {
		body["release"] = release
	}
	return func(w http.ResponseWriter, _ *http.Request) {
		response.OK(w, body, "Service is running.")
	}
}

// CheckResult is the outcome of one readiness check.
type CheckResult struct {
	Name   string `json:"name"`
	Status string `json:"status"`
}

// readiness runs all checks concurrently with a shared deadline. Failures
// are logged with their cause but only reported as "fail" to the caller,
// so no topology or error text leaks.
func readiness(checks []Checker, timeout time.Duration) http.HandlerFunc {
	if timeout <= 0 {
		timeout = 2 * time.Second
	}
	return func(w http.ResponseWriter, r *http.Request) {
		ctx, cancel := context.WithTimeout(r.Context(), timeout)
		defer cancel()
		log := logger.FromContext(r.Context())

		results := make([]CheckResult, len(checks))
		var wg sync.WaitGroup
		for i, c := range checks {
			wg.Add(1)
			go func() {
				defer wg.Done()
				status := "ok"
				if err := c.Check(ctx); err != nil {
					status = "fail"
					log.WarnContext(ctx, "readiness check failed", "check", c.Name, "error", err)
				}
				results[i] = CheckResult{Name: c.Name, Status: status}
			}()
		}
		wg.Wait()

		for _, res := range results {
			if res.Status != "ok" {
				response.WriteError(w, r, response.Unavailable("The service is not ready.").WithDetails("checks", results))
				return
			}
		}
		response.OK(w, map[string]any{"status": "ready", "checks": results}, "Service is ready.")
	}
}

func openAPIDocument(w http.ResponseWriter, _ *http.Request) {
	w.Header().Set("Content-Type", "application/yaml; charset=utf-8")
	w.Header().Set("Cache-Control", "no-cache")
	w.WriteHeader(http.StatusOK)
	_, _ = w.Write(api.OpenAPI)
}
