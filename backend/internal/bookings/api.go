package bookings

import (
	"context"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
)

// openBookingsSQL finds bookings that still need to happen or be resolved
// (including money still owed back). Unpaid holds count while they last.
const openBookingsSQL = `
	SELECT EXISTS (
		SELECT 1 FROM bookings
		 WHERE (client_id = $1 OR lawyer_id = $2)
		   AND (status IN ('CONFIRMED', 'ACCEPTED', 'RESCHEDULE_REQUESTED', 'IN_PROGRESS', 'REFUND_PENDING')
		        OR (status IN ('PENDING', 'PAYMENT_PENDING') AND hold_expires_at > now())))`

// HasOpenBookings reports whether the user has bookings that are not yet
// finished, either as the client (clientUserID) or as the lawyer
// (lawyerProfileID, may be nil). Used to block account deletion.
func (m *Module) HasOpenBookings(ctx context.Context, clientUserID uuid.UUID, lawyerProfileID *uuid.UUID) (bool, error) {
	var open bool
	err := m.deps.Tx.Conn(ctx).QueryRow(ctx, openBookingsSQL, clientUserID, lawyerProfileID).Scan(&open)
	return open, err
}

// Facts is what the chat and documents modules need to know about a
// booking to decide who may share what (see [SharingFor]).
type Facts struct {
	ID           uuid.UUID
	ClientID     uuid.UUID // client user
	LawyerID     uuid.UUID // lawyer profile
	Reference    string
	Status       string
	ServiceTitle string
	Mode         string
	StartAt      time.Time
	EndAt        time.Time
	PaidAt       *time.Time
	StartedAt    *time.Time
	CompletedAt  *time.Time
	CancelledAt  *time.Time
	RejectedAt   *time.Time
}

// FactsFor returns the bookings with the given IDs (unknown IDs are left
// out). Authorization is the caller's job.
func (m *Module) FactsFor(ctx context.Context, ids []uuid.UUID) (map[uuid.UUID]*Facts, error) {
	out := make(map[uuid.UUID]*Facts, len(ids))
	if len(ids) == 0 {
		return out, nil
	}
	rows, err := m.deps.Tx.Conn(ctx).Query(ctx, `SELECT `+recordCols+` FROM bookings WHERE id = ANY ($1)`, ids)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	for rows.Next() {
		b, err := scanRecord(rows)
		if err != nil {
			return nil, err
		}
		out[b.ID] = &Facts{ID: b.ID, ClientID: b.ClientID, LawyerID: b.LawyerID, Reference: b.Reference,
			Status: b.Status, ServiceTitle: b.ServiceTitle, Mode: b.Mode, StartAt: b.Start, EndAt: b.End,
			PaidAt: b.PaidAt, StartedAt: b.StartedAt, CompletedAt: b.CompletedAt, CancelledAt: b.CancelledAt, RejectedAt: b.RejectedAt}
	}
	return out, rows.Err()
}

// StartConsultation starts a consultation when its lawyer joins. Starting
// one already under way does nothing.
func (m *Module) StartConsultation(ctx context.Context, bookingID, lawyerUserID uuid.UUID) error {
	return m.withLocked(ctx, bookingID, func(ctx context.Context, b *record) error {
		if b.Status == StatusInProgress {
			return nil
		}
		return m.applyStart(ctx, b, actor{Type: string(PartyLawyer), UserID: &lawyerUserID, Roles: []string{string(PartyLawyer)}})
	})
}

// CompleteConsultation completes a consultation for its lawyer. Completing
// one already completed does nothing.
func (m *Module) CompleteConsultation(ctx context.Context, bookingID, lawyerUserID uuid.UUID) error {
	return m.withLocked(ctx, bookingID, func(ctx context.Context, b *record) error {
		if b.Status == StatusCompleted {
			return nil
		}
		return m.applyComplete(ctx, b, actor{Type: string(PartyLawyer), UserID: &lawyerUserID, Roles: []string{string(PartyLawyer)}})
	})
}

// AutoComplete completes, as the system, a consultation both parties
// attended that nobody closed. A booking that was never marked as started
// is started first, so its history stays valid.
func (m *Module) AutoComplete(ctx context.Context, bookingID uuid.UUID) error {
	return m.withLocked(ctx, bookingID, func(ctx context.Context, b *record) error {
		now := m.now()
		reason := "completed automatically after the scheduled end; both parties attended"
		switch b.Status {
		case StatusCompleted:
			return nil
		case StatusAccepted:
			if err := m.apply(ctx, b, systemActor, (&change{to: StatusInProgress, reason: &reason}).set("started_at", now)); err != nil {
				return err
			}
		case StatusInProgress:
		default:
			return errTransition(b.Status, StatusCompleted)
		}
		return m.apply(ctx, b, systemActor, (&change{to: StatusCompleted, reason: &reason}).set("completed_at", now))
	})
}

// EndedUnfinished pages through bookings still ACCEPTED or IN_PROGRESS whose
// scheduled end is at or before the given time, by ID after the given one.
func (m *Module) EndedUnfinished(ctx context.Context, endedBy time.Time, after uuid.UUID, limit int) ([]uuid.UUID, error) {
	rows, err := m.deps.Tx.Conn(ctx).Query(ctx, `
		SELECT id FROM bookings
		 WHERE status IN ('ACCEPTED', 'IN_PROGRESS') AND upper(scheduled_period) <= $1 AND id > $2
		 ORDER BY id LIMIT $3`, endedBy, after, limit)
	if err != nil {
		return nil, err
	}
	return pgx.CollectRows(rows, pgx.RowTo[uuid.UUID])
}

// HasCompletedBooking reports whether a client has completed a consultation.
func (m *Module) HasCompletedBooking(ctx context.Context, clientUserID uuid.UUID) (bool, error) {
	var done bool
	err := m.deps.Tx.Conn(ctx).QueryRow(ctx, `SELECT EXISTS (SELECT 1 FROM bookings WHERE client_id = $1 AND status = 'COMPLETED')`, clientUserID).Scan(&done)
	return done, err
}

// Completed identifies a completed booking and its client.
type Completed struct {
	ID, ClientID uuid.UUID
}

// CompletedBetween lists bookings completed in [from, to), ordered by ID.
func (m *Module) CompletedBetween(ctx context.Context, from, to time.Time, after uuid.UUID, limit int) ([]Completed, error) {
	rows, err := m.deps.Tx.Conn(ctx).Query(ctx, `SELECT id, client_id FROM bookings
		 WHERE status = 'COMPLETED' AND completed_at >= $1 AND completed_at < $2 AND id > $3 ORDER BY id LIMIT $4`, from, to, after, limit)
	if err != nil {
		return nil, err
	}
	return pgx.CollectRows(rows, func(r pgx.CollectableRow) (Completed, error) {
		var c Completed
		err := r.Scan(&c.ID, &c.ClientID)
		return c, err
	})
}
