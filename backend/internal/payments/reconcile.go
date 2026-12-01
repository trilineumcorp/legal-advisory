package payments

import (
	"context"
	"errors"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
)

// ReconcileResult counts what one reconciliation run did.
type ReconcileResult struct {
	OrdersChecked   int `json:"orders_checked"`
	OrdersAbandoned int `json:"orders_abandoned"`
	RefundsQueued   int `json:"refunds_queued"`
	RefundsSent     int `json:"refunds_sent"`
	RefundsChecked  int `json:"refunds_checked"`
}

// ReconcileInterval is how often the API process reconciles.
var ReconcileInterval = time.Minute

const (
	orderQuietPeriod  = 2 * time.Minute // let checkout and webhooks finish first
	refundQuietPeriod = 2 * time.Minute
)

// Reconcile makes our records match Cashfree when a webhook was delayed,
// lost or failed, or when a call was interrupted:
//
//   - open Cashfree orders (CREATED) quiet for 2 minutes have their payments
//     fetched from Cashfree: a successful payment confirms the booking,
//     failures are recorded once, pending ones are left for the next run;
//     orders whose booking can no longer be paid are closed as FAILED;
//   - bookings owed a refund get one; refunds not yet sent are sent again
//     (adopting any that an interrupted attempt created); refunds sent but
//     not confirmed are checked.
//
// Each item is handled in its own transaction under row locks, so this can
// run on several instances and alongside webhooks.
func (m *Module) Reconcile(ctx context.Context) (ReconcileResult, error) {
	var res ReconcileResult
	if m.gateway == nil {
		return res, nil
	}
	rows, err := m.db(ctx).Query(ctx, `SELECT id FROM payments WHERE provider = 'CASHFREE' AND status = 'CREATED' AND updated_at <= $1
		ORDER BY updated_at LIMIT 100`, m.now().Add(-orderQuietPeriod))
	if err != nil {
		return res, err
	}
	ids, err := pgx.CollectRows(rows, pgx.RowTo[uuid.UUID])
	if err != nil {
		return res, err
	}
	var errs []error
	for _, id := range ids {
		abandoned, err := m.reconcileOrder(ctx, id)
		if err != nil {
			errs = append(errs, err)
			continue
		}
		res.OrdersChecked++
		if abandoned {
			res.OrdersAbandoned++
		}
	}
	queued, err := m.queueBookingRefunds(ctx)
	res.RefundsQueued = len(queued)
	if err != nil {
		errs = append(errs, err)
	}
	toSend, err := m.pendingRefunds(ctx, "REQUESTED", 0)
	if err != nil {
		errs = append(errs, err)
	}
	for _, id := range toSend {
		if err := m.sendRefund(ctx, id); err != nil {
			errs = append(errs, err)
			continue
		}
		res.RefundsSent++
	}
	toCheck, err := m.pendingRefunds(ctx, "INITIATED", refundQuietPeriod)
	if err != nil {
		errs = append(errs, err)
	}
	for _, id := range toCheck {
		if err := m.checkRefund(ctx, id); err != nil {
			errs = append(errs, err)
			continue
		}
		res.RefundsChecked++
	}
	return res, errors.Join(errs...)
}

// reconcileOrder fetches an open order's payments and applies them. It
// reports whether the order was closed as abandoned.
func (m *Module) reconcileOrder(ctx context.Context, id uuid.UUID) (bool, error) {
	row, err := m.paymentByID(ctx, id, false)
	if err != nil || row == nil {
		return false, err
	}
	if _, err := m.syncOrder(ctx, row.OrderID, "reconciliation"); err != nil {
		return false, err
	}
	abandoned := false
	err = m.deps.Tx.WithTx(ctx, func(ctx context.Context) error {
		row, err := m.paymentByID(ctx, id, true)
		if err != nil || row == nil {
			return err
		}
		if _, err := m.db(ctx).Exec(ctx, `UPDATE payments SET last_reconciled_at = now() WHERE id = $1`, id); err != nil {
			return err
		}
		if row.Status != StatusCreated {
			return nil
		}
		bk, err := m.bookings.Payable(ctx, row.BookingID)
		if err != nil {
			return err
		}
		if bk != nil && bk.IsPayable(m.now()) {
			return nil // still within the hold: the client may still pay
		}
		// The booking can no longer be paid (expired, cancelled, paid by
		// another order) and nothing succeeded on this order: close it. A
		// capture reported later is still recorded and refunded.
		code := "ORDER_ABANDONED"
		if err := m.setStatus(ctx, row, StatusFailed, map[string]any{"failure_code": code,
			"failure_reason": "no successful payment before the booking hold ended"}); err != nil {
			return err
		}
		abandoned = true
		return m.record(ctx, "payment.failed", row, map[string]any{"source": "reconciliation", "failure_code": code})
	})
	return abandoned, err
}

// RunBackground implements module.Background.
func (m *Module) RunBackground(ctx context.Context) {
	t := time.NewTicker(ReconcileInterval)
	defer t.Stop()
	for {
		select {
		case <-ctx.Done():
			return
		case <-t.C:
			res, err := m.Reconcile(ctx)
			if err != nil && ctx.Err() == nil {
				m.warn(ctx, "payment reconciliation had errors", "error", err)
			}
			if res.OrdersAbandoned+res.RefundsQueued+res.RefundsSent > 0 && m.deps.Logger != nil {
				m.deps.Logger.InfoContext(ctx, "payment reconciliation", "orders_checked", res.OrdersChecked,
					"orders_abandoned", res.OrdersAbandoned, "refunds_queued", res.RefundsQueued, "refunds_sent", res.RefundsSent)
			}
		}
	}
}
