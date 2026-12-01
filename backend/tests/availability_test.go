//go:build integration

package tests

import (
	"bytes"
	"context"
	"crypto/rand"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"slices"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/internal/auth"
)

// ---------------------------------------------------------------------------
// helpers
// ---------------------------------------------------------------------------

// tokenFor gives a fixture user (created in SQL) its role and a session, and
// returns an access token.
func (e *authEnv) tokenFor(userID uuid.UUID, role string) string {
	e.t.Helper()
	db := requireDB(e.t)
	mustExec(e.t, db, `INSERT INTO user_roles (user_id, role_id) SELECT $1, id FROM roles WHERE code = $2 ON CONFLICT DO NOTHING`, userID, role)
	family := uuid.New()
	hash := make([]byte, 32)
	_, _ = rand.Read(hash)
	mustExec(e.t, db, `INSERT INTO refresh_tokens (user_id, family_id, token_hash, expires_at) VALUES ($1, $2, $3, now() + interval '1 day')`,
		userID, family, hash)
	ts := auth.NewTokenService(e.key, "k1", "legaladvisory-api", "legaladvisory", 15*time.Minute, nil)
	tok, _, err := ts.IssueAccess(userID, family)
	if err != nil {
		e.t.Fatal(err)
	}
	return tok
}

func (e *authEnv) newClient() (uuid.UUID, string) {
	e.t.Helper()
	id := newUser(e.t, requireDB(e.t), "CLIENT")
	return id, e.tokenFor(id, "CLIENT")
}

type slotDay struct {
	Date  string `json:"date"`
	Slots []struct {
		Start time.Time `json:"start_at"`
		End   time.Time `json:"end_at"`
	} `json:"slots"`
}

func istLoc() *time.Location { l, _ := time.LoadLocation("Asia/Kolkata"); return l }

// daysAhead is local midnight in India n days from today.
func daysAhead(n int) time.Time {
	now := time.Now().In(istLoc())
	return time.Date(now.Year(), now.Month(), now.Day()+n, 0, 0, 0, 0, istLoc())
}

// localTimes lists slot start times (HH:MM, IST) of one day's preview.
func (e *authEnv) localTimes(token string, day time.Time, extra string) []string {
	e.t.Helper()
	r := e.call(http.MethodGet, "/api/v1/lawyer/availability/slots?days=1&from="+day.Format("2006-01-02")+extra, token, nil)
	expectStatus(e.t, r, http.StatusOK, "")
	var out struct {
		Days []slotDay `json:"days"`
	}
	r.decode(e.t, &out)
	times := []string{}
	for _, d := range out.Days {
		for _, s := range d.Slots {
			times = append(times, s.Start.In(istLoc()).Format("15:04"))
		}
	}
	return times
}

func isoWeekday(t time.Time) int {
	d := int(t.Weekday())
	if d == 0 {
		return 7
	}
	return d
}

// ---------------------------------------------------------------------------
// Weekly hours and settings
// ---------------------------------------------------------------------------

func TestAvailabilityWeeklyHoursAndSettings(t *testing.T) {
	e := newAuthEnv(t, nil)
	db := requireDB(t)
	l := makeLawyer(t, db, lawyerSpec{Name: "Hours Advocate", City: uniqueCity(), NoRules: true})
	tk := e.tokenFor(l.UserID, "LAWYER")
	day := daysAhead(3)
	wd := isoWeekday(day)

	// Several ranges on one day.
	var ids []uuid.UUID
	for _, rg := range [][2]string{{"09:00", "10:00"}, {"14:00", "15:00"}} {
		r := e.call(http.MethodPost, "/api/v1/lawyer/availability/rules", tk, map[string]any{"weekday": wd, "start": rg[0], "end": rg[1]})
		expectStatus(t, r, http.StatusCreated, "")
		var v struct {
			ID uuid.UUID `json:"id"`
		}
		r.decode(t, &v)
		ids = append(ids, v.ID)
	}
	expectStatus(t, e.call(http.MethodPost, "/api/v1/lawyer/availability/rules", tk, map[string]any{"weekday": wd, "start": "09:30", "end": "11:00"}),
		http.StatusConflict, "OVERLAPPING_HOURS")
	for _, bad := range []map[string]any{
		{"weekday": 8, "start": "09:00", "end": "10:00"}, {"weekday": wd, "start": "09:10", "end": "10:00"},
		{"weekday": wd, "start": "11:00", "end": "10:00"}, {"weekday": wd, "start": "9am", "end": "10:00"},
	} {
		if r := e.call(http.MethodPost, "/api/v1/lawyer/availability/rules", tk, bad); r.Status != http.StatusUnprocessableEntity {
			t.Fatalf("rule %v = %d", bad, r.Status)
		}
	}
	if got := e.localTimes(tk, day, ""); !slices.Equal(got, []string{"09:00", "09:15", "09:30", "14:00", "14:15", "14:30"}) {
		t.Fatalf("slots = %v", got)
	}

	// Update and delete; other lawyers cannot touch these rules.
	other := e.tokenFor(makeLawyer(t, db, lawyerSpec{Name: "Other Hours", City: uniqueCity()}).UserID, "LAWYER")
	rp := "/api/v1/lawyer/availability/rules/" + ids[1].String()
	expectStatus(t, e.call(http.MethodPatch, rp, other, map[string]any{"end": "16:00"}), http.StatusNotFound, "NOT_FOUND")
	expectStatus(t, e.call(http.MethodDelete, rp, other, nil), http.StatusNotFound, "NOT_FOUND")
	expectStatus(t, e.call(http.MethodPatch, rp, tk, map[string]any{"end": "15:30"}), http.StatusOK, "")
	expectStatus(t, e.call(http.MethodPatch, rp, tk, map[string]any{"start": "09:30"}), http.StatusConflict, "OVERLAPPING_HOURS")
	if got := e.localTimes(tk, day, "&duration_minutes=60"); !slices.Equal(got, []string{"09:00", "14:00", "14:15", "14:30"}) {
		t.Fatalf("after update = %v", got)
	}
	expectStatus(t, e.call(http.MethodDelete, "/api/v1/lawyer/availability/rules/"+ids[0].String(), tk, nil), http.StatusOK, "")
	if got := e.localTimes(tk, day, "&duration_minutes=60"); !slices.Equal(got, []string{"14:00", "14:15", "14:30"}) {
		t.Fatalf("after delete = %v", got)
	}

	// Settings: slot interval, buffer, time zone, holidays.
	settings := map[string]any{"timezone": "Asia/Kolkata", "min_notice_minutes": 0, "booking_horizon_days": 60,
		"buffer_minutes": 0, "slot_interval_minutes": 30, "observe_public_holidays": false}
	expectStatus(t, e.call(http.MethodPut, "/api/v1/lawyer/availability/settings", tk, settings), http.StatusOK, "")
	if got := e.localTimes(tk, day, "&duration_minutes=30"); !slices.Equal(got, []string{"14:00", "14:30", "15:00"}) {
		t.Fatalf("30 min interval = %v", got)
	}
	for k, v := range map[string]any{"timezone": "Mars/Base", "slot_interval_minutes": 20, "buffer_minutes": 500, "booking_horizon_days": 0} {
		bad := map[string]any{}
		for kk, vv := range settings {
			bad[kk] = vv
		}
		bad[k] = v
		expectStatus(t, e.call(http.MethodPut, "/api/v1/lawyer/availability/settings", tk, bad), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	}
	r := e.call(http.MethodGet, "/api/v1/lawyer/availability", tk, nil)
	expectStatus(t, r, http.StatusOK, "")
	if !strings.Contains(r.Raw, `"slot_interval_minutes":30`) || !strings.Contains(r.Raw, `"start":"14:00","end":"15:30"`) {
		t.Fatalf("availability view = %s", r.Raw)
	}
	if n := auditCount(t, "lawyer.availability.rule_created", l.ID); n != 2 {
		t.Fatalf("rule audit rows = %d", n)
	}
	// Clients cannot use lawyer endpoints.
	_, client := e.newClient()
	expectStatus(t, e.call(http.MethodGet, "/api/v1/lawyer/availability", client, nil), http.StatusForbidden, "FORBIDDEN")
}

// ---------------------------------------------------------------------------
// Custom dates, blocked dates, blocked slots, holidays
// ---------------------------------------------------------------------------

func TestAvailabilityDatesBlocksAndHolidays(t *testing.T) {
	e := newAuthEnv(t, nil)
	db := requireDB(t)
	l := makeLawyer(t, db, lawyerSpec{Name: "Dates Advocate", City: uniqueCity(), State: "IN-KA"}) // every day 09:00-18:00
	tk := e.tokenFor(l.UserID, "LAWYER")
	day := daysAhead(4)
	date := day.Format("2006-01-02")
	all := e.localTimes(tk, day, "&duration_minutes=60")
	if len(all) != 33 { // 09:00 … 17:00 every 15 minutes
		t.Fatalf("weekly slots = %d", len(all))
	}

	// Custom hours replace the weekly hours for that date only.
	dp := "/api/v1/lawyer/availability/dates/" + date
	expectStatus(t, e.call(http.MethodPut, dp, tk, map[string]any{"hours": []map[string]string{{"start": "07:00", "end": "08:00"}, {"start": "20:00", "end": "21:00"}},
		"reason": "Early and late only"}), http.StatusOK, "")
	if got := e.localTimes(tk, day, "&duration_minutes=60"); !slices.Equal(got, []string{"07:00", "20:00"}) {
		t.Fatalf("custom hours = %v", got)
	}
	if got := e.localTimes(tk, day.AddDate(0, 0, 1), "&duration_minutes=60"); len(got) != 33 {
		t.Fatalf("next day must keep weekly hours: %d", len(got))
	}
	// Block the date, then unblock it.
	expectStatus(t, e.call(http.MethodPost, dp+"/block", tk, map[string]any{"reason": "Court hearing out of town"}), http.StatusOK, "")
	if got := e.localTimes(tk, day, ""); len(got) != 0 {
		t.Fatalf("blocked date has slots: %v", got)
	}
	r := e.call(http.MethodGet, "/api/v1/lawyer/availability/dates?from="+date+"&to="+date, tk, nil)
	if !strings.Contains(r.Raw, `"kind":"BLOCKED"`) {
		t.Fatalf("dates = %s", r.Raw)
	}
	expectStatus(t, e.call(http.MethodDelete, dp, tk, nil), http.StatusOK, "")
	expectStatus(t, e.call(http.MethodDelete, dp, tk, nil), http.StatusNotFound, "NOT_FOUND")
	if got := e.localTimes(tk, day, "&duration_minutes=60"); len(got) != 33 {
		t.Fatalf("unblocked date = %d slots", len(got))
	}
	for _, bad := range []string{daysAhead(-1).Format("2006-01-02"), "2099-01-01", "tomorrow"} {
		expectStatus(t, e.call(http.MethodPost, "/api/v1/lawyer/availability/dates/"+bad+"/block", tk, nil), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	}
	expectStatus(t, e.call(http.MethodPut, dp, tk, map[string]any{"hours": []map[string]string{{"start": "10:00", "end": "12:00"}, {"start": "11:00", "end": "13:00"}}}),
		http.StatusUnprocessableEntity, "VALIDATION_FAILED")

	// Block a slot (local form), then the same period again, then remove it.
	r = e.call(http.MethodPost, "/api/v1/lawyer/availability/blocks", tk, map[string]any{"date": date, "start": "09:00", "end": "13:00", "reason": "Client meeting"})
	expectStatus(t, r, http.StatusCreated, "")
	var block struct {
		ID uuid.UUID `json:"id"`
	}
	r.decode(t, &block)
	if got := e.localTimes(tk, day, "&duration_minutes=60"); got[0] != "13:00" || len(got) != 17 {
		t.Fatalf("after block = %v", got)
	}
	expectStatus(t, e.call(http.MethodPost, "/api/v1/lawyer/availability/blocks", tk, map[string]any{
		"start_at": day.Add(12 * time.Hour), "end_at": day.Add(14 * time.Hour)}), http.StatusConflict, "BLOCK_OVERLAPS")
	for _, bad := range []map[string]any{
		{"start_at": day.Add(14 * time.Hour), "end_at": day.Add(13 * time.Hour)},
		{"start_at": day, "end_at": day.Add(40 * 24 * time.Hour)},
		{"start_at": daysAhead(-3), "end_at": daysAhead(-2)},
		{"date": date, "start": "09:00"},
		{"date": date, "start": "09:00", "end": "10:00", "start_at": day},
	} {
		if r := e.call(http.MethodPost, "/api/v1/lawyer/availability/blocks", tk, bad); r.Status != http.StatusUnprocessableEntity {
			t.Fatalf("block %v = %d: %s", bad, r.Status, r.Raw)
		}
	}
	other := e.tokenFor(makeLawyer(t, db, lawyerSpec{Name: "Other Dates", City: uniqueCity()}).UserID, "LAWYER")
	expectStatus(t, e.call(http.MethodDelete, "/api/v1/lawyer/availability/blocks/"+block.ID.String(), other, nil), http.StatusNotFound, "NOT_FOUND")
	expectStatus(t, e.call(http.MethodDelete, "/api/v1/lawyer/availability/blocks/"+block.ID.String(), tk, nil), http.StatusOK, "")

	// Time with a booking cannot be blocked or cut out by custom hours.
	clientID, _ := e.newClient()
	newBooking(t, db, bookingInput{clientID: clientID, lawyerID: l.ID, serviceID: l.Services[0], start: day.Add(10 * time.Hour)})
	expectStatus(t, e.call(http.MethodPost, dp+"/block", tk, nil), http.StatusConflict, "BOOKINGS_IN_PERIOD")
	expectStatus(t, e.call(http.MethodPost, "/api/v1/lawyer/availability/blocks", tk, map[string]any{"date": date, "start": "10:15", "end": "11:00"}),
		http.StatusConflict, "BOOKINGS_IN_PERIOD")
	expectStatus(t, e.call(http.MethodPut, dp, tk, map[string]any{"hours": []map[string]string{{"start": "14:00", "end": "18:00"}}}),
		http.StatusConflict, "BOOKINGS_IN_PERIOD")
	expectStatus(t, e.call(http.MethodPut, dp, tk, map[string]any{"hours": []map[string]string{{"start": "10:00", "end": "12:00"}}}),
		http.StatusOK, "")
	expectStatus(t, e.call(http.MethodPost, "/api/v1/lawyer/availability/blocks", tk, map[string]any{"date": date, "start": "11:00", "end": "12:00"}),
		http.StatusCreated, "")

	// Holidays: admins manage them; lawyers who observe them are unavailable.
	admin, _ := e.staffToken("ADMIN")
	support, _ := e.staffToken("SUPPORT")
	hday := daysAhead(6)
	holiday := map[string]any{"date": hday.Format("2006-01-02"), "name": "Test Rajyotsava " + randomCode(4), "state_code": "IN-KA"}
	expectStatus(t, e.call(http.MethodPost, "/api/v1/admin/holidays", support, holiday), http.StatusForbidden, "FORBIDDEN")
	expectStatus(t, e.call(http.MethodPost, "/api/v1/admin/holidays", tk, holiday), http.StatusForbidden, "FORBIDDEN")
	r = e.call(http.MethodPost, "/api/v1/admin/holidays", admin, holiday)
	expectStatus(t, r, http.StatusCreated, "")
	var h struct {
		ID uuid.UUID `json:"id"`
	}
	r.decode(t, &h)
	t.Cleanup(func() { mustExec(t, db, `DELETE FROM public_holidays WHERE id = $1`, h.ID) })
	expectStatus(t, e.call(http.MethodPost, "/api/v1/admin/holidays", admin, holiday), http.StatusConflict, "HOLIDAY_EXISTS")
	expectStatus(t, e.call(http.MethodPost, "/api/v1/admin/holidays", admin, map[string]any{"date": "2026-13-01", "name": "x"}),
		http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	if r := e.call(http.MethodGet, fmt.Sprintf("/api/v1/holidays?year=%d&state=IN-KA", hday.Year()), "", nil); !strings.Contains(r.Raw, h.ID.String()) {
		t.Fatalf("public holidays = %s", r.Raw)
	}
	if r := e.call(http.MethodGet, fmt.Sprintf("/api/v1/holidays?year=%d&state=IN-DL", hday.Year()), "", nil); strings.Contains(r.Raw, h.ID.String()) {
		t.Fatal("a Karnataka holiday is listed for Delhi")
	}
	if got := e.localTimes(tk, hday, ""); len(got) == 0 {
		t.Fatal("holiday applied to a lawyer who does not observe holidays")
	}
	expectStatus(t, e.call(http.MethodPut, "/api/v1/lawyer/availability/settings", tk, map[string]any{"timezone": "Asia/Kolkata",
		"min_notice_minutes": 0, "booking_horizon_days": 30, "buffer_minutes": 0, "slot_interval_minutes": 15, "observe_public_holidays": true}),
		http.StatusOK, "")
	if got := e.localTimes(tk, hday, ""); len(got) != 0 {
		t.Fatalf("observed holiday has slots: %v", got)
	}
	r = e.call(http.MethodGet, "/api/v1/lawyer/availability", tk, nil)
	if !strings.Contains(r.Raw, holiday["name"].(string)) {
		t.Fatalf("observed holidays missing from the view: %s", r.Raw)
	}
	// Public slots follow the same rules.
	r = e.call(http.MethodGet, "/api/v1/lawyers/"+l.ID.String()+"/availability?days=1&from="+hday.Format("2006-01-02"), "", nil)
	if strings.Contains(r.Raw, "start_at") {
		t.Fatalf("public slots on an observed holiday: %s", r.Raw)
	}
	expectStatus(t, e.call(http.MethodDelete, "/api/v1/admin/holidays/"+h.ID.String(), admin, nil), http.StatusOK, "")
	if got := e.localTimes(tk, hday, ""); len(got) == 0 {
		t.Fatal("deleted holiday still applied")
	}
	for _, a := range []string{"lawyer.availability.date_custom_hours", "lawyer.availability.date_blocked", "lawyer.availability.date_cleared",
		"lawyer.availability.slot_blocked", "lawyer.availability.slot_unblocked"} {
		if auditCount(t, a, l.ID) == 0 {
			t.Errorf("no %s audit row", a)
		}
	}
}

// ---------------------------------------------------------------------------
// Booking a slot
// ---------------------------------------------------------------------------

type bookingDoc struct {
	ID            uuid.UUID  `json:"id"`
	Reference     string     `json:"reference"`
	Status        string     `json:"status"`
	StartAt       time.Time  `json:"start_at"`
	EndAt         time.Time  `json:"end_at"`
	HoldExpiresAt *time.Time `json:"hold_expires_at"`
	Price         struct {
		ConsultationFee int64 `json:"consultation_fee"`
		Total           int64 `json:"total"`
	} `json:"price"`
}

func bookBody(service uuid.UUID, start time.Time) map[string]any {
	return map[string]any{"lawyer_service_id": service, "start_at": start, "idempotency_key": "key-" + uuid.NewString()}
}

func TestBookingHoldUsesServerRules(t *testing.T) {
	e := newAuthEnv(t, nil)
	db := requireDB(t)
	l := makeLawyer(t, db, lawyerSpec{Name: "Booking Advocate", City: uniqueCity(), Services: []serviceSpec{
		{Template: "family-law-consultation", Mode: "VIDEO", Duration: 30, Price: 125000}}})
	mustExec(t, db, `UPDATE lawyer_profiles SET buffer_minutes = 15 WHERE id = $1`, l.ID)
	clientID, client := e.newClient()
	start := daysAhead(2).Add(10 * time.Hour)

	body := bookBody(l.Services[0], start)
	r := e.call(http.MethodPost, "/api/v1/bookings", client, body)
	expectStatus(t, r, http.StatusCreated, "")
	var b bookingDoc
	r.decode(t, &b)
	if b.Status != "PENDING" || !b.StartAt.Equal(start) || b.EndAt.Sub(b.StartAt) != 30*time.Minute ||
		b.Price.Total != 125000 || b.HoldExpiresAt == nil || !strings.HasPrefix(b.Reference, "LA-BK-") {
		t.Fatalf("booking = %s", r.Raw)
	}
	if strings.Contains(r.Raw, "commission") {
		t.Fatal("client sees the commission")
	}
	var bufferSeconds int
	if err := db.QueryRow(context.Background(), `SELECT extract(epoch FROM upper(blocking_period) - upper(scheduled_period))::int FROM bookings WHERE id = $1`,
		b.ID).Scan(&bufferSeconds); err != nil || bufferSeconds != 900 {
		t.Fatalf("buffer in the blocking period = %ds (%v), want 900", bufferSeconds, err)
	}

	// Retrying with the same key returns the same booking; reusing it for another time is refused.
	r = e.call(http.MethodPost, "/api/v1/bookings", client, body)
	expectStatus(t, r, http.StatusOK, "")
	var again bookingDoc
	r.decode(t, &again)
	if again.ID != b.ID {
		t.Fatal("idempotent retry created a second booking")
	}
	body2 := map[string]any{"lawyer_service_id": l.Services[0], "start_at": start.Add(2 * time.Hour), "idempotency_key": body["idempotency_key"]}
	expectStatus(t, e.call(http.MethodPost, "/api/v1/bookings", client, body2), http.StatusUnprocessableEntity, "IDEMPOTENCY_KEY_REUSED")

	// The held time and the buffers around it disappear from the public slots:
	// 10:00-10:30 is held and 10:30-10:45 is its buffer, so a 30-minute slot
	// (plus its own 15-minute buffer) can start at 09:15 or from 10:45.
	r = e.call(http.MethodGet, "/api/v1/lawyers/"+l.ID.String()+"/availability?days=1&from="+start.In(istLoc()).Format("2006-01-02"), "", nil)
	expectStatus(t, r, http.StatusOK, "")
	offered := func(local string) bool {
		hm, _ := time.ParseInLocation("15:04", local, istLoc())
		at := time.Date(start.In(istLoc()).Year(), start.In(istLoc()).Month(), start.In(istLoc()).Day(), hm.Hour(), hm.Minute(), 0, 0, istLoc())
		return strings.Contains(r.Raw, `"start_at":"`+at.UTC().Format(time.RFC3339)+`"`)
	}
	for _, gone := range []string{"09:30", "09:45", "10:00", "10:15", "10:30"} {
		if offered(gone) {
			t.Fatalf("slot %s IST still offered", gone)
		}
	}
	for _, free := range []string{"09:15", "10:45", "11:00"} {
		if !offered(free) {
			t.Fatalf("slot %s IST missing", free)
		}
	}

	// Times the slot list would not offer are refused.
	_, otherTok := e.newClient()
	_, thirdTok := e.newClient()
	for name, when := range map[string]time.Time{
		"same time":         start,
		"inside buffer":     start.Add(30 * time.Minute),
		"off the grid":      start.Add(3*time.Hour + 5*time.Minute),
		"outside hours":     daysAhead(2).Add(20 * time.Hour),
		"beyond horizon":    daysAhead(60).Add(10 * time.Hour),
		"overlapping start": start.Add(-15 * time.Minute),
	} {
		r := e.call(http.MethodPost, "/api/v1/bookings", otherTok, bookBody(l.Services[0], when))
		if r.Status != http.StatusConflict || r.Error.Code != "BOOKING_SLOT_UNAVAILABLE" {
			t.Fatalf("%s: %d %s", name, r.Status, r.Raw)
		}
	}
	expectStatus(t, e.call(http.MethodPost, "/api/v1/bookings", thirdTok, bookBody(l.Services[0], daysAhead(-1))), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	expectStatus(t, e.call(http.MethodPost, "/api/v1/bookings", thirdTok, bookBody(uuid.New(), start.Add(3*time.Hour))), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	// Clients cannot send prices; only the server sets them.
	withPrice := bookBody(l.Services[0], start.Add(3*time.Hour))
	withPrice["total"] = 1
	expectStatus(t, e.call(http.MethodPost, "/api/v1/bookings", thirdTok, withPrice), http.StatusUnprocessableEntity, "VALIDATION_FAILED")

	// A hidden lawyer cannot be booked.
	suspended := makeLawyer(t, db, lawyerSpec{Name: "Suspended Advocate", City: uniqueCity(), Status: "SUSPENDED"})
	expectStatus(t, e.call(http.MethodPost, "/api/v1/bookings", thirdTok, bookBody(suspended.Services[0], start)), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	// Lawyers and staff cannot create bookings.
	lawyerTok := e.tokenFor(l.UserID, "LAWYER")
	expectStatus(t, e.call(http.MethodPost, "/api/v1/bookings", lawyerTok, bookBody(l.Services[0], start.Add(4*time.Hour))), http.StatusForbidden, "FORBIDDEN")

	// Only the booking's client and lawyer can read it.
	bp := "/api/v1/bookings/" + b.ID.String()
	expectStatus(t, e.call(http.MethodGet, bp, client, nil), http.StatusOK, "")
	expectStatus(t, e.call(http.MethodGet, bp, lawyerTok, nil), http.StatusOK, "")
	expectStatus(t, e.call(http.MethodGet, bp, otherTok, nil), http.StatusNotFound, "NOT_FOUND")
	otherLawyer := e.tokenFor(makeLawyer(t, db, lawyerSpec{Name: "Nosy Advocate", City: uniqueCity()}).UserID, "LAWYER")
	expectStatus(t, e.call(http.MethodGet, bp, otherLawyer, nil), http.StatusNotFound, "NOT_FOUND")

	var history int
	_ = db.QueryRow(context.Background(), `SELECT count(*) FROM booking_status_history WHERE booking_id = $1 AND to_status = 'PENDING' AND actor_id = $2`,
		b.ID, clientID).Scan(&history)
	if history != 1 || auditCount(t, "booking.created", b.ID) != 1 {
		t.Fatalf("history rows %d", history)
	}
}

// An unpaid hold that has run out no longer blocks the slot.
func TestExpiredHoldFreesTheSlot(t *testing.T) {
	e := newAuthEnv(t, nil)
	db := requireDB(t)
	l := makeLawyer(t, db, lawyerSpec{Name: "Expiry Advocate", City: uniqueCity()})
	start := daysAhead(2).Add(11 * time.Hour)
	firstClient, _ := e.newClient()
	stale := newBooking(t, db, bookingInput{clientID: firstClient, lawyerID: l.ID, serviceID: l.Services[0], start: start})
	mustExec(t, db, `UPDATE bookings SET hold_expires_at = now() - interval '1 minute' WHERE id = $1`, stale)

	_, client := e.newClient()
	expectStatus(t, e.call(http.MethodPost, "/api/v1/bookings", client, bookBody(l.Services[0], start)), http.StatusCreated, "")
	var status string
	_ = db.QueryRow(context.Background(), `SELECT status FROM bookings WHERE id = $1`, stale).Scan(&status)
	if status != "CANCELLED" {
		t.Fatalf("stale hold status = %s", status)
	}
}

// ---------------------------------------------------------------------------
// Concurrency: two (or many) clients book the same slot at the same moment
// ---------------------------------------------------------------------------

type rawResult struct {
	status int
	code   string
	id     string
}

// rawPost is goroutine-safe (no testing.T calls).
func (e *authEnv) rawPost(path, token string, body any) rawResult {
	b, _ := json.Marshal(body)
	req := httptest.NewRequest(http.MethodPost, path, bytes.NewReader(b))
	req.RemoteAddr = randomIP() + ":40000"
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("Authorization", "Bearer "+token)
	rec := httptest.NewRecorder()
	e.handler.ServeHTTP(rec, req)
	var out struct {
		Data struct {
			ID string `json:"id"`
		} `json:"data"`
		Error struct {
			Code string `json:"code"`
		} `json:"error"`
	}
	_ = json.Unmarshal(rec.Body.Bytes(), &out)
	return rawResult{status: rec.Code, code: out.Error.Code, id: out.Data.ID}
}

// race fires all requests at once (after a barrier) and returns the results.
func (e *authEnv) race(tokens []string, bodies []map[string]any) []rawResult {
	results := make([]rawResult, len(tokens))
	var ready, done sync.WaitGroup
	start := make(chan struct{})
	for i := range tokens {
		ready.Add(1)
		done.Add(1)
		go func(i int) {
			defer done.Done()
			ready.Done()
			<-start
			results[i] = e.rawPost("/api/v1/bookings", tokens[i], bodies[i])
		}(i)
	}
	ready.Wait()
	close(start)
	done.Wait()
	return results
}

func tally(t *testing.T, results []rawResult) (created int) {
	t.Helper()
	for _, r := range results {
		switch {
		case r.status == http.StatusCreated:
			created++
		case r.status == http.StatusConflict && r.code == "BOOKING_SLOT_UNAVAILABLE":
		default:
			t.Fatalf("unexpected result %+v (a request must either win or fail safely)", r)
		}
	}
	return created
}

func TestConcurrentBookingOfTheSameSlot(t *testing.T) {
	e := newAuthEnv(t, nil)
	db := requireDB(t)
	l := makeLawyer(t, db, lawyerSpec{Name: "Contended Advocate", City: uniqueCity(), Services: []serviceSpec{
		{Template: "family-law-consultation", Mode: "VIDEO", Duration: 30, Price: 100000},
		{Template: "family-law-consultation", Mode: "AUDIO", Duration: 60, Price: 150000}}})

	// Two users, same slot, same moment: exactly one booking.
	_, a := e.newClient()
	_, b := e.newClient()
	slotStart := daysAhead(3).Add(10 * time.Hour)
	results := e.race([]string{a, b}, []map[string]any{bookBody(l.Services[0], slotStart), bookBody(l.Services[0], slotStart)})
	if created := tally(t, results); created != 1 {
		t.Fatalf("two clients: %d bookings created, want exactly 1 (%+v)", created, results)
	}

	// Many users and several rounds.
	for round := 0; round < 5; round++ {
		n := 12
		tokens := make([]string, n)
		bodies := make([]map[string]any, n)
		when := daysAhead(4 + round).Add(time.Duration(9+round) * time.Hour)
		for i := range tokens {
			_, tokens[i] = e.newClient()
			bodies[i] = bookBody(l.Services[0], when)
		}
		if created := tally(t, e.race(tokens, bodies)); created != 1 {
			t.Fatalf("round %d: %d of %d requests created a booking", round, created, n)
		}
	}

	// Different but overlapping requests (60 min at 14:00 vs 30 min at 14:30): one wins.
	_, c := e.newClient()
	_, d := e.newClient()
	day := daysAhead(10)
	results = e.race([]string{c, d}, []map[string]any{bookBody(l.Services[1], day.Add(14*time.Hour)), bookBody(l.Services[0], day.Add(14*time.Hour+30*time.Minute))})
	if created := tally(t, results); created != 1 {
		t.Fatalf("overlapping requests: %d created", created)
	}

	// The database holds exactly the winners: no two active bookings overlap.
	var overlaps int
	_ = db.QueryRow(context.Background(), `
		SELECT count(*) FROM bookings x JOIN bookings y ON x.lawyer_id = y.lawyer_id AND x.id < y.id
		 WHERE x.lawyer_id = $1 AND x.blocking_period && y.blocking_period
		   AND x.status IN ('PENDING', 'PAYMENT_PENDING', 'CONFIRMED', 'ACCEPTED', 'RESCHEDULE_REQUESTED', 'IN_PROGRESS')
		   AND y.status IN ('PENDING', 'PAYMENT_PENDING', 'CONFIRMED', 'ACCEPTED', 'RESCHEDULE_REQUESTED', 'IN_PROGRESS')`,
		l.ID).Scan(&overlaps)
	var total int
	_ = db.QueryRow(context.Background(), `SELECT count(*) FROM bookings WHERE lawyer_id = $1`, l.ID).Scan(&total)
	if overlaps != 0 || total != 7 {
		t.Fatalf("overlapping bookings = %d, total = %d (want 0 and 7)", overlaps, total)
	}

	// Same client double-submitting with one idempotency key: one booking.
	_, e1 := e.newClient()
	body := bookBody(l.Services[0], daysAhead(12).Add(10*time.Hour))
	results = e.race([]string{e1, e1, e1}, []map[string]any{body, body, body})
	ids := map[string]bool{}
	for _, r := range results {
		if r.status != http.StatusCreated && r.status != http.StatusOK {
			t.Fatalf("idempotent retry result %+v", r)
		}
		ids[r.id] = true
	}
	if len(ids) != 1 {
		t.Fatalf("double submit produced %d bookings", len(ids))
	}
}

// Even without the application's lock, the database refuses overlapping
// bookings (the lock only makes the failure clean).
func TestDatabaseRejectsOverlapWithoutTheAppLock(t *testing.T) {
	db := requireDB(t)
	l := newLawyer(t, db)
	client := newUser(t, db, "CLIENT")
	start := slot(t)
	var wg sync.WaitGroup
	errs := make([]error, 8)
	for i := range errs {
		wg.Add(1)
		go func(i int) {
			defer wg.Done()
			_, errs[i] = insertBooking(context.Background(), db, bookingInput{clientID: client, lawyerID: l.lawyerID, serviceID: l.serviceID,
				start: start.Add(time.Duration(i) * 3 * time.Minute)}) // all pairwise overlapping
		}(i)
	}
	wg.Wait()
	ok := 0
	for _, err := range errs {
		if err == nil {
			ok++
		} else if !rejectedOverlap(err) {
			t.Fatalf("unexpected error: %v", err)
		}
	}
	if ok != 1 {
		t.Fatalf("%d overlapping inserts succeeded, want 1", ok)
	}
}
