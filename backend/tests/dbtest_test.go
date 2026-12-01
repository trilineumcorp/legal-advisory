//go:build integration

package tests

import (
	"context"
	"crypto/rand"
	"errors"
	"fmt"
	"math/big"
	"net/url"
	"os"
	"strings"
	"testing"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/trilineum/legaladvisory/backend/internal/dbmigrate"
)

// Database tests run against a fresh, throwaway database created from
// TEST_DATABASE_URL (which must point at a disposable server, e.g. the
// docker compose Postgres). The database is migrated once and dropped at the end.

var (
	testDB    *pgxpool.Pool
	testAppDB *pgxpool.Pool
	testDBURL string
)

func TestMain(m *testing.M) {
	os.Exit(runWithTestDatabase(m))
}

func runWithTestDatabase(m *testing.M) int {
	base := os.Getenv("TEST_DATABASE_URL")
	if base == "" {
		fmt.Println("TEST_DATABASE_URL not set; database tests will be skipped")
		return m.Run()
	}
	ctx := context.Background()

	admin, err := pgx.Connect(ctx, base)
	if err != nil {
		fmt.Println("cannot connect to TEST_DATABASE_URL:", err)
		return 1
	}
	name := "la_test_" + strings.ReplaceAll(uuid.NewString()[:8], "-", "")
	if _, err := admin.Exec(ctx, "CREATE DATABASE "+pgx.Identifier{name}.Sanitize()); err != nil {
		fmt.Println("create test database:", err)
		return 1
	}
	defer func() {
		if testDB != nil {
			testDB.Close()
		}
		_, _ = admin.Exec(ctx, "DROP DATABASE IF EXISTS "+pgx.Identifier{name}.Sanitize()+" WITH (FORCE)")
		_ = admin.Close(ctx)
	}()

	u, _ := url.Parse(base)
	u.Path = "/" + name
	testDBURL = u.String()

	mg, err := dbmigrate.New(testDBURL)
	if err != nil {
		fmt.Println(err)
		return 1
	}
	if err := mg.Up(0); err != nil {
		fmt.Println("migrate up:", err)
		_ = mg.Close()
		return 1
	}
	_ = mg.Close()

	cfg, _ := pgxpool.ParseConfig(testDBURL)
	cfg.MaxConns = 20
	testDB, err = pgxpool.NewWithConfig(ctx, cfg)
	if err != nil {
		fmt.Println(err)
		return 1
	}

	// The API under test logs in the way it does when deployed: as a member
	// of app_rw (migration 000030), not as the schema owner. Fixtures keep
	// using testDB, the owner, so they can set up any state.
	appRole := name + "_app"
	appPassword := uuid.NewString()
	if _, err := admin.Exec(ctx, fmt.Sprintf("CREATE ROLE %s LOGIN PASSWORD %s IN ROLE app_rw",
		pgx.Identifier{appRole}.Sanitize(), quoteLiteral(appPassword))); err != nil {
		fmt.Println("create application role:", err)
		return 1
	}
	defer func() {
		if testAppDB != nil {
			testAppDB.Close()
		}
		// The role owns nothing and holds no grants of its own (they belong
		// to app_rw), so it can be dropped while the database still exists.
		_, _ = admin.Exec(context.Background(), "DROP ROLE IF EXISTS "+pgx.Identifier{appRole}.Sanitize())
	}()
	au, _ := url.Parse(testDBURL)
	au.User = url.UserPassword(appRole, appPassword)
	appCfg, _ := pgxpool.ParseConfig(au.String())
	appCfg.MaxConns = 20
	testAppDB, err = pgxpool.NewWithConfig(ctx, appCfg)
	if err != nil {
		fmt.Println(err)
		return 1
	}
	return m.Run()
}

func quoteLiteral(s string) string { return "'" + strings.ReplaceAll(s, "'", "''") + "'" }

// requireAppDB returns the pool that logs in as the application's
// least-privilege role (a member of app_rw).
func requireAppDB(t *testing.T) *pgxpool.Pool {
	t.Helper()
	requireDB(t)
	return testAppDB
}

func requireDB(t *testing.T) *pgxpool.Pool {
	t.Helper()
	if testDB == nil {
		t.Skip("TEST_DATABASE_URL not set")
	}
	return testDB
}

// sqlState returns the SQLSTATE of a Postgres error, or "".
func sqlState(err error) string {
	var pgErr *pgconn.PgError
	if errors.As(err, &pgErr) {
		return pgErr.Code
	}
	return ""
}

// expectSQLState fails unless err carries the given SQLSTATE.
func expectSQLState(t *testing.T, err error, state, what string) {
	t.Helper()
	if err == nil {
		t.Fatalf("%s: expected SQLSTATE %s, got success", what, state)
	}
	if got := sqlState(err); got != state {
		t.Fatalf("%s: expected SQLSTATE %s, got %q (%v)", what, state, got, err)
	}
}

func mustExec(t *testing.T, db *pgxpool.Pool, sql string, args ...any) {
	t.Helper()
	if _, err := db.Exec(context.Background(), sql, args...); err != nil {
		t.Fatalf("exec failed: %v\nSQL: %s", err, sql)
	}
}

const (
	stateCheck     = "23514" // check_violation (CHECK constraints and our triggers)
	stateUnique    = "23505"
	stateFK        = "23503"
	stateExclusion = "23P01"
	stateForbidden = "42501" // insufficient_privilege (append-only / immutable rules)
	stateDeadlock  = "40P01"
)

// rejectedOverlap reports whether the database refused an overlapping booking.
// Without the application's calendar lock, concurrent exclusion-constraint
// checks can wait on each other; PostgreSQL then aborts one as a deadlock
// victim, which is also a safe refusal.
func rejectedOverlap(err error) bool {
	s := sqlState(err)
	return s == stateExclusion || s == stateDeadlock
}

// ---------------------------------------------------------------------------
// Fixtures. Test-only data created inside the throwaway database.
// ---------------------------------------------------------------------------

func randomCode(n int) string {
	const alphabet = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
	b := make([]byte, n)
	for i := range b {
		x, _ := rand.Int(rand.Reader, big.NewInt(int64(len(alphabet))))
		b[i] = alphabet[x.Int64()]
	}
	return string(b)
}

func randomPhone() string {
	x, _ := rand.Int(rand.Reader, big.NewInt(900000000))
	return fmt.Sprintf("+919%09d", x.Int64())
}

func newUser(t *testing.T, db *pgxpool.Pool, accountType string) uuid.UUID {
	t.Helper()
	id := uuid.New()
	var phone, email any
	if accountType == "STAFF" {
		email = fmt.Sprintf("staff-%s@example.test", strings.ToLower(randomCode(8)))
	} else {
		phone = randomPhone()
	}
	mustExec(t, db, `INSERT INTO users (id, phone_e164, email, full_name, account_type) VALUES ($1, $2, $3, 'Test User', $4)`,
		id, phone, email, accountType)
	return id
}

type lawyerFixture struct {
	userID, lawyerID, serviceID uuid.UUID
}

// newLawyer creates a lawyer with one 30-minute video service priced ₹1,000
// from the seeded "family-law-consultation" template.
func newLawyer(t *testing.T, db *pgxpool.Pool) lawyerFixture {
	t.Helper()
	f := lawyerFixture{userID: newUser(t, db, "LAWYER"), lawyerID: uuid.New(), serviceID: uuid.New()}
	mustExec(t, db, `INSERT INTO lawyer_profiles (id, user_id, display_name, slug) VALUES ($1, $2, 'Test Lawyer', $3)`,
		f.lawyerID, f.userID, "lawyer-"+strings.ToLower(randomCode(10)))
	mustExec(t, db, `
		INSERT INTO lawyer_services (id, lawyer_id, legal_service_id, title, mode, duration_minutes, price_amount)
		SELECT $1, $2, id, 'Consultation', 'VIDEO', 30, 100000 FROM legal_services WHERE slug = 'family-law-consultation'`,
		f.serviceID, f.lawyerID)
	return f
}

type bookingInput struct {
	clientID, lawyerID, serviceID uuid.UUID
	start                         time.Time
	duration                      time.Duration
	price, fee, tax, total        int64
}

func (in bookingInput) withDefaults() bookingInput {
	if in.duration == 0 {
		in.duration = 30 * time.Minute
	}
	if in.price == 0 {
		in.price, in.total = 100000, 100000
	}
	return in
}

func insertBooking(ctx context.Context, q interface {
	Exec(context.Context, string, ...any) (pgconn.CommandTag, error)
}, in bookingInput) (uuid.UUID, error) {
	in = in.withDefaults()
	id := uuid.New()
	end := in.start.Add(in.duration)
	_, err := q.Exec(ctx, `
		INSERT INTO bookings (id, reference, client_id, lawyer_id, lawyer_service_id, service_snapshot, mode,
		                      scheduled_period, blocking_period, hold_expires_at,
		                      price_amount, platform_fee_amount, tax_amount, total_amount, commission_rate_bps,
		                      cancellation_policy_snapshot, idempotency_key)
		VALUES ($1, $2, $3, $4, $5, '{"title":"Consultation"}', 'VIDEO',
		        tstzrange($6, $7, '[)'), tstzrange($6, $7, '[)'), now() + interval '15 minutes',
		        $8, $9, $10, $11, 1500,
		        '[{"min_hours_before":24,"refund_bps":10000}]', $12)`,
		id, "LA-BK-"+randomCode(8), in.clientID, in.lawyerID, in.serviceID, in.start, end,
		in.price, in.fee, in.tax, in.total, uuid.NewString())
	return id, err
}

func newBooking(t *testing.T, db *pgxpool.Pool, in bookingInput) uuid.UUID {
	t.Helper()
	id, err := insertBooking(context.Background(), db, in)
	if err != nil {
		t.Fatalf("insert booking: %v", err)
	}
	return id
}

// slot returns a distinct future start time so tests never collide.
func slot(t *testing.T) time.Time {
	t.Helper()
	x, _ := rand.Int(rand.Reader, big.NewInt(1_000_000))
	return time.Now().UTC().Truncate(time.Hour).Add(time.Duration(48+x.Int64()) * time.Hour)
}

// confirmBooking marks a booking as paid (PENDING -> CONFIRMED).
func confirmBooking(t *testing.T, db *pgxpool.Pool, bookingID uuid.UUID) {
	t.Helper()
	mustExec(t, db, `UPDATE bookings SET status = 'CONFIRMED', paid_at = now(), accept_by = now() + interval '1 day' WHERE id = $1`, bookingID)
}

// completeBooking walks a booking through the legal transitions to COMPLETED.
func completeBooking(t *testing.T, db *pgxpool.Pool, bookingID uuid.UUID) {
	t.Helper()
	confirmBooking(t, db, bookingID)
	mustExec(t, db, `UPDATE bookings SET status = 'ACCEPTED', accepted_at = now() WHERE id = $1`, bookingID)
	mustExec(t, db, `UPDATE bookings SET status = 'IN_PROGRESS', started_at = now() WHERE id = $1`, bookingID)
	mustExec(t, db, `UPDATE bookings SET status = 'COMPLETED', completed_at = now() WHERE id = $1`, bookingID)
}

// capturedPayment creates a payment for the booking and marks it captured.
func capturedPayment(t *testing.T, db *pgxpool.Pool, bookingID, clientID uuid.UUID, amount int64) uuid.UUID {
	t.Helper()
	id := uuid.New()
	mustExec(t, db, `INSERT INTO payments (id, booking_id, payer_id, provider_order_id, amount) VALUES ($1, $2, $3, $4, $5)`,
		id, bookingID, clientID, "order_"+randomCode(14), amount)
	mustExec(t, db, `UPDATE payments SET status = 'CAPTURED', captured_at = now(), provider_payment_id = $2 WHERE id = $1`,
		id, "pay_"+randomCode(14))
	return id
}
