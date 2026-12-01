package bookings

import (
	"context"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
)

// Payable is what the payments module needs to charge for a booking.
type Payable struct {
	ID               uuid.UUID
	ClientID         uuid.UUID
	Reference        string
	Status           string
	ServiceTitle     string
	Total            int64
	Currency         string
	HoldExpiresAt    *time.Time
	PaymentReference *string // the captured payment's provider ID once paid
	RefundAmount     int64
	// LawyerApproved is false once the lawyer was rejected or suspended: a
	// slot held before that cannot be paid for any more.
	LawyerApproved bool
}

// Payable returns a booking's payment details, or nil if it does not exist.
// Callers check that the client owns it.
func (m *Module) Payable(ctx context.Context, bookingID uuid.UUID) (*Payable, error) {
	b, err := m.load(ctx, bookingID, false)
	if err != nil || b == nil {
		return nil, err
	}
	approved := true
	if m.lawyers != nil {
		if approved, err = m.lawyers.IsApproved(ctx, b.LawyerID); err != nil {
			return nil, err
		}
	}
	return &Payable{ID: b.ID, ClientID: b.ClientID, Reference: b.Reference, Status: b.Status, ServiceTitle: b.ServiceTitle,
		Total: b.Price.Total, Currency: b.Price.Currency, HoldExpiresAt: b.HoldExpiresAt, PaymentReference: b.PaymentReference,
		RefundAmount: b.RefundAmount, LawyerApproved: approved}, nil
}

// IsPayable reports whether a booking in this state may be paid now.
func (p *Payable) IsPayable(now time.Time) bool {
	return (p.Status == StatusPending || p.Status == StatusPaymentPending) && p.HoldExpiresAt != nil && now.Before(*p.HoldExpiresAt)
}

// RefundDue is a booking whose refund the payments module must pay out.
type RefundDue struct {
	BookingID uuid.UUID
	Amount    int64
}

// RefundsDue lists bookings in REFUND_PENDING, oldest first.
func (m *Module) RefundsDue(ctx context.Context, limit int) ([]RefundDue, error) {
	rows, err := m.deps.Tx.Conn(ctx).Query(ctx, `
		SELECT id, refund_amount FROM bookings WHERE status = 'REFUND_PENDING' ORDER BY updated_at LIMIT $1`, limit)
	if err != nil {
		return nil, err
	}
	return pgx.CollectRows(rows, func(r pgx.CollectableRow) (RefundDue, error) {
		var d RefundDue
		err := r.Scan(&d.BookingID, &d.Amount)
		return d, err
	})
}
