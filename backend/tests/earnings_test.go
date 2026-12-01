//go:build integration

package tests

import (
	"context"
	"net/http"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/internal/payouts"
	"github.com/trilineum/legaladvisory/backend/pkg/cashfree"
	"github.com/trilineum/legaladvisory/backend/pkg/pricing"
)

func (e *payEnv) payoutsModule() *payouts.Module {
	e.t.Helper()
	for _, m := range e.modules {
		if p, ok := m.(*payouts.Module); ok {
			return p
		}
	}
	e.t.Fatal("payouts module not found")
	return nil
}

// charges reads what a booking costs, as fixed when it was made.
type bookingCharges struct {
	Fee, PlatformFee, Tax, Total, Commission int64
}

func chargesOf(t *testing.T, bookingID uuid.UUID) bookingCharges {
	t.Helper()
	var c bookingCharges
	var bps int
	if err := requireDB(t).QueryRow(context.Background(), `SELECT price_amount, platform_fee_amount, tax_amount, total_amount, commission_rate_bps
		FROM bookings WHERE id = $1`, bookingID).Scan(&c.Fee, &c.PlatformFee, &c.Tax, &c.Total, &bps); err != nil {
		t.Fatal(err)
	}
	c.Commission = pricing.Commission(c.Fee, bps)
	return c
}

type earningsDoc struct {
	Balances struct {
		Pending, Available, Total int64
		InPayout                  int64 `json:"in_payout"`
	} `json:"balances"`
	PaidOut  int64 `json:"paid_out"`
	Lifetime struct {
		BookingAmount int64 `json:"booking_amount"`
		PlatformFees  int64 `json:"platform_fees"`
		Refunds       int64 `json:"refunds"`
		Adjustments   int64 `json:"adjustments"`
		Net           int64 `json:"net"`
	} `json:"lifetime"`
	Period struct {
		From string `json:"from"`
		To   string `json:"to"`
		Net  int64  `json:"net"`
	} `json:"period"`
}

func (e *payEnv) earnings(token string) earningsDoc {
	e.t.Helper()
	r := e.call(http.MethodGet, "/api/v1/lawyer/earnings", token, nil)
	expectStatus(e.t, r, http.StatusOK, "")
	var d earningsDoc
	r.decode(e.t, &d)
	return d
}

type txLine struct {
	Type             string  `json:"type"`
	Amount           int64   `json:"amount"`
	BookingReference *string `json:"booking_reference"`
	Description      *string `json:"description"`
}

func (e *payEnv) transactions(token, query string) []txLine {
	e.t.Helper()
	r := e.call(http.MethodGet, "/api/v1/lawyer/transactions?limit=100"+query, token, nil)
	expectStatus(e.t, r, http.StatusOK, "")
	var out struct {
		Items []txLine `json:"items"`
	}
	r.decode(e.t, &out)
	return out.Items
}

// paidByWebhook books and pays through Cashfree's webhook, like production.
func (e *payEnv) paidByWebhook(p *bookingParties, hour int) bookingView {
	e.t.Helper()
	p.bookingClock.Set(time.Now())
	b := e.book(p.clientTok, p.lawyer.Services[0], at10(p.slotDay, hour, 0))
	pay := e.order(p.clientTok, b.ID, http.StatusCreated)
	rp := e.cf.Pay(pay.Checkout.OrderID, "upi")
	r, _ := e.webhook(cashfree.EventPaymentSuccess, &rp, nil)
	expectStatus(e.t, r, http.StatusOK, "")
	e.webhook(cashfree.EventPaymentSuccess, &rp, nil) // a replay records nothing more
	return b
}

func (e *payEnv) completeBooking(p *bookingParties, b bookingView) {
	e.t.Helper()
	expectStatus(e.t, e.action(p.lawyerTok, b.ID, "accept", nil), http.StatusOK, "")
	p.bookingClock.Set(b.StartAt)
	expectStatus(e.t, e.action(p.lawyerTok, b.ID, "start", nil), http.StatusOK, "")
	expectStatus(e.t, e.action(p.lawyerTok, b.ID, "complete", nil), http.StatusOK, "")
}

func (e *payEnv) release(after time.Duration) {
	e.t.Helper()
	pm := e.payoutsModule()
	pm.SetNow(func() time.Time { return time.Now().Add(after) })
	defer pm.SetNow(time.Now)
	if _, err := pm.ReleaseEarnings(context.Background()); err != nil {
		e.t.Fatal(err)
	}
}

// wellAfter is past the release hold of bookings made in these tests, which
// start a few days ahead.
const wellAfter = 30 * 24 * time.Hour

func TestLedgerRecordsEarningsFromPaymentsAndRefunds(t *testing.T) {
	e := newPayEnv(t)
	p := e.parties()
	ctx := context.Background()

	b := e.paidByWebhook(p, 9)
	c := chargesOf(t, b.ID)
	net := c.Fee - c.Commission

	// Captured: the lawyer's share is pending; the parts appear separately.
	d := e.earnings(p.lawyerTok)
	if d.Balances.Pending != net || d.Balances.Available != 0 || d.Lifetime.BookingAmount != c.Fee || d.Lifetime.PlatformFees != -c.Commission {
		t.Fatalf("after capture: %+v", d)
	}
	lines := e.transactions(p.lawyerTok, "")
	if len(lines) != 2 {
		t.Fatalf("lines after capture: %+v", lines)
	}
	for _, l := range lines {
		if l.BookingReference == nil || (l.Type == "BOOKING_AMOUNT") != (l.Amount == c.Fee) || (l.Type == "PLATFORM_FEE") != (l.Amount == -c.Commission) {
			t.Fatalf("line: %+v", l)
		}
	}
	// Every journal balances, and platform accounts get the rest.
	db := requireDB(t)
	var cash, commission, tax int64
	if err := db.QueryRow(ctx, `SELECT
		coalesce(sum(amount) FILTER (WHERE account = 'PLATFORM_CASH'), 0),
		coalesce(sum(amount) FILTER (WHERE account = 'PLATFORM_COMMISSION'), 0),
		coalesce(sum(amount) FILTER (WHERE account = 'PLATFORM_TAX_PAYABLE'), 0)
		FROM ledger_entries WHERE booking_id = $1`, b.ID).Scan(&cash, &commission, &tax); err != nil {
		t.Fatal(err)
	}
	if cash != c.Total || commission != c.Commission+c.PlatformFee || tax != c.Tax {
		t.Fatalf("platform: cash %d commission %d tax %d, charges %+v", cash, commission, tax, c)
	}

	// Not released before it settles, nor before the hold ends.
	e.release(30 * 24 * time.Hour)
	if d := e.earnings(p.lawyerTok); d.Balances.Available != 0 {
		t.Fatalf("released an unfinished booking: %+v", d.Balances)
	}
	e.completeBooking(p, b)
	e.release(time.Hour)
	if d := e.earnings(p.lawyerTok); d.Balances.Available != 0 {
		t.Fatalf("released during the hold: %+v", d.Balances)
	}
	e.release(wellAfter)
	e.release(wellAfter) // once only
	d = e.earnings(p.lawyerTok)
	if d.Balances.Pending != 0 || d.Balances.Available != net || len(e.transactions(p.lawyerTok, "")) != 2 {
		t.Fatalf("after release: %+v", d.Balances)
	}

	// A rejected booking is refunded in full: everything reverses exactly.
	r := e.paidByWebhook(p, 11)
	expectStatus(t, e.action(p.lawyerTok, r.ID, "reject", map[string]any{"reason": "Conflict of interest."}), http.StatusOK, "")
	if _, err := e.payments().Reconcile(ctx); err != nil {
		t.Fatal(err)
	}
	d = e.earnings(p.lawyerTok)
	if d.Balances.Pending != 0 || d.Balances.Available != net || d.Lifetime.Refunds != -c.Fee {
		t.Fatalf("after full refund: %+v", d)
	}
	var left int64
	if err := db.QueryRow(ctx, `SELECT coalesce(sum(CASE direction WHEN 'DEBIT' THEN amount ELSE -amount END), 0)
		FROM ledger_entries WHERE booking_id = $1 AND account IN ('PLATFORM_CASH', 'PLATFORM_COMMISSION', 'PLATFORM_TAX_PAYABLE')`,
		r.ID).Scan(&left); err != nil || left != 0 {
		t.Fatalf("platform after full refund: %d %v", left, err)
	}

	// A late cancellation is half refunded: the lawyer keeps half, in proportion.
	h := e.paidByWebhook(p, 13)
	expectStatus(t, e.action(p.lawyerTok, h.ID, "accept", nil), http.StatusOK, "")
	p.bookingClock.Set(h.StartAt.Add(-3 * time.Hour))
	expectStatus(t, e.action(p.clientTok, h.ID, "cancel", map[string]any{"reason": "Something came up"}), http.StatusOK, "")
	if _, err := e.payments().Reconcile(ctx); err != nil {
		t.Fatal(err)
	}
	var refunded int64
	if err := db.QueryRow(ctx, `SELECT amount FROM refunds WHERE booking_id = $1`, h.ID).Scan(&refunded); err != nil {
		t.Fatal(err)
	}
	refundTax := (2*refunded*c.Tax + c.Total) / (2 * c.Total)
	refundPlatformFee := (2*refunded*c.PlatformFee + c.Total) / (2 * c.Total)
	refundFee := refunded - refundTax - refundPlatformFee
	kept := net - (refundFee - pricing.Commission(refundFee, int(c.Commission*10000/c.Fee)))
	d = e.earnings(p.lawyerTok)
	if d.Balances.Pending != kept {
		t.Fatalf("half refund: pending %d, want %d (refund %d of %d)", d.Balances.Pending, kept, refunded, c.Total)
	}
	// Released once the refund is paid and the hold has passed.
	e.release(wellAfter)
	if d := e.earnings(p.lawyerTok); d.Balances.Pending != 0 || d.Balances.Available != net+kept {
		t.Fatalf("after release of the kept half: %+v", d.Balances)
	}

	// Other people see none of it.
	if d := e.earnings(p.otherLawyer); d.Balances.Total != 0 || d.Lifetime.Net != 0 {
		t.Fatalf("other lawyer: %+v", d)
	}
	expectStatus(t, e.call(http.MethodGet, "/api/v1/lawyer/earnings", p.clientTok, nil), http.StatusForbidden, "FORBIDDEN")
	expectStatus(t, e.call(http.MethodGet, "/api/v1/lawyer/transactions", p.clientTok, nil), http.StatusForbidden, "FORBIDDEN")
	expectStatus(t, e.call(http.MethodGet, "/api/v1/lawyer/earnings?from=2026-13-01", p.lawyerTok, nil), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	expectStatus(t, e.call(http.MethodGet, "/api/v1/lawyer/transactions?type=NONSENSE", p.lawyerTok, nil), http.StatusUnprocessableEntity, "VALIDATION_FAILED")

	// The ledger cannot be edited, even with SQL.
	_, err := db.Exec(ctx, `UPDATE ledger_entries SET amount = amount + 1 WHERE booking_id = $1`, b.ID)
	if err == nil {
		t.Fatal("ledger entry updated")
	}
	_, err = db.Exec(ctx, `DELETE FROM ledger_entries WHERE booking_id = $1`, b.ID)
	if err == nil {
		t.Fatal("ledger entry deleted")
	}
}

// A refund after the earnings were released comes out of the available
// balance, which may go below zero. (Today refunds come before release; a
// dispute decided later would refund after it.)
func TestRefundAfterReleaseComesFromAvailable(t *testing.T) {
	e := newPayEnv(t)
	p := e.parties()
	ctx := context.Background()
	b := e.paidByWebhook(p, 9)
	c := chargesOf(t, b.ID)
	net := c.Fee - c.Commission
	expectStatus(t, e.action(p.lawyerTok, b.ID, "reject", map[string]any{"reason": "Conflict of interest."}), http.StatusOK, "")

	// Release the earnings before the refund is paid, as a later dispute would.
	db := requireDB(t)
	tx, err := db.Begin(ctx)
	if err != nil {
		t.Fatal(err)
	}
	journal, key := uuid.New(), "release:"+b.ID.String()
	for _, l := range [][2]string{{"LAWYER_PENDING", "DEBIT"}, {"LAWYER_AVAILABLE", "CREDIT"}} {
		if _, err := tx.Exec(ctx, `INSERT INTO ledger_entries (journal_id, account, lawyer_id, direction, amount, event_type, booking_id, idempotency_key)
			VALUES ($1, $2, $3, $4, $5, 'EARNING_RELEASED', $6, $7)`, journal, l[0], p.lawyer.ID, l[1], net, b.ID, key); err != nil {
			t.Fatal(err)
		}
	}
	if err := tx.Commit(ctx); err != nil {
		t.Fatal(err)
	}
	if _, err := e.payments().Reconcile(ctx); err != nil {
		t.Fatal(err)
	}
	if d := e.earnings(p.lawyerTok); d.Balances.Pending != 0 || d.Balances.Available != 0 {
		t.Fatalf("after refunding released earnings: %+v", d.Balances)
	}
}

// earnedLawyer has an available balance from one completed, released booking.
func (e *payEnv) earnedLawyer() (*bookingParties, int64) {
	e.t.Helper()
	p := e.parties()
	b := e.paidByWebhook(p, 9)
	e.completeBooking(p, b)
	e.release(wellAfter)
	return p, e.earnings(p.lawyerTok).Balances.Available
}

type payoutDoc struct {
	ID     uuid.UUID `json:"id"`
	Status string    `json:"status"`
	Amount int64     `json:"amount"`
	UTR    *string   `json:"utr"`
}

func (e *payEnv) createPayout(token string, lawyer uuid.UUID, amount *int64, key string) apiResponse {
	e.t.Helper()
	body := map[string]any{"lawyer_id": lawyer, "idempotency_key": key}
	if amount != nil {
		body["amount"] = *amount
	}
	return e.call(http.MethodPost, "/api/v1/admin/payouts", token, body)
}

func (e *payEnv) payoutAction(token string, id uuid.UUID, action string, body any) apiResponse {
	e.t.Helper()
	return e.call(http.MethodPost, "/api/v1/admin/payouts/"+id.String()+"/"+action, token, body)
}

func TestPayoutLifecycle(t *testing.T) {
	e := newPayEnv(t)
	p, available := e.earnedLawyer()
	if available <= 0 {
		t.Fatalf("nothing earned: %d", available)
	}
	maker, _ := e.staffToken("SUPER_ADMIN")
	checker, _ := e.staffToken("SUPER_ADMIN")
	viewer, _ := e.staffToken("ADMIN")
	lawyerID := p.lawyer.ID

	// Who may do what.
	expectStatus(t, e.createPayout(p.lawyerTok, lawyerID, nil, "key-"+uuid.NewString()), http.StatusForbidden, "FORBIDDEN")
	expectStatus(t, e.createPayout(viewer, lawyerID, nil, "key-"+uuid.NewString()), http.StatusForbidden, "FORBIDDEN")
	expectStatus(t, e.call(http.MethodGet, "/api/v1/admin/payouts?lawyer_id="+lawyerID.String(), viewer, nil), http.StatusOK, "")
	expectStatus(t, e.call(http.MethodGet, "/api/v1/admin/payouts", p.lawyerTok, nil), http.StatusForbidden, "FORBIDDEN")

	// The server decides what can be paid.
	tooMuch := available + 1
	expectStatus(t, e.createPayout(maker, lawyerID, &tooMuch, "key-"+uuid.NewString()), http.StatusUnprocessableEntity, payouts.CodeExceedsBalance)
	expectStatus(t, e.createPayout(maker, uuid.New(), nil, "key-"+uuid.NewString()), http.StatusUnprocessableEntity, payouts.CodeNothingToPay)
	expectStatus(t, e.call(http.MethodPost, "/api/v1/admin/payouts", maker, map[string]any{"lawyer_id": lawyerID, "amount": -5, "idempotency_key": "key-12345678"}), // gitleaks:allow (test idempotency key)
		http.StatusUnprocessableEntity, "VALIDATION_FAILED")

	key := "key-" + uuid.NewString()
	r := e.createPayout(maker, lawyerID, nil, key)
	expectStatus(t, r, http.StatusCreated, "")
	var po payoutDoc
	r.decode(t, &po)
	if po.Status != "PENDING" || po.Amount != available {
		t.Fatalf("created: %+v", po)
	}
	// A retry with the same key is the same payout.
	r = e.createPayout(maker, lawyerID, nil, key)
	expectStatus(t, r, http.StatusOK, "")
	var again payoutDoc
	r.decode(t, &again)
	if again.ID != po.ID {
		t.Fatalf("retry made another payout: %s", again.ID)
	}
	if d := e.earnings(p.lawyerTok); d.Balances.Available != 0 || d.Balances.InPayout != available || d.Balances.Total != available {
		t.Fatalf("held: %+v", d.Balances)
	}
	// Nothing more can be paid while it is held.
	expectStatus(t, e.createPayout(maker, lawyerID, nil, "key-"+uuid.NewString()), http.StatusUnprocessableEntity, payouts.CodeNothingToPay)

	// Another person sends it; only in order.
	expectStatus(t, e.payoutAction(checker, po.ID, "complete", map[string]any{"utr": "UTR123456789"}), http.StatusConflict, payouts.CodeInvalidPayout)
	expectStatus(t, e.payoutAction(maker, po.ID, "processing", nil), http.StatusForbidden, payouts.CodeSamePerson)
	expectStatus(t, e.payoutAction(checker, po.ID, "processing", nil), http.StatusOK, "")
	expectStatus(t, e.payoutAction(checker, po.ID, "complete", map[string]any{"utr": "bad utr!"}), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	r = e.payoutAction(checker, po.ID, "complete", map[string]any{"utr": "UTR123456789"})
	expectStatus(t, r, http.StatusOK, "")
	r.decode(t, &po)
	if po.Status != "COMPLETED" || po.UTR == nil {
		t.Fatalf("completed: %+v", po)
	}
	d := e.earnings(p.lawyerTok)
	if d.Balances.Total != 0 || d.PaidOut != available {
		t.Fatalf("after payout: %+v", d)
	}
	lines := e.transactions(p.lawyerTok, "&type=PAYOUT")
	if len(lines) != 1 || lines[0].Amount != -available {
		t.Fatalf("payout line: %+v", lines)
	}
	// The lawyer sees the payout and was told.
	r = e.call(http.MethodGet, "/api/v1/lawyer/payouts", p.lawyerTok, nil)
	expectStatus(t, r, http.StatusOK, "")
	if !strings.Contains(r.Raw, `"COMPLETED"`) || !strings.Contains(r.Raw, "UTR123456789") {
		t.Fatalf("lawyer payouts: %s", r.Raw)
	}
	if types := e.inboxTypes(p.lawyerTok); !strings.Contains(strings.Join(types, ","), "PAYOUT_UPDATE") {
		t.Fatalf("not notified: %v", types)
	}

	// The bank returns it: owed again.
	expectStatus(t, e.payoutAction(checker, po.ID, "reverse", map[string]any{"reason": "no"}), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	expectStatus(t, e.payoutAction(checker, po.ID, "reverse", map[string]any{"reason": "Beneficiary account closed"}), http.StatusOK, "")
	expectStatus(t, e.payoutAction(checker, po.ID, "reverse", map[string]any{"reason": "Beneficiary account closed"}), http.StatusConflict, payouts.CodeInvalidPayout)
	if d := e.earnings(p.lawyerTok); d.Balances.Available != available || d.PaidOut != 0 {
		t.Fatalf("after reversal: %+v", d)
	}

	// A failed payout returns the money too.
	r = e.createPayout(maker, lawyerID, nil, "key-"+uuid.NewString())
	expectStatus(t, r, http.StatusCreated, "")
	r.decode(t, &po)
	expectStatus(t, e.payoutAction(checker, po.ID, "fail", map[string]any{"reason": "IFSC not found"}), http.StatusOK, "")
	if d := e.earnings(p.lawyerTok); d.Balances.Available != available || d.Balances.InPayout != 0 {
		t.Fatalf("after failure: %+v", d.Balances)
	}
	expectStatus(t, e.payoutAction(checker, uuid.New(), "fail", map[string]any{"reason": "IFSC not found"}), http.StatusNotFound, "NOT_FOUND")

	// The database keeps payouts honest too.
	db := requireDB(t)
	ctx := context.Background()
	_, err := db.Exec(ctx, `UPDATE payouts SET amount = amount + 1 WHERE id = $1`, po.ID)
	expectSQLState(t, err, "42501", "changing a payout's amount")
	_, err = db.Exec(ctx, `UPDATE payouts SET status = 'COMPLETED', paid_at = now(), utr = 'UTR999999' WHERE id = $1`, po.ID)
	expectSQLState(t, err, stateCheck, "reviving a failed payout")
}

// Several staff paying the same lawyer at once cannot pay more than is owed.
func TestConcurrentPayoutsCannotOverpay(t *testing.T) {
	e := newPayEnv(t)
	p, available := e.earnedLawyer()
	maker, _ := e.staffToken("SUPER_ADMIN")
	var wg sync.WaitGroup
	results := make([]apiResponse, 12)
	start := make(chan struct{})
	for i := range results {
		wg.Add(1)
		go func(i int) {
			defer wg.Done()
			<-start
			results[i] = e.createPayout(maker, p.lawyer.ID, nil, "race-"+uuid.NewString())
		}(i)
	}
	close(start)
	wg.Wait()
	created := 0
	for _, r := range results {
		switch {
		case r.Status == http.StatusCreated:
			created++
		case r.Status == http.StatusUnprocessableEntity && r.Error.Code == payouts.CodeNothingToPay:
			// Nothing left: a clear answer, not a refused commit.
		default:
			t.Fatalf("results %d %s", r.Status, r.Raw)
		}
	}
	if d := e.earnings(p.lawyerTok); created != 1 || d.Balances.InPayout != available || d.Balances.Available != 0 {
		t.Fatalf("created %d of %d, balances %+v", created, len(results), d.Balances)
	}

	// The database refuses an overdraft even if the code did not.
	ctx := context.Background()
	db := requireDB(t)
	tx, err := db.Begin(ctx)
	if err != nil {
		t.Fatal(err)
	}
	defer func() { _ = tx.Rollback(ctx) }()
	journal, key := uuid.New(), "overdraft-"+uuid.NewString()
	for _, l := range [][2]string{{"LAWYER_AVAILABLE", "DEBIT"}, {"LAWYER_IN_PAYOUT", "CREDIT"}} {
		if _, err := tx.Exec(ctx, `INSERT INTO ledger_entries (journal_id, account, lawyer_id, direction, amount, event_type, idempotency_key)
			VALUES ($1, $2, $3, $4, 100, 'PAYOUT', $5)`, journal, l[0], p.lawyer.ID, l[1], key); err != nil {
			t.Fatal(err)
		}
	}
	expectSQLState(t, tx.Commit(ctx), stateCheck, "payout beyond the available balance")
}

func TestAdjustments(t *testing.T) {
	e := newPayEnv(t)
	p, available := e.earnedLawyer()
	finance, _ := e.staffToken("SUPER_ADMIN")
	viewer, _ := e.staffToken("ADMIN")
	path := "/api/v1/admin/lawyers/" + p.lawyer.ID.String() + "/adjustments"
	body := func(amount int64, reason string) map[string]any {
		return map[string]any{"amount": amount, "reason": reason, "idempotency_key": "adj-" + uuid.NewString()}
	}

	expectStatus(t, e.call(http.MethodPost, path, viewer, body(100, "Goodwill credit for delay")), http.StatusForbidden, "FORBIDDEN")
	expectStatus(t, e.call(http.MethodPost, path, finance, body(0, "Goodwill credit for delay")), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	expectStatus(t, e.call(http.MethodPost, path, finance, body(100, "short")), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	expectStatus(t, e.call(http.MethodPost, "/api/v1/admin/lawyers/"+uuid.NewString()+"/adjustments", finance, body(100, "Goodwill credit for delay")),
		http.StatusNotFound, "NOT_FOUND")

	credit := body(5000, "Goodwill credit for delay")
	expectStatus(t, e.call(http.MethodPost, path, finance, credit), http.StatusOK, "")
	expectStatus(t, e.call(http.MethodPost, path, finance, credit), http.StatusOK, "") // a retry posts once
	expectStatus(t, e.call(http.MethodPost, path, finance, body(-2000, "Recovering an overpayment")), http.StatusOK, "")
	d := e.earnings(p.lawyerTok)
	if d.Balances.Available != available+3000 || d.Lifetime.Adjustments != 3000 {
		t.Fatalf("after adjustments: %+v", d)
	}
	lines := e.transactions(p.lawyerTok, "&type=ADJUSTMENT")
	if len(lines) != 2 || lines[0].Description == nil || *lines[0].Description != "Recovering an overpayment" {
		t.Fatalf("adjustment lines: %+v", lines)
	}
}

func TestReconciliation(t *testing.T) {
	e := newPayEnv(t)
	p, _ := e.earnedLawyer()
	finance, financeID := e.staffToken("SUPER_ADMIN")
	viewer, _ := e.staffToken("ADMIN")
	ctx := context.Background()
	db := requireDB(t)

	// Things that should not happen, planted.
	missed := uuid.New() // a captured payment the ledger never heard of
	p.bookingClock.Set(time.Now())
	unrecorded := e.book(p.clientTok, p.lawyer.Services[0], at10(p.slotDay, 15, 0))
	mustExec(t, db, `INSERT INTO payments (id, booking_id, payer_id, provider_order_id, amount)
		VALUES ($1, $2, $3, $4, $5)`, missed, unrecorded.ID, p.clientID, "order_"+randomCode(14), unrecorded.Price.Total)
	mustExec(t, db, `UPDATE payments SET status = 'CAPTURED', captured_at = now(), provider_payment_id = $2 WHERE id = $1`,
		missed, "pay_"+randomCode(14))
	short := uuid.New() // a payment recorded for less than was captured
	shortBooking := e.book(p.clientTok, p.lawyer.Services[0], at10(p.slotDay, 16, 0))
	mustExec(t, db, `INSERT INTO payments (id, booking_id, payer_id, provider_order_id, amount)
		VALUES ($1, $2, $3, $4, $5)`, short, shortBooking.ID, p.clientID, "order_"+randomCode(14), shortBooking.Price.Total)
	mustExec(t, db, `UPDATE payments SET status = 'CAPTURED', captured_at = now(), provider_payment_id = $2 WHERE id = $1`,
		short, "pay_"+randomCode(14))
	tx, err := db.Begin(ctx)
	if err != nil {
		t.Fatal(err)
	}
	journal, key := uuid.New(), "short-"+uuid.NewString()
	for _, l := range [][2]string{{"PLATFORM_CASH", "DEBIT"}, {"PLATFORM_REFUNDS", "CREDIT"}} {
		if _, err := tx.Exec(ctx, `INSERT INTO ledger_entries (journal_id, account, direction, amount, event_type, payment_id, idempotency_key)
			VALUES ($1, $2, $3, $4, 'PAYMENT_CAPTURED', $5, $6)`, journal, l[0], l[1], shortBooking.Price.Total-1, short, key); err != nil {
			t.Fatal(err)
		}
	}
	if err := tx.Commit(ctx); err != nil {
		t.Fatal(err)
	}
	_, checkerID := e.staffToken("SUPER_ADMIN")
	unpaid := uuid.New() // completed, but the money never left the ledger
	mustExec(t, db, `INSERT INTO payouts (id, lawyer_id, amount, status, created_by, approved_by, approved_at, processing_at, paid_at, utr,
			idempotency_key)
		VALUES ($1, $2, 500, 'COMPLETED', $3, $4, now(), now(), now(), 'UTR7777777', $5)`, unpaid, p.lawyer.ID, financeID, checkerID,
		"unpaid-"+uuid.NewString())
	stray := uuid.New() // a payout with no ledger entries
	mustExec(t, db, `INSERT INTO payouts (id, lawyer_id, amount, created_by, idempotency_key) VALUES ($1, $2, 1234, $3, $4)`,
		stray, p.lawyer.ID, financeID, "stray-"+uuid.NewString())
	expectStatus(t, e.call(http.MethodPost, "/api/v1/admin/lawyers/"+p.lawyer.ID.String()+"/adjustments", finance,
		map[string]any{"amount": -100000000, "reason": "Recover a large overpayment", "idempotency_key": "neg-" + uuid.NewString()}), http.StatusOK, "")

	expectStatus(t, e.call(http.MethodPost, "/api/v1/admin/ledger/reconciliation", viewer, nil), http.StatusForbidden, "FORBIDDEN")
	r := e.call(http.MethodPost, "/api/v1/admin/ledger/reconciliation", finance, nil)
	expectStatus(t, r, http.StatusOK, "")
	var run struct {
		ID      uuid.UUID      `json:"id"`
		Checked map[string]int `json:"checked"`
		Issues  []struct {
			Kind     string     `json:"kind"`
			ID       *uuid.UUID `json:"id"`
			LawyerID *uuid.UUID `json:"lawyer_id"`
		} `json:"issues"`
	}
	r.decode(t, &run)
	found := map[string]bool{}
	for _, i := range run.Issues {
		switch {
		case i.Kind == payouts.IssuePaymentMissing && i.ID != nil && *i.ID == missed:
			found["payment"] = true
		case i.Kind == payouts.IssuePayoutMismatch && i.ID != nil && *i.ID == stray:
			found["payout"] = true
		case i.Kind == payouts.IssuePayoutMismatch && i.ID != nil && *i.ID == unpaid:
			found["completed"] = true
		case i.Kind == payouts.IssuePaymentAmount && i.ID != nil && *i.ID == short:
			found["amount"] = true
		case i.Kind == payouts.IssueNegativeBalance && i.LawyerID != nil && *i.LawyerID == p.lawyer.ID:
			found["negative"] = true
		case i.Kind == payouts.IssueJournalUnbalanced:
			t.Fatalf("unbalanced journal: %+v", i)
		}
		// This lawyer's real payments reconcile.
		if i.Kind == payouts.IssuePaymentMissing && i.ID != nil && *i.ID != missed {
			var lawyer uuid.UUID
			_ = db.QueryRow(ctx, `SELECT b.lawyer_id FROM payments p JOIN bookings b ON b.id = p.booking_id WHERE p.id = $1`, *i.ID).Scan(&lawyer)
			if lawyer == p.lawyer.ID {
				t.Fatalf("a real payment is missing from the ledger: %s", *i.ID)
			}
		}
	}
	if len(found) != 5 || run.Checked["payments"] == 0 {
		t.Fatalf("found %v, checked %v", found, run.Checked)
	}
	if strings.Contains(r.Raw, "Recover a large") {
		t.Fatal("reconciliation exposes adjustment reasons")
	}

	r = e.call(http.MethodGet, "/api/v1/admin/ledger/reconciliation", viewer, nil)
	expectStatus(t, r, http.StatusOK, "")
	if !strings.Contains(r.Raw, run.ID.String()) {
		t.Fatalf("run not listed: %s", r.Raw)
	}
}
