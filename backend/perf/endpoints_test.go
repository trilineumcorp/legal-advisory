//go:build perf

package perf

import (
	"fmt"
	"net/url"
	"slices"
	"strings"
	"testing"
	"time"
)

// endpoint is one measured request. path returns the URL and token for
// iteration i, so requests rotate over different users and records (no
// single warm row). page names the page-size parameter of a list, if any.
type endpoint struct {
	name   string
	path   func(s sample, i int) (string, string)
	budget time.Duration
	page   string
}

const (
	userBudget   = 100 * time.Millisecond  // p95 of what clients and lawyers wait for
	adminBudget  = 250 * time.Millisecond  // console lists
	reportBudget = 1500 * time.Millisecond // analytics over a year of data
)

func public(p string) func(sample, int) (string, string) {
	return func(sample, int) (string, string) { return p, "" }
}

func endpoints() []endpoint {
	api := "/api/v1"
	year := time.Now().AddDate(-1, 0, 0).Format("2006-01-02")
	today := time.Now().Format("2006-01-02")
	return []endpoint{
		// Discovery (anonymous).
		{"categories", public(api + "/categories"), userBudget, ""},
		{"lawyers: default", public(api + "/lawyers"), userBudget, "limit"},
		{"lawyers: text", public(api + "/lawyers?q=family%20law"), userBudget, "limit"},
		{"lawyers: city + rating", public(api + "/lawyers?city=Pune&sort=rating"), userBudget, "limit"},
		{"lawyers: near", public(api + "/lawyers?lat=19.07&lng=72.88&radius_km=10&sort=distance"), userBudget, "limit"},
		{"lawyer profile", func(s sample, i int) (string, string) { return api + "/lawyers/" + pick(s.lawyerSlugs, i), "" }, userBudget, ""},
		{"lawyer services", func(s sample, i int) (string, string) {
			return api + "/lawyers/" + pick(s.lawyerIDs, i) + "/services", ""
		}, userBudget, ""},
		{"lawyer reviews", func(s sample, i int) (string, string) {
			return api + "/lawyers/" + pick(s.lawyerIDs, i) + "/reviews", ""
		}, userBudget, "limit"},
		{"lawyer availability (7 days)", func(s sample, i int) (string, string) {
			return api + "/lawyers/" + pick(s.lawyerIDs, i) + "/availability?days=7", ""
		}, userBudget, ""},

		// Client.
		{"client: me", func(s sample, i int) (string, string) { return api + "/me", pick(s.clients, i) }, userBudget, ""},
		{"client: bookings", func(s sample, i int) (string, string) { return api + "/bookings", pick(s.clients, i) }, userBudget, "limit"},
		{"client: upcoming bookings", func(s sample, i int) (string, string) {
			return api + "/bookings?status=PENDING,PAYMENT_PENDING,CONFIRMED,ACCEPTED,RESCHEDULE_REQUESTED,IN_PROGRESS&order=asc", pick(s.clients, i)
		}, userBudget, "limit"},
		{"client: booking", func(s sample, i int) (string, string) {
			tok := pick(s.clients, i)
			return api + "/bookings/" + s.bookingByClient[tok], tok
		}, userBudget, ""},
		{"client: notifications", func(s sample, i int) (string, string) { return api + "/notifications", pick(s.clients, i) }, userBudget, "limit"},
		{"client: unread count", func(s sample, i int) (string, string) { return api + "/notifications/unread-count", pick(s.clients, i) }, userBudget, ""},
		{"client: support tickets", func(s sample, i int) (string, string) { return api + "/support/tickets", pick(s.clients, i) }, userBudget, "limit"},

		// Lawyer.
		{"lawyer: bookings", func(s sample, i int) (string, string) { return api + "/bookings", pick(s.lawyers, i) }, userBudget, "limit"},
		{"lawyer: profile", func(s sample, i int) (string, string) { return api + "/lawyer/profile", pick(s.lawyers, i) }, userBudget, ""},
		{"lawyer: onboarding", func(s sample, i int) (string, string) { return api + "/lawyer/onboarding", pick(s.lawyers, i) }, userBudget, ""},
		{"lawyer: earnings", func(s sample, i int) (string, string) { return api + "/lawyer/earnings", pick(s.lawyers, i) }, userBudget, ""},
		{"lawyer: transactions", func(s sample, i int) (string, string) { return api + "/lawyer/transactions", pick(s.lawyers, i) }, userBudget, "limit"},
		{"lawyer: slots preview", func(s sample, i int) (string, string) {
			return api + "/lawyer/availability/slots?days=7", pick(s.lawyers, i)
		}, userBudget, ""},

		// Admin console.
		{"admin: dashboard", func(s sample, _ int) (string, string) { return api + "/admin/dashboard", s.admin }, reportBudget, ""},
		{"admin: analytics (default)", func(s sample, _ int) (string, string) { return api + "/admin/analytics", s.admin }, reportBudget, ""},
		{"admin: analytics (1 year)", func(s sample, _ int) (string, string) {
			return api + "/admin/analytics?from=" + year + "&to=" + today, s.admin
		}, reportBudget, ""},
		// A different period each time, so every request misses the cache.
		{"admin: analytics (1 year, cold)", func(s sample, i int) (string, string) {
			from := time.Now().AddDate(0, 0, -(330 + i)).Format("2006-01-02")
			return api + "/admin/analytics?from=" + from + "&to=" + today, s.admin
		}, reportBudget, ""},
		{"admin: users", func(s sample, _ int) (string, string) { return api + "/admin/users", s.admin }, adminBudget, "page_size"},
		{"admin: users search", func(s sample, i int) (string, string) {
			return api + "/admin/users?q=" + url.QueryEscape(fmt.Sprintf("Perf Client %d", 100+i)), s.admin
		}, adminBudget, "page_size"},
		{"admin: lawyers", func(s sample, _ int) (string, string) { return api + "/admin/lawyers", s.admin }, adminBudget, "page_size"},
		{"admin: bookings", func(s sample, _ int) (string, string) { return api + "/admin/bookings", s.admin }, adminBudget, "page_size"},
		{"admin: bookings by status", func(s sample, _ int) (string, string) { return api + "/admin/bookings?status=NO_SHOW", s.admin }, adminBudget, "page_size"},
		{"admin: booking reference", func(s sample, i int) (string, string) {
			return api + fmt.Sprintf("/admin/bookings?q=LA-BK-P%08X", 1000+i), s.admin
		}, adminBudget, "page_size"},
		{"admin: payments", func(s sample, _ int) (string, string) { return api + "/admin/payments", s.admin }, adminBudget, "page_size"},
		{"admin: refunds", func(s sample, _ int) (string, string) { return api + "/admin/refunds", s.admin }, adminBudget, "page_size"},
		{"admin: reviews", func(s sample, _ int) (string, string) { return api + "/admin/reviews", s.admin }, adminBudget, "page_size"},
		{"admin: audit log", func(s sample, _ int) (string, string) { return api + "/admin/audit-logs", s.admin }, adminBudget, "page_size"},
		{"admin: audit log by action", func(s sample, _ int) (string, string) {
			return api + "/admin/audit-logs?action=booking.accepted", s.admin
		}, adminBudget, "page_size"},
		{"admin: support queue", func(s sample, _ int) (string, string) { return api + "/admin/support/tickets", s.admin }, adminBudget, "page_size"},
		{"admin: disputes", func(s sample, _ int) (string, string) { return api + "/admin/disputes", s.admin }, adminBudget, "page_size"},
		{"admin: verifications", func(s sample, _ int) (string, string) { return api + "/admin/verifications", s.admin }, adminBudget, "page_size"},
		{"admin: payouts", func(s sample, _ int) (string, string) { return api + "/admin/payouts", s.admin }, adminBudget, "page_size"},
	}
}

func withParam(path, name, value string) string {
	sep := "?"
	if strings.Contains(path, "?") {
		sep = "&"
	}
	return path + sep + name + "=" + value
}

// TestEndpointLatency times every endpoint, reports p50/p95/max, SQL
// statements per request and response size, and fails when a p95 exceeds
// its budget or a request fails.
func TestEndpointLatency(t *testing.T) {
	e := setup(t)
	const runs = 30
	var report strings.Builder
	fmt.Fprintf(&report, "\n%-32s %9s %9s %9s %8s %9s\n", "endpoint", "p50", "p95", "max", "queries", "bytes")
	for _, ep := range endpoints() {
		path, tok := ep.path(e.sample, 0)
		if r := e.get(path, tok); r.status != 200 { // warm-up, and a sanity check
			t.Errorf("%s: status %d (%s)", ep.name, r.status, path)
			continue
		}
		var times []time.Duration
		var queries int64
		var bytes int
		for i := range runs {
			path, tok := ep.path(e.sample, i)
			r := e.get(path, tok)
			if r.status != 200 {
				t.Errorf("%s: status %d", ep.name, r.status)
			}
			times = append(times, r.elapsed)
			queries += r.queries
			bytes = r.bytes
		}
		slices.Sort(times)
		p50, p95, maxT := times[runs/2], times[runs*95/100], times[runs-1]
		fmt.Fprintf(&report, "%-32s %9s %9s %9s %8.1f %9d\n", ep.name, fmtDur(p50), fmtDur(p95), fmtDur(maxT),
			float64(queries)/runs, bytes)
		if p95 > ep.budget {
			t.Errorf("%s: p95 %s over budget %s", ep.name, fmtDur(p95), ep.budget)
		}
	}
	t.Log(report.String())
}

// TestNoNPlusOne checks that a list costs the same number of statements
// whatever its page size: per-row lookups would grow with it.
func TestNoNPlusOne(t *testing.T) {
	e := setup(t)
	for _, ep := range endpoints() {
		if ep.page == "" {
			continue
		}
		path, tok := ep.path(e.sample, 1)
		small := e.get(withParam(path, ep.page, "5"), tok)
		large := e.get(withParam(path, ep.page, "50"), tok)
		if small.status != 200 || large.status != 200 {
			t.Errorf("%s: status %d / %d", ep.name, small.status, large.status)
			continue
		}
		if large.queries > small.queries {
			t.Errorf("%s: %d statements for 5 rows, %d for 50 (per-row queries)", ep.name, small.queries, large.queries)
		} else {
			t.Logf("%-32s %d statements for 5 or 50 rows", ep.name, large.queries)
		}
	}
}
