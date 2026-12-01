//go:build integration

package tests

import (
	"context"
	"net/http"
	"strings"
	"testing"
	"time"

	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/internal/analytics"
	"github.com/trilineum/legaladvisory/backend/pkg/cashfree"
)

// Phase 25: analytics. The figures are checked as differences: a report is
// built, activity happens through the real API, and a second report must
// differ by exactly that activity. (Tests in this package do not run in
// parallel, so nothing else writes in between.)

func (e *authEnv) analyticsModule() *analytics.Module {
	e.t.Helper()
	for _, m := range e.modules {
		if a, ok := m.(*analytics.Module); ok {
			return a
		}
	}
	e.t.Fatal("analytics module not found")
	return nil
}

// analyticsWindow is yesterday to a week ahead in India time: the booking
// clock moves to the consultation time, a few days ahead.
func analyticsWindow() analytics.Period {
	today := daysAhead(0)
	return analytics.Period{From: today.AddDate(0, 0, -1), End: today.AddDate(0, 0, 8), Interval: analytics.IntervalDay}
}

func TestAnalyticsReport(t *testing.T) {
	e := newPayEnv(t)
	ctx := context.Background()
	am := e.analyticsModule()
	window := analyticsWindow()
	before, err := am.Build(ctx, window)
	if err != nil {
		t.Fatal(err)
	}

	// Activity: two approved lawyers and two clients (fixtures), one client
	// who signs up through the API, three paid bookings
	// with one lawyer, two of them completed and reviewed, one cancelled.
	p := e.parties()
	e.register("client", newPhone(), newEmail())
	var ids []uuid.UUID
	var total int64
	for _, hour := range []int{10, 11, 14} {
		b := e.book(p.clientTok, p.lawyer.Services[0], at10(p.slotDay, hour, 0))
		pay := e.order(p.clientTok, b.ID, http.StatusCreated)
		rp := e.cf.Pay(pay.Checkout.OrderID, "upi")
		r, _ := e.webhook(cashfree.EventPaymentSuccess, &rp, nil)
		expectStatus(t, r, http.StatusOK, "")
		ids = append(ids, b.ID)
		total += b.Price.Total
	}
	for i, hour := range []int{10, 11} {
		expectStatus(t, e.action(p.lawyerTok, ids[i], "accept", nil), http.StatusOK, "")
		p.bookingClock.Set(at10(p.slotDay, hour, 0).Add(-5 * time.Minute))
		expectStatus(t, e.action(p.lawyerTok, ids[i], "start", nil), http.StatusOK, "")
		expectStatus(t, e.action(p.lawyerTok, ids[i], "complete", nil), http.StatusOK, "")
	}
	expectStatus(t, e.action(p.clientTok, ids[2], "cancel", map[string]any{"reason": "Found another lawyer."}), http.StatusOK, "")
	r := e.call(http.MethodPost, "/api/v1/bookings/"+ids[0].String()+"/review", p.clientTok, map[string]any{
		"rating": 4, "professionalism": 5, "communication": 4, "timeliness": 4, "comment": "Clear and helpful advice."})
	expectStatus(t, r, http.StatusCreated, "")

	after, err := am.Build(ctx, window)
	if err != nil {
		t.Fatal(err)
	}
	b, a := before.Metrics, after.Metrics
	check := func(name string, got, want int64) {
		t.Helper()
		if got != want {
			t.Errorf("%s: changed by %d, want %d", name, got, want)
		}
	}
	check("users.total", a.Users.Total-b.Users.Total, 5)
	check("users.new", a.Users.New-b.Users.New, 5)
	// Every new user holds a session: the fixtures sign in their users
	// (tokenFor) and the sign-up issues one.
	check("users.active", a.Users.Active-b.Users.Active, 5)
	check("lawyers.total", a.Lawyers.Total-b.Lawyers.Total, 2)
	check("lawyers.approved", a.Lawyers.Approved-b.Lawyers.Approved, 2)
	check("lawyers.new", a.Lawyers.New-b.Lawyers.New, 2)
	check("bookings.total", a.Bookings.Total-b.Bookings.Total, 3)
	check("bookings.completed", a.Bookings.Completed-b.Bookings.Completed, 2)
	check("bookings.cancelled", a.Bookings.Cancelled-b.Bookings.Cancelled, 1)
	check("cancellations.client", after.Cancellations.Client-before.Cancellations.Client, 1)
	check("consultations", a.Consultations.Total-b.Consultations.Total, 2)
	check("consultations.video", a.Consultations.Video-b.Consultations.Video, 2)
	check("money.revenue", a.Money.Revenue-b.Money.Revenue, total)
	check("rating.reviews", a.Rating.Reviews-b.Rating.Reviews, 1)
	check("lawyers.active", after.Lawyers.Active-before.Lawyers.Active, 1)

	// Platform fees and refunds agree with the ledger and refunds of these bookings.
	var fees, refunded int64
	db := requireDB(t)
	if err := db.QueryRow(ctx, `SELECT coalesce(sum(CASE direction WHEN 'CREDIT' THEN amount ELSE -amount END), 0)
		FROM ledger_entries WHERE account = 'PLATFORM_COMMISSION' AND booking_id = ANY ($1)`, ids).Scan(&fees); err != nil {
		t.Fatal(err)
	}
	if err := db.QueryRow(ctx, `SELECT coalesce(sum(amount), 0) FROM refunds WHERE status = 'PROCESSED' AND booking_id = ANY ($1)`,
		ids).Scan(&refunded); err != nil {
		t.Fatal(err)
	}
	if fees <= 0 {
		t.Fatalf("no platform fees recorded: %d", fees)
	}
	check("money.platform_fees", a.Money.PlatformFees-b.Money.PlatformFees, fees)
	check("money.refunds", a.Money.Refunds-b.Money.Refunds, refunded)

	// The rate is cancelled ÷ (completed + cancelled).
	if r := a.Bookings.CancellationRate; r == nil ||
		*r != float64(a.Bookings.Cancelled)/float64(a.Bookings.Cancelled+a.Bookings.Completed) {
		t.Fatalf("cancellation rate = %v", r)
	}
	if a.Rating.Average == nil || *a.Rating.Average < 1 || *a.Rating.Average > 5 {
		t.Fatalf("average rating = %v", a.Rating.Average)
	}

	// The series cover every day of the window and add up to the totals.
	if len(after.Series) != 9 || after.Series[0].Bucket != window.From.Format(time.DateOnly) {
		t.Fatalf("series = %d buckets from %s", len(after.Series), after.Series[0].Bucket)
	}
	var sum analytics.Point
	for _, pt := range after.Series {
		sum.Bookings += pt.Bookings
		sum.Completed += pt.Completed
		sum.Cancelled += pt.Cancelled
		sum.Revenue += pt.Revenue
		sum.PlatformFees += pt.PlatformFees
		sum.NewUsers += pt.NewUsers
		sum.Consultations += pt.Consultations
	}
	if sum.Bookings != a.Bookings.Total || sum.Completed != a.Bookings.Completed || sum.Cancelled != a.Bookings.Cancelled ||
		sum.Revenue != a.Money.Revenue || sum.PlatformFees != a.Money.PlatformFees || sum.NewUsers != a.Users.New ||
		sum.Consultations != a.Consultations.Total {
		t.Fatalf("series sum %+v does not match totals %+v", sum, a)
	}

	// Popular categories: the family law bookings are counted.
	catDelta := func(rep *analytics.Report) (bookings, completed int64) {
		for _, c := range rep.Categories {
			if c.Name == "Family Law" {
				return c.Bookings, c.Completed
			}
		}
		return 0, 0
	}
	b0, c0 := catDelta(before)
	b1, c1 := catDelta(after)
	check("category.bookings", b1-b0, 3)
	check("category.completed", c1-c0, 2)

	// Lawyer activity: the lawyer with the most completed consultations.
	var found *analytics.LawyerActivity
	for i := range after.Lawyers.Top {
		if after.Lawyers.Top[i].ID == p.lawyer.ID {
			found = &after.Lawyers.Top[i]
		}
	}
	if found == nil || found.Bookings != 3 || found.Completed != 2 || found.Cancelled != 1 || found.Value != total ||
		found.Name != "Engine Advocate" {
		t.Fatalf("lawyer activity = %+v (top %+v)", found, after.Lawyers.Top)
	}
}

func TestAnalyticsEndpoint(t *testing.T) {
	e := newAuthEnv(t, nil)
	admin, _ := e.staffToken("ADMIN")
	support, _ := e.staffToken("SUPPORT")
	client := e.register("client", newPhone(), newEmail())

	expectStatus(t, e.call(http.MethodGet, "/api/v1/admin/analytics", "", nil), http.StatusUnauthorized, "")
	expectStatus(t, e.call(http.MethodGet, "/api/v1/admin/analytics", client.AccessToken, nil), http.StatusForbidden, "")
	expectStatus(t, e.call(http.MethodGet, "/api/v1/admin/analytics", support, nil), http.StatusForbidden, "")

	r := e.call(http.MethodGet, "/api/v1/admin/analytics", admin, nil)
	expectStatus(t, r, http.StatusOK, "")
	var rep analytics.Report
	r.decode(t, &rep)
	if rep.Period.Days != 30 || rep.Period.Interval != "day" || len(rep.Series) != 30 || rep.Period.Timezone != "Asia/Kolkata" {
		t.Fatalf("default report period = %+v, %d points", rep.Period, len(rep.Series))
	}
	// The answer is private and never cached by the browser.
	if !strings.Contains(r.Header.Get("Cache-Control"), "no-store") {
		t.Fatalf("Cache-Control = %q", r.Header.Get("Cache-Control"))
	}

	// A year by month; the same request again is served from the cache.
	r = e.call(http.MethodGet, "/api/v1/admin/analytics?from=2025-12-01&to=2026-11-30", admin, nil)
	expectStatus(t, r, http.StatusOK, "")
	var year analytics.Report
	r.decode(t, &year)
	if year.Period.Interval != "month" || len(year.Series) != 12 || year.Series[0].Bucket != "2025-12-01" {
		t.Fatalf("year = %+v (%d points)", year.Period, len(year.Series))
	}
	r = e.call(http.MethodGet, "/api/v1/admin/analytics?from=2025-12-01&to=2026-11-30", admin, nil)
	var again analytics.Report
	r.decode(t, &again)
	if !again.GeneratedAt.Equal(year.GeneratedAt) {
		t.Fatal("the second request was not served from the cache")
	}

	for _, q := range []string{"from=2026-02-01&to=2026-01-01", "from=2020-01-01&to=2026-01-01", "interval=hour", "from=not-a-date"} {
		expectStatus(t, e.call(http.MethodGet, "/api/v1/admin/analytics?"+q, admin, nil), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	}
}

// Every analytics query can be answered from the index it was written for:
// with sequential scans disabled, the plan uses that index (a query whose
// predicate drifted from its partial index would fall back to another plan).
func TestAnalyticsQueriesUseTheirIndexes(t *testing.T) {
	db := requireDB(t)
	ctx := context.Background()
	p := analyticsWindow()
	for _, q := range analytics.Queries() {
		tx, err := db.Begin(ctx)
		if err != nil {
			t.Fatal(err)
		}
		if _, err := tx.Exec(ctx, `SET LOCAL enable_seqscan = off`); err != nil {
			t.Fatal(err)
		}
		rows, err := tx.Query(ctx, `EXPLAIN `+q.SQL, q.Args(p)...)
		if err != nil {
			t.Fatalf("%s: %v", q.Name, err)
		}
		var plan strings.Builder
		for rows.Next() {
			var line string
			_ = rows.Scan(&line)
			plan.WriteString(line + "\n")
		}
		rows.Close()
		_ = tx.Rollback(ctx)
		if !strings.Contains(plan.String(), q.Index) {
			t.Errorf("%s does not use %s:\n%s", q.Name, q.Index, plan.String())
		}
	}
}
