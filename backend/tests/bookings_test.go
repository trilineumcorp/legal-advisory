//go:build integration

package tests

import (
	"context"
	"errors"
	"net/http"
	"net/url"
	"slices"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/internal/bookings"
)

// ---------------------------------------------------------------------------
// helpers
// ---------------------------------------------------------------------------

func (e *authEnv) bookingsModule() *bookings.Module {
	e.t.Helper()
	for _, m := range e.modules {
		if b, ok := m.(*bookings.Module); ok {
			return b
		}
	}
	e.t.Fatal("bookings module not found")
	return nil
}

// clock is a settable clock for the bookings module.
type clock struct {
	mu  sync.Mutex
	now time.Time
}

func (c *clock) Now() time.Time  { c.mu.Lock(); defer c.mu.Unlock(); return c.now }
func (c *clock) Set(t time.Time) { c.mu.Lock(); c.now = t; c.mu.Unlock() }

func (e *authEnv) bookingClock() *clock {
	c := &clock{now: time.Now()}
	e.bookingsModule().SetNow(c.Now)
	return c
}

type bookingView struct {
	ID              uuid.UUID `json:"id"`
	Status          string    `json:"status"`
	StartAt         time.Time `json:"start_at"`
	EndAt           time.Time `json:"end_at"`
	LawyerName      string    `json:"lawyer_name"`
	ClientName      *string   `json:"client_name"`
	RefundAmount    int64     `json:"refund_amount"`
	RescheduleCount int       `json:"reschedule_count"`
	AcceptBy        *time.Time
	AllowedActions  []string `json:"allowed_actions"`
	Price           struct {
		Total int64 `json:"total"`
	} `json:"price"`
	Cancellation *struct {
		By string `json:"by"`
	} `json:"cancellation"`
	Reschedule *struct {
		StartAt     time.Time `json:"start_at"`
		RequestedBy string    `json:"requested_by"`
	} `json:"reschedule"`
}

type bookingParties struct {
	lawyer       fixtureLawyer
	lawyerTok    string
	clientID     uuid.UUID
	clientTok    string
	otherTok     string
	otherLawyer  string
	slotDay      time.Time // a day with 09:00-18:00 hours
	bookingClock *clock
}

func (e *authEnv) parties() *bookingParties {
	e.t.Helper()
	db := requireDB(e.t)
	l := makeLawyer(e.t, db, lawyerSpec{Name: "Engine Advocate", City: uniqueCity(), Services: []serviceSpec{
		{Template: "family-law-consultation", Mode: "VIDEO", Duration: 30, Price: 100000},
		{Template: "family-law-consultation", Mode: "AUDIO", Duration: 60, Price: 150000}}})
	cID, cTok := e.newClient()
	_, oTok := e.newClient()
	return &bookingParties{lawyer: l, lawyerTok: e.tokenFor(l.UserID, "LAWYER"), clientID: cID, clientTok: cTok, otherTok: oTok,
		otherLawyer: e.tokenFor(makeLawyer(e.t, db, lawyerSpec{Name: "Other Engine", City: uniqueCity()}).UserID, "LAWYER"),
		slotDay:     daysAhead(3), bookingClock: e.bookingClock()}
}

func (e *authEnv) book(token string, service uuid.UUID, start time.Time) bookingView {
	e.t.Helper()
	r := e.call(http.MethodPost, "/api/v1/bookings", token, bookBody(service, start))
	expectStatus(e.t, r, http.StatusCreated, "")
	var b bookingView
	r.decode(e.t, &b)
	return b
}

func (e *authEnv) booking(token string, id uuid.UUID) bookingView {
	e.t.Helper()
	r := e.call(http.MethodGet, "/api/v1/bookings/"+id.String(), token, nil)
	expectStatus(e.t, r, http.StatusOK, "")
	var b bookingView
	r.decode(e.t, &b)
	return b
}

func (e *authEnv) action(token string, id uuid.UUID, action string, body any) apiResponse {
	e.t.Helper()
	return e.call(http.MethodPost, "/api/v1/bookings/"+id.String()+"/"+action, token, body)
}

// pay simulates the payments module: payment started, then captured.
func (e *authEnv) pay(id uuid.UUID, total int64) {
	e.t.Helper()
	bm := e.bookingsModule()
	if err := bm.StartPayment(context.Background(), id, "order_"+randomCode(10)); err != nil {
		e.t.Fatalf("start payment: %v", err)
	}
	if _, err := bm.PaymentCaptured(context.Background(), id, total, "INR", "pay_"+randomCode(10)); err != nil {
		e.t.Fatalf("capture: %v", err)
	}
}

func statusOf(t *testing.T, id uuid.UUID) string {
	t.Helper()
	var s string
	if err := requireDB(t).QueryRow(context.Background(), `SELECT status FROM bookings WHERE id = $1`, id).Scan(&s); err != nil {
		t.Fatal(err)
	}
	return s
}

func historyOf(t *testing.T, id uuid.UUID) []string {
	t.Helper()
	rows, err := requireDB(t).Query(context.Background(), `SELECT to_status FROM booking_status_history WHERE booking_id = $1 ORDER BY created_at, id`, id)
	if err != nil {
		t.Fatal(err)
	}
	defer rows.Close()
	var out []string
	for rows.Next() {
		var s string
		_ = rows.Scan(&s)
		out = append(out, s)
	}
	return out
}

func at10(day time.Time, h, m int) time.Time {
	return day.Add(time.Duration(h)*time.Hour + time.Duration(m)*time.Minute)
}

// ---------------------------------------------------------------------------
// The state machine
// ---------------------------------------------------------------------------

func TestBookingStateMachineMatchesDatabase(t *testing.T) {
	db := requireDB(t)
	for _, from := range bookings.Statuses {
		for _, to := range bookings.Statuses {
			var dbAllowed bool
			if err := db.QueryRow(context.Background(), `SELECT booking_transition_allowed($1, $2)`, from, to).Scan(&dbAllowed); err != nil {
				t.Fatal(err)
			}
			if dbAllowed != bookings.Allowed(from, to) {
				t.Errorf("%s -> %s: database %v, application %v", from, to, dbAllowed, bookings.Allowed(from, to))
			}
		}
	}
}

func TestBookingLifecycle(t *testing.T) {
	e := newAuthEnv(t, nil)
	p := e.parties()
	start := at10(p.slotDay, 10, 0)
	b := e.book(p.clientTok, p.lawyer.Services[0], start)
	if b.Status != "PENDING" || b.LawyerName != "Engine Advocate" || b.ClientName != nil || !slices.Contains(b.AllowedActions, "cancel") {
		t.Fatalf("created = %+v", b)
	}
	// The lawyer sees the client's name; the client never does see the commission.
	lv := e.booking(p.lawyerTok, b.ID)
	if lv.ClientName == nil || *lv.ClientName != "Test User" || !slices.Contains(lv.AllowedActions, "reject") {
		t.Fatalf("lawyer view = %+v", lv)
	}

	// Lawyer cannot accept an unpaid booking.
	expectStatus(t, e.action(p.lawyerTok, b.ID, "accept", nil), http.StatusConflict, "INVALID_BOOKING_TRANSITION")

	e.pay(b.ID, b.Price.Total)
	if s := statusOf(t, b.ID); s != "CONFIRMED" {
		t.Fatalf("after payment: %s", s)
	}
	r := e.action(p.lawyerTok, b.ID, "accept", nil)
	expectStatus(t, r, http.StatusOK, "")
	expectStatus(t, e.action(p.lawyerTok, b.ID, "accept", nil), http.StatusConflict, "INVALID_BOOKING_TRANSITION")

	// Start only near the time; complete only when started.
	expectStatus(t, e.action(p.lawyerTok, b.ID, "start", nil), http.StatusConflict, "BOOKING_TIME_WINDOW")
	expectStatus(t, e.action(p.lawyerTok, b.ID, "complete", nil), http.StatusConflict, "INVALID_BOOKING_TRANSITION")
	p.bookingClock.Set(start.Add(-5 * time.Minute))
	expectStatus(t, e.action(p.lawyerTok, b.ID, "start", nil), http.StatusOK, "")
	expectStatus(t, e.action(p.clientTok, b.ID, "cancel", nil), http.StatusConflict, "INVALID_BOOKING_TRANSITION")
	expectStatus(t, e.action(p.lawyerTok, b.ID, "complete", nil), http.StatusOK, "")
	if got := e.booking(p.clientTok, b.ID); got.Status != "COMPLETED" || len(got.AllowedActions) != 0 {
		t.Fatalf("completed = %+v", got)
	}
	for _, a := range []string{"cancel", "accept", "reject", "start", "complete"} {
		tok := p.lawyerTok
		if a == "cancel" {
			tok = p.clientTok
		}
		if r := e.action(tok, b.ID, a, map[string]any{"reason": "Trying after completion."}); r.Status != http.StatusConflict {
			t.Fatalf("%s after completion = %d", a, r.Status)
		}
	}
	want := []string{"PENDING", "PAYMENT_PENDING", "CONFIRMED", "ACCEPTED", "IN_PROGRESS", "COMPLETED"}
	if got := historyOf(t, b.ID); !slices.Equal(got, want) {
		t.Fatalf("history = %v", got)
	}
	for _, a := range []string{"booking.created", "booking.payment_pending", "booking.confirmed", "booking.accepted", "booking.in_progress", "booking.completed"} {
		if auditCount(t, a, b.ID) != 1 {
			t.Errorf("missing audit %s", a)
		}
	}
	// The database refuses illegal jumps whatever the caller.
	_, err := requireDB(t).Exec(context.Background(), `UPDATE bookings SET status = 'PENDING' WHERE id = $1`, b.ID)
	if sqlState(err) != "23514" {
		t.Fatalf("COMPLETED -> PENDING allowed by the database: %v", err)
	}
}

// ---------------------------------------------------------------------------
// Cancellation and refunds
// ---------------------------------------------------------------------------

func TestBookingCancellationAndRefunds(t *testing.T) {
	e := newAuthEnv(t, nil)
	p := e.parties()
	bm := e.bookingsModule()

	// Unpaid: cancelled, nothing to refund, slot free again.
	b := e.book(p.clientTok, p.lawyer.Services[0], at10(p.slotDay, 9, 0))
	expectStatus(t, e.action(p.clientTok, b.ID, "cancel", map[string]any{"reason": "Changed my mind."}), http.StatusOK, "")
	if got := e.booking(p.clientTok, b.ID); got.Status != "CANCELLED" || got.RefundAmount != 0 || got.Cancellation == nil || got.Cancellation.By != "CLIENT" {
		t.Fatalf("cancelled = %+v", got)
	}
	e.book(p.otherTok, p.lawyer.Services[0], at10(p.slotDay, 9, 0))

	// Paid, more than 24 h ahead: full refund, then the payments module completes it.
	b = e.book(p.clientTok, p.lawyer.Services[0], at10(p.slotDay, 11, 0))
	e.pay(b.ID, b.Price.Total)
	expectStatus(t, e.action(p.clientTok, b.ID, "cancel", nil), http.StatusOK, "")
	got := e.booking(p.clientTok, b.ID)
	if got.Status != "REFUND_PENDING" || got.RefundAmount != b.Price.Total {
		t.Fatalf("full refund = %+v", got)
	}
	if err := bm.RefundCompleted(context.Background(), b.ID); err != nil {
		t.Fatal(err)
	}
	if err := bm.RefundCompleted(context.Background(), b.ID); err != nil {
		t.Fatal("refund completion must be idempotent")
	}
	if s := statusOf(t, b.ID); s != "REFUNDED" {
		t.Fatalf("after refund: %s", s)
	}
	if h := historyOf(t, b.ID); !slices.Equal(h[len(h)-3:], []string{"CANCELLED", "REFUND_PENDING", "REFUNDED"}) {
		t.Fatalf("history = %v", h)
	}

	// Paid, 10 h ahead: half refund (default policy).
	start := at10(p.slotDay, 12, 0)
	b = e.book(p.clientTok, p.lawyer.Services[0], start)
	e.pay(b.ID, b.Price.Total)
	p.bookingClock.Set(start.Add(-10 * time.Hour))
	expectStatus(t, e.action(p.clientTok, b.ID, "cancel", nil), http.StatusOK, "")
	if got := e.booking(p.clientTok, b.ID); got.Status != "REFUND_PENDING" || got.RefundAmount != b.Price.Total/2 {
		t.Fatalf("half refund = %+v", got)
	}

	// Paid, 1 h ahead: no refund; the booking just ends cancelled.
	start = at10(p.slotDay, 13, 0)
	p.bookingClock.Set(time.Now())
	b = e.book(p.clientTok, p.lawyer.Services[0], start)
	e.pay(b.ID, b.Price.Total)
	p.bookingClock.Set(start.Add(-time.Hour))
	expectStatus(t, e.action(p.clientTok, b.ID, "cancel", nil), http.StatusOK, "")
	if got := e.booking(p.clientTok, b.ID); got.Status != "CANCELLED" || got.RefundAmount != 0 {
		t.Fatalf("late cancellation = %+v", got)
	}

	// A lawyer must give a reason and always refunds in full.
	p.bookingClock.Set(time.Now())
	b = e.book(p.clientTok, p.lawyer.Services[0], at10(p.slotDay, 14, 0))
	e.pay(b.ID, b.Price.Total)
	expectStatus(t, e.action(p.lawyerTok, b.ID, "accept", nil), http.StatusOK, "")
	expectStatus(t, e.action(p.lawyerTok, b.ID, "cancel", nil), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	p.bookingClock.Set(at10(p.slotDay, 13, 30)) // 30 minutes before: still a full refund from a lawyer
	expectStatus(t, e.action(p.lawyerTok, b.ID, "cancel", map[string]any{"reason": "Called to court unexpectedly."}), http.StatusOK, "")
	if got := e.booking(p.clientTok, b.ID); got.Status != "REFUND_PENDING" || got.RefundAmount != b.Price.Total || got.Cancellation.By != "LAWYER" {
		t.Fatalf("lawyer cancellation = %+v", got)
	}

	// Nobody can cancel once the start time has passed.
	p.bookingClock.Set(time.Now())
	b = e.book(p.clientTok, p.lawyer.Services[0], at10(p.slotDay, 15, 0))
	p.bookingClock.Set(at10(p.slotDay, 15, 1))
	expectStatus(t, e.action(p.clientTok, b.ID, "cancel", nil), http.StatusConflict, "BOOKING_TIME_WINDOW")
}

// ---------------------------------------------------------------------------
// Lawyer decisions, expiry and payment events
// ---------------------------------------------------------------------------

func TestBookingRejectionExpiryAndPayments(t *testing.T) {
	e := newAuthEnv(t, nil)
	p := e.parties()
	bm := e.bookingsModule()
	ctx := context.Background()

	// Only the lawyer decides, with a reason.
	b := e.book(p.clientTok, p.lawyer.Services[0], at10(p.slotDay, 9, 0))
	for _, a := range []string{"accept", "reject", "start", "complete"} {
		expectStatus(t, e.action(p.clientTok, b.ID, a, map[string]any{"reason": "Client trying a lawyer action."}), http.StatusForbidden, "FORBIDDEN")
	}
	expectStatus(t, e.action(p.lawyerTok, b.ID, "reject", nil), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	expectStatus(t, e.action(p.lawyerTok, b.ID, "reject", map[string]any{"reason": "Outside my practice area."}), http.StatusOK, "")
	if s := statusOf(t, b.ID); s != "REJECTED" {
		t.Fatalf("unpaid reject: %s", s)
	}
	// Rejecting a paid booking refunds it in full.
	b = e.book(p.clientTok, p.lawyer.Services[0], at10(p.slotDay, 10, 0))
	e.pay(b.ID, b.Price.Total)
	expectStatus(t, e.action(p.lawyerTok, b.ID, "reject", map[string]any{"reason": "Conflict of interest."}), http.StatusOK, "")
	if got := e.booking(p.clientTok, b.ID); got.Status != "REFUND_PENDING" || got.RefundAmount != b.Price.Total {
		t.Fatalf("paid reject = %+v", got)
	}

	// A captured amount must match the server total exactly.
	b = e.book(p.clientTok, p.lawyer.Services[0], at10(p.slotDay, 11, 0))
	if _, err := bm.PaymentCaptured(ctx, b.ID, b.Price.Total-1, "INR", "pay_short"); !errors.Is(err, bookings.ErrPaymentMismatch) {
		t.Fatalf("short capture: %v", err)
	}
	if s := statusOf(t, b.ID); s != "PENDING" {
		t.Fatalf("mismatch changed the booking: %s", s)
	}
	// A failed payment returns to PENDING; a retry can still succeed.
	if err := bm.StartPayment(ctx, b.ID, "order_1"); err != nil {
		t.Fatal(err)
	}
	if err := bm.PaymentFailed(ctx, b.ID); err != nil {
		t.Fatal(err)
	}
	if s := statusOf(t, b.ID); s != "PENDING" {
		t.Fatalf("after failure: %s", s)
	}
	e.pay(b.ID, b.Price.Total)
	var reference string
	if err := requireDB(t).QueryRow(ctx, `SELECT payment_reference FROM bookings WHERE id = $1`, b.ID).Scan(&reference); err != nil {
		t.Fatal(err)
	}
	if _, err := bm.PaymentCaptured(ctx, b.ID, b.Price.Total, "INR", reference); err != nil {
		t.Fatal("a repeated capture must be a no-op")
	}
	// A different payment for a paid booking is reported, so it can be refunded.
	if _, err := bm.PaymentCaptured(ctx, b.ID, b.Price.Total, "INR", "pay_dup"); !errors.Is(err, bookings.ErrAlreadyPaid) {
		t.Fatalf("second payment: %v", err)
	}

	// Holds expire.
	held := e.book(p.clientTok, p.lawyer.Services[0], at10(p.slotDay, 12, 0))
	p.bookingClock.Set(time.Now().Add(16 * time.Minute))
	res, err := bm.Sweep(ctx)
	if err != nil || res.HoldsExpired < 1 {
		t.Fatalf("sweep = %+v %v", res, err)
	}
	if got := e.booking(p.clientTok, held.ID); got.Status != "CANCELLED" || got.Cancellation.By != "SYSTEM" {
		t.Fatalf("expired hold = %+v", got)
	}
	// A payment captured after the hold expired is refunded, never revived.
	status, err := bm.PaymentCaptured(ctx, held.ID, held.Price.Total, "INR", "pay_late")
	if err != nil || status != "REFUND_PENDING" {
		t.Fatalf("late capture = %s %v", status, err)
	}
	if got := e.booking(p.clientTok, held.ID); got.RefundAmount != held.Price.Total {
		t.Fatalf("late capture refund = %+v", got)
	}

	// Paid bookings the lawyer does not answer in time are rejected and refunded.
	p.bookingClock.Set(time.Now())
	b = e.book(p.clientTok, p.lawyer.Services[0], at10(p.slotDay, 13, 0))
	e.pay(b.ID, b.Price.Total)
	p.bookingClock.Set(time.Now().Add(25 * time.Hour))
	if res, err := bm.Sweep(ctx); err != nil || res.AutoRejected < 1 {
		t.Fatalf("sweep = %+v %v", res, err)
	}
	if got := e.booking(p.clientTok, b.ID); got.Status != "REFUND_PENDING" || got.RefundAmount != b.Price.Total {
		t.Fatalf("auto-rejected = %+v", got)
	}
}

// ---------------------------------------------------------------------------
// Rescheduling
// ---------------------------------------------------------------------------

func TestBookingReschedule(t *testing.T) {
	e := newAuthEnv(t, nil)
	p := e.parties()
	bm := e.bookingsModule()
	orig := at10(p.slotDay, 10, 0)
	b := e.book(p.clientTok, p.lawyer.Services[0], orig)
	e.pay(b.ID, b.Price.Total)
	expectStatus(t, e.action(p.lawyerTok, b.ID, "accept", nil), http.StatusOK, "")

	path := "reschedule"
	// Exactly one of start_at or response.
	expectStatus(t, e.action(p.clientTok, b.ID, path, map[string]any{}), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	expectStatus(t, e.action(p.clientTok, b.ID, path, map[string]any{"start_at": at10(p.slotDay, 15, 0), "response": "accept"}),
		http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	// Not an offered slot.
	expectStatus(t, e.action(p.clientTok, b.ID, path, map[string]any{"start_at": at10(p.slotDay, 15, 5)}), http.StatusConflict, "BOOKING_SLOT_UNAVAILABLE")
	expectStatus(t, e.action(p.clientTok, b.ID, path, map[string]any{"start_at": at10(p.slotDay, 20, 0)}), http.StatusConflict, "BOOKING_SLOT_UNAVAILABLE")
	// Taken by someone else.
	e.book(p.otherTok, p.lawyer.Services[0], at10(p.slotDay, 16, 0))
	expectStatus(t, e.action(p.clientTok, b.ID, path, map[string]any{"start_at": at10(p.slotDay, 16, 0)}), http.StatusConflict, "BOOKING_SLOT_UNAVAILABLE")

	// A small shift that overlaps the booking's own time is fine.
	newStart := orig.Add(15 * time.Minute)
	r := e.action(p.clientTok, b.ID, path, map[string]any{"start_at": newStart, "reason": "Running late."})
	expectStatus(t, r, http.StatusOK, "")
	got := e.booking(p.clientTok, b.ID)
	if got.Status != "RESCHEDULE_REQUESTED" || got.Reschedule == nil || !got.Reschedule.StartAt.Equal(newStart) || !got.StartAt.Equal(orig) {
		t.Fatalf("requested = %+v", got)
	}
	// The requester cannot accept their own request.
	expectStatus(t, e.action(p.clientTok, b.ID, path, map[string]any{"response": "accept"}), http.StatusForbidden, "FORBIDDEN")
	expectStatus(t, e.action(p.lawyerTok, b.ID, path, map[string]any{"response": "withdraw"}), http.StatusForbidden, "FORBIDDEN")
	expectStatus(t, e.action(p.lawyerTok, b.ID, path, map[string]any{"response": "accept"}), http.StatusOK, "")
	got = e.booking(p.clientTok, b.ID)
	if got.Status != "ACCEPTED" || !got.StartAt.Equal(newStart) || got.RescheduleCount != 1 || got.Reschedule != nil {
		t.Fatalf("rescheduled = %+v", got)
	}
	// The old time is free again; the new one is taken.
	e.book(p.otherTok, p.lawyer.Services[0], orig.Add(-30*time.Minute))
	r = e.call(http.MethodPost, "/api/v1/bookings", p.otherTok, bookBody(p.lawyer.Services[0], newStart))
	expectStatus(t, r, http.StatusConflict, "BOOKING_SLOT_UNAVAILABLE")

	// The lawyer proposes, the client declines: nothing changes.
	expectStatus(t, e.action(p.lawyerTok, b.ID, path, map[string]any{"start_at": at10(p.slotDay, 17, 0)}), http.StatusOK, "")
	expectStatus(t, e.action(p.clientTok, b.ID, path, map[string]any{"response": "decline"}), http.StatusOK, "")
	if got := e.booking(p.clientTok, b.ID); got.Status != "ACCEPTED" || !got.StartAt.Equal(newStart) {
		t.Fatalf("declined = %+v", got)
	}
	// Withdrawn by the party who asked.
	expectStatus(t, e.action(p.clientTok, b.ID, path, map[string]any{"start_at": at10(p.slotDay, 17, 0)}), http.StatusOK, "")
	expectStatus(t, e.action(p.clientTok, b.ID, path, map[string]any{"response": "withdraw"}), http.StatusOK, "")
	// Cancelling while a request is open clears it.
	expectStatus(t, e.action(p.lawyerTok, b.ID, path, map[string]any{"start_at": at10(p.slotDay, 17, 0)}), http.StatusOK, "")
	// A request lapses after 24 hours.
	p.bookingClock.Set(time.Now().Add(25 * time.Hour))
	if res, err := bm.Sweep(context.Background()); err != nil || res.ProposalsLapsed < 1 {
		t.Fatalf("sweep = %+v %v", res, err)
	}
	p.bookingClock.Set(time.Now())
	if got := e.booking(p.clientTok, b.ID); got.Status != "ACCEPTED" {
		t.Fatalf("lapsed = %+v", got)
	}

	// Second accepted reschedule, then the limit.
	expectStatus(t, e.action(p.clientTok, b.ID, path, map[string]any{"start_at": at10(p.slotDay, 11, 30)}), http.StatusOK, "")
	expectStatus(t, e.action(p.lawyerTok, b.ID, path, map[string]any{"response": "accept"}), http.StatusOK, "")
	expectStatus(t, e.action(p.clientTok, b.ID, path, map[string]any{"start_at": at10(p.slotDay, 12, 30)}), http.StatusConflict, "RESCHEDULE_LIMIT_REACHED")

	// Too close to the start.
	c := e.book(p.clientTok, p.lawyer.Services[0], at10(p.slotDay, 14, 0))
	e.pay(c.ID, c.Price.Total)
	p.bookingClock.Set(at10(p.slotDay, 12, 30))
	expectStatus(t, e.action(p.clientTok, c.ID, path, map[string]any{"start_at": at10(p.slotDay, 15, 0)}), http.StatusConflict, "BOOKING_TIME_WINDOW")
	p.bookingClock.Set(time.Now())

	// Cancelling an open request.
	expectStatus(t, e.action(p.clientTok, c.ID, path, map[string]any{"start_at": at10(p.slotDay, 15, 0)}), http.StatusOK, "")
	expectStatus(t, e.action(p.clientTok, c.ID, "cancel", nil), http.StatusOK, "")
	if got := e.booking(p.clientTok, c.ID); got.Status != "REFUND_PENDING" || got.Reschedule != nil {
		t.Fatalf("cancelled during request = %+v", got)
	}
	for _, a := range []string{"booking.reschedule_requested", "booking.accepted"} {
		if auditCount(t, a, b.ID) == 0 {
			t.Errorf("missing audit %s", a)
		}
	}
}

// ---------------------------------------------------------------------------
// Access control
// ---------------------------------------------------------------------------

func TestBookingAccessControl(t *testing.T) {
	e := newAuthEnv(t, nil)
	p := e.parties()
	mine := []bookingView{
		e.book(p.clientTok, p.lawyer.Services[0], at10(p.slotDay, 9, 0)),
		e.book(p.clientTok, p.lawyer.Services[0], at10(p.slotDay, 10, 0)),
		e.book(p.clientTok, p.lawyer.Services[0], at10(p.slotDay, 11, 0)),
	}
	theirs := e.book(p.otherTok, p.lawyer.Services[0], at10(p.slotDay, 12, 0))
	staff, _ := e.staffToken("ADMIN")

	// Strangers get 404 on read and every action.
	for _, tok := range []string{p.otherTok, p.otherLawyer} {
		expectStatus(t, e.call(http.MethodGet, "/api/v1/bookings/"+mine[0].ID.String(), tok, nil), http.StatusNotFound, "NOT_FOUND")
		for _, a := range []string{"cancel", "reschedule", "accept", "reject", "start", "complete"} {
			r := e.action(tok, mine[0].ID, a, map[string]any{"reason": "Not my booking at all.", "response": "accept"})
			if r.Status != http.StatusNotFound && r.Status != http.StatusUnprocessableEntity {
				t.Fatalf("%s by a stranger = %d", a, r.Status)
			}
		}
	}
	expectStatus(t, e.call(http.MethodGet, "/api/v1/bookings", staff, nil), http.StatusForbidden, "FORBIDDEN")
	expectStatus(t, e.call(http.MethodGet, "/api/v1/bookings", "", nil), http.StatusUnauthorized, "UNAUTHENTICATED")
	expectStatus(t, e.call(http.MethodGet, "/api/v1/bookings/"+uuid.NewString(), p.clientTok, nil), http.StatusNotFound, "NOT_FOUND")

	// Lists contain only the caller's bookings, paged and filtered.
	var ids []string
	cursor := ""
	for {
		q := "/api/v1/bookings?limit=2&order=asc"
		if cursor != "" {
			q += "&cursor=" + cursor
		}
		r := e.call(http.MethodGet, q, p.clientTok, nil)
		expectStatus(t, r, http.StatusOK, "")
		var page struct {
			Items      []bookingView `json:"items"`
			NextCursor *string       `json:"next_cursor"`
		}
		r.decode(t, &page)
		for _, b := range page.Items {
			ids = append(ids, b.ID.String())
		}
		if page.NextCursor == nil {
			break
		}
		cursor = *page.NextCursor
	}
	want := []string{mine[0].ID.String(), mine[1].ID.String(), mine[2].ID.String()}
	if !slices.Equal(ids, want) {
		t.Fatalf("client list = %v, want %v", ids, want)
	}
	r := e.call(http.MethodGet, "/api/v1/bookings?limit=100", p.lawyerTok, nil)
	for _, b := range append(mine, theirs) {
		if !strings.Contains(r.Raw, b.ID.String()) {
			t.Fatal("the lawyer's list misses a booking")
		}
	}
	if r := e.call(http.MethodGet, "/api/v1/bookings", p.otherLawyer, nil); strings.Contains(r.Raw, mine[0].ID.String()) {
		t.Fatal("another lawyer sees these bookings")
	}
	expectStatus(t, e.action(p.clientTok, mine[0].ID, "cancel", nil), http.StatusOK, "")
	r = e.call(http.MethodGet, "/api/v1/bookings?status=CANCELLED", p.clientTok, nil)
	if !strings.Contains(r.Raw, mine[0].ID.String()) || strings.Contains(r.Raw, mine[1].ID.String()) {
		t.Fatalf("status filter = %s", r.Raw)
	}
	r = e.call(http.MethodGet, "/api/v1/bookings?from="+url.QueryEscape(at10(p.slotDay, 10, 30).Format(time.RFC3339)), p.clientTok, nil)
	if strings.Contains(r.Raw, mine[1].ID.String()) || !strings.Contains(r.Raw, mine[2].ID.String()) {
		t.Fatalf("from filter = %s", r.Raw)
	}
	for _, bad := range []string{"status=DONE", "from=yesterday", "order=sideways", "cursor=nope"} {
		expectStatus(t, e.call(http.MethodGet, "/api/v1/bookings?"+bad, p.clientTok, nil), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	}
	// The client never sees the commission; the client's view has no client name.
	r = e.call(http.MethodGet, "/api/v1/bookings/"+mine[1].ID.String(), p.clientTok, nil)
	if strings.Contains(r.Raw, "commission") || strings.Contains(r.Raw, `"client_name":"`) {
		t.Fatalf("client view leaks: %s", r.Raw)
	}
}

// ---------------------------------------------------------------------------
// Concurrency
// ---------------------------------------------------------------------------

func TestConcurrentBookingActions(t *testing.T) {
	e := newAuthEnv(t, nil)
	p := e.parties()
	bm := e.bookingsModule()
	ctx := context.Background()
	slot := func(i int) time.Time { return at10(p.slotDay, 9, 0).Add(time.Duration(i) * 30 * time.Minute) }
	n := 0
	next := func() time.Time { n++; return slot(n) }

	race2 := func(a, b func() rawResult) (rawResult, rawResult) {
		var ra, rb rawResult
		var wg sync.WaitGroup
		start := make(chan struct{})
		wg.Add(2)
		go func() { defer wg.Done(); <-start; ra = a() }()
		go func() { defer wg.Done(); <-start; rb = b() }()
		close(start)
		wg.Wait()
		return ra, rb
	}
	post := func(tok string, id uuid.UUID, action string, body any) func() rawResult {
		return func() rawResult { return e.rawPost("/api/v1/bookings/"+id.String()+"/"+action, tok, body) }
	}
	oneWins := func(name string, a, b rawResult) {
		t.Helper()
		ok := 0
		for _, r := range []rawResult{a, b} {
			switch r.status {
			case http.StatusOK, http.StatusCreated:
				ok++
			case http.StatusConflict:
			default:
				t.Fatalf("%s: unexpected %+v", name, r)
			}
		}
		if ok != 1 {
			t.Fatalf("%s: %d winners (%+v, %+v)", name, ok, a, b)
		}
	}

	// Mutually exclusive actions on one booking: exactly one wins, and the
	// final state is the winner's. (Actions that are legal one after the
	// other, such as accept then cancel, are serialised by the row lock.)
	reason := map[string]any{"reason": "Cannot take this matter."}
	for i := 0; i < 3; i++ {
		_, p.clientTok = e.newClient()
		b := e.book(p.clientTok, p.lawyer.Services[0], next())
		e.pay(b.ID, b.Price.Total)
		ra, rb := race2(post(p.clientTok, b.ID, "cancel", nil), post(p.lawyerTok, b.ID, "reject", reason))
		oneWins("client cancel vs lawyer reject", ra, rb)
		h := strings.Join(historyOf(t, b.ID), ",")
		if strings.Contains(h, "CANCELLED") == strings.Contains(h, "REJECTED") || statusOf(t, b.ID) != "REFUND_PENDING" {
			t.Fatalf("cancel vs reject history = %s", h)
		}

		_, p.clientTok = e.newClient()
		c := e.book(p.clientTok, p.lawyer.Services[0], next())
		e.pay(c.ID, c.Price.Total)
		ra, rb = race2(post(p.lawyerTok, c.ID, "accept", nil), post(p.lawyerTok, c.ID, "reject", reason))
		oneWins("accept vs reject", ra, rb)
		want := "ACCEPTED"
		if rb.status == http.StatusOK {
			want = "REFUND_PENDING"
		}
		if s := statusOf(t, c.ID); s != want {
			t.Fatalf("accept vs reject: %s, want %s", s, want)
		}
	}

	// Accept and cancel at once: both may succeed, but only in a legal order
	// (accept, then cancel), never cancel then accept.
	_, p.clientTok = e.newClient()
	b := e.book(p.clientTok, p.lawyer.Services[0], next())
	e.pay(b.ID, b.Price.Total)
	ra, rb := race2(post(p.clientTok, b.ID, "cancel", nil), post(p.lawyerTok, b.ID, "accept", nil))
	h := historyOf(t, b.ID)
	if ra.status != http.StatusOK || (rb.status == http.StatusOK) != slices.Contains(h, "ACCEPTED") || statusOf(t, b.ID) != "REFUND_PENDING" {
		t.Fatalf("cancel+accept: %+v %+v history %v", ra, rb, h)
	}

	// Double cancel: refunded once.
	_, p.clientTok = e.newClient()
	b = e.book(p.clientTok, p.lawyer.Services[0], next())
	e.pay(b.ID, b.Price.Total)
	ra, rb = race2(post(p.clientTok, b.ID, "cancel", nil), post(p.clientTok, b.ID, "cancel", nil))
	oneWins("double cancel", ra, rb)
	if h := historyOf(t, b.ID); strings.Count(strings.Join(h, ","), "REFUND_PENDING") != 1 {
		t.Fatalf("history = %v", h)
	}

	// Two bookings asking to move to the same new time; the lawyer accepts both at once.
	target := next()
	_, p.clientTok = e.newClient()
	x := e.book(p.clientTok, p.lawyer.Services[0], next())
	y := e.book(p.otherTok, p.lawyer.Services[0], next())
	for _, bk := range []struct {
		id  uuid.UUID
		tok string
		tot int64
	}{{x.ID, p.clientTok, x.Price.Total}, {y.ID, p.otherTok, y.Price.Total}} {
		e.pay(bk.id, bk.tot)
		expectStatus(t, e.action(bk.tok, bk.id, "reschedule", map[string]any{"start_at": target}), http.StatusOK, "")
	}
	ra, rb = race2(post(p.lawyerTok, x.ID, "reschedule", map[string]any{"response": "accept"}),
		post(p.lawyerTok, y.ID, "reschedule", map[string]any{"response": "accept"}))
	oneWins("two reschedules into one slot", ra, rb)
	if (ra.status == http.StatusConflict && ra.code != "BOOKING_SLOT_UNAVAILABLE") || (rb.status == http.StatusConflict && rb.code != "BOOKING_SLOT_UNAVAILABLE") {
		t.Fatalf("loser code: %+v %+v", ra, rb)
	}

	// A reschedule into a time a new client is booking at the same moment.
	target = next()
	_, p.clientTok = e.newClient()
	z := e.book(p.clientTok, p.lawyer.Services[0], next())
	e.pay(z.ID, z.Price.Total)
	expectStatus(t, e.action(p.clientTok, z.ID, "reschedule", map[string]any{"start_at": target}), http.StatusOK, "")
	_, fresh := e.newClient()
	ra, rb = race2(post(p.lawyerTok, z.ID, "reschedule", map[string]any{"response": "accept"}),
		func() rawResult { return e.rawPost("/api/v1/bookings", fresh, bookBody(p.lawyer.Services[0], target)) })
	oneWins("reschedule vs new booking", ra, rb)

	// Payment capture racing the expiry sweep: never a paid booking without a refund.
	for i := 0; i < 4; i++ {
		p.bookingClock.Set(time.Now())
		_, p.clientTok = e.newClient()
		h := e.book(p.clientTok, p.lawyer.Services[0], next())
		if err := bm.StartPayment(ctx, h.ID, "order_"+randomCode(6)); err != nil {
			t.Fatal(err)
		}
		p.bookingClock.Set(time.Now().Add(16 * time.Minute))
		var wg sync.WaitGroup
		wg.Add(2)
		go func() { defer wg.Done(); _, _ = bm.Sweep(ctx) }()
		go func() {
			defer wg.Done()
			_, _ = bm.PaymentCaptured(ctx, h.ID, h.Price.Total, "INR", "pay_"+randomCode(6))
		}()
		wg.Wait()
		var status string
		var paidAt *time.Time
		var refund int64
		_ = requireDB(t).QueryRow(ctx, `SELECT status, paid_at, refund_amount FROM bookings WHERE id = $1`, h.ID).Scan(&status, &paidAt, &refund)
		switch {
		case status == "CONFIRMED" && paidAt != nil:
		case status == "REFUND_PENDING" && refund == h.Price.Total:
		default:
			t.Fatalf("capture vs expiry left %s (paid %v, refund %d)", status, paidAt != nil, refund)
		}
	}

	// No two bookings that hold time overlap, whatever happened above.
	var overlaps int
	_ = requireDB(t).QueryRow(ctx, `
		SELECT count(*) FROM bookings x JOIN bookings y ON x.lawyer_id = y.lawyer_id AND x.id < y.id
		 WHERE x.lawyer_id = $1 AND x.blocking_period && y.blocking_period
		   AND x.status IN ('PENDING', 'PAYMENT_PENDING', 'CONFIRMED', 'ACCEPTED', 'RESCHEDULE_REQUESTED', 'IN_PROGRESS')
		   AND y.status IN ('PENDING', 'PAYMENT_PENDING', 'CONFIRMED', 'ACCEPTED', 'RESCHEDULE_REQUESTED', 'IN_PROGRESS')`,
		p.lawyer.ID).Scan(&overlaps)
	if overlaps != 0 {
		t.Fatalf("%d overlapping bookings", overlaps)
	}
}
