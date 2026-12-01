package payments

import (
	"context"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
)

// Settled is money that moved at the provider: a captured payment or a
// processed refund. Reconciliation compares these with the ledger.
type Settled struct {
	ID        uuid.UUID
	PaymentID uuid.UUID // the payment itself, or the payment a refund returns
	Amount    int64
}

// CapturedPayments lists captured payments after `after` (by ID), with the
// amount captured.
func (m *Module) CapturedPayments(ctx context.Context, after uuid.UUID, limit int) ([]Settled, error) {
	rows, err := m.db(ctx).Query(ctx, `SELECT id, id, amount FROM payments
		 WHERE status IN ('CAPTURED', 'REFUND_PENDING', 'REFUNDED') AND id > $1 ORDER BY id LIMIT $2`, after, limit)
	if err != nil {
		return nil, err
	}
	return pgx.CollectRows(rows, pgx.RowToStructByPos[Settled])
}

// ProcessedRefunds lists refunds the provider has paid, after `after` (by ID).
func (m *Module) ProcessedRefunds(ctx context.Context, after uuid.UUID, limit int) ([]Settled, error) {
	rows, err := m.db(ctx).Query(ctx, `SELECT id, payment_id, amount FROM refunds
		 WHERE status = 'PROCESSED' AND id > $1 ORDER BY id LIMIT $2`, after, limit)
	if err != nil {
		return nil, err
	}
	return pgx.CollectRows(rows, pgx.RowToStructByPos[Settled])
}
