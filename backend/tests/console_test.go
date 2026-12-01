//go:build integration

package tests

import (
	"context"
	"net/http"
	"strings"
	"testing"

	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/internal/admin"
)

type consolePage struct {
	Items    []map[string]any `json:"items"`
	Page     int              `json:"page"`
	PageSize int              `json:"page_size"`
	Total    int              `json:"total"`
}

func (e *authEnv) consoleList(token, path string) consolePage {
	e.t.Helper()
	r := e.call(http.MethodGet, "/api/v1"+path, token, nil)
	expectStatus(e.t, r, http.StatusOK, "")
	var p consolePage
	r.decode(e.t, &p)
	return p
}

// Every console endpoint needs its permission. The role checks in the
// console's pages are only cosmetic; these are the real ones.
func TestConsoleEndpointsNeedTheirPermission(t *testing.T) {
	e := newAuthEnv(t, nil)
	p := e.parties()
	super, _ := e.staffToken("SUPER_ADMIN")
	admin, _ := e.staffToken("ADMIN")
	support, _ := e.staffToken("SUPPORT")

	reads := map[string][]string{ // path -> roles allowed (SUPER_ADMIN always)
		"/admin/dashboard":                {"ADMIN", "SUPPORT"},
		"/admin/users":                    {"ADMIN", "SUPPORT"},
		"/admin/lawyers":                  {"ADMIN", "SUPPORT"},
		"/admin/bookings":                 {"ADMIN", "SUPPORT"},
		"/admin/payments":                 {"ADMIN", "SUPPORT"},
		"/admin/refunds":                  {"ADMIN", "SUPPORT"},
		"/admin/documents":                {"ADMIN"},
		"/admin/notifications/deliveries": {"ADMIN"},
		"/admin/support/tickets":          {"ADMIN", "SUPPORT"},
		"/admin/reports/summary":          {"ADMIN"},
		"/admin/settings":                 {"ADMIN"},
		"/admin/audit-logs":               {"ADMIN"},
		"/admin/staff":                    {},
	}
	tokens := map[string]string{"ADMIN": admin, "SUPPORT": support}
	for path, allowed := range reads {
		expectStatus(t, e.call(http.MethodGet, "/api/v1"+path, "", nil), http.StatusUnauthorized, "")
		for _, tok := range []string{p.clientTok, p.lawyerTok} {
			expectStatus(t, e.call(http.MethodGet, "/api/v1"+path, tok, nil), http.StatusForbidden, "FORBIDDEN")
		}
		expectStatus(t, e.call(http.MethodGet, "/api/v1"+path, super, nil), http.StatusOK, "")
		for role, tok := range tokens {
			want := http.StatusForbidden
			for _, a := range allowed {
				if a == role {
					want = http.StatusOK
				}
			}
			if r := e.call(http.MethodGet, "/api/v1"+path, tok, nil); r.Status != want {
				t.Errorf("%s as %s: %d, want %d", path, role, r.Status, want)
			}
		}
	}
	// Writes.
	expectStatus(t, e.call(http.MethodPost, "/api/v1/admin/users/"+p.clientID.String()+"/suspend", support, map[string]any{"reason": "Testing permissions"}),
		http.StatusForbidden, "FORBIDDEN")
	expectStatus(t, e.call(http.MethodPut, "/api/v1/admin/settings/pricing.commission_rate_bps", admin, map[string]any{"value": 1500, "version": 1}),
		http.StatusForbidden, "FORBIDDEN")
}

func TestConsoleListsSearchFilterSortAndPage(t *testing.T) {
	e := newAuthEnv(t, nil)
	p := e.parties()
	super, _ := e.staffToken("SUPER_ADMIN")
	b := e.paidBooking(p, 9)

	// Users: search finds the client; staff accounts are not listed.
	page := e.consoleList(super, "/admin/users?q=&type=CLIENT&page_size=2&sort=-created")
	if page.PageSize != 2 || len(page.Items) > 2 || page.Total < 1 {
		t.Fatalf("users page: %+v", page)
	}
	var phone string
	if err := requireDB(t).QueryRow(context.Background(), `SELECT phone_e164 FROM users WHERE id = $1`, p.clientID).Scan(&phone); err != nil {
		t.Fatal(err)
	}
	found := e.consoleList(super, "/admin/users?q="+strings.TrimPrefix(phone, "+"))
	if found.Total != 1 || found.Items[0]["id"] != p.clientID.String() {
		t.Fatalf("search: %+v", found)
	}
	if staff := e.consoleList(super, "/admin/users?q=Staff%20Member"); staff.Total != 0 {
		t.Fatalf("staff listed with users: %+v", staff)
	}
	for _, bad := range []string{"?sort=password_hash", "?page=0", "?page_size=1000", "?type=STAFF", "?status=HAPPY"} {
		expectStatus(t, e.call(http.MethodGet, "/api/v1/admin/users"+bad, super, nil), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	}
	if p2 := e.consoleList(super, "/admin/users?page=2&page_size=1"); p2.Page != 2 || len(p2.Items) != 1 {
		t.Fatalf("page 2: %+v", p2)
	}

	// Bookings: by reference, with names; detail with history.
	bk := e.booking(p.clientTok, b.ID)
	var ref string
	if err := requireDB(t).QueryRow(context.Background(), `SELECT reference FROM bookings WHERE id = $1`, bk.ID).Scan(&ref); err != nil {
		t.Fatal(err)
	}
	bookings := e.consoleList(super, "/admin/bookings?q="+ref+"&status=CONFIRMED")
	if bookings.Total != 1 || bookings.Items[0]["lawyer_name"] == "" || bookings.Items[0]["client_name"] == "" {
		t.Fatalf("bookings: %+v", bookings)
	}
	r := e.call(http.MethodGet, "/api/v1/admin/bookings/"+b.ID.String(), super, nil)
	expectStatus(t, r, http.StatusOK, "")
	if !strings.Contains(r.Raw, `"history"`) || !strings.Contains(r.Raw, "CONFIRMED") {
		t.Fatalf("booking detail: %s", r.Raw)
	}
	expectStatus(t, e.call(http.MethodGet, "/api/v1/admin/bookings?from=2026-13-01", super, nil), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	expectStatus(t, e.call(http.MethodGet, "/api/v1/admin/bookings/"+uuid.NewString(), super, nil), http.StatusNotFound, "NOT_FOUND")

	// Lawyers by name; detail with verification attempts.
	lawyers := e.consoleList(super, "/admin/lawyers?q=Engine%20Advocate&sort=name")
	if lawyers.Total < 1 {
		t.Fatalf("lawyers: %+v", lawyers)
	}
	expectStatus(t, e.call(http.MethodGet, "/api/v1/admin/lawyers/"+p.lawyer.ID.String(), super, nil), http.StatusOK, "")

	// The audit log finds what happened.
	logs := e.consoleList(super, "/admin/audit-logs?action=booking.&resource_id="+b.ID.String())
	if logs.Total < 1 {
		t.Fatalf("audit: %+v", logs)
	}
	expectStatus(t, e.call(http.MethodGet, "/api/v1/admin/audit-logs?action=%25", super, nil), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	expectStatus(t, e.call(http.MethodGet, "/api/v1/admin/audit-logs?from=2020-01-01&to=2026-01-01", super, nil), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
}

func TestSuspendingAUser(t *testing.T) {
	e := newAuthEnv(t, nil)
	p := e.parties()
	super, _ := e.staffToken("SUPER_ADMIN")
	path := "/api/v1/admin/users/" + p.clientID.String()

	expectStatus(t, e.call(http.MethodPost, path+"/suspend", super, map[string]any{"reason": "short"}), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	expectStatus(t, e.call(http.MethodPost, path+"/reinstate", super, map[string]any{"reason": "Mistaken suspension"}), http.StatusConflict, "")
	expectStatus(t, e.call(http.MethodPost, path+"/suspend", super, map[string]any{"reason": "Abusive messages to a lawyer"}), http.StatusOK, "")
	// Signed out at once.
	expectStatus(t, e.call(http.MethodGet, "/api/v1/me", p.clientTok, nil), http.StatusUnauthorized, "")
	expectStatus(t, e.call(http.MethodPost, path+"/reinstate", super, map[string]any{"reason": "Appeal accepted after review"}), http.StatusOK, "")
	// Staff accounts are not managed here.
	_, staffID := e.staffToken("SUPPORT")
	expectStatus(t, e.call(http.MethodPost, "/api/v1/admin/users/"+staffID.String()+"/suspend", super, map[string]any{"reason": "Not through this page"}),
		http.StatusNotFound, "NOT_FOUND")
}

func TestDashboardAndReports(t *testing.T) {
	e := newAuthEnv(t, nil)
	p := e.parties()
	super, _ := e.staffToken("SUPER_ADMIN")
	before := struct {
		TotalUsers         int   `json:"total_users"`
		CompletedBookings  int   `json:"completed_bookings"`
		OpenSupportTickets int   `json:"open_support_tickets"`
		RevenueAllTime     int64 `json:"revenue_all_time"`
	}{}
	// The dashboard is cached for a minute (shared by all staff); start fresh.
	_ = e.rdb.Del(context.Background(), admin.DashboardCacheKey).Err()
	r := e.call(http.MethodGet, "/api/v1/admin/dashboard", super, nil)
	expectStatus(t, r, http.StatusOK, "")
	r.decode(t, &before)

	// One more user, an open ticket, and a completed booking.
	e.newClient()
	mustExec(t, requireDB(t), `INSERT INTO support_tickets (reference, requester_id, category, subject) VALUES ($1, $2, 'BOOKING', 'Cannot join the call')`,
		"LA-ST-"+strings.ToUpper(randomCode(8)), p.clientID)
	b := e.paidBooking(p, 9)
	expectStatus(t, e.action(p.lawyerTok, b.ID, "accept", nil), http.StatusOK, "")
	p.bookingClock.Set(b.StartAt)
	expectStatus(t, e.action(p.lawyerTok, b.ID, "start", nil), http.StatusOK, "")
	expectStatus(t, e.action(p.lawyerTok, b.ID, "complete", nil), http.StatusOK, "")

	// Within the minute the cached figures are served, generated_at and all.
	cached := e.call(http.MethodGet, "/api/v1/admin/dashboard", super, nil)
	if !strings.Contains(r.Raw, `"generated_at"`) || cached.Raw != r.Raw {
		t.Fatalf("not served from the cache: %s / %s", r.Raw, cached.Raw)
	}
	_ = e.rdb.Del(context.Background(), admin.DashboardCacheKey).Err()
	after := before
	r = e.call(http.MethodGet, "/api/v1/admin/dashboard", super, nil)
	r.decode(t, &after)
	if after.TotalUsers < before.TotalUsers+1 || after.CompletedBookings < before.CompletedBookings+1 || after.OpenSupportTickets < before.OpenSupportTickets+1 {
		t.Fatalf("before %+v after %+v", before, after)
	}
	for _, key := range []string{"pending_verifications", "todays_bookings", "revenue_30_days", "refunds_30_days"} {
		if !strings.Contains(r.Raw, `"`+key+`"`) {
			t.Fatalf("missing %s: %s", key, r.Raw)
		}
	}

	r = e.call(http.MethodGet, "/api/v1/admin/reports/summary", super, nil)
	expectStatus(t, r, http.StatusOK, "")
	if !strings.Contains(r.Raw, `"bookings_by_status"`) || !strings.Contains(r.Raw, `"COMPLETED"`) {
		t.Fatalf("report: %s", r.Raw)
	}
	expectStatus(t, e.call(http.MethodGet, "/api/v1/admin/reports/summary?from=2026-05-01&to=2026-01-01", super, nil),
		http.StatusUnprocessableEntity, "VALIDATION_FAILED")
}

func TestSupportTickets(t *testing.T) {
	e := newAuthEnv(t, nil)
	p := e.parties()
	support, _ := e.staffToken("SUPPORT")
	viewer, _ := e.staffToken("ADMIN")
	id := uuid.New()
	mustExec(t, requireDB(t), `INSERT INTO support_tickets (id, reference, requester_id, category, subject, priority) VALUES ($1, $2, $3, 'PAYMENT', 'Charged twice', 'HIGH')`,
		id, "LA-ST-"+strings.ToUpper(randomCode(8)), p.clientID)
	path := "/api/v1/admin/support/tickets/" + id.String()

	list := e.consoleList(support, "/admin/support/tickets?status=ALL_OPEN&priority=HIGH&q=Charged&sort=priority")
	if list.Total < 1 {
		t.Fatalf("queue: %+v", list)
	}
	expectStatus(t, e.call(http.MethodPost, path+"/messages", support, map[string]any{"body": "Checking with payments.", "internal": true}), http.StatusCreated, "")
	r := e.call(http.MethodPost, path+"/messages", support, map[string]any{"body": "We have refunded the second charge."})
	expectStatus(t, r, http.StatusCreated, "")
	if !strings.Contains(r.Raw, `"internal":true`) || !strings.Contains(r.Raw, "refunded the second charge") {
		t.Fatalf("thread: %s", r.Raw)
	}
	expectStatus(t, e.call(http.MethodPost, path+"/status", support, map[string]any{"status": "WHATEVER"}), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	expectStatus(t, e.call(http.MethodPost, path+"/status", support, map[string]any{"status": "RESOLVED"}), http.StatusOK, "")
	expectStatus(t, e.call(http.MethodPost, path+"/status", support, map[string]any{"status": "CLOSED"}), http.StatusOK, "")
	expectStatus(t, e.call(http.MethodPost, path+"/messages", support, map[string]any{"body": "One more thing"}), http.StatusConflict, "TICKET_CLOSED")

	// The text is not copied into the audit log.
	logs := e.consoleList(viewer, "/admin/audit-logs?resource_id="+id.String())
	if logs.Total < 3 {
		t.Fatalf("audit: %+v", logs)
	}
	raw := e.call(http.MethodGet, "/api/v1/admin/audit-logs?resource_id="+id.String(), viewer, nil).Raw
	if strings.Contains(raw, "refunded the second charge") {
		t.Fatal("audit holds the reply text")
	}
}

func TestSettings(t *testing.T) {
	e := newAuthEnv(t, nil)
	super, _ := e.staffToken("SUPER_ADMIN")
	r := e.call(http.MethodGet, "/api/v1/admin/settings", super, nil)
	expectStatus(t, r, http.StatusOK, "")
	var out struct {
		Items []struct {
			Key      string `json:"key"`
			Version  int    `json:"version"`
			Editable bool   `json:"editable"`
		} `json:"items"`
	}
	r.decode(t, &out)
	version := 0
	for _, s := range out.Items {
		if s.Key == "pricing.client_fee_rate_bps" {
			version = s.Version
		}
	}
	if version == 0 {
		t.Fatalf("settings: %s", r.Raw)
	}
	path := "/api/v1/admin/settings/pricing.client_fee_rate_bps"
	expectStatus(t, e.call(http.MethodPut, path, super, map[string]any{"value": 99999, "version": version}), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	expectStatus(t, e.call(http.MethodPut, path, super, map[string]any{"value": "0", "version": version}), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	expectStatus(t, e.call(http.MethodPut, path, super, map[string]any{"value": 0, "version": version + 7}), http.StatusConflict, "SETTING_CHANGED")
	expectStatus(t, e.call(http.MethodPut, path, super, map[string]any{"value": 0, "version": version}), http.StatusOK, "")
	expectStatus(t, e.call(http.MethodPut, path, super, map[string]any{"value": 0, "version": version}), http.StatusConflict, "SETTING_CHANGED")
	expectStatus(t, e.call(http.MethodPut, "/api/v1/admin/settings/no.such_setting", super, map[string]any{"value": 1, "version": 1}), http.StatusNotFound, "NOT_FOUND")
}

func TestDocumentsListShowsNoFileNames(t *testing.T) {
	e := newAuthEnv(t, nil)
	p := e.parties()
	super, _ := e.staffToken("SUPER_ADMIN")
	b := e.paidBooking(p, 9)
	mustExec(t, requireDB(t), `INSERT INTO documents (owner_id, context, booking_id, object_key, original_filename, mime_type, size_bytes, status)
		VALUES ($1, 'BOOKING', $2, $3, 'divorce-petition-draft.pdf', 'application/pdf', 1000, 'AVAILABLE')`,
		p.clientID, b.ID, "bookings/"+strings.ToLower(randomCode(12))+"/file")
	r := e.call(http.MethodGet, "/api/v1/admin/documents?booking_id="+b.ID.String(), super, nil)
	expectStatus(t, r, http.StatusOK, "")
	if !strings.Contains(r.Raw, "application/pdf") || strings.Contains(r.Raw, "divorce") || strings.Contains(r.Raw, "bookings/") {
		t.Fatalf("documents: %s", r.Raw)
	}
}
