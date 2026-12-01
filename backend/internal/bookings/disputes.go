package bookings

import (
	"context"
	"time"

	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/pkg/response"
)

// What the support module needs to run booking disputes. A dispute can be
// raised on a booking that has ended without a refund (completed, no-show,
// or cancelled or rejected with nothing refunded), while its lawyer's
// earnings are still pending (DisputeWindow after it ended).

// DisputeWindow is how long after a booking ends it can be disputed. It is
// the same as the payouts module's release delay, so a dispute always comes
// before the lawyer's earnings become available.
const DisputeWindow = 7 * 24 * time.Hour

// DisputeTarget is a booking as a dispute sees it.
type DisputeTarget struct {
	ID           uuid.UUID
	Reference    string
	ClientID     uuid.UUID
	LawyerID     uuid.UUID
	Status       string
	ServiceTitle string
	Mode         string
	StartAt      time.Time
	Total        int64
	RefundAmount int64
	// EndedAt is when it completed, was cancelled, rejected or marked no-show;
	// nil while it has not ended.
	EndedAt *time.Time
}

// Disputable reports whether the booking can be disputed now, and if not, why.
func (t *DisputeTarget) Disputable(now time.Time) (bool, string) {
	switch t.Status {
	case StatusCompleted, StatusNoShow, StatusCancelled, StatusRejected:
	default:
		return false, "Only bookings that have ended can be disputed."
	}
	if t.RefundAmount > 0 {
		return false, "This booking has already been refunded. Contact support instead."
	}
	if t.EndedAt == nil || now.After(t.EndedAt.Add(DisputeWindow)) {
		return false, "Bookings can be disputed for 7 days after they end."
	}
	return true, ""
}

// DisputeTarget loads a booking for a dispute (nil if it does not exist).
// Authorization is the caller's job.
func (m *Module) DisputeTarget(ctx context.Context, id uuid.UUID) (*DisputeTarget, error) {
	b, err := m.load(ctx, id, false)
	if err != nil || b == nil {
		return nil, err
	}
	var ended *time.Time
	switch b.Status {
	case StatusCompleted:
		ended = b.CompletedAt
	case StatusCancelled:
		ended = b.CancelledAt
	case StatusRejected:
		ended = b.RejectedAt
	case StatusNoShow:
		var at time.Time
		if err := m.deps.Tx.Conn(ctx).QueryRow(ctx, `SELECT max(created_at) FROM booking_status_history
			WHERE booking_id = $1 AND to_status = 'NO_SHOW'`, id).Scan(&at); err != nil {
			return nil, err
		}
		ended = &at
	}
	return &DisputeTarget{ID: b.ID, Reference: b.Reference, ClientID: b.ClientID, LawyerID: b.LawyerID, Status: b.Status,
		ServiceTitle: b.ServiceTitle, Mode: b.Mode, StartAt: b.Start, Total: b.Price.Total, RefundAmount: b.RefundAmount,
		EndedAt: ended}, nil
}

// RefundForDispute orders a refund that a dispute decided: the booking moves
// to REFUND_PENDING with the amount, and the payments module pays it like
// any booking refund (the ledger takes it from the lawyer's earnings and the
// platform's fee in proportion). The booking must have ended with nothing
// refunded yet.
func (m *Module) RefundForDispute(ctx context.Context, id uuid.UUID, amount int64, staffID uuid.UUID, roles []string, note string) error {
	return m.withLocked(ctx, id, func(ctx context.Context, b *record) error {
		switch b.Status {
		case StatusCompleted, StatusNoShow, StatusCancelled, StatusRejected:
		default:
			return errTransition(b.Status, StatusRefundPending)
		}
		if b.RefundAmount > 0 {
			return response.Conflict(CodeInvalidTransition, "This booking has already been refunded.")
		}
		if amount <= 0 || amount > b.Price.Total {
			return response.Validation([]response.FieldError{{Field: "refund_amount", Code: "range",
				Message: "must be more than zero and at most the booking total"}})
		}
		reason := note
		return m.apply(ctx, b, actor{Type: "ADMIN", UserID: &staffID, Roles: roles},
			(&change{to: StatusRefundPending, reason: &reason, meta: map[string]any{"refund_amount": amount, "dispute": true}}).
				set("refund_amount", amount))
	})
}
