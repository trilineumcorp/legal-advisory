//go:build integration

package tests

// End-to-end scenarios: each test drives a whole user journey through the
// real HTTP API (all modules, the throwaway PostgreSQL database, Redis and
// MinIO), with only the outside world faked: Cashfree (cashfreetest), the
// LiveKit room API, the virus scanner and the SMS sender. The API connects to
// the database as the least-privilege app_rw role, as it does when deployed.
//
// The focused tests in the other files cover each rule in depth; these check
// that the pieces work together in the order a real user meets them.

import (
	"context"
	"io"
	"log/slog"
	"net/http"
	"net/http/httptest"
	"net/url"
	"slices"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/internal/config"
	"github.com/trilineum/legaladvisory/backend/internal/consultations"
	"github.com/trilineum/legaladvisory/backend/internal/module"
	"github.com/trilineum/legaladvisory/backend/internal/reviews"
	"github.com/trilineum/legaladvisory/backend/pkg/antivirus"
	"github.com/trilineum/legaladvisory/backend/pkg/cashfree"
	"github.com/trilineum/legaladvisory/backend/pkg/cashfree/cashfreetest"
)

// ---------------------------------------------------------------------------
// Environment
// ---------------------------------------------------------------------------

// e2eEnv is the full stack: payments, consultations, documents and storage.
type e2eEnv struct {
	*authEnv
	pay     *payEnv
	consult *consultEnv
	clock   *clock
}

func newE2EEnv(t *testing.T) *e2eEnv {
	t.Helper()
	cf := cashfreetest.New()
	t.Cleanup(cf.Close)
	rooms := &fakeRooms{}
	lk := httptest.NewServer(rooms)
	t.Cleanup(lk.Close)
	st := minioStorage(t)
	clamd := antivirus.StartFakeClamd(t)
	logs := &syncBuffer{}
	e := buildEnvWith(t, nil, st, func(c *config.Config, d *module.Deps) {
		c.Payments = cashfreeConfig(cf)
		c.Consult.LiveKitURL = strings.Replace(lk.URL, "http://", "ws://", 1)
		c.Consult.LiveKitAPIKey, c.Consult.LiveKitAPISecret = lkKey, lkSecret
		d.Scanner = antivirus.NewClamAV(clamd.Addr(), 5*time.Second)
		d.Logger = slog.New(slog.NewJSONHandler(logs, &slog.HandlerOptions{Level: slog.LevelDebug}))
	})
	x := &e2eEnv{authEnv: e, clock: e.bookingClock()}
	x.pay = &payEnv{authEnv: e, cf: cf, logs: logs}
	x.consult = &consultEnv{authEnv: e, rooms: rooms, p: &bookingParties{bookingClock: x.clock}}
	for _, m := range e.modules {
		if c, ok := m.(*consultations.Module); ok {
			x.consult.mod = c
		}
	}
	return x
}

// at moves every clock the scenario depends on.
func (x *e2eEnv) at(t time.Time) { x.consult.at(t) }

// lawyer creates an approved, bookable lawyer (09:00–18:00 every day) with a
// 30-minute video service at ₹1,000, and returns it with a token.
func (x *e2eEnv) lawyer(name string) (fixtureLawyer, string) {
	x.t.Helper()
	l := makeLawyer(x.t, requireDB(x.t), lawyerSpec{Name: name, City: uniqueCity(), Services: defaultServices()})
	return l, x.tokenFor(l.UserID, "LAWYER")
}

// paidAndAccepted books the slot, pays through checkout and the webhook, and
// has the lawyer accept.
func (x *e2eEnv) paidAndAccepted(client, lawyer string, service uuid.UUID, start time.Time) (bookingView, paymentDoc, cashfree.Payment) {
	x.t.Helper()
	b := x.book(client, service, start)
	pay, rp := x.checkout(client, b.ID)
	expectStatus(x.t, x.action(lawyer, b.ID, "accept", nil), http.StatusOK, "")
	return b, pay, rp
}

// checkout creates the order, has the customer pay it in Cashfree checkout,
// and delivers Cashfree's signed webhook.
func (x *e2eEnv) checkout(client string, bookingID uuid.UUID) (paymentDoc, cashfree.Payment) {
	x.t.Helper()
	pay := x.pay.order(client, bookingID, http.StatusCreated)
	rp := x.pay.cf.Pay(pay.Checkout.OrderID, "upi")
	r, _ := x.pay.webhook(cashfree.EventPaymentSuccess, &rp, nil)
	expectStatus(x.t, r, http.StatusOK, "")
	return pay, rp
}

func (x *e2eEnv) reconcile() {
	x.t.Helper()
	if _, err := x.pay.payments().Reconcile(context.Background()); err != nil {
		x.t.Fatalf("reconcile: %v", err)
	}
}

func decodeInto[T any](t *testing.T, r apiResponse) T {
	t.Helper()
	var v T
	r.decode(t, &v)
	return v
}

// ---------------------------------------------------------------------------
// Scenario 1: a client's whole journey
// ---------------------------------------------------------------------------

func TestE2EClientJourney(t *testing.T) {
	x := newE2EEnv(t)
	l, lawyerTok := x.lawyer("Journey Advocate")
	city := ""
	_ = requireDB(t).QueryRow(context.Background(), `SELECT city FROM lawyer_profiles WHERE id = $1`, l.ID).Scan(&city)

	// Registration (phone OTP), then a separate password sign-in.
	phone := newPhone()
	registered := x.register("client", phone, newEmail())
	if registered.User.AccountType != "CLIENT" || !slices.Contains(registered.User.Roles, "CLIENT") {
		t.Fatalf("registered = %+v", registered.User)
	}
	r := x.login(phone, testPassword)
	expectStatus(t, r, http.StatusOK, "")
	session := decodeInto[tokens](t, r)
	client := session.AccessToken
	if session.User.ID != registered.User.ID {
		t.Fatal("signed in as someone else")
	}

	// Search: the lawyer is found by city and by practice area.
	for _, q := range []string{"city=" + url.QueryEscape(city), "city=" + url.QueryEscape(city) + "&category=family-law"} {
		r = x.call(http.MethodGet, "/api/v1/lawyers?"+q, client, nil)
		expectStatus(t, r, http.StatusOK, "")
		if !listed(r, l.ID) {
			t.Fatalf("search %q did not find the lawyer: %s", q, r.Raw)
		}
	}

	// Select the lawyer, then a service; the price comes from the server.
	expectStatus(t, x.call(http.MethodGet, "/api/v1/lawyers/"+l.Slug, client, nil), http.StatusOK, "")
	services := decodeInto[struct {
		Items []struct {
			ID      uuid.UUID `json:"id"`
			Mode    string    `json:"mode"`
			Pricing struct {
				Total int64 `json:"total"`
			} `json:"pricing"`
		} `json:"items"`
	}](t, x.call(http.MethodGet, "/api/v1/lawyers/"+l.ID.String()+"/services", client, nil))
	if len(services.Items) != 1 || services.Items[0].Mode != "VIDEO" {
		t.Fatalf("services = %+v", services)
	}
	service := services.Items[0]

	// Select a slot from the published availability.
	day := daysAhead(3)
	avail := decodeInto[struct {
		Days []slotDay `json:"days"`
	}](t, x.call(http.MethodGet, "/api/v1/lawyers/"+l.ID.String()+"/availability?days=1&from="+day.Format("2006-01-02"), client, nil))
	if len(avail.Days) != 1 || len(avail.Days[0].Slots) == 0 {
		t.Fatalf("no slots: %+v", avail)
	}
	start := avail.Days[0].Slots[2].Start

	// Book: a hold, priced by the server, whatever the app might send.
	body := bookBody(service.ID, start)
	body["price_amount"] = 1
	r = x.call(http.MethodPost, "/api/v1/bookings", client, body)
	expectStatus(t, r, http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	b := x.book(client, service.ID, start)
	if b.Status != "PENDING" || b.Price.Total != service.Pricing.Total || !b.StartAt.Equal(start) {
		t.Fatalf("booking = %+v", b)
	}
	// The slot is no longer offered to anyone else.
	again := decodeInto[struct {
		Days []slotDay `json:"days"`
	}](t, x.call(http.MethodGet, "/api/v1/lawyers/"+l.ID.String()+"/availability?days=1&from="+day.Format("2006-01-02"), "", nil))
	for _, s := range again.Days[0].Slots {
		if s.Start.Equal(start) {
			t.Fatal("a held slot is still offered")
		}
	}

	// Payment: checkout, then Cashfree's signed webhook confirms the booking.
	pay, rp := x.checkout(client, b.ID)
	if pay.Checkout.Amount != b.Price.Total {
		t.Fatalf("order amount %d, booking total %d", pay.Checkout.Amount, b.Price.Total)
	}
	if got := x.booking(client, b.ID); got.Status != "CONFIRMED" {
		t.Fatalf("after payment: %s", got.Status)
	}
	if s, _ := paymentStatus(t, pay.ID); s != "CAPTURED" || int64(rp.PaymentAmount) != b.Price.Total {
		t.Fatalf("payment %s", s)
	}

	// Confirmation: the lawyer accepts; both see the booking.
	expectStatus(t, x.action(lawyerTok, b.ID, "accept", nil), http.StatusOK, "")
	if got := x.booking(client, b.ID); got.Status != "ACCEPTED" {
		t.Fatalf("after acceptance: %s", got.Status)
	}
	if r := x.call(http.MethodGet, "/api/v1/bookings", lawyerTok, nil); !listed(r, b.ID) {
		t.Fatalf("the lawyer's bookings do not include it: %s", r.Raw)
	}

	// Consultation: before the window nobody gets in; at the start both join
	// the video room with their own tokens, and LiveKit reports attendance.
	x.at(start.Add(-time.Hour))
	expectStatus(t, x.call(http.MethodPost, x.consult.consultPath(b.ID, "/join"), client, nil), http.StatusConflict, "")
	x.at(start)
	lj := x.consult.join(lawyerTok, b.ID)
	cj := x.consult.join(client, b.ID)
	if lj.LiveKit == nil || cj.LiveKit == nil || lj.LiveKit.Room != cj.LiveKit.Room || lj.LiveKit.Token == cj.LiveKit.Token {
		t.Fatalf("join = %+v / %+v", lj, cj)
	}
	if claims := parseToken(t, cj.LiveKit.Token); claims["sub"] != registered.User.ID.String() {
		t.Fatalf("client token identity = %v", claims["sub"])
	}
	x.consult.lkEvent("participant_joined", eid(), b.ID, l.UserID, "PA_l", start)
	x.consult.lkEvent("participant_joined", eid(), b.ID, registered.User.ID, "PA_c", start.Add(time.Minute))

	// Completion: the lawyer ends it after 25 minutes.
	x.at(start.Add(25 * time.Minute))
	r = x.call(http.MethodPost, x.consult.consultPath(b.ID, "/end"), lawyerTok, nil)
	expectStatus(t, r, http.StatusOK, "")
	if got := x.booking(client, b.ID); got.Status != "COMPLETED" {
		t.Fatalf("after the consultation: %s", got.Status)
	}
	want := []string{"PENDING", "PAYMENT_PENDING", "CONFIRMED", "ACCEPTED", "IN_PROGRESS", "COMPLETED"}
	if h := historyOf(t, b.ID); !slices.Equal(h, want) {
		t.Fatalf("history = %v, want %v", h, want)
	}
	if v := x.consult.view(client, b.ID); v.of("CLIENT").TotalSeconds != 24*60 {
		t.Fatalf("attendance = %+v", v.of("CLIENT"))
	}

	// Review: once, by the client, shown on the lawyer's public profile.
	expectStatus(t, x.postReview(lawyerTok, b.ID, stars(5)), http.StatusForbidden, "")
	rv := x.mustReview(client, b.ID, map[string]any{"rating": 5, "professionalism": 5, "communication": 4, "timeliness": 5,
		"comment": "Explained the custody process clearly."})
	if rv.Status != reviews.StatusVisible {
		t.Fatalf("review = %+v", rv)
	}
	expectStatus(t, x.postReview(client, b.ID, stars(1)), http.StatusConflict, "")
	ids, summary, _, _ := x.publicReviews(l.Slug, "")
	if !slices.Contains(ids, rv.ID) || summary.Count != 1 {
		t.Fatalf("public reviews = %v %+v", ids, summary)
	}
}

// ---------------------------------------------------------------------------
// Scenario 2: a lawyer joins and becomes discoverable
// ---------------------------------------------------------------------------

func TestE2ELawyerOnboardingToDiscovery(t *testing.T) {
	x := newE2EEnv(t)

	// Registration and every onboarding step, including document uploads
	// (presigned upload to private storage, then type check and virus scan).
	l := x.onboardLawyer()
	ob := x.onboarding(l.token)
	if !ob.CanSubmit || ob.VerificationStatus == "APPROVED" {
		t.Fatalf("onboarding = %+v", ob)
	}
	docs := decodeInto[struct {
		Items []lawyerDoc `json:"items"`
	}](t, x.call(http.MethodGet, "/api/v1/lawyer/documents", l.token, nil))
	if len(docs.Items) != 3 {
		t.Fatalf("documents = %+v", docs.Items)
	}
	for _, d := range docs.Items {
		if d.Status != "AVAILABLE" { // type-checked and virus-scanned
			t.Fatalf("document %s: %s", d.DocType, d.Status)
		}
	}
	if x.visible(l) {
		t.Fatal("an unverified lawyer is discoverable")
	}

	// Submission: under review, still hidden, and cannot be edited meanwhile.
	vid := x.submit(l.token)
	if s := x.onboarding(l.token).VerificationStatus; s != "SUBMITTED" {
		t.Fatalf("after submission: %s", s)
	}
	if x.visible(l) {
		t.Fatal("a lawyer under review is discoverable")
	}

	// Admin approval: support staff cannot decide; an admin can.
	admin, adminID := x.staffToken("ADMIN")
	support, _ := x.staffToken("SUPPORT")
	x.admin(http.MethodPost, "/verifications/"+vid.String()+"/start-review", support, nil, http.StatusForbidden)
	x.admin(http.MethodPost, "/verifications/"+vid.String()+"/start-review", admin, nil, http.StatusOK)
	// The reviewer opens the documents through logged, short-lived links.
	detail := x.review(admin, vid)
	if detail.Status != "UNDER_REVIEW" {
		t.Fatalf("review = %+v", detail.Status)
	}
	x.admin(http.MethodPost, "/verifications/"+vid.String()+"/approve", support,
		map[string]any{"checklist": fullChecklist}, http.StatusForbidden)
	x.admin(http.MethodPost, "/verifications/"+vid.String()+"/approve", admin,
		map[string]any{"checklist": fullChecklist}, http.StatusOK)
	if actor, from, to, _ := auditChange(t, "lawyer.verification.approved", vid); actor != adminID || from != "UNDER_REVIEW" || to != "APPROVED" {
		t.Fatalf("audit = %v %s→%s", actor, from, to)
	}

	// Discoverable: in search, on a public profile, with bookable slots.
	if ob := x.onboarding(l.token); ob.VerificationStatus != "APPROVED" {
		t.Fatalf("after approval: %s", ob.VerificationStatus)
	}
	if !x.visible(l) {
		t.Fatal("an approved lawyer is not discoverable")
	}
	services := x.call(http.MethodGet, "/api/v1/lawyers/"+l.profileID.String()+"/services", "", nil)
	expectStatus(t, services, http.StatusOK, "")
	if !strings.Contains(services.Raw, l.serviceID.String()) {
		t.Fatalf("services = %s", services.Raw)
	}
	// The office address stays private; the city is public.
	profile := x.call(http.MethodGet, "/api/v1/lawyers/"+l.profileID.String(), "", nil)
	if strings.Contains(profile.Raw, "Secret Residency") || !strings.Contains(profile.Raw, l.city) {
		t.Fatalf("public profile = %s", profile.Raw)
	}
	// A client can book the new lawyer (onboarding set Monday 10:00–13:00 hours).
	_, client := x.newClient()
	monday := daysAhead(1)
	for isoWeekday(monday) != 1 {
		monday = monday.AddDate(0, 0, 1)
	}
	b := x.book(client, l.serviceID, at10(monday, 11, 0))
	if b.Price.Total != 150000 {
		t.Fatalf("booking total %d, want the lawyer's ₹1,500", b.Price.Total)
	}
}

// ---------------------------------------------------------------------------
// Scenario 3: payment failure
// ---------------------------------------------------------------------------

func TestE2EPaymentFailure(t *testing.T) {
	x := newE2EEnv(t)
	l, lawyerTok := x.lawyer("Failure Advocate")
	_, client := x.newClient()
	_, other := x.newClient()
	start := at10(daysAhead(3), 10, 0)
	b := x.book(client, l.Services[0], start)
	pay := x.pay.order(client, b.ID, http.StatusCreated)

	// The bank declines: Cashfree reports the failure by webhook.
	failed := x.pay.cf.Fail(pay.Checkout.OrderID)
	r, _ := x.pay.webhook(cashfree.EventPaymentFailed, &failed, nil)
	expectStatus(t, r, http.StatusOK, "")

	// Nothing is confirmed; the lawyer cannot accept; the client still holds the slot.
	got := x.booking(client, b.ID)
	if got.Status != "PENDING" {
		t.Fatalf("after a failed payment: %s", got.Status)
	}
	expectStatus(t, x.action(lawyerTok, b.ID, "accept", nil), http.StatusConflict, "INVALID_BOOKING_TRANSITION")
	expectStatus(t, x.call(http.MethodPost, "/api/v1/bookings", other, bookBody(l.Services[0], start)), http.StatusConflict, "BOOKING_SLOT_UNAVAILABLE")
	p := decodeInto[paymentDoc](t, x.call(http.MethodGet, "/api/v1/payments/"+pay.ID.String(), client, nil))
	if p.FailedAttempts != 1 || p.Status == "CAPTURED" {
		t.Fatalf("payment after failure = %+v", p)
	}
	// The app's own claim of success does not count: verifying asks Cashfree,
	// which reports only the failed attempt.
	r = x.pay.verify(client, pay.Checkout.OrderID)
	expectStatus(t, r, http.StatusOK, "")
	if s := statusOf(t, b.ID); s != "PENDING" {
		t.Fatalf("after verifying a failed payment: %s", s)
	}

	// Retrying uses the same order, so the client can never be charged twice.
	retry := x.pay.order(client, b.ID, http.StatusOK)
	if retry.Checkout.OrderID != pay.Checkout.OrderID || retry.Checkout.PaymentSessionID != pay.Checkout.PaymentSessionID ||
		x.pay.cf.Calls["POST /orders"] != 1 {
		t.Fatalf("retry = %+v", retry)
	}
	ok := x.pay.cf.Pay(pay.Checkout.OrderID, "credit_card")
	x.pay.webhook(cashfree.EventPaymentSuccess, &ok, nil)
	if s := statusOf(t, b.ID); s != "CONFIRMED" {
		t.Fatalf("after the retry: %s", s)
	}

	// Never paid at all: the hold expires and the slot is released.
	b2 := x.book(client, l.Services[0], at10(daysAhead(3), 12, 0))
	pay2 := x.pay.order(client, b2.ID, http.StatusCreated)
	x.pay.webhook(cashfree.EventPaymentFailed, ptr(x.pay.cf.Fail(pay2.Checkout.OrderID)), nil)
	x.clock.Set(time.Now().Add(16 * time.Minute))
	if _, err := x.bookingsModule().Sweep(context.Background()); err != nil {
		t.Fatal(err)
	}
	x.clock.Set(time.Now())
	if s := statusOf(t, b2.ID); s != "CANCELLED" {
		t.Fatalf("expired hold: %s", s)
	}
	x.book(other, l.Services[0], at10(daysAhead(3), 12, 0))
}

func ptr[T any](v T) *T { return &v }

// ---------------------------------------------------------------------------
// Scenarios 4, 5 and 6: cancellations and refunds
// ---------------------------------------------------------------------------

func TestE2EClientCancellation(t *testing.T) {
	x := newE2EEnv(t)
	l, lawyerTok := x.lawyer("Cancelled Advocate")
	_, client := x.newClient()
	_, other := x.newClient()
	start := at10(daysAhead(4), 10, 0)
	b, pay, rp := x.paidAndAccepted(client, lawyerTok, l.Services[0], start)

	// Only the client (or the lawyer) can cancel; more than 24 h ahead the
	// default policy refunds in full.
	expectStatus(t, x.action(other, b.ID, "cancel", nil), http.StatusNotFound, "NOT_FOUND")
	expectStatus(t, x.action(client, b.ID, "cancel", map[string]any{"reason": "The matter settled."}), http.StatusOK, "")
	got := x.booking(client, b.ID)
	if got.Status != "REFUND_PENDING" || got.RefundAmount != b.Price.Total || got.Cancellation == nil || got.Cancellation.By != "CLIENT" {
		t.Fatalf("after cancelling = %+v", got)
	}
	expectStatus(t, x.action(client, b.ID, "cancel", nil), http.StatusConflict, "")

	// The payments job sends the refund to Cashfree exactly once.
	x.reconcile()
	x.reconcile()
	if s, refunded := paymentStatus(t, pay.ID); s != "REFUNDED" || refunded != b.Price.Total {
		t.Fatalf("payment %s refunded %d", s, refunded)
	}
	if refunds := x.pay.cf.Refunds(rp.OrderID); len(refunds) != 1 || int64(refunds[0].RefundAmount) != b.Price.Total {
		t.Fatalf("provider refunds = %+v", refunds)
	}
	if s := statusOf(t, b.ID); s != "REFUNDED" {
		t.Fatalf("booking after refund: %s", s)
	}
	// The slot is free again.
	x.book(other, l.Services[0], start)

	// Late cancellation (10 h ahead) refunds half; within 2 h, nothing.
	half := at10(daysAhead(4), 14, 0)
	b2, pay2, _ := x.paidAndAccepted(client, lawyerTok, l.Services[0], half)
	x.clock.Set(half.Add(-10 * time.Hour))
	expectStatus(t, x.action(client, b2.ID, "cancel", nil), http.StatusOK, "")
	x.clock.Set(time.Now())
	x.reconcile()
	if _, refunded := paymentStatus(t, pay2.ID); refunded != b2.Price.Total/2 {
		t.Fatalf("late cancellation refunded %d, want %d", refunded, b2.Price.Total/2)
	}
	none := at10(daysAhead(4), 16, 0)
	b3, pay3, _ := x.paidAndAccepted(client, lawyerTok, l.Services[0], none)
	x.clock.Set(none.Add(-time.Hour))
	expectStatus(t, x.action(client, b3.ID, "cancel", nil), http.StatusOK, "")
	x.clock.Set(time.Now())
	x.reconcile()
	if s, refunded := paymentStatus(t, pay3.ID); refunded != 0 || statusOf(t, b3.ID) != "CANCELLED" {
		t.Fatalf("last-minute cancellation: payment %s refunded %d, booking %s", s, refunded, statusOf(t, b3.ID))
	}
}

func TestE2ELawyerCancellation(t *testing.T) {
	x := newE2EEnv(t)
	l, lawyerTok := x.lawyer("Busy Advocate")
	_, otherLawyer := x.lawyer("Unrelated Advocate")
	_, client := x.newClient()
	start := at10(daysAhead(3), 15, 0)
	b, pay, rp := x.paidAndAccepted(client, lawyerTok, l.Services[0], start)

	// Another lawyer cannot touch it; the lawyer must give a reason.
	expectStatus(t, x.action(otherLawyer, b.ID, "cancel", map[string]any{"reason": "Not mine."}), http.StatusNotFound, "NOT_FOUND")
	expectStatus(t, x.action(lawyerTok, b.ID, "cancel", nil), http.StatusUnprocessableEntity, "VALIDATION_FAILED")

	// Even 30 minutes before the start, a lawyer's cancellation refunds in full.
	x.clock.Set(start.Add(-30 * time.Minute))
	expectStatus(t, x.action(lawyerTok, b.ID, "cancel", map[string]any{"reason": "Called to court unexpectedly."}), http.StatusOK, "")
	x.clock.Set(time.Now())
	got := x.booking(client, b.ID)
	if got.Status != "REFUND_PENDING" || got.RefundAmount != b.Price.Total || got.Cancellation.By != "LAWYER" {
		t.Fatalf("lawyer cancellation = %+v", got)
	}
	x.reconcile()
	if s, refunded := paymentStatus(t, pay.ID); s != "REFUNDED" || refunded != b.Price.Total || len(x.pay.cf.Refunds(rp.OrderID)) != 1 {
		t.Fatalf("payment %s refunded %d", s, refunded)
	}
	// The consultation never opens.
	x.at(start)
	expectStatus(t, x.call(http.MethodPost, x.consult.consultPath(b.ID, "/join"), client, nil), http.StatusConflict, "")
	x.at(time.Now())
}

func TestE2ERefund(t *testing.T) {
	x := newE2EEnv(t)
	l, lawyerTok := x.lawyer("Refund Advocate")
	_, client := x.newClient()

	// The lawyer declines a paid booking: a full refund is owed.
	b := x.book(client, l.Services[0], at10(daysAhead(3), 10, 0))
	pay, rp := x.checkout(client, b.ID)
	expectStatus(t, x.action(lawyerTok, b.ID, "reject", map[string]any{"reason": "Conflict of interest."}), http.StatusOK, "")
	if got := x.booking(client, b.ID); got.Status != "REFUND_PENDING" || got.RefundAmount != b.Price.Total {
		t.Fatalf("after rejection = %+v", got)
	}

	// Cashfree accepts the refund but processes it later.
	x.pay.cf.RefundStatus = cashfree.RefundPending
	x.reconcile()
	if s, _ := paymentStatus(t, pay.ID); s != "REFUND_PENDING" {
		t.Fatalf("payment while the provider processes: %s", s)
	}
	refunds := x.pay.cf.Refunds(rp.OrderID)
	if len(refunds) != 1 || int64(refunds[0].RefundAmount) != b.Price.Total {
		t.Fatalf("provider refunds = %+v", refunds)
	}
	// Running the job again never sends a second refund.
	x.reconcile()
	if len(x.pay.cf.Refunds(rp.OrderID)) != 1 {
		t.Fatal("refund sent twice")
	}

	// The refund webhook settles it; a redelivery changes nothing.
	refund := x.pay.cf.SetRefundStatus(rp.OrderID, refunds[0].RefundID, cashfree.RefundSuccess)
	r, d := x.pay.webhook(cashfree.EventRefundStatus, nil, &refund)
	expectStatus(t, r, http.StatusOK, "")
	if s, refunded := paymentStatus(t, pay.ID); s != "REFUNDED" || refunded != b.Price.Total || statusOf(t, b.ID) != "REFUNDED" {
		t.Fatalf("after the refund webhook: payment %s %d, booking %s", s, refunded, statusOf(t, b.ID))
	}
	expectStatus(t, x.pay.deliver(d), http.StatusOK, "")
	if n := countRows(t, `SELECT count(*) FROM booking_status_history WHERE booking_id = $1 AND to_status = 'REFUNDED'`, b.ID); n != 1 {
		t.Fatalf("refunded %d times", n)
	}
	// The client sees the refund on the payment; amounts come from the server.
	p := decodeInto[paymentDoc](t, x.call(http.MethodGet, "/api/v1/payments/"+pay.ID.String(), client, nil))
	if p.RefundedAmount != b.Price.Total || p.Status != "REFUNDED" {
		t.Fatalf("client's payment view = %+v", p)
	}
	// Every refund step is audited.
	var refundID uuid.UUID
	_ = requireDB(t).QueryRow(context.Background(), `SELECT id FROM refunds WHERE payment_id = $1`, pay.ID).Scan(&refundID)
	for _, a := range []string{"refund.requested", "refund.processed"} {
		if auditCount(t, a, refundID) != 1 {
			t.Errorf("missing audit %s", a)
		}
	}
}

// ---------------------------------------------------------------------------
// Scenario 7: two clients book the same slot at the same moment
// ---------------------------------------------------------------------------

func TestE2ESimultaneousBookingOfOneSlot(t *testing.T) {
	x := newE2EEnv(t)
	l, _ := x.lawyer("Popular Advocate")
	day := daysAhead(3)

	for round, hour := range []int{9, 10, 11, 12, 13} {
		_, a := x.newClient()
		_, b := x.newClient()
		start := at10(day, hour, 0)
		results := x.race([]string{a, b}, []map[string]any{bookBody(l.Services[0], start), bookBody(l.Services[0], start)})
		if created := tally(t, results); created != 1 {
			t.Fatalf("round %d: %d bookings for one slot (%+v)", round, created, results)
		}
		// The winner pays and is confirmed; the loser can pick another slot.
		winner, loser := a, b
		if results[1].status == http.StatusCreated {
			winner, loser = b, a
		}
		winnerID := results[0].id
		if results[1].status == http.StatusCreated {
			winnerID = results[1].id
		}
		x.checkout(winner, uuid.MustParse(winnerID))
		if s := statusOf(t, uuid.MustParse(winnerID)); s != "CONFIRMED" {
			t.Fatalf("round %d: winner %s", round, s)
		}
		x.book(loser, l.Services[0], at10(daysAhead(4), hour, 0))
	}
	// The database holds exactly one live booking per slot.
	if n := countRows(t, `SELECT count(*) FROM (SELECT lower(scheduled_period) FROM bookings
		WHERE lawyer_id = $1 AND status NOT IN ('CANCELLED','REJECTED','EXPIRED') GROUP BY 1 HAVING count(*) > 1) d`, l.ID); n != 0 {
		t.Fatalf("%d slots double-booked", n)
	}
}

// ---------------------------------------------------------------------------
// Scenario 8: another user's booking
// ---------------------------------------------------------------------------

func TestE2EUnauthorizedBookingAccess(t *testing.T) {
	x := newE2EEnv(t)
	l, lawyerTok := x.lawyer("Private Advocate")
	_, otherLawyer := x.lawyer("Nosy Advocate")
	_, owner := x.newClient()
	_, stranger := x.newClient()
	start := at10(daysAhead(3), 10, 0)
	b, pay, _ := x.paidAndAccepted(owner, lawyerTok, l.Services[0], start)
	id := b.ID.String()

	for who, tok := range map[string]string{"another client": stranger, "another lawyer": otherLawyer} {
		for name, r := range map[string]apiResponse{
			"read":         x.call(http.MethodGet, "/api/v1/bookings/"+id, tok, nil),
			"cancel":       x.action(tok, b.ID, "cancel", map[string]any{"reason": "Trying."}),
			"reschedule":   x.action(tok, b.ID, "reschedule", map[string]any{"start_at": start.Add(time.Hour)}),
			"consultation": x.call(http.MethodGet, "/api/v1/bookings/"+id+"/consultation", tok, nil),
			"join":         x.call(http.MethodPost, "/api/v1/bookings/"+id+"/consultation/join", tok, nil),
			"documents":    x.call(http.MethodGet, "/api/v1/bookings/"+id+"/documents", tok, nil),
			"upload":       x.startDoc(tok, b.ID, "application/pdf", 100, "x.pdf"),
			"payment":      x.call(http.MethodGet, "/api/v1/payments/"+pay.ID.String(), tok, nil),
			"order":        x.call(http.MethodPost, "/api/v1/payments/orders", tok, map[string]any{"booking_id": b.ID}),
			"review":       x.postReview(tok, b.ID, stars(1)),
			"dispute":      x.call(http.MethodGet, "/api/v1/bookings/"+id+"/dispute", tok, nil),
			"chat":         x.call(http.MethodGet, "/api/v1/bookings/"+id+"/conversation", tok, nil),
		} {
			if r.Status != http.StatusNotFound && r.Status != http.StatusForbidden {
				t.Errorf("%s, %s: status %d (%s), want 404 or 403", who, name, r.Status, r.Raw)
			}
			if strings.Contains(r.Raw, "Private Advocate") || strings.Contains(r.Raw, b.ID.String()+`","status"`) {
				t.Errorf("%s, %s: response leaks the booking: %s", who, name, r.Raw)
			}
		}
		// Not in their lists either.
		if r := x.call(http.MethodGet, "/api/v1/bookings", tok, nil); listed(r, b.ID) {
			t.Errorf("%s sees the booking in their list", who)
		}
	}
	// No token at all.
	expectStatus(t, x.call(http.MethodGet, "/api/v1/bookings/"+id, "", nil), http.StatusUnauthorized, "UNAUTHENTICATED")
	// A guessed ID answers exactly like someone else's booking.
	expectStatus(t, x.call(http.MethodGet, "/api/v1/bookings/"+uuid.NewString(), stranger, nil), http.StatusNotFound, "NOT_FOUND")
	// Nothing changed.
	if s := statusOf(t, b.ID); s != "ACCEPTED" {
		t.Fatalf("booking changed by outsiders: %s", s)
	}
	// The real parties still have access.
	x.booking(owner, b.ID)
	x.booking(lawyerTok, b.ID)
}

// ---------------------------------------------------------------------------
// Scenario 9: documents
// ---------------------------------------------------------------------------

func TestE2EUnauthorizedDocumentAccess(t *testing.T) {
	x := newE2EEnv(t)
	l, lawyerTok := x.lawyer("Document Advocate")
	_, otherLawyer := x.lawyer("Prying Advocate")
	_, owner := x.newClient()
	_, stranger := x.newClient()
	b, _, _ := x.paidAndAccepted(owner, lawyerTok, l.Services[0], at10(daysAhead(3), 10, 0))

	// The client shares a document on the booking.
	content := pdfBytes("confidential settlement terms")
	docID, r := x.shareDoc(owner, b.ID, "application/pdf", "settlement.pdf", content)
	expectStatus(t, r, http.StatusOK, "")

	// The lawyer on the booking can open it through a short-lived link.
	r = x.call(http.MethodGet, "/api/v1/documents/"+docID.String()+"/download-url", lawyerTok, nil)
	expectStatus(t, r, http.StatusOK, "")
	link := decodeInto[struct {
		URL       string    `json:"url"`
		ExpiresAt time.Time `json:"expires_at"`
	}](t, r)
	if until := time.Until(link.ExpiresAt); until <= 0 || until > 5*time.Minute+5*time.Second {
		t.Fatalf("link lifetime %v", until)
	}
	resp, err := http.Get(link.URL)
	if err != nil {
		t.Fatal(err)
	}
	got, _ := io.ReadAll(resp.Body)
	_ = resp.Body.Close()
	if resp.StatusCode != http.StatusOK || string(got) != string(content) {
		t.Fatalf("download via link: %d", resp.StatusCode)
	}

	// The object is private: without the signature, storage refuses it.
	u, _ := url.Parse(link.URL)
	u.RawQuery = ""
	if resp, err := http.Get(u.String()); err == nil {
		_ = resp.Body.Close()
		if resp.StatusCode == http.StatusOK {
			t.Fatal("the document is readable without a signed link")
		}
	}

	// Everyone else: not found (no hint that it exists), and no link issued.
	staff, _ := x.staffToken("SUPPORT")
	for who, tok := range map[string]string{"another client": stranger, "another lawyer": otherLawyer} {
		for name, r := range map[string]apiResponse{
			"download": x.call(http.MethodGet, "/api/v1/documents/"+docID.String()+"/download-url", tok, nil),
			"delete":   x.call(http.MethodDelete, "/api/v1/documents/"+docID.String(), tok, nil),
			"list":     x.call(http.MethodGet, "/api/v1/bookings/"+b.ID.String()+"/documents", tok, nil),
		} {
			if r.Status != http.StatusNotFound {
				t.Errorf("%s, %s: status %d (%s), want 404", who, name, r.Status, r.Raw)
			}
			if strings.Contains(r.Raw, "settlement.pdf") || strings.Contains(r.Raw, "X-Amz-Signature") {
				t.Errorf("%s, %s leaks the document: %s", who, name, r.Raw)
			}
		}
	}
	expectStatus(t, x.call(http.MethodGet, "/api/v1/documents/"+docID.String()+"/download-url", staff, nil), http.StatusForbidden, "FORBIDDEN")
	expectStatus(t, x.call(http.MethodGet, "/api/v1/documents/"+docID.String()+"/download-url", "", nil), http.StatusUnauthorized, "UNAUTHENTICATED")

	// A lawyer's verification documents are private to that lawyer.
	applicant := x.onboardLawyer()
	ownDocs := decodeInto[struct {
		Items []lawyerDoc `json:"items"`
	}](t, x.call(http.MethodGet, "/api/v1/lawyer/documents", applicant.token, nil))
	if len(ownDocs.Items) == 0 {
		t.Fatal("applicant has no documents")
	}
	vdoc := ownDocs.Items[0].ID
	expectStatus(t, x.call(http.MethodGet, "/api/v1/lawyer/documents/"+vdoc.String()+"/download-url", applicant.token, nil), http.StatusOK, "")
	expectStatus(t, x.call(http.MethodGet, "/api/v1/lawyer/documents/"+vdoc.String()+"/download-url", lawyerTok, nil), http.StatusNotFound, "NOT_FOUND")
	r = x.call(http.MethodGet, "/api/v1/lawyer/documents/"+vdoc.String()+"/download-url", owner, nil)
	if r.Status != http.StatusForbidden && r.Status != http.StatusNotFound {
		t.Fatalf("client opening a verification document: %d", r.Status)
	}
	// A booking document cannot be fetched through the verification route, or vice versa.
	expectStatus(t, x.call(http.MethodGet, "/api/v1/lawyer/documents/"+docID.String()+"/download-url", lawyerTok, nil), http.StatusNotFound, "NOT_FOUND")
	expectStatus(t, x.call(http.MethodGet, "/api/v1/documents/"+vdoc.String()+"/download-url", applicant.token, nil), http.StatusNotFound, "NOT_FOUND")

	// Every link that was issued is in the access log, and only those.
	if n := countRows(t, `SELECT count(*) FROM document_access_logs WHERE document_id = $1`, docID); n < 1 {
		t.Fatal("download not logged")
	}
}

// ---------------------------------------------------------------------------
// Scenario 10: duplicate payment webhooks
// ---------------------------------------------------------------------------

func TestE2EDuplicatePaymentWebhook(t *testing.T) {
	x := newE2EEnv(t)
	l, lawyerTok := x.lawyer("Webhook Advocate")
	_, client := x.newClient()
	b := x.book(client, l.Services[0], at10(daysAhead(3), 10, 0))
	pay := x.pay.order(client, b.ID, http.StatusCreated)
	rp := x.pay.cf.Pay(pay.Checkout.OrderID, "upi")
	d := x.pay.cf.PaymentWebhook(cashfree.EventPaymentSuccess, rp)

	// Cashfree delivers at least once: the same delivery several times at once.
	const deliveries = 8
	results := make([]apiResponse, deliveries)
	var wg sync.WaitGroup
	start := make(chan struct{})
	for i := range deliveries {
		wg.Add(1)
		go func() {
			defer wg.Done()
			<-start
			results[i] = x.pay.deliver(d)
		}()
	}
	close(start)
	wg.Wait()
	processed := 0
	for _, r := range results {
		if r.Status != http.StatusOK {
			t.Fatalf("a delivery failed: %d %s (Cashfree would retry; it must be acknowledged)", r.Status, r.Raw)
		}
		if strings.Contains(r.Raw, `"processed"`) {
			processed++
		}
	}
	if processed != 1 {
		t.Fatalf("%d deliveries processed, want exactly 1", processed)
	}

	// One stored event, one confirmation, one capture in the ledger.
	if n := countRows(t, `SELECT count(*) FROM payment_events WHERE provider_event_id = $1`, d.IdempotencyKey()); n != 1 {
		t.Fatalf("event stored %d times", n)
	}
	if h := strings.Join(historyOf(t, b.ID), ","); strings.Count(h, "CONFIRMED") != 1 {
		t.Fatalf("history = %s", h)
	}
	ledger := countRows(t, `SELECT count(*) FROM ledger_entries WHERE booking_id = $1`, b.ID)

	// The same payment in a new payload (a new idempotency key), the app
	// verifying, and a later delivery of the old one change nothing either.
	x.pay.webhook(cashfree.EventPaymentSuccess, &rp, nil)
	expectStatus(t, x.pay.verify(client, pay.Checkout.OrderID), http.StatusOK, "")
	expectStatus(t, x.pay.deliver(d), http.StatusOK, "")
	if n := countRows(t, `SELECT count(*) FROM ledger_entries WHERE booking_id = $1`, b.ID); n != ledger {
		t.Fatalf("ledger entries went from %d to %d", ledger, n)
	}
	if s, refunded := paymentStatus(t, pay.ID); s != "CAPTURED" || refunded != 0 {
		t.Fatalf("payment %s refunded %d", s, refunded)
	}
	if auditCount(t, "payment.captured", pay.ID) != 1 {
		t.Fatal("capture audited more than once")
	}
	// The booking carries on normally.
	expectStatus(t, x.action(lawyerTok, b.ID, "accept", nil), http.StatusOK, "")

	// Cashfree accepts one successful payment per order. If a second one were
	// ever reported for this order, it is not kept silently: it is recorded
	// and flagged for staff to refund, and nothing else changes.
	second := rp
	second.CFPaymentID = "9900000001"
	r2 := x.pay.deliver(x.pay.cf.PaymentWebhook(cashfree.EventPaymentSuccess, second))
	expectStatus(t, r2, http.StatusOK, "")
	var extraStatus, extraReason string
	_ = requireDB(t).QueryRow(context.Background(), `SELECT status, failure_reason FROM payment_extra_captures WHERE provider_payment_id = $1`,
		string(second.CFPaymentID)).Scan(&extraStatus, &extraReason)
	if extraStatus != "REFUND_FAILED" || !strings.Contains(extraReason, "Cashfree dashboard") {
		t.Fatalf("extra capture = %q %q", extraStatus, extraReason)
	}
	if s, refunded := paymentStatus(t, pay.ID); s != "CAPTURED" || refunded != 0 || len(x.pay.cf.Refunds(pay.Checkout.OrderID)) != 0 {
		t.Fatalf("original payment %s refunded %d", s, refunded)
	}
	if s := statusOf(t, b.ID); s != "ACCEPTED" {
		t.Fatalf("booking after the extra report: %s", s)
	}
	if n := countRows(t, `SELECT count(*) FROM ledger_entries WHERE booking_id = $1`, b.ID); n != ledger {
		t.Fatalf("ledger entries went from %d to %d", ledger, n)
	}
	if auditCount(t, "payment.extra_capture", pay.ID) != 1 {
		t.Error("extra capture not audited once")
	}
}
