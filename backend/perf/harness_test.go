//go:build perf

// Package perf measures the API against a database with realistic volume
// (seeded by cmd/perfseed; synthetic data only). See docs/PERFORMANCE.md.
//
//	PERF_DATABASE_URL=postgres://…/legaladvisory_perf TEST_REDIS_URL=redis://… \
//	  go test -tags perf -run . -bench . -benchmem -v ./perf/
package perf

import (
	"context"
	"crypto/ed25519"
	"crypto/rand"
	"fmt"
	"io"
	"log/slog"
	"net/http"
	"net/http/httptest"
	"os"
	"strconv"
	"strings"
	"sync/atomic"
	"testing"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/trilineum/legaladvisory/backend/internal/app"
	"github.com/trilineum/legaladvisory/backend/internal/audit"
	"github.com/trilineum/legaladvisory/backend/internal/auth"
	"github.com/trilineum/legaladvisory/backend/internal/config"
	"github.com/trilineum/legaladvisory/backend/internal/module"
	"github.com/trilineum/legaladvisory/backend/internal/server"
	"github.com/trilineum/legaladvisory/backend/pkg/cache"
	"github.com/trilineum/legaladvisory/backend/pkg/database"
	"github.com/trilineum/legaladvisory/backend/pkg/ratelimit"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// queryCounter counts statements sent to PostgreSQL (pgx tracer).
type queryCounter struct{ n atomic.Int64 }

func (q *queryCounter) TraceQueryStart(ctx context.Context, _ *pgx.Conn, _ pgx.TraceQueryStartData) context.Context {
	q.n.Add(1)
	return ctx
}
func (q *queryCounter) TraceQueryEnd(context.Context, *pgx.Conn, pgx.TraceQueryEndData) {}

// allowAll disables rate limiting: the benchmark sends far more requests
// per user than the limits allow (they are tested elsewhere).
type allowAll struct{}

func (allowAll) Allow(context.Context, string, ratelimit.Limit) (ratelimit.Result, error) {
	return ratelimit.Result{Allowed: true}, nil
}

// env is the API wired as in production (all modules, real middleware),
// against the perf database and Redis.
type env struct {
	handler http.Handler
	pool    *pgxpool.Pool
	queries *queryCounter
	key     ed25519.PrivateKey
	sample  sample
}

// sample holds IDs and tokens of existing seeded rows.
type sample struct {
	clients, lawyers       []string // access tokens
	lawyerIDs, lawyerSlugs []string
	bookingByClient        map[string]string // client token -> one of their bookings
	admin                  string
}

var shared *env

func setup(tb testing.TB) *env {
	tb.Helper()
	if shared != nil {
		return shared
	}
	dbURL, redisURL := os.Getenv("PERF_DATABASE_URL"), os.Getenv("TEST_REDIS_URL")
	if dbURL == "" || redisURL == "" {
		tb.Skip("PERF_DATABASE_URL and TEST_REDIS_URL must be set (see docs/PERFORMANCE.md)")
	}
	ctx := context.Background()
	pc, err := pgxpool.ParseConfig(strings.Replace(dbURL, "pgx5://", "postgres://", 1))
	if err != nil {
		tb.Fatal(err)
	}
	q := &queryCounter{}
	pc.ConnConfig.Tracer = q
	pc.ConnConfig.RuntimeParams["jit"] = "off" // as pkg/database does
	pc.MaxConns = 20                           // the production default (DATABASE_MAX_CONNS)
	if n, err := strconv.Atoi(os.Getenv("PERF_POOL")); err == nil && n > 0 {
		pc.MaxConns = int32(n)
	}
	pool, err := pgxpool.NewWithConfig(ctx, pc)
	if err != nil {
		tb.Fatal(err)
	}
	rdb, err := cache.Connect(ctx, cache.Config{URL: redisURL})
	if err != nil {
		tb.Fatal(err)
	}
	_, key, _ := ed25519.GenerateKey(rand.Reader)
	otpKey := make([]byte, 32)
	msgKey := make([]byte, 32)
	_, _ = rand.Read(otpKey)
	_, _ = rand.Read(msgKey)
	cfg := config.Config{AppEnv: config.EnvTest, Auth: config.AuthConfig{
		JWTSigningKey: key, JWTKeyID: "k1", JWTIssuer: "legaladvisory-api", JWTAudience: "legaladvisory",
		OTPKey: otpKey, AccessTokenTTL: 15 * time.Minute, RefreshTokenTTL: 30 * 24 * time.Hour,
		SessionMaxLifetime: 90 * 24 * time.Hour, OTPTTL: 5 * time.Minute,
	}, Chat: config.ChatConfig{EncryptionKeyID: "perf", EncryptionKey: msgKey, Window: 7 * 24 * time.Hour},
		Consult: config.ConsultationConfig{JoinEarly: 10 * time.Minute, JoinGrace: 15 * time.Minute, AutoCompleteAfter: 2 * time.Hour}}
	tx := database.NewTxManager(pool)
	deps := module.Deps{Config: cfg, DB: pool, Tx: tx, Redis: rdb, Validator: validator.New(), Limiter: allowAll{},
		Audit: audit.NewRecorder(tx), Logger: slog.New(slog.NewTextHandler(io.Discard, nil))}
	h := server.NewRouter(server.Options{MaxBodyBytes: 1 << 20, RequestTimeout: 10 * time.Second,
		Modules: app.Modules(deps, auth.Options{})})
	e := &env{handler: h, pool: pool, queries: q, key: key}
	e.sample = e.loadSample(tb)
	shared = e
	return e
}

// session starts a session for userID directly in the database and signs
// an access token for it, as the auth module would after sign-in.
func (e *env) session(tb testing.TB, userID uuid.UUID) string {
	tb.Helper()
	family := uuid.New()
	hash := make([]byte, 32)
	_, _ = rand.Read(hash)
	if _, err := e.pool.Exec(context.Background(), `INSERT INTO refresh_tokens (user_id, family_id, token_hash, expires_at)
		VALUES ($1, $2, $3, now() + interval '1 day')`, userID, family, hash); err != nil {
		tb.Fatal(err)
	}
	tok, _, err := auth.NewTokenService(e.key, "k1", "legaladvisory-api", "legaladvisory", time.Hour, nil).IssueAccess(userID, family)
	if err != nil {
		tb.Fatal(err)
	}
	return tok
}

func (e *env) ids(tb testing.TB, sql string) []uuid.UUID {
	tb.Helper()
	rows, err := e.pool.Query(context.Background(), sql)
	if err != nil {
		tb.Fatal(err)
	}
	out, err := pgx.CollectRows(rows, pgx.RowTo[uuid.UUID])
	if err != nil {
		tb.Fatal(err)
	}
	return out
}

func (e *env) loadSample(tb testing.TB) sample {
	tb.Helper()
	ctx := context.Background()
	s := sample{bookingByClient: map[string]string{}}
	// Busy clients and lawyers: the ones with the most rows behind them.
	for _, c := range e.ids(tb, `SELECT client_id FROM bookings GROUP BY client_id ORDER BY count(*) DESC, client_id LIMIT 20`) {
		tok := e.session(tb, c)
		s.clients = append(s.clients, tok)
		var b uuid.UUID
		_ = e.pool.QueryRow(ctx, `SELECT id FROM bookings WHERE client_id = $1 ORDER BY lower(scheduled_period) DESC LIMIT 1`, c).Scan(&b)
		s.bookingByClient[tok] = b.String()
	}
	for _, l := range e.ids(tb, `SELECT user_id FROM lawyer_profiles ORDER BY completed_bookings_count DESC, id LIMIT 20`) {
		s.lawyers = append(s.lawyers, e.session(tb, l))
	}
	rows, err := e.pool.Query(ctx, `SELECT id::text, slug::text FROM lawyer_profiles WHERE verification_status = 'APPROVED'
		ORDER BY rating_count DESC LIMIT 20`)
	if err != nil {
		tb.Fatal(err)
	}
	for rows.Next() {
		var id, slug string
		_ = rows.Scan(&id, &slug)
		s.lawyerIDs, s.lawyerSlugs = append(s.lawyerIDs, id), append(s.lawyerSlugs, slug)
	}
	rows.Close()
	// A super administrator (synthetic) for the console endpoints.
	var admin uuid.UUID
	err = e.pool.QueryRow(ctx, `SELECT u.id FROM users u JOIN user_roles ur ON ur.user_id = u.id JOIN roles r ON r.id = ur.role_id
		WHERE r.code = 'SUPER_ADMIN' LIMIT 1`).Scan(&admin)
	if err != nil {
		admin = uuid.New()
		if _, err := e.pool.Exec(ctx, `INSERT INTO users (id, email, full_name, account_type) VALUES ($1, 'perf-admin@example.test', 'Perf Admin', 'STAFF')`, admin); err != nil {
			tb.Fatal(err)
		}
		if _, err := e.pool.Exec(ctx, `INSERT INTO user_roles (user_id, role_id) SELECT $1, id FROM roles WHERE code = 'SUPER_ADMIN'`, admin); err != nil {
			tb.Fatal(err)
		}
	}
	s.admin = e.session(tb, admin)
	return s
}

// result of one request.
type result struct {
	status  int
	elapsed time.Duration
	queries int64
	bytes   int
}

func (e *env) get(path, token string) result {
	req := httptest.NewRequest(http.MethodGet, path, nil)
	req.RemoteAddr = "10.1.2.3:40000"
	if token != "" {
		req.Header.Set("Authorization", "Bearer "+token)
	}
	rec := httptest.NewRecorder()
	before := e.queries.n.Load()
	start := time.Now()
	e.handler.ServeHTTP(rec, req)
	return result{status: rec.Code, elapsed: time.Since(start), queries: e.queries.n.Load() - before, bytes: rec.Body.Len()}
}

func pick[T any](xs []T, i int) T { return xs[i%len(xs)] }

func fmtDur(d time.Duration) string { return fmt.Sprintf("%.1fms", float64(d.Microseconds())/1000) }
