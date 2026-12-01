package bookings

import (
	"context"
	"errors"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/pkg/pricing"
)

// Charges is how a booking's price divides, as the ledger records it. The
// amounts were fixed when the booking was made.
type Charges struct {
	BookingID       uuid.UUID
	LawyerID        uuid.UUID // lawyer profile
	ConsultationFee int64
	PlatformFee     int64
	Tax             int64
	Total           int64
	// Commission is the platform's share of the consultation fee.
	Commission        int64
	CommissionRateBPS int
}

// ChargesFor returns a booking's charges, or nil if it does not exist.
func (m *Module) ChargesFor(ctx context.Context, bookingID uuid.UUID) (*Charges, error) {
	var c Charges
	err := m.deps.Tx.Conn(ctx).QueryRow(ctx, `SELECT id, lawyer_id, price_amount, platform_fee_amount, tax_amount, total_amount, commission_rate_bps
		 FROM bookings WHERE id = $1`, bookingID).
		Scan(&c.BookingID, &c.LawyerID, &c.ConsultationFee, &c.PlatformFee, &c.Tax, &c.Total, &c.CommissionRateBPS)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, nil
	}
	if err != nil {
		return nil, err
	}
	c.Commission = pricing.Commission(c.ConsultationFee, c.CommissionRateBPS)
	return &c, nil
}

// SettledAt reports when each booking reached a final state with nothing
// left owed to the client: completed, refunded, or ended without a refund.
// Bookings still open, or with a refund to pay, are left out.
func (m *Module) SettledAt(ctx context.Context, ids []uuid.UUID) (map[uuid.UUID]time.Time, error) {
	out := make(map[uuid.UUID]time.Time, len(ids))
	if len(ids) == 0 {
		return out, nil
	}
	rows, err := m.deps.Tx.Conn(ctx).Query(ctx, `
		SELECT id, CASE status
		         WHEN 'COMPLETED' THEN completed_at
		         WHEN 'REFUNDED' THEN refunded_at
		         WHEN 'CANCELLED' THEN cancelled_at
		         WHEN 'REJECTED' THEN rejected_at
		         ELSE updated_at END
		  FROM bookings
		 WHERE id = ANY ($1)
		   AND (status IN ('COMPLETED', 'REFUNDED')
		        OR (status IN ('CANCELLED', 'REJECTED', 'NO_SHOW') AND refund_amount = 0))`, ids)
	if err != nil {
		return nil, err
	}
	var id uuid.UUID
	var at *time.Time
	_, err = pgx.ForEachRow(rows, []any{&id, &at}, func() error {
		if at != nil {
			out[id] = *at
		}
		return nil
	})
	return out, err
}
