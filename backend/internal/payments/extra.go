package payments

import (
	"context"

	"github.com/trilineum/legaladvisory/backend/pkg/cashfree"
)

// Extra captures: a second successful payment reported for an order that is
// already paid. Cashfree accepts one successful payment per order, so this
// is not expected; if it ever happens the money must not be kept silently.
// Refunds are made per order, and the order's own payment is the one the
// booking holds, so this one is recorded (payment_extra_captures, history
// from Razorpay is kept there too), audited and logged for staff to refund
// from the Cashfree dashboard.

func (m *Module) recordExtraCapture(ctx context.Context, row *payment, cp *cashfree.Payment, source string) error {
	amount := int64(cp.PaymentAmount)
	if amount <= 0 {
		return nil
	}
	tag, err := m.db(ctx).Exec(ctx, `INSERT INTO payment_extra_captures (provider_payment_id, payment_id, amount, currency, status, failure_reason)
		VALUES ($1, $2, $3, $4, 'REFUND_FAILED', 'second successful payment on a paid order: refund it from the Cashfree dashboard')
		ON CONFLICT (provider_payment_id) DO NOTHING`, string(cp.CFPaymentID), row.ID, amount, row.Currency)
	if err != nil || tag.RowsAffected() == 0 {
		return err
	}
	if m.deps.Logger != nil {
		m.deps.Logger.ErrorContext(ctx, "second successful payment on a paid order; refund it manually", "payment_id", row.ID)
	}
	return m.record(ctx, "payment.extra_capture", row, map[string]any{"source": source, "amount": amount,
		"provider_payment_id": string(cp.CFPaymentID), "action_required": "manual refund"})
}
