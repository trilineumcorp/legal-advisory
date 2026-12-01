package payments

import (
	"context"
	"encoding/hex"
	"errors"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
	"github.com/trilineum/legaladvisory/backend/pkg/cashfree"
	"github.com/trilineum/legaladvisory/backend/pkg/notify"
)

// Refunds. A refund is recorded first (REQUESTED), then sent to Cashfree
// (INITIATED), then confirmed (PROCESSED) by webhook or by reconciliation.
// Cashfree refunds belong to an order and carry the merchant's own
// refund_id: ours is "RF" + the refund's ID, so before sending (and when
// retrying after a network failure) the refund is looked up by that ID and
// adopted instead of being created twice. The request also carries an
// x-idempotency-key.

const maxRefundAttempts = 3

type refundRow struct {
	ID, PaymentID, BookingID uuid.UUID
	ProviderRefundID         *string
	Amount                   int64
	ReasonCode, Status       string
}

func (m *Module) refundByID(ctx context.Context, id uuid.UUID, lock bool) (*refundRow, error) {
	q := `SELECT id, payment_id, booking_id, provider_refund_id, amount, reason_code, status FROM refunds WHERE id = $1`
	if lock {
		q += ` FOR UPDATE`
	}
	var r refundRow
	err := m.db(ctx).QueryRow(ctx, q, id).Scan(&r.ID, &r.PaymentID, &r.BookingID, &r.ProviderRefundID, &r.Amount, &r.ReasonCode, &r.Status)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, nil
	}
	return &r, err
}

// requestRefund records a refund for a locked, captured payment and marks
// the payment REFUND_PENDING. The caller sends it after commit.
func (m *Module) requestRefund(ctx context.Context, p *payment, amount int64, reasonCode, note string) (uuid.UUID, error) {
	id, err := uuid.NewV7()
	if err != nil {
		return uuid.Nil, err
	}
	if _, err := m.db(ctx).Exec(ctx, `INSERT INTO refunds (id, payment_id, booking_id, amount, currency, reason_code, reason_note, idempotency_key)
		VALUES ($1, $2, $3, $4, $5, $6, $7, $8)`, id, p.ID, p.BookingID, amount, p.Currency, reasonCode, note, "refund_"+id.String()); err != nil {
		return uuid.Nil, err
	}
	if p.Status != StatusRefundPending {
		if err := m.setStatus(ctx, p, StatusRefundPending, nil); err != nil {
			return uuid.Nil, err
		}
	}
	return id, m.audit.Record(ctx, auditlog.Entry{Action: "refund.requested", ResourceType: "refund", ResourceID: auditlog.ID(id),
		Changes: map[string]any{"payment_id": p.ID, "booking_id": p.BookingID, "amount": amount, "reason": reasonCode}})
}

// refundRef is the refund_id sent to Cashfree for one of our refunds
// (letters and digits, 34 characters).
func refundRef(id uuid.UUID) string { return "RF" + hex.EncodeToString(id[:]) }

// refundIDFromRef reverses refundRef.
func refundIDFromRef(ref string) (uuid.UUID, bool) {
	b, err := hex.DecodeString(strings.TrimPrefix(ref, "RF"))
	if !strings.HasPrefix(ref, "RF") || err != nil || len(b) != 16 {
		return uuid.Nil, false
	}
	id, err := uuid.FromBytes(b)
	return id, err == nil
}

// sendRefund sends a REQUESTED refund to Cashfree (idempotently).
func (m *Module) sendRefund(ctx context.Context, id uuid.UUID) error {
	return m.deps.Tx.WithTx(ctx, func(ctx context.Context) error {
		rf, err := m.refundByID(ctx, id, true)
		if err != nil || rf == nil || rf.Status != "REQUESTED" {
			return err
		}
		p, err := m.paymentByID(ctx, rf.PaymentID, true)
		if err != nil || p == nil {
			return err
		}
		if p.Provider != ProviderCashfree {
			// A payment taken through Razorpay before the gateway changed:
			// Razorpay is no longer connected, so staff refund it there.
			return m.failRefund(ctx, rf, p, "paid through Razorpay before the gateway changed: refund it from the Razorpay dashboard")
		}
		ref := refundRef(rf.ID)
		// Adopt a refund an earlier, interrupted attempt already created.
		sent, err := m.gateway.GetRefund(ctx, p.OrderID, ref)
		if errors.Is(err, cashfree.ErrNotFound) {
			sent, err = m.gateway.CreateRefund(ctx, p.OrderID, cashfree.RefundInput{RefundID: ref, Amount: cashfree.Amount(rf.Amount),
				Note: refundNote(rf.ReasonCode), Idempotency: rf.ID.String()})
		}
		var apiErr *cashfree.APIError
		if errors.As(err, &apiErr) {
			return m.failRefund(ctx, rf, p, "Cashfree refused the refund: "+apiErr.Code)
		}
		if errors.Is(err, cashfree.ErrNotFound) {
			return m.failRefund(ctx, rf, p, "the order was not found at Cashfree")
		}
		if err != nil {
			return err // provider unreachable: stays REQUESTED, retried later
		}
		if _, err := m.db(ctx).Exec(ctx, `UPDATE refunds SET status = 'INITIATED', provider_refund_id = $2 WHERE id = $1`,
			rf.ID, string(sent.CFRefundID)); err != nil {
			return err
		}
		cf := string(sent.CFRefundID)
		rf.Status, rf.ProviderRefundID = "INITIATED", &cf
		return m.settleRefund(ctx, rf, p, sent.RefundStatus, "send")
	})
}

// refundNote is the refund_note sent to Cashfree (3-100 characters, no
// personal details).
func refundNote(reasonCode string) string {
	return truncate("Legal Advisory refund: "+strings.ToLower(strings.ReplaceAll(reasonCode, "_", " ")), 100)
}

// applyProviderRefund applies a refund status reported by Cashfree.
func (m *Module) applyProviderRefund(ctx context.Context, r *cashfree.Refund, source string) error {
	var id uuid.UUID
	err := m.db(ctx).QueryRow(ctx, `SELECT id FROM refunds WHERE provider_refund_id = $1`, string(r.CFRefundID)).Scan(&id)
	if errors.Is(err, pgx.ErrNoRows) {
		var ok bool
		if id, ok = refundIDFromRef(r.RefundID); !ok {
			return nil // a refund made outside the platform (dashboard): nothing to update
		}
	} else if err != nil {
		return err
	}
	rf, err := m.refundByID(ctx, id, true)
	if err != nil || rf == nil {
		return err
	}
	p, err := m.paymentByID(ctx, rf.PaymentID, true)
	if err != nil || p == nil {
		return err
	}
	if rf.ProviderRefundID == nil {
		if _, err := m.db(ctx).Exec(ctx, `UPDATE refunds SET status = 'INITIATED', provider_refund_id = $2 WHERE id = $1 AND status = 'REQUESTED'`,
			rf.ID, string(r.CFRefundID)); err != nil {
			return err
		}
		rf.Status = "INITIATED"
	}
	return m.settleRefund(ctx, rf, p, r.RefundStatus, source)
}

// settleRefund finishes an INITIATED refund once Cashfree reports it.
func (m *Module) settleRefund(ctx context.Context, rf *refundRow, p *payment, providerStatus, source string) error {
	if rf.Status != "INITIATED" {
		return nil // already settled (duplicate event)
	}
	switch providerStatus {
	case cashfree.RefundSuccess:
		if _, err := m.db(ctx).Exec(ctx, `UPDATE refunds SET status = 'PROCESSED', processed_at = $2 WHERE id = $1`, rf.ID, m.now()); err != nil {
			return err
		}
		if _, err := m.db(ctx).Exec(ctx, `UPDATE payments SET refunded_amount = refunded_amount + $2 WHERE id = $1`, p.ID, rf.Amount); err != nil {
			return err
		}
		if err := m.closeRefundPending(ctx, p); err != nil {
			return err
		}
		if rf.ReasonCode == "BOOKING_REFUND" {
			if err := m.ledger.BookingRefund(ctx, rf.ID, p.ID, rf.BookingID, rf.Amount); err != nil {
				return err
			}
			if err := m.bookings.RefundCompleted(ctx, rf.BookingID); err != nil {
				return err
			}
		} else if err := m.ledger.UnallocatedRefund(ctx, rf.ID, p.ID, rf.Amount); err != nil {
			return err
		}
		if err := m.deps.Notify.Notify(ctx, notify.Event{UserID: p.PayerID, Type: notify.RefundProcessed, BookingID: &rf.BookingID,
			DedupeKey: string(notify.RefundProcessed) + ":" + rf.ID.String()}); err != nil {
			return err
		}
		return m.audit.Record(ctx, auditlog.Entry{Action: "refund.processed", ResourceType: "refund", ResourceID: auditlog.ID(rf.ID),
			Changes: map[string]any{"payment_id": p.ID, "amount": rf.Amount, "source": source}})
	case cashfree.RefundCancelled, cashfree.RefundRejected:
		return m.failRefund(ctx, rf, p, "refund "+strings.ToLower(providerStatus)+" by Cashfree")
	}
	return nil // PENDING, PENDING_APPROVAL, ONHOLD: wait for the webhook or the next reconciliation
}

func (m *Module) failRefund(ctx context.Context, rf *refundRow, p *payment, reason string) error {
	if _, err := m.db(ctx).Exec(ctx, `UPDATE refunds SET status = 'FAILED', failed_at = $2, failure_reason = $3 WHERE id = $1`,
		rf.ID, m.now(), truncate(reason, 500)); err != nil {
		return err
	}
	if err := m.closeRefundPending(ctx, p); err != nil {
		return err
	}
	m.warn(ctx, "refund failed", "refund_id", rf.ID)
	return m.audit.Record(ctx, auditlog.Entry{Action: "refund.failed", Outcome: auditlog.Failure, ResourceType: "refund",
		ResourceID: auditlog.ID(rf.ID), Changes: map[string]any{"payment_id": p.ID, "amount": rf.Amount}})
}

// closeRefundPending moves a payment out of REFUND_PENDING once no refund
// is in flight: REFUNDED if anything was refunded, otherwise back to CAPTURED.
func (m *Module) closeRefundPending(ctx context.Context, p *payment) error {
	var inFlight int
	var refunded int64
	if err := m.db(ctx).QueryRow(ctx, `SELECT
		(SELECT count(*) FROM refunds WHERE payment_id = $1 AND status IN ('REQUESTED', 'INITIATED')),
		(SELECT refunded_amount FROM payments WHERE id = $1)`, p.ID).Scan(&inFlight, &refunded); err != nil {
		return err
	}
	if inFlight > 0 || p.Status != StatusRefundPending {
		return nil
	}
	to := StatusCaptured
	if refunded > 0 {
		to = StatusRefunded
	}
	return m.setStatus(ctx, p, to, nil)
}

// queueBookingRefunds creates refunds for bookings in REFUND_PENDING that
// have none in flight, against the payment that confirmed the booking.
func (m *Module) queueBookingRefunds(ctx context.Context) ([]uuid.UUID, error) {
	due, err := m.bookings.RefundsDue(ctx, 100)
	if err != nil {
		return nil, err
	}
	var ids []uuid.UUID
	for _, d := range due {
		err := m.deps.Tx.WithTx(ctx, func(ctx context.Context) error {
			bk, err := m.bookings.Payable(ctx, d.BookingID)
			if err != nil || bk == nil || bk.PaymentReference == nil {
				return err
			}
			p, err := scanPayment(m.db(ctx).QueryRow(ctx, `SELECT `+paymentCols+` FROM payments
				WHERE booking_id = $1 AND provider_payment_id = $2 FOR UPDATE`, d.BookingID, *bk.PaymentReference))
			if err != nil || p == nil {
				return err
			}
			var open, failed int
			if err := m.db(ctx).QueryRow(ctx, `SELECT
				count(*) FILTER (WHERE status <> 'FAILED'), count(*) FILTER (WHERE status = 'FAILED')
				FROM refunds WHERE booking_id = $1 AND reason_code = 'BOOKING_REFUND'`, d.BookingID).Scan(&open, &failed); err != nil {
				return err
			}
			if open > 0 || failed >= maxRefundAttempts || d.Amount <= 0 {
				return nil
			}
			id, err := m.requestRefund(ctx, p, d.Amount, "BOOKING_REFUND", "refund owed by the booking")
			ids = append(ids, id)
			return err
		})
		if err != nil {
			return ids, err
		}
	}
	return ids, nil
}

// pendingRefunds lists refunds to (re)send or to check.
func (m *Module) pendingRefunds(ctx context.Context, status string, olderThan time.Duration) ([]uuid.UUID, error) {
	rows, err := m.db(ctx).Query(ctx, `SELECT id FROM refunds WHERE status = $1 AND updated_at <= $2 ORDER BY created_at LIMIT 100`,
		status, m.now().Add(-olderThan))
	if err != nil {
		return nil, err
	}
	return pgx.CollectRows(rows, pgx.RowTo[uuid.UUID])
}

// checkRefund asks Cashfree about an INITIATED refund.
func (m *Module) checkRefund(ctx context.Context, id uuid.UUID) error {
	return m.deps.Tx.WithTx(ctx, func(ctx context.Context) error {
		rf, err := m.refundByID(ctx, id, true)
		if err != nil || rf == nil || rf.Status != "INITIATED" {
			return err
		}
		p, err := m.paymentByID(ctx, rf.PaymentID, true)
		if err != nil || p == nil || p.Provider != ProviderCashfree {
			return err
		}
		got, err := m.gateway.GetRefund(ctx, p.OrderID, refundRef(rf.ID))
		if errors.Is(err, cashfree.ErrNotFound) {
			return nil
		}
		if err != nil {
			return err
		}
		return m.settleRefund(ctx, rf, p, got.RefundStatus, "reconciliation")
	})
}
