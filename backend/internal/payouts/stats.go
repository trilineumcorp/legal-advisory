package payouts

import (
	"context"
	"time"
)

// PlatformMoney sums the ledger, optionally only entries in [from, to):
//
//   - gmv: what clients paid for bookings (captured);
//   - revenue: the platform's commission and fees, net of refunds;
//   - paidOut: money paid to lawyers (completed payouts, less reversals).
func (m *Module) PlatformMoney(ctx context.Context, from, to *time.Time) (gmv, revenue, paidOut int64, err error) {
	q := `SELECT
		coalesce(sum(amount) FILTER (WHERE account = 'PLATFORM_CASH' AND direction = 'DEBIT' AND event_type = 'PAYMENT_CAPTURED'
		                            AND booking_id IS NOT NULL), 0),
		coalesce(sum(CASE direction WHEN 'CREDIT' THEN amount ELSE -amount END) FILTER (WHERE account = 'PLATFORM_COMMISSION'), 0),
		coalesce(sum(amount) FILTER (WHERE account = 'LAWYER_IN_PAYOUT' AND event_type = 'PAYOUT' AND direction = 'DEBIT'), 0)
		- coalesce(sum(amount) FILTER (WHERE account = 'LAWYER_AVAILABLE' AND event_type = 'PAYOUT_REVERSED'), 0)
		FROM ledger_entries`
	args := []any{}
	if from != nil {
		q += ` WHERE created_at >= $1 AND created_at < $2`
		args = append(args, *from, *to)
	}
	err = m.deps.Tx.Conn(ctx).QueryRow(ctx, q, args...).Scan(&gmv, &revenue, &paidOut)
	return gmv, revenue, paidOut, err
}
