package bookings

import (
	"context"
	"errors"
	"fmt"
	"strings"

	"github.com/google/uuid"
)

// Payment hooks. The payments module (Cashfree order creation, checkout
// verification and webhooks) calls these after it has verified the
// webhook signature or fetched the payment from Cashfree; not reachable over
// HTTP. Each runs in its own transaction with the booking row locked, so a
// payment event racing a cancellation or the expiry sweep is applied to the
// booking's real current state.

// ErrPaymentMismatch is returned when a captured amount differs from the
// booking's server-calculated total. Nothing changes; the payments module
// flags and refunds the payment.
var ErrPaymentMismatch = errors.New("bookings: captured amount does not match the booking total")

// ErrAlreadyPaid is returned when a different payment is captured for a
// booking that is already paid. Nothing changes; the payments module refunds
// the second payment.
var ErrAlreadyPaid = errors.New("bookings: booking already paid by another payment")

// ErrNoBooking is returned for an unknown booking.
var ErrNoBooking = errors.New("bookings: booking not found")

// StartPayment records that a payment was started (PENDING -> PAYMENT_PENDING).
func (m *Module) StartPayment(ctx context.Context, bookingID uuid.UUID, reference string) error {
	return m.withLocked(ctx, bookingID, func(ctx context.Context, b *record) error {
		if b.Status == StatusPaymentPending && b.PaymentReference != nil && *b.PaymentReference == reference {
			return nil // repeated event
		}
		if b.Status != StatusPending {
			return errTransition(b.Status, StatusPaymentPending)
		}
		if b.HoldExpiresAt != nil && !m.now().Before(*b.HoldExpiresAt) {
			return errTimeWindow("The slot hold has expired. Please book again.")
		}
		return m.apply(ctx, b, systemActor, (&change{to: StatusPaymentPending, meta: map[string]any{"payment_reference": reference}}).
			set("payment_reference", reference))
	})
}

// PaymentFailed returns a booking to PENDING so the client can retry while
// the hold lasts (PAYMENT_PENDING -> PENDING).
func (m *Module) PaymentFailed(ctx context.Context, bookingID uuid.UUID) error {
	return m.withLocked(ctx, bookingID, func(ctx context.Context, b *record) error {
		if b.Status != StatusPaymentPending {
			return nil // already moved on (captured, expired, cancelled)
		}
		reason := "payment failed"
		return m.apply(ctx, b, systemActor, &change{to: StatusPending, reason: &reason})
	})
}

// PaymentCaptured confirms a booking once its payment is captured. The
// amount must equal the booking's total exactly. A capture that arrives after
// the booking was cancelled (for example the hold expired during checkout) is
// recorded and refunded in full; it never revives the booking.
func (m *Module) PaymentCaptured(ctx context.Context, bookingID uuid.UUID, amount int64, currency, reference string) (string, error) {
	var status string
	err := m.withLocked(ctx, bookingID, func(ctx context.Context, b *record) error {
		if amount != b.Price.Total || !strings.EqualFold(currency, b.Price.Currency) {
			return fmt.Errorf("%w: got %d %s, booking %s total %d %s", ErrPaymentMismatch, amount, currency, b.Reference, b.Price.Total, b.Price.Currency)
		}
		now := m.now()
		switch {
		case b.PaidAt != nil && b.PaymentReference != nil && *b.PaymentReference != reference:
			return ErrAlreadyPaid
		case b.PaidAt != nil:
			status = b.Status // repeated event
			return nil
		case b.Status == StatusPending || b.Status == StatusPaymentPending:
			acceptBy := now.Add(acceptWindow)
			if latest := b.Start.Add(-acceptLead); latest.Before(acceptBy) {
				acceptBy = latest
			}
			if !acceptBy.After(now) {
				acceptBy = b.Start
			}
			if err := m.apply(ctx, b, systemActor, (&change{to: StatusConfirmed, meta: map[string]any{"payment_reference": reference}}).
				set("paid_at", now).set("payment_reference", reference).set("accept_by", acceptBy)); err != nil {
				return err
			}
		case b.Status == StatusCancelled || b.Status == StatusRejected:
			if _, err := m.deps.Tx.Conn(ctx).Exec(ctx, `UPDATE bookings SET paid_at = $2, payment_reference = $3 WHERE id = $1`,
				b.ID, now, reference); err != nil {
				return err
			}
			if err := m.refund(ctx, b, b.Price.Total, "payment captured after the booking ended; refunded in full"); err != nil {
				return err
			}
		default:
			return errTransition(b.Status, StatusConfirmed)
		}
		status = b.Status
		return nil
	})
	return status, err
}

// RefundCompleted marks a refund as paid out (REFUND_PENDING -> REFUNDED).
func (m *Module) RefundCompleted(ctx context.Context, bookingID uuid.UUID) error {
	return m.withLocked(ctx, bookingID, func(ctx context.Context, b *record) error {
		if b.Status == StatusRefunded {
			return nil
		}
		if b.Status != StatusRefundPending {
			return errTransition(b.Status, StatusRefunded)
		}
		return m.apply(ctx, b, systemActor, (&change{to: StatusRefunded}).set("refunded_at", m.now()))
	})
}

func (m *Module) withLocked(ctx context.Context, id uuid.UUID, fn func(context.Context, *record) error) error {
	return m.deps.Tx.WithTx(ctx, func(ctx context.Context) error {
		b, err := m.load(ctx, id, true)
		if err != nil {
			return err
		}
		if b == nil {
			return ErrNoBooking
		}
		return fn(ctx, b)
	})
}
