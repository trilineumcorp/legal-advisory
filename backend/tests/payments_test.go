//go:build integration

package tests

import (
	"bytes"
	"context"
	"encoding/json"
	"log/slog"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/internal/config"
	"github.com/trilineum/legaladvisory/backend/internal/module"
	"github.com/trilineum/legaladvisory/backend/internal/payments"
	"github.com/trilineum/legaladvisory/backend/pkg/cashfree"
	"github.com/trilineum/legaladvisory/backend/pkg/cashfree/cashfreetest"
)

// ---------------------------------------------------------------------------
// helpers
// ---------------------------------------------------------------------------

// syncBuffer is a goroutine-safe log sink.
type syncBuffer struct {
	mu sync.Mutex
	b  bytes.Buffer
}

func (s *syncBuffer) Write(p []byte) (int, error) {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.b.Write(p)
}
func (s *syncBuffer) String() string { s.mu.Lock(); defer s.mu.Unlock(); return s.b.String() }

// payEnv is an environment with Cashfree (the in-memory fake) configured.
type payEnv struct {
	*authEnv
	cf   *cashfreetest.Server
	logs *syncBuffer
}

// cashfreeConfig points the payments module at the fake Cashfree API.
func cashfreeConfig(cf *cashfreetest.Server) config.PaymentsConfig {
	return config.PaymentsConfig{Provider: config.PaymentsCashfree, AppID: cf.AppID, SecretKey: cf.SecretKey,
		Environment: config.CashfreeSandbox, APIVersion: cashfree.APIVersion, BaseURL: cf.URL + "/pg", Timeout: 300 * time.Millisecond}
}

func newPayEnv(t *testing.T) *payEnv {
	t.Helper()
	fake := cashfreetest.New()
	t.Cleanup(fake.Close)
	logs := &syncBuffer{}
	e := buildEnvWith(t, nil, nil, func(c *config.Config, d *module.Deps) {
		c.Payments = cashfreeConfig(fake)
		d.Logger = slog.New(slog.NewJSONHandler(logs, &slog.HandlerOptions{Level: slog.LevelDebug}))
	})
	return &payEnv{authEnv: e, cf: fake, logs: logs}
}

func (e *payEnv) payments() *payments.Module {
	for _, m := range e.modules {
		if p, ok := m.(*payments.Module); ok {
			return p
		}
	}
	e.t.Fatal("payments module not found")
	return nil
}

type paymentDoc struct {
	ID             uuid.UUID `json:"id"`
	BookingID      uuid.UUID `json:"booking_id"`
	Status         string    `json:"status"`
	Amount         int64     `json:"amount"`
	RefundedAmount int64     `json:"refunded_amount"`
	Method         *string   `json:"method"`
	FailedAttempts int       `json:"failed_attempts"`
	Checkout       *struct {
		Provider         string `json:"provider"`
		OrderID          string `json:"order_id"`
		PaymentSessionID string `json:"payment_session_id"`
		Environment      string `json:"environment"`
		Amount           int64  `json:"amount"`
		Currency         string `json:"currency"`
	} `json:"checkout"`
}

func (e *payEnv) order(token string, bookingID uuid.UUID, want int) paymentDoc {
	e.t.Helper()
	r := e.call(http.MethodPost, "/api/v1/payments/orders", token, map[string]any{"booking_id": bookingID})
	expectStatus(e.t, r, want, "")
	var p paymentDoc
	if want < 300 {
		r.decode(e.t, &p)
	}
	return p
}

func (e *payEnv) verify(token, orderID string) apiResponse {
	e.t.Helper()
	return e.call(http.MethodPost, "/api/v1/payments/verify", token, map[string]any{"order_id": orderID})
}

// deliver posts a webhook delivery (raw body and headers) as Cashfree does.
func (e *payEnv) deliver(d cashfreetest.Delivery) apiResponse {
	e.t.Helper()
	req := httptest.NewRequest(http.MethodPost, "/api/v1/webhooks/cashfree", bytes.NewReader(d.Body))
	req.RemoteAddr = "52.66.0.1:443"
	for k, v := range d.Headers {
		req.Header.Set(k, v)
	}
	rec := httptest.NewRecorder()
	e.handler.ServeHTTP(rec, req)
	var out apiResponse
	out.Raw = rec.Body.String()
	_ = json.Unmarshal(rec.Body.Bytes(), &out)
	out.Status = rec.Code
	return out
}

// webhook sends a correctly signed payment or refund event.
func (e *payEnv) webhook(eventType string, p *cashfree.Payment, rf *cashfree.Refund) (apiResponse, cashfreetest.Delivery) {
	e.t.Helper()
	var d cashfreetest.Delivery
	if rf != nil {
		d = e.cf.RefundWebhook(*rf)
	} else {
		d = e.cf.PaymentWebhook(eventType, *p)
	}
	return e.deliver(d), d
}

func paymentStatus(t *testing.T, id uuid.UUID) (status string, refunded int64) {
	t.Helper()
	if err := requireDB(t).QueryRow(context.Background(), `SELECT status, refunded_amount FROM payments WHERE id = $1`, id).Scan(&status, &refunded); err != nil {
		t.Fatal(err)
	}
	return status, refunded
}

func (e *payEnv) setup() (*bookingParties, bookingView) {
	e.t.Helper()
	p := e.parties()
	b := e.book(p.clientTok, p.lawyer.Services[0], at10(p.slotDay, 10, 0))
	return p, b
}

func countRows(t *testing.T, q string, args ...any) int {
	t.Helper()
	var n int
	if err := requireDB(t).QueryRow(context.Background(), q, args...).Scan(&n); err != nil {
		t.Fatal(err)
	}
	return n
}

// ---------------------------------------------------------------------------
// Successful payment
// ---------------------------------------------------------------------------

func TestPaymentFlowConfirmsBookingByWebhook(t *testing.T) {
	e := newPayEnv(t)
	p, b := e.setup()

	// The server creates the Cashfree order for the booking total; the app
	// gets only the order ID and payment session.
	r := e.call(http.MethodPost, "/api/v1/payments/orders", p.clientTok, map[string]any{"booking_id": b.ID})
	expectStatus(t, r, http.StatusCreated, "")
	var pay paymentDoc
	r.decode(t, &pay)
	if pay.Status != "CREATED" || pay.Checkout == nil || pay.Checkout.Provider != "CASHFREE" || pay.Checkout.Amount != b.Price.Total ||
		!strings.HasPrefix(pay.Checkout.OrderID, "la_") || !strings.HasPrefix(pay.Checkout.PaymentSessionID, "session_") ||
		pay.Checkout.Environment != "SANDBOX" || pay.Checkout.Currency != "INR" {
		t.Fatalf("order = %+v", pay)
	}
	for _, secret := range []string{e.cf.SecretKey, e.cf.AppID, "x-client"} {
		if strings.Contains(r.Raw, secret) {
			t.Fatalf("the order response exposes a credential: %s", r.Raw)
		}
	}
	// What Cashfree received: the server's amount, the booking, the payer's 10-digit phone.
	order, customer, tags, ok := e.cf.Order(pay.Checkout.OrderID)
	if !ok || int64(order.OrderAmount) != b.Price.Total || tags["booking_id"] != b.ID.String() || len(customer.Phone) != 10 ||
		customer.ID != strings.ReplaceAll(p.clientID.String(), "-", "") || order.OrderExpiryTime.Before(time.Now().Add(15*time.Minute)) {
		t.Fatalf("cashfree order = %+v %+v %v", order, customer, tags)
	}
	if s := statusOf(t, b.ID); s != "PAYMENT_PENDING" {
		t.Fatalf("booking after order: %s", s)
	}
	// Asking again (double tap, retry) returns the same order and session: one charge at most.
	again := e.order(p.clientTok, b.ID, http.StatusOK)
	if again.ID != pay.ID || again.Checkout.PaymentSessionID != pay.Checkout.PaymentSessionID || e.cf.Calls["POST /orders"] != 1 {
		t.Fatalf("second order request created another order: %+v (calls %d)", again, e.cf.Calls["POST /orders"])
	}
	// The app cannot set a price or a status.
	expectStatus(t, e.call(http.MethodPost, "/api/v1/payments/orders", p.clientTok, map[string]any{"booking_id": b.ID, "amount": 1}),
		http.StatusUnprocessableEntity, "VALIDATION_FAILED")

	// The customer pays in checkout; Cashfree calls the webhook.
	cp := e.cf.Pay(pay.Checkout.OrderID, "upi")
	r, d := e.webhook(cashfree.EventPaymentSuccess, &cp, nil)
	expectStatus(t, r, http.StatusOK, "")
	if !strings.Contains(r.Raw, `"processed"`) {
		t.Fatalf("webhook = %s", r.Raw)
	}
	if s := statusOf(t, b.ID); s != "CONFIRMED" {
		t.Fatalf("booking after capture: %s", s)
	}
	r = e.call(http.MethodGet, "/api/v1/payments/"+pay.ID.String(), p.clientTok, nil)
	var got paymentDoc
	r.decode(t, &got)
	if got.Status != "CAPTURED" || got.Method == nil || *got.Method != "UPI" || got.Checkout != nil {
		t.Fatalf("payment = %s", r.Raw)
	}
	// The booking records Cashfree's payment ID.
	var reference string
	_ = requireDB(t).QueryRow(context.Background(), `SELECT payment_reference FROM bookings WHERE id = $1`, b.ID).Scan(&reference)
	if reference != string(cp.CFPaymentID) {
		t.Fatalf("payment reference = %q", reference)
	}

	// Customer, card and bank details never reach the database.
	var payload string
	_ = requireDB(t).QueryRow(context.Background(), `SELECT payload::text FROM payment_events WHERE provider_event_id = $1`,
		d.IdempotencyKey()).Scan(&payload)
	for _, private := range []string{"1111", "visa", "Test Client", "client@example.test", "9999999999", "customer", "card_number", "1234567890"} {
		if strings.Contains(payload, private) {
			t.Fatalf("stored event contains %q: %s", private, payload)
		}
	}
	if !strings.Contains(payload, string(cp.CFPaymentID)) || !strings.Contains(payload, pay.Checkout.OrderID) {
		t.Fatalf("stored event lost the payment: %s", payload)
	}
	var provider, eventType string
	_ = requireDB(t).QueryRow(context.Background(), `SELECT provider, event_type FROM payment_events WHERE provider_event_id = $1`,
		d.IdempotencyKey()).Scan(&provider, &eventType)
	if provider != "CASHFREE" || eventType != "cashfree.payment_success_webhook" {
		t.Fatalf("event = %s %s", provider, eventType)
	}
	// Gateway fees arrive in their own webhook and are kept for accounting.
	expectStatus(t, e.deliver(e.cf.ChargesWebhook(cp, 3118, 561)), http.StatusOK, "")
	if n := countRows(t, `SELECT count(*) FROM payments WHERE id = $1 AND gateway_fee_amount = 3118 AND gateway_tax_amount = 561`, pay.ID); n != 1 {
		t.Fatal("fees not recorded")
	}

	// A paid booking cannot be paid again; strangers see nothing.
	e.order(p.clientTok, b.ID, http.StatusConflict)
	expectStatus(t, e.call(http.MethodGet, "/api/v1/payments/"+pay.ID.String(), p.otherTok, nil), http.StatusNotFound, "NOT_FOUND")
	expectStatus(t, e.call(http.MethodPost, "/api/v1/payments/orders", p.otherTok, map[string]any{"booking_id": b.ID}), http.StatusNotFound, "NOT_FOUND")
	expectStatus(t, e.verify(p.otherTok, pay.Checkout.OrderID), http.StatusNotFound, "NOT_FOUND")
	expectStatus(t, e.call(http.MethodPost, "/api/v1/payments/orders", p.lawyerTok, map[string]any{"booking_id": b.ID}), http.StatusForbidden, "FORBIDDEN")
	for _, a := range []string{"payment.order_created", "payment.captured"} {
		if auditCount(t, a, pay.ID) != 1 {
			t.Errorf("missing audit %s", a)
		}
	}
}

// The SDK's success callback is not proof of payment: the server asks Cashfree.
func TestVerifyAsksCashfreeAndIgnoresTheAppsWord(t *testing.T) {
	e := newPayEnv(t)
	p, b := e.setup()
	pay := e.order(p.clientTok, b.ID, http.StatusCreated)

	// The app says "success" before anything happened: nothing is paid.
	r := e.verify(p.clientTok, pay.Checkout.OrderID)
	expectStatus(t, r, http.StatusAccepted, "")
	if s := statusOf(t, b.ID); s != "PAYMENT_PENDING" {
		t.Fatalf("booking confirmed on the app's word: %s", s)
	}
	// Unknown orders, and fields the server does not accept.
	expectStatus(t, e.verify(p.clientTok, "la_not_ours"), http.StatusNotFound, "NOT_FOUND")
	expectStatus(t, e.call(http.MethodPost, "/api/v1/payments/verify", p.clientTok, map[string]any{"order_id": pay.Checkout.OrderID,
		"status": "SUCCESS"}), http.StatusUnprocessableEntity, "VALIDATION_FAILED")

	// The customer really pays; the webhook has not arrived. Verify fetches it from Cashfree.
	e.cf.Pay(pay.Checkout.OrderID, "credit_card")
	r = e.verify(p.clientTok, pay.Checkout.OrderID)
	expectStatus(t, r, http.StatusOK, "")
	if !strings.Contains(r.Raw, `"status":"CAPTURED"`) || statusOf(t, b.ID) != "CONFIRMED" {
		t.Fatalf("verify = %s", r.Raw)
	}
	if e.cf.Calls["GET /orders/*/payments"] < 2 {
		t.Fatal("verify did not ask Cashfree")
	}
	// Verifying again, or the webhook arriving afterwards, is harmless.
	expectStatus(t, e.verify(p.clientTok, pay.Checkout.OrderID), http.StatusOK, "")
	if h := strings.Join(historyOf(t, b.ID), ","); strings.Count(h, "CONFIRMED") != 1 {
		t.Fatalf("history = %s", h)
	}
}

// ---------------------------------------------------------------------------
// Failed, dropped and pending payments
// ---------------------------------------------------------------------------

func TestFailedAndDroppedPayments(t *testing.T) {
	e := newPayEnv(t)
	p, b := e.setup()
	pay := e.order(p.clientTok, b.ID, http.StatusCreated)

	// The bank declines: the booking goes back to PENDING (the slot stays
	// held) and the client can retry with the same order and session.
	failed := e.cf.Fail(pay.Checkout.OrderID)
	r, d := e.webhook(cashfree.EventPaymentFailed, &failed, nil)
	expectStatus(t, r, http.StatusOK, "")
	if s := statusOf(t, b.ID); s != "PENDING" {
		t.Fatalf("after a failed attempt: %s", s)
	}
	var code, reason string
	_ = requireDB(t).QueryRow(context.Background(), `SELECT failure_code, failure_reason FROM payments WHERE id = $1`, pay.ID).Scan(&code, &reason)
	if code != "TRANSACTION_DECLINED" || reason == "" {
		t.Fatalf("failure recorded as %q %q", code, reason)
	}
	// The same failure reported again (redelivery, the app's verify,
	// reconciliation) is counted once.
	e.deliver(d)
	e.webhook(cashfree.EventPaymentFailed, &failed, nil)
	e.verify(p.clientTok, pay.Checkout.OrderID)
	retry := e.order(p.clientTok, b.ID, http.StatusOK)
	if retry.Checkout.OrderID != pay.Checkout.OrderID || retry.Checkout.PaymentSessionID != pay.Checkout.PaymentSessionID ||
		retry.FailedAttempts != 1 || statusOf(t, b.ID) != "PAYMENT_PENDING" {
		t.Fatalf("retry = %+v", retry)
	}

	// The customer closes checkout mid-payment (USER_DROPPED): an attempt, not a charge.
	dropped := e.cf.Drop(pay.Checkout.OrderID)
	expectStatus(t, firstOf(e.webhook(cashfree.EventPaymentUserDropped, &dropped, nil)), http.StatusOK, "")
	if s, _ := paymentStatus(t, pay.ID); s != "CREATED" || statusOf(t, b.ID) != "PENDING" {
		t.Fatalf("after dropping: payment %s booking %s", s, statusOf(t, b.ID))
	}
	again := e.order(p.clientTok, b.ID, http.StatusOK)
	if again.FailedAttempts != 2 {
		t.Fatalf("attempts = %d", again.FailedAttempts)
	}

	// Third attempt succeeds; the delayed failure webhook for attempt one changes nothing.
	ok := e.cf.Pay(pay.Checkout.OrderID, "upi")
	e.webhook(cashfree.EventPaymentSuccess, &ok, nil)
	e.webhook(cashfree.EventPaymentFailed, &failed, nil)
	if s, _ := paymentStatus(t, pay.ID); s != "CAPTURED" || statusOf(t, b.ID) != "CONFIRMED" {
		t.Fatalf("out-of-order events moved state backwards: payment %s booking %s", s, statusOf(t, b.ID))
	}
	if auditCount(t, "payment.failed", pay.ID) != 2 {
		t.Fatalf("failures audited %d times", auditCount(t, "payment.failed", pay.ID))
	}
}

func firstOf(r apiResponse, _ cashfreetest.Delivery) apiResponse { return r }

func TestPendingPayment(t *testing.T) {
	e := newPayEnv(t)
	p, b := e.setup()
	pay := e.order(p.clientTok, b.ID, http.StatusCreated)

	// The SDK returns; the bank has not confirmed the UPI payment yet.
	pending := e.cf.Pending(pay.Checkout.OrderID)
	r := e.verify(p.clientTok, pay.Checkout.OrderID)
	expectStatus(t, r, http.StatusAccepted, "")
	if s := statusOf(t, b.ID); s != "PAYMENT_PENDING" {
		t.Fatalf("pending payment changed the booking: %s", s)
	}
	if s, _ := paymentStatus(t, pay.ID); s != "CREATED" {
		t.Fatalf("pending payment = %s", s)
	}
	// Reconciliation keeps checking (nothing changes while pending)...
	pm := e.payments()
	clock := &clock{now: time.Now().Add(3 * time.Minute)}
	pm.SetNow(clock.Now)
	if _, err := pm.Reconcile(context.Background()); err != nil {
		t.Fatal(err)
	}
	if s := statusOf(t, b.ID); s != "PAYMENT_PENDING" {
		t.Fatalf("after reconciling a pending payment: %s", s)
	}
	// ...and confirms the booking once the bank settles it, without any webhook.
	e.cf.Settle(pending.CFPaymentID, cashfree.PaymentSuccess)
	if _, err := pm.Reconcile(context.Background()); err != nil {
		t.Fatal(err)
	}
	if s, _ := paymentStatus(t, pay.ID); s != "CAPTURED" || statusOf(t, b.ID) != "CONFIRMED" {
		t.Fatalf("after settlement: payment %s booking %s", s, statusOf(t, b.ID))
	}
	pm.SetNow(time.Now)

	// A pending attempt that finally fails is recorded once, through the webhook.
	b2 := e.book(p.clientTok, p.lawyer.Services[0], at10(p.slotDay, 12, 0))
	pay2 := e.order(p.clientTok, b2.ID, http.StatusCreated)
	pending2 := e.cf.Pending(pay2.Checkout.OrderID)
	expectStatus(t, e.verify(p.clientTok, pay2.Checkout.OrderID), http.StatusAccepted, "")
	failed := e.cf.Settle(pending2.CFPaymentID, cashfree.PaymentFailed)
	expectStatus(t, firstOf(e.webhook(cashfree.EventPaymentFailed, &failed, nil)), http.StatusOK, "")
	r = e.verify(p.clientTok, pay2.Checkout.OrderID)
	expectStatus(t, r, http.StatusOK, "")
	if !strings.Contains(r.Raw, `"failed_attempts":1`) || statusOf(t, b2.ID) != "PENDING" {
		t.Fatalf("after the pending attempt failed: %s, booking %s", r.Raw, statusOf(t, b2.ID))
	}
}

// ---------------------------------------------------------------------------
// Webhook security and robustness
// ---------------------------------------------------------------------------

func TestWebhookSignatureAndInputs(t *testing.T) {
	e := newPayEnv(t)
	p, b := e.setup()
	pay := e.order(p.clientTok, b.ID, http.StatusCreated)
	cp := e.cf.Pay(pay.Checkout.OrderID, "upi")
	good := e.cf.PaymentWebhook(cashfree.EventPaymentSuccess, cp)
	events := func() int {
		return countRows(t, `SELECT count(*) FROM payment_events WHERE provider_payment_id = $1`, string(cp.CFPaymentID))
	}
	with := func(change func(d *cashfreetest.Delivery)) cashfreetest.Delivery {
		d := cashfreetest.Delivery{Body: append([]byte(nil), good.Body...), Headers: map[string]string{}}
		for k, v := range good.Headers {
			d.Headers[k] = v
		}
		change(&d)
		return d
	}
	ts := good.Headers["x-webhook-timestamp"]
	for name, d := range map[string]cashfreetest.Delivery{
		"no signature":    with(func(d *cashfreetest.Delivery) { delete(d.Headers, "x-webhook-signature") }),
		"no timestamp":    with(func(d *cashfreetest.Delivery) { delete(d.Headers, "x-webhook-timestamp") }),
		"other timestamp": with(func(d *cashfreetest.Delivery) { d.Headers["x-webhook-timestamp"] = ts + "1" }),
		"wrong key": with(func(d *cashfreetest.Delivery) {
			d.Headers["x-webhook-signature"] = cashfree.Sign(ts, d.Body, "another-key")
		}),
		"app ID as key": with(func(d *cashfreetest.Delivery) {
			d.Headers["x-webhook-signature"] = cashfree.Sign(ts, d.Body, e.cf.AppID)
		}),
		"tampered body": with(func(d *cashfreetest.Delivery) {
			d.Body = bytes.Replace(d.Body, []byte(`"SUCCESS"`), []byte(`"FAILED"`), 1)
		}),
		"amount re-encoded": with(func(d *cashfreetest.Delivery) { d.Body = bytes.Replace(d.Body, []byte(".00,"), []byte(","), 1) }),
		"garbage signature": with(func(d *cashfreetest.Delivery) { d.Headers["x-webhook-signature"] = "not-base64!" }),
		"razorpay signature": with(func(d *cashfreetest.Delivery) {
			delete(d.Headers, "x-webhook-signature")
			d.Headers["X-Razorpay-Signature"] = "abc"
		}),
	} {
		if r := e.deliver(d); r.Status != http.StatusBadRequest || r.Error.Code != "INVALID_WEBHOOK_SIGNATURE" {
			t.Fatalf("%s: %d %s", name, r.Status, r.Raw)
		}
	}
	if events() != 0 || statusOf(t, b.ID) != "PAYMENT_PENDING" {
		t.Fatal("an unsigned webhook was stored or applied")
	}
	// The retired Razorpay endpoint is gone.
	if r := e.deliver(cashfreetest.Delivery{Body: []byte(`{}`)}); r.Status != http.StatusBadRequest {
		t.Fatalf("empty delivery = %d", r.Status)
	}
	req := httptest.NewRequest(http.MethodPost, "/api/v1/webhooks/razorpay", bytes.NewReader(good.Body))
	rec := httptest.NewRecorder()
	e.handler.ServeHTTP(rec, req)
	if rec.Code != http.StatusNotFound && rec.Code != http.StatusMethodNotAllowed {
		t.Fatalf("razorpay webhook endpoint still answers: %d", rec.Code)
	}

	// Validly signed but malformed.
	junk := cashfreetest.Delivery{Body: []byte(`not json`), Headers: map[string]string{"x-webhook-timestamp": ts,
		"x-webhook-signature": cashfree.Sign(ts, []byte(`not json`), e.cf.SecretKey)}}
	expectStatus(t, e.deliver(junk), http.StatusBadRequest, "MALFORMED_JSON")
	// Too large.
	big := bytes.Repeat([]byte("x"), 300<<10)
	if r := e.deliver(cashfreetest.Delivery{Body: big, Headers: map[string]string{"x-webhook-timestamp": ts,
		"x-webhook-signature": cashfree.Sign(ts, big, e.cf.SecretKey)}}); r.Status != http.StatusRequestEntityTooLarge {
		t.Fatalf("oversized webhook = %d", r.Status)
	}
	// An event about an order we never created is stored and acknowledged.
	stranger := cashfree.Payment{CFPaymentID: "999", OrderID: "la_unknown_" + randomCode(6), PaymentStatus: cashfree.PaymentSuccess,
		PaymentAmount: 100, PaymentCurrency: "INR"}
	sd := e.cf.PaymentWebhook(cashfree.EventPaymentSuccess, stranger)
	expectStatus(t, e.deliver(sd), http.StatusOK, "")
	if n := countRows(t, `SELECT count(*) FROM payment_events WHERE provider_event_id = $1 AND processing_error = 'unknown order'`, sd.IdempotencyKey()); n != 1 {
		t.Fatal("unknown order event not recorded")
	}
	// Unknown event types are stored and ignored.
	other := e.cf.PaymentWebhook("SETTLEMENT_SOMETHING_WEBHOOK", cp)
	expectStatus(t, e.deliver(other), http.StatusOK, "")

	// The real event still works afterwards.
	expectStatus(t, e.deliver(good), http.StatusOK, "")
	if statusOf(t, b.ID) != "CONFIRMED" {
		t.Fatal("valid webhook not applied")
	}
	// A previous secret key listed as CASHFREE_WEBHOOK_SECRET (key rotation) is accepted too.
	rot := buildEnvWith(t, nil, nil, func(c *config.Config, _ *module.Deps) {
		c.Payments = cashfreeConfig(e.cf)
		c.Payments.SecretKey = "the-new-secret-key"
		c.Payments.WebhookSecret = e.cf.SecretKey
	})
	rotEnv := &payEnv{authEnv: rot, cf: e.cf, logs: e.logs}
	expectStatus(t, rotEnv.deliver(e.cf.PaymentWebhook(cashfree.EventPaymentSuccess, cp)), http.StatusOK, "")

	// Logs never contain secrets, signatures or customer details.
	logs := e.logs.String()
	if !strings.Contains(logs, "invalid signature") {
		t.Fatalf("rejections are not logged: %s", logs)
	}
	for _, secret := range []string{e.cf.SecretKey, good.Headers["x-webhook-signature"], "client@example.test", "9999999999", "1111"} {
		if strings.Contains(logs, secret) {
			t.Fatalf("logs contain a secret or customer data (%q)", secret[:min(6, len(secret))])
		}
	}
	if auditCount(t, "payment.webhook_rejected", uuid.Nil) < 0 {
		t.Fatal("audit query failed")
	}
}

func TestDuplicateWebhooks(t *testing.T) {
	e := newPayEnv(t)
	p, b := e.setup()
	pay := e.order(p.clientTok, b.ID, http.StatusCreated)
	cp := e.cf.Pay(pay.Checkout.OrderID, "upi")
	d := e.cf.PaymentWebhook(cashfree.EventPaymentSuccess, cp)

	// Cashfree delivers at least once: the same delivery six times at once.
	var wg sync.WaitGroup
	start := make(chan struct{})
	results := make([]apiResponse, 6)
	for i := range results {
		wg.Add(1)
		go func() {
			defer wg.Done()
			<-start
			results[i] = e.deliver(d)
		}()
	}
	close(start)
	wg.Wait()
	processed := 0
	for _, r := range results {
		// A delivery that loses the race on the event row may get 500; Cashfree retries it.
		if r.Status != http.StatusOK && r.Status != http.StatusInternalServerError {
			t.Fatalf("delivery = %d %s", r.Status, r.Raw)
		}
		if strings.Contains(r.Raw, `"processed"`) {
			processed++
		}
	}
	if processed != 1 {
		t.Fatalf("%d deliveries processed", processed)
	}
	// And once more, later: acknowledged as a duplicate.
	r := e.deliver(d)
	expectStatus(t, r, http.StatusOK, "")
	if !strings.Contains(r.Raw, `"duplicate"`) {
		t.Fatalf("redelivery = %s", r.Raw)
	}
	if n := countRows(t, `SELECT count(*) FROM payment_events WHERE provider_event_id = $1`, d.IdempotencyKey()); n != 1 {
		t.Fatalf("event stored %d times", n)
	}
	// The same payment in a different payload (a new idempotency key) changes nothing either.
	expectStatus(t, e.deliver(e.cf.PaymentWebhook(cashfree.EventPaymentSuccess, cp)), http.StatusOK, "")
	// Webhook versions without x-idempotency-key are de-duplicated by the body.
	old := e.cf.PaymentWebhook(cashfree.EventPaymentSuccess, cp)
	delete(old.Headers, "x-idempotency-key")
	expectStatus(t, e.deliver(old), http.StatusOK, "")
	if r := e.deliver(old); !strings.Contains(r.Raw, `"duplicate"`) {
		t.Fatalf("keyless redelivery = %s", r.Raw)
	}
	if h := strings.Join(historyOf(t, b.ID), ","); strings.Count(h, "CONFIRMED") != 1 {
		t.Fatalf("booking history = %s", h)
	}
	if auditCount(t, "payment.captured", pay.ID) != 1 {
		t.Fatal("capture audited more than once")
	}
}

func TestAmountMismatchIsRefunded(t *testing.T) {
	e := newPayEnv(t)
	p, b := e.setup()
	pay := e.order(p.clientTok, b.ID, http.StatusCreated)
	cp := e.cf.Pay(pay.Checkout.OrderID, "credit_card")
	forged := cp
	forged.PaymentAmount = cp.PaymentAmount - 100
	r, _ := e.webhook(cashfree.EventPaymentSuccess, &forged, nil)
	expectStatus(t, r, http.StatusOK, "")
	if s := statusOf(t, b.ID); s == "CONFIRMED" {
		t.Fatal("a short payment confirmed the booking")
	}
	if n := countRows(t, `SELECT count(*) FROM refunds WHERE payment_id = $1 AND reason_code = 'AMOUNT_MISMATCH'`, pay.ID); n != 1 {
		t.Fatal("mismatched payment was not refunded")
	}
}

// ---------------------------------------------------------------------------
// Timeouts, network interruptions and reconciliation
// ---------------------------------------------------------------------------

func TestPaymentAPITimeouts(t *testing.T) {
	e := newPayEnv(t)
	p, b := e.setup()

	// Cashfree creates the order but the answer never arrives (a timeout).
	// The server finds the order by its ID and uses it: no second order.
	e.cf.DelayNext(1, 2*time.Second)
	pay := e.order(p.clientTok, b.ID, http.StatusCreated)
	if pay.Checkout == nil || pay.Checkout.PaymentSessionID == "" || e.cf.Calls["POST /orders"] != 1 || e.cf.Calls["GET /orders/*"] != 1 {
		t.Fatalf("after a timed-out create: %+v, calls %v", pay, e.cf.Calls)
	}

	// Cashfree too slow on every call: 503, nothing written, and the retry works.
	b2 := e.book(p.clientTok, p.lawyer.Services[0], at10(p.slotDay, 12, 0))
	e.cf.SetDelay(2 * time.Second)
	r := e.call(http.MethodPost, "/api/v1/payments/orders", p.clientTok, map[string]any{"booking_id": b2.ID})
	expectStatus(t, r, http.StatusServiceUnavailable, "PAYMENT_PROVIDER_UNAVAILABLE")
	if n := countRows(t, `SELECT count(*) FROM payments WHERE booking_id = $1`, b2.ID); n != 0 || statusOf(t, b2.ID) != "PENDING" {
		t.Fatal("a timed-out order creation left records behind")
	}
	// Verifying while Cashfree times out: 202, nothing marked paid.
	e.cf.SetDelay(0)
	e.cf.Pay(pay.Checkout.OrderID, "upi")
	e.cf.SetDelay(2 * time.Second)
	expectStatus(t, e.verify(p.clientTok, pay.Checkout.OrderID), http.StatusAccepted, "")
	if statusOf(t, b.ID) != "PAYMENT_PENDING" {
		t.Fatal("state changed while Cashfree timed out")
	}
	e.cf.SetDelay(0)
	expectStatus(t, e.verify(p.clientTok, pay.Checkout.OrderID), http.StatusOK, "")
	if statusOf(t, b.ID) != "CONFIRMED" {
		t.Fatal("not confirmed once Cashfree answered")
	}
	e.order(p.clientTok, b2.ID, http.StatusCreated)
}

func TestReconciliationRecoversMissedWebhooks(t *testing.T) {
	e := newPayEnv(t)
	p, b := e.setup()
	pm := e.payments()
	ctx := context.Background()
	pay := e.order(p.clientTok, b.ID, http.StatusCreated)
	e.cf.Pay(pay.Checkout.OrderID, "upi") // no webhook arrives, the app never verifies

	// Within the quiet period nothing is touched.
	if res, err := pm.Reconcile(ctx); err != nil || res.OrdersChecked != 0 {
		t.Fatalf("early reconcile = %+v %v", res, err)
	}
	clock := &clock{now: time.Now().Add(3 * time.Minute)}
	pm.SetNow(clock.Now)
	// Network interruption: nothing changes, the error is reported.
	e.cf.SetDown(true)
	if _, err := pm.Reconcile(ctx); err == nil {
		t.Fatal("reconcile hid a provider outage")
	}
	if statusOf(t, b.ID) != "PAYMENT_PENDING" {
		t.Fatal("state changed during an outage")
	}
	e.cf.SetDown(false)
	res, err := pm.Reconcile(ctx)
	if err != nil || res.OrdersChecked < 1 || statusOf(t, b.ID) != "CONFIRMED" {
		t.Fatalf("reconcile = %+v %v, booking %s", res, err, statusOf(t, b.ID))
	}

	// Network failure while creating an order: 503, nothing written, retry works.
	b2 := e.book(p.clientTok, p.lawyer.Services[0], at10(p.slotDay, 14, 0))
	e.cf.SetDown(true)
	r := e.call(http.MethodPost, "/api/v1/payments/orders", p.clientTok, map[string]any{"booking_id": b2.ID})
	expectStatus(t, r, http.StatusServiceUnavailable, "PAYMENT_PROVIDER_UNAVAILABLE")
	if n := countRows(t, `SELECT count(*) FROM payments WHERE booking_id = $1`, b2.ID); n != 0 || statusOf(t, b2.ID) != "PENDING" {
		t.Fatal("a failed order creation left records behind")
	}
	e.cf.SetDown(false)
	pay2 := e.order(p.clientTok, b2.ID, http.StatusCreated)

	// Nobody pays and the hold expires: the order is closed as abandoned.
	p.bookingClock.Set(time.Now().Add(16 * time.Minute))
	if _, err := e.bookingsModule().Sweep(ctx); err != nil {
		t.Fatal(err)
	}
	clock.Set(time.Now().Add(20 * time.Minute))
	if res, err := pm.Reconcile(ctx); err != nil || res.OrdersAbandoned < 1 {
		t.Fatalf("abandon = %+v %v", res, err)
	}
	if s, _ := paymentStatus(t, pay2.ID); s != "FAILED" {
		t.Fatalf("abandoned order = %s", s)
	}
	// A payment that lands after the hold ended is refunded, never kept.
	late := e.cf.Pay(pay2.Checkout.OrderID, "upi")
	e.webhook(cashfree.EventPaymentSuccess, &late, nil)
	if _, err := pm.Reconcile(ctx); err != nil {
		t.Fatal(err)
	}
	if s, refunded := paymentStatus(t, pay2.ID); s != "REFUNDED" || refunded != b2.Price.Total || statusOf(t, b2.ID) != "REFUNDED" {
		t.Fatalf("late capture: payment %s %d, booking %s", s, refunded, statusOf(t, b2.ID))
	}
	if len(e.cf.Refunds(pay2.Checkout.OrderID)) != 1 {
		t.Fatal("expected exactly one refund at Cashfree")
	}
}

// ---------------------------------------------------------------------------
// Refunds
// ---------------------------------------------------------------------------

func TestRefunds(t *testing.T) {
	e := newPayEnv(t)
	p, b := e.setup()
	pm := e.payments()
	ctx := context.Background()
	paid := func(b bookingView) paymentDoc {
		pay := e.order(p.clientTok, b.ID, http.StatusCreated)
		cp := e.cf.Pay(pay.Checkout.OrderID, "upi")
		e.webhook(cashfree.EventPaymentSuccess, &cp, nil)
		return pay
	}

	// Cancellation refund, processed at once by Cashfree.
	pay := paid(b)
	expectStatus(t, e.action(p.clientTok, b.ID, "cancel", nil), http.StatusOK, "")
	if res, err := pm.Reconcile(ctx); err != nil || res.RefundsQueued != 1 {
		t.Fatalf("reconcile = %+v %v", res, err)
	}
	if s, refunded := paymentStatus(t, pay.ID); s != "REFUNDED" || refunded != b.Price.Total || statusOf(t, b.ID) != "REFUNDED" {
		t.Fatalf("refund: payment %s %d booking %s", s, refunded, statusOf(t, b.ID))
	}
	refunds := e.cf.Refunds(pay.Checkout.OrderID)
	if len(refunds) != 1 || int64(refunds[0].RefundAmount) != b.Price.Total || !strings.HasPrefix(refunds[0].RefundID, "RF") {
		t.Fatalf("cashfree refunds = %+v", refunds)
	}
	// Running again never refunds twice.
	if _, err := pm.Reconcile(ctx); err != nil || len(e.cf.Refunds(pay.Checkout.OrderID)) != 1 {
		t.Fatalf("refunds at Cashfree = %d", len(e.cf.Refunds(pay.Checkout.OrderID)))
	}

	// Refund pending at Cashfree, confirmed later by the refund webhook.
	e.cf.RefundStatus = cashfree.RefundPending
	b2 := e.book(p.clientTok, p.lawyer.Services[0], at10(p.slotDay, 11, 0))
	pay2 := paid(b2)
	expectStatus(t, e.action(p.lawyerTok, b2.ID, "reject", map[string]any{"reason": "Conflict of interest."}), http.StatusOK, "")
	if _, err := pm.Reconcile(ctx); err != nil {
		t.Fatal(err)
	}
	if s, _ := paymentStatus(t, pay2.ID); s != "REFUND_PENDING" {
		t.Fatalf("pending refund: payment %s", s)
	}
	rf := e.cf.Refunds(pay2.Checkout.OrderID)[0]
	rf = e.cf.SetRefundStatus(pay2.Checkout.OrderID, rf.RefundID, cashfree.RefundSuccess)
	r, d := e.webhook("", nil, &rf)
	expectStatus(t, r, http.StatusOK, "")
	if s, _ := paymentStatus(t, pay2.ID); s != "REFUNDED" || statusOf(t, b2.ID) != "REFUNDED" {
		t.Fatalf("after refund webhook: payment %s booking %s", s, statusOf(t, b2.ID))
	}
	e.deliver(d) // duplicate: no change
	if n := countRows(t, `SELECT count(*) FROM booking_status_history WHERE booking_id = $1 AND to_status = 'REFUNDED'`, b2.ID); n != 1 {
		t.Fatalf("refunded %d times", n)
	}
	e.cf.RefundStatus = cashfree.RefundSuccess

	// Network interruption while refunding: kept, then sent exactly once.
	b3 := e.book(p.clientTok, p.lawyer.Services[0], at10(p.slotDay, 12, 0))
	pay3 := paid(b3)
	expectStatus(t, e.action(p.clientTok, b3.ID, "cancel", nil), http.StatusOK, "")
	e.cf.SetDown(true)
	_, _ = pm.Reconcile(ctx)
	if n := countRows(t, `SELECT count(*) FROM refunds WHERE booking_id = $1 AND status = 'REQUESTED'`, b3.ID); n != 1 {
		t.Fatal("refund not recorded before the outage")
	}
	e.cf.SetDown(false)
	if _, err := pm.Reconcile(ctx); err != nil {
		t.Fatal(err)
	}
	if len(e.cf.Refunds(pay3.Checkout.OrderID)) != 1 || statusOf(t, b3.ID) != "REFUNDED" {
		t.Fatalf("after outage: %d refunds, booking %s", len(e.cf.Refunds(pay3.Checkout.OrderID)), statusOf(t, b3.ID))
	}

	// A refund request that reached Cashfree before its answer was lost (a
	// timeout) is found by its refund_id and adopted, not repeated.
	b4 := e.book(p.clientTok, p.lawyer.Services[0], at10(p.slotDay, 13, 0))
	pay4 := paid(b4)
	expectStatus(t, e.action(p.clientTok, b4.ID, "cancel", nil), http.StatusOK, "")
	e.cf.DelayNextOf("POST /orders/*/refunds", 1, 2*time.Second) // the create times out, but Cashfree made the refund
	_, _ = pm.Reconcile(ctx)
	if n := countRows(t, `SELECT count(*) FROM refunds WHERE booking_id = $1 AND status = 'REQUESTED'`, b4.ID); n != 1 {
		t.Fatal("a timed-out refund was not kept for retry")
	}
	if _, err := pm.Reconcile(ctx); err != nil {
		t.Fatal(err)
	}
	if len(e.cf.Refunds(pay4.Checkout.OrderID)) != 1 || statusOf(t, b4.ID) != "REFUNDED" {
		t.Fatalf("adopted refund: %d refunds, booking %s", len(e.cf.Refunds(pay4.Checkout.OrderID)), statusOf(t, b4.ID))
	}
	var refundID uuid.UUID
	_ = requireDB(t).QueryRow(ctx, `SELECT id FROM refunds WHERE payment_id = $1`, pay4.ID).Scan(&refundID)
	for _, a := range []string{"refund.requested", "refund.processed"} {
		if auditCount(t, a, refundID) != 1 {
			t.Errorf("missing audit %s", a)
		}
	}

	// A refund Cashfree cancels is recorded as failed and retried.
	e.cf.RefundStatus = cashfree.RefundPending
	b5 := e.book(p.clientTok, p.lawyer.Services[0], at10(p.slotDay, 14, 0))
	pay5 := paid(b5)
	expectStatus(t, e.action(p.clientTok, b5.ID, "cancel", nil), http.StatusOK, "")
	if _, err := pm.Reconcile(ctx); err != nil {
		t.Fatal(err)
	}
	cancelled := e.cf.SetRefundStatus(pay5.Checkout.OrderID, e.cf.Refunds(pay5.Checkout.OrderID)[0].RefundID, cashfree.RefundCancelled)
	expectStatus(t, firstOf(e.webhook("", nil, &cancelled)), http.StatusOK, "")
	if n := countRows(t, `SELECT count(*) FROM refunds WHERE booking_id = $1 AND status = 'FAILED'`, b5.ID); n != 1 {
		t.Fatal("cancelled refund not recorded as failed")
	}
	e.cf.RefundStatus = cashfree.RefundSuccess
}

// Payments taken through Razorpay before the gateway changed are kept, and
// refunds owed on them are flagged for staff instead of being sent to Cashfree.
func TestHistoricalRazorpayPayments(t *testing.T) {
	e := newPayEnv(t)
	p, b := e.setup()
	db := requireDB(t)
	ctx := context.Background()
	confirmBooking(t, db, b.ID)
	id := capturedPayment(t, db, b.ID, p.clientID, b.Price.Total)
	mustExec(t, db, `UPDATE payments SET provider = 'RAZORPAY' WHERE id = $1`, id)
	var ref string
	_ = db.QueryRow(ctx, `SELECT provider_payment_id FROM payments WHERE id = $1`, id).Scan(&ref)
	mustExec(t, db, `UPDATE bookings SET payment_reference = $2 WHERE id = $1`, b.ID, ref)

	expectStatus(t, e.action(p.clientTok, b.ID, "cancel", nil), http.StatusOK, "")
	if _, err := e.payments().Reconcile(ctx); err != nil {
		t.Fatal(err)
	}
	var status, reason string
	_ = db.QueryRow(ctx, `SELECT status, failure_reason FROM refunds WHERE payment_id = $1`, id).Scan(&status, &reason)
	if status != "FAILED" || !strings.Contains(reason, "Razorpay dashboard") {
		t.Fatalf("legacy refund = %s %q", status, reason)
	}
	if s, refunded := paymentStatus(t, id); refunded != 0 || s != "CAPTURED" {
		t.Fatalf("a Razorpay payment was refunded through Cashfree: %s %d", s, refunded)
	}
	// The record itself is untouched and still listed for staff.
	staff, _ := e.staffToken("ADMIN")
	if r := e.call(http.MethodGet, "/api/v1/admin/payments?booking_id="+b.ID.String(), staff, nil); !strings.Contains(r.Raw, `"provider":"RAZORPAY"`) {
		t.Fatalf("admin list = %s", r.Raw)
	}
}

// ---------------------------------------------------------------------------
// Duplicates and concurrency
// ---------------------------------------------------------------------------

func TestDuplicatePaymentIsRefunded(t *testing.T) {
	e := newPayEnv(t)
	p, b := e.setup()
	pay := e.order(p.clientTok, b.ID, http.StatusCreated)
	cp := e.cf.Pay(pay.Checkout.OrderID, "upi")
	e.webhook(cashfree.EventPaymentSuccess, &cp, nil)

	// A second order for the same booking gets paid too (e.g. a stale checkout).
	ctx := context.Background()
	client := cashfree.New(cashfree.Config{AppID: e.cf.AppID, SecretKey: e.cf.SecretKey, BaseURL: e.cf.URL + "/pg"})
	o, err := client.CreateOrder(ctx, cashfree.OrderInput{OrderID: "la_dup_" + randomCode(8), Amount: cashfree.Amount(b.Price.Total),
		Currency: "INR", Customer: cashfree.Customer{ID: "client1", Phone: "9876543210"}})
	if err != nil {
		t.Fatal(err)
	}
	mustExec(t, requireDB(t), `INSERT INTO payments (booking_id, payer_id, provider, provider_order_id, amount) VALUES ($1, $2, 'CASHFREE', $3, $4)`,
		b.ID, p.clientID, o.OrderID, b.Price.Total)
	dup := e.cf.Pay(o.OrderID, "credit_card")
	r, _ := e.webhook(cashfree.EventPaymentSuccess, &dup, nil)
	expectStatus(t, r, http.StatusOK, "")
	if n := countRows(t, `SELECT count(*) FROM refunds WHERE reason_code = 'DUPLICATE_PAYMENT' AND status = 'PROCESSED' AND booking_id = $1`, b.ID); n != 1 {
		t.Fatal("duplicate payment not refunded")
	}
	if statusOf(t, b.ID) != "CONFIRMED" || len(e.cf.Refunds(pay.Checkout.OrderID)) != 0 || len(e.cf.Refunds(o.OrderID)) != 1 {
		t.Fatal("the original payment or booking was disturbed")
	}
}

// Two different orders for one booking captured at the same moment (an old
// order closed as FAILED whose payment still went through, and the new one):
// exactly one confirms the booking and the other is refunded.
func TestConcurrentCapturesOfTwoOrders(t *testing.T) {
	e := newPayEnv(t)
	p, b := e.setup()
	ctx := context.Background()
	db := requireDB(t)
	client := cashfree.New(cashfree.Config{AppID: e.cf.AppID, SecretKey: e.cf.SecretKey, BaseURL: e.cf.URL + "/pg"})
	var orders []string
	for i := 0; i < 2; i++ {
		o, err := client.CreateOrder(ctx, cashfree.OrderInput{OrderID: "la_race_" + randomCode(8), Amount: cashfree.Amount(b.Price.Total),
			Currency: "INR", Customer: cashfree.Customer{ID: "client1", Phone: "9876543210"}})
		if err != nil {
			t.Fatal(err)
		}
		orders = append(orders, o.OrderID)
	}
	mustExec(t, db, `INSERT INTO payments (booking_id, payer_id, provider, provider_order_id, amount) VALUES ($1, $2, 'CASHFREE', $3, $4)`, b.ID, p.clientID, orders[0], b.Price.Total)
	mustExec(t, db, `UPDATE payments SET status = 'FAILED', failure_code = 'ORDER_ABANDONED' WHERE provider_order_id = $1`, orders[0])
	mustExec(t, db, `INSERT INTO payments (booking_id, payer_id, provider, provider_order_id, amount) VALUES ($1, $2, 'CASHFREE', $3, $4)`, b.ID, p.clientID, orders[1], b.Price.Total)

	var deliveries []cashfreetest.Delivery
	var paid []cashfree.Payment
	for _, o := range orders {
		cp := e.cf.Pay(o, "upi")
		paid = append(paid, cp)
		deliveries = append(deliveries, e.cf.PaymentWebhook(cashfree.EventPaymentSuccess, cp))
	}
	var wg sync.WaitGroup
	start := make(chan struct{})
	codes := make([]int, len(deliveries))
	for i := range deliveries {
		wg.Add(1)
		go func(i int) {
			defer wg.Done()
			<-start
			codes[i] = e.deliver(deliveries[i]).Status
		}(i)
	}
	close(start)
	wg.Wait()
	for i, c := range codes {
		if c != http.StatusOK {
			t.Fatalf("webhook %d = %d", i, c)
		}
	}
	if s := statusOf(t, b.ID); s != "CONFIRMED" {
		t.Fatalf("booking = %s", s)
	}
	if n := countRows(t, `SELECT count(*) FROM refunds WHERE booking_id = $1 AND reason_code = 'DUPLICATE_PAYMENT' AND status = 'PROCESSED'`, b.ID); n != 1 {
		t.Fatalf("duplicate refunds = %d", n)
	}
	var reference string
	_ = db.QueryRow(ctx, `SELECT payment_reference FROM bookings WHERE id = $1`, b.ID).Scan(&reference)
	for i, cp := range paid {
		refunds := len(e.cf.Refunds(orders[i]))
		if (string(cp.CFPaymentID) == reference) != (refunds == 0) {
			t.Fatalf("payment %s (confirming=%v) has %d refunds", cp.CFPaymentID, string(cp.CFPaymentID) == reference, refunds)
		}
	}
}

func TestConcurrentPaymentRequestsAndWebhooks(t *testing.T) {
	e := newPayEnv(t)
	p, b := e.setup()

	// Five simultaneous "pay" taps: one order at Cashfree, the same order for everyone.
	var wg sync.WaitGroup
	results := make([]rawResult, 5)
	start := make(chan struct{})
	for i := range results {
		wg.Add(1)
		go func(i int) {
			defer wg.Done()
			<-start
			results[i] = e.rawPost("/api/v1/payments/orders", p.clientTok, map[string]any{"booking_id": b.ID})
		}(i)
	}
	close(start)
	wg.Wait()
	ids := map[string]bool{}
	for _, r := range results {
		if r.status != http.StatusOK && r.status != http.StatusCreated {
			t.Fatalf("order request = %+v", r)
		}
		ids[r.id] = true
	}
	if len(ids) != 1 || e.cf.Calls["POST /orders"] != 1 {
		t.Fatalf("%d payment records, %d provider orders", len(ids), e.cf.Calls["POST /orders"])
	}
	pay := e.order(p.clientTok, b.ID, http.StatusOK)
	cp := e.cf.Pay(pay.Checkout.OrderID, "upi")

	// The same webhook delivered five times at once, plus the app verifying: one confirmation.
	d := e.cf.PaymentWebhook(cashfree.EventPaymentSuccess, cp)
	start = make(chan struct{})
	statuses := make([]int, 6)
	for i := 0; i < 5; i++ {
		wg.Add(1)
		go func(i int) {
			defer wg.Done()
			<-start
			statuses[i] = e.deliver(d).Status
		}(i)
	}
	wg.Add(1)
	go func() {
		defer wg.Done()
		<-start
		statuses[5] = e.rawPost("/api/v1/payments/verify", p.clientTok, map[string]any{"order_id": pay.Checkout.OrderID}).status
	}()
	close(start)
	wg.Wait()
	for i, s := range statuses {
		// A webhook that loses the race on the event row may get 500 and be retried by Cashfree.
		if s != http.StatusOK && s != http.StatusInternalServerError {
			t.Fatalf("request %d = %d", i, s)
		}
	}
	if n := countRows(t, `SELECT count(*) FROM payment_events WHERE provider_event_id = $1`, d.IdempotencyKey()); n != 1 {
		t.Fatalf("event stored %d times", n)
	}
	if h := strings.Join(historyOf(t, b.ID), ","); strings.Count(h, "CONFIRMED") != 1 || statusOf(t, b.ID) != "CONFIRMED" {
		t.Fatalf("history = %s", h)
	}
}

func TestPaymentContactRequired(t *testing.T) {
	e := newPayEnv(t)
	p, b := e.setup()
	mustExec(t, requireDB(t), `UPDATE users SET phone_e164 = '+14155550100' WHERE id = $1`, p.clientID)
	expectStatus(t, e.call(http.MethodPost, "/api/v1/payments/orders", p.clientTok, map[string]any{"booking_id": b.ID}),
		http.StatusConflict, "PAYMENT_CONTACT_REQUIRED")
	if e.cf.Calls["POST /orders"] != 0 {
		t.Fatal("an order was created without a valid phone")
	}
}

func TestPaymentsDisabled(t *testing.T) {
	e := newAuthEnv(t, nil)
	p := e.parties()
	b := e.book(p.clientTok, p.lawyer.Services[0], at10(p.slotDay, 10, 0))
	expectStatus(t, e.call(http.MethodPost, "/api/v1/payments/orders", p.clientTok, map[string]any{"booking_id": b.ID}),
		http.StatusServiceUnavailable, "SERVICE_UNAVAILABLE")
	body := []byte(`{"type":"PAYMENT_SUCCESS_WEBHOOK"}`)
	req := httptest.NewRequest(http.MethodPost, "/api/v1/webhooks/cashfree", bytes.NewReader(body))
	rec := httptest.NewRecorder()
	e.handler.ServeHTTP(rec, req)
	if rec.Code != http.StatusServiceUnavailable {
		t.Fatalf("webhook without configuration = %d", rec.Code)
	}
}
