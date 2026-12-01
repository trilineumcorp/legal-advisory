package payments

import (
	"context"
	"encoding/hex"
	"errors"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/internal/bookings"
	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
	"github.com/trilineum/legaladvisory/backend/pkg/cashfree"
	"github.com/trilineum/legaladvisory/backend/pkg/notify"
)

// Payment statuses (docs/PAYMENTS.md). AUTHORIZED appears only on
// historical Razorpay rows: Cashfree captures successful payments itself.
const (
	StatusCreated       = "CREATED"
	StatusAuthorized    = "AUTHORIZED"
	StatusCaptured      = "CAPTURED"
	StatusFailed        = "FAILED"
	StatusRefundPending = "REFUND_PENDING"
	StatusRefunded      = "REFUNDED"
)

// Payment gateways a payments row can belong to. New payments are Cashfree's;
// RAZORPAY rows are history from before the gateway changed.
const (
	ProviderCashfree = "CASHFREE"
	ProviderRazorpay = "RAZORPAY"
)

// payment is a payments row.
type payment struct {
	ID, BookingID, PayerID uuid.UUID
	Provider               string
	OrderID                string
	ProviderPaymentID      *string
	SessionID              *string
	Amount, RefundedAmount int64
	Currency, Status       string
	Method                 *string
	FailureCode            *string
	FailedAttempts         int
	CapturedAt             *time.Time
	CreatedAt, UpdatedAt   time.Time
}

const paymentCols = `id, booking_id, payer_id, provider, provider_order_id, provider_payment_id, provider_session_id, amount,
	refunded_amount, currency, status, method, failure_code, failed_attempts, captured_at, created_at, updated_at`

func scanPayment(row pgx.Row) (*payment, error) {
	var p payment
	err := row.Scan(&p.ID, &p.BookingID, &p.PayerID, &p.Provider, &p.OrderID, &p.ProviderPaymentID, &p.SessionID, &p.Amount,
		&p.RefundedAmount, &p.Currency, &p.Status, &p.Method, &p.FailureCode, &p.FailedAttempts, &p.CapturedAt, &p.CreatedAt, &p.UpdatedAt)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, nil
	}
	return &p, err
}

// orderIDFor is the Cashfree order_id of a payment: derived from the
// payment's own ID, so a create that timed out can be retried with the same
// order_id (Cashfree answers 409 and the existing order is used).
func orderIDFor(id uuid.UUID) string { return "la_" + hex.EncodeToString(id[:]) }

func (m *Module) paymentByOrder(ctx context.Context, orderID string, lock bool) (*payment, error) {
	q := `SELECT ` + paymentCols + ` FROM payments WHERE provider = 'CASHFREE' AND provider_order_id = $1`
	if lock {
		q += ` FOR UPDATE`
	}
	return scanPayment(m.db(ctx).QueryRow(ctx, q, orderID))
}

func (m *Module) paymentByID(ctx context.Context, id uuid.UUID, lock bool) (*payment, error) {
	q := `SELECT ` + paymentCols + ` FROM payments WHERE id = $1`
	if lock {
		q += ` FOR UPDATE`
	}
	return scanPayment(m.db(ctx).QueryRow(ctx, q, id))
}

// errUnknownOrder marks events about orders this platform did not create.
var errUnknownOrder = errors.New("payments: unknown order")

// outcome tells the caller what to do after the transaction commits.
type outcome struct {
	sendRefunds   []uuid.UUID
	bookingStatus string
	pending       bool // the attempt is still being processed by the bank
}

// applyProviderPayment brings our records in line with a payment attempt as
// Cashfree reports it (webhook, the order's payments, or reconciliation). It
// runs inside the caller's transaction with the payment row locked, is
// idempotent, and never moves a status backwards, so duplicate, delayed and
// out-of-order reports are harmless.
func (m *Module) applyProviderPayment(ctx context.Context, cp *cashfree.Payment, source string) (*outcome, error) {
	out := &outcome{}
	row, err := m.paymentByOrder(ctx, cp.OrderID, true)
	if err != nil {
		return nil, err
	}
	if row == nil {
		return nil, errUnknownOrder
	}
	switch cp.PaymentStatus {
	case cashfree.PaymentSuccess:
		return out, m.onCaptured(ctx, row, cp, source, out)
	case cashfree.PaymentFailed, cashfree.PaymentUserDropped, cashfree.PaymentCancelled, cashfree.PaymentVoid:
		return out, m.onFailed(ctx, row, cp, source)
	}
	// PENDING, NOT_ATTEMPTED, FLAGGED: not final. Nothing changes; a webhook
	// or reconciliation reports the outcome.
	out.pending = true
	return out, nil
}

func (m *Module) onCaptured(ctx context.Context, row *payment, cp *cashfree.Payment, source string, out *outcome) error {
	cfID := string(cp.CFPaymentID)
	if row.Status == StatusCaptured || row.Status == StatusRefundPending || row.Status == StatusRefunded {
		// The same payment again is a duplicate or delayed report. Cashfree
		// accepts one successful payment per order, so a different one is not
		// expected; if it ever happens it is recorded for staff to refund.
		if row.ProviderPaymentID != nil && *row.ProviderPaymentID != cfID {
			return m.recordExtraCapture(ctx, row, cp, source)
		}
		return nil
	}
	if err := m.setStatus(ctx, row, StatusCaptured, map[string]any{"provider_payment_id": cfID, "captured_at": m.now(),
		"method": method(cp.PaymentGroup)}); err != nil {
		return err
	}
	amount := int64(cp.PaymentAmount)
	if err := m.record(ctx, "payment.captured", row, map[string]any{"source": source, "amount": amount}); err != nil {
		return err
	}
	// Money that cannot go to the booking is recorded as owed back to the
	// client, then refunded in full.
	giveBack := func(refund int64, code, why string) error {
		if err := m.ledger.UnallocatedCapture(ctx, row.ID, amount); err != nil {
			return err
		}
		id, err := m.requestRefund(ctx, row, refund, code, why)
		out.sendRefunds = append(out.sendRefunds, id)
		return err
	}
	// The order amount is the booking total, so a mismatch means something
	// is badly wrong: keep the money safe by refunding it.
	if amount != row.Amount || !strings.EqualFold(cp.PaymentCurrency, row.Currency) {
		return giveBack(min(amount, row.Amount), "AMOUNT_MISMATCH", "captured amount differs from the order")
	}
	// A second successful payment for the same booking (another order) is refunded in full.
	var others int
	if err := m.db(ctx).QueryRow(ctx, `SELECT count(*) FROM payments WHERE booking_id = $1 AND id <> $2
		AND status IN ('CAPTURED', 'REFUND_PENDING', 'REFUNDED')`, row.BookingID, row.ID).Scan(&others); err != nil {
		return err
	}
	if others > 0 {
		return giveBack(row.Amount, "DUPLICATE_PAYMENT", "the booking was already paid")
	}
	status, err := m.bookings.PaymentCaptured(ctx, row.BookingID, amount, row.Currency, cfID)
	switch {
	case errors.Is(err, bookings.ErrPaymentMismatch):
		return giveBack(row.Amount, "AMOUNT_MISMATCH", "captured amount differs from the booking total")
	case errors.Is(err, bookings.ErrAlreadyPaid):
		// Another order's capture won the race on the booking row.
		return giveBack(row.Amount, "DUPLICATE_PAYMENT", "the booking was already paid")
	case err != nil:
		return err
	}
	out.bookingStatus = status
	// The booking took the money (a capture after it ended is refunded by
	// the booking, through the ledger like any other refund).
	if err := m.ledger.BookingPaymentCaptured(ctx, row.ID, row.BookingID, amount); err != nil {
		return err
	}
	if status != bookings.StatusConfirmed {
		return nil
	}
	return m.deps.Notify.Notify(ctx, notify.Event{UserID: row.PayerID, Type: notify.PaymentSuccess, BookingID: &row.BookingID,
		DedupeKey: string(notify.PaymentSuccess) + ":" + row.ID.String()})
}

// onFailed records a failed (or abandoned) attempt once per cf_payment_id.
// The order stays open: Cashfree allows another attempt on it until one
// succeeds, so the client retries with the same checkout while the hold lasts.
func (m *Module) onFailed(ctx context.Context, row *payment, cp *cashfree.Payment, source string) error {
	if row.Status != StatusCreated {
		return nil // a later attempt succeeded, or the order is closed: a late failure changes nothing
	}
	code, reason := "PAYMENT_"+cp.PaymentStatus, "payment "+strings.ToLower(strings.ReplaceAll(cp.PaymentStatus, "_", " "))
	if d := cp.ErrorDetails; d != nil {
		if d.ErrorCode != "" {
			code = d.ErrorCode
		}
		if d.ErrorDescription != "" {
			reason = d.ErrorDescription
		}
	} else if cp.PaymentMessage != "" {
		reason = cp.PaymentMessage
	}
	tag, err := m.db(ctx).Exec(ctx, `UPDATE payments SET failed_attempts = failed_attempts + 1, failure_code = $2, failure_reason = $3,
		failed_attempt_ids = array_append(failed_attempt_ids, $4) WHERE id = $1 AND NOT ($4 = ANY (failed_attempt_ids))`,
		row.ID, truncate(code, 100), truncate(reason, 500), string(cp.CFPaymentID))
	if err != nil || tag.RowsAffected() == 0 {
		return err // already counted
	}
	if err := m.bookings.PaymentFailed(ctx, row.BookingID); err != nil {
		return err
	}
	if err := m.deps.Notify.Notify(ctx, notify.Event{UserID: row.PayerID, Type: notify.PaymentFailed, BookingID: &row.BookingID,
		DedupeKey: string(notify.PaymentFailed) + ":" + string(cp.CFPaymentID)}); err != nil {
		return err
	}
	return m.record(ctx, "payment.failed", row, map[string]any{"source": source, "failure_code": code})
}

// setStatus moves a locked payment to a new status with extra columns.
func (m *Module) setStatus(ctx context.Context, row *payment, to string, sets map[string]any) error {
	q := `UPDATE payments SET status = $2, version = version + 1, last_reconciled_at = now()`
	args := []any{row.ID, to}
	for col, v := range sets {
		args = append(args, v)
		q += `, ` + col + ` = $` + itoa(len(args))
	}
	if _, err := m.db(ctx).Exec(ctx, q+` WHERE id = $1`, args...); err != nil {
		return err
	}
	row.Status = to
	if pid, ok := sets["provider_payment_id"].(string); ok {
		row.ProviderPaymentID = &pid
	}
	return nil
}

func (m *Module) record(ctx context.Context, action string, row *payment, changes map[string]any) error {
	if changes == nil {
		changes = map[string]any{}
	}
	changes["booking_id"] = row.BookingID
	changes["status"] = row.Status
	changes["provider"] = row.Provider
	return m.audit.Record(ctx, auditlog.Entry{Action: action, ResourceType: "payment", ResourceID: auditlog.ID(row.ID), Changes: changes})
}

// method maps Cashfree's payment_group to ours. Nothing else about the
// instrument (card number, UPI ID, bank) is ever stored.
func method(group string) *string {
	g := strings.ToLower(group)
	v := "OTHER"
	switch {
	case g == "":
		return nil
	case strings.HasSuffix(g, "emi"):
		v = "EMI"
	case strings.HasPrefix(g, "upi"):
		v = "UPI"
	case strings.HasSuffix(g, "_card"):
		v = "CARD"
	case g == "net_banking":
		v = "NETBANKING"
	case g == "wallet":
		v = "WALLET"
	}
	return &v
}

func truncate(s string, n int) string {
	if len(s) <= n {
		return s
	}
	return s[:n]
}

func itoa(n int) string {
	const digits = "0123456789"
	if n < 10 {
		return digits[n : n+1]
	}
	return itoa(n/10) + digits[n%10:n%10+1]
}
