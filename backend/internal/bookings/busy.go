package bookings

import (
	"context"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
)

// Period is a half-open [Start, End) interval.
type Period struct {
	Start, End time.Time
}

// BusyPeriods returns, per lawyer profile, the blocking periods (scheduled
// time plus buffer) of bookings that hold a slot and overlap [from, to):
// confirmed or in-progress bookings, and pending-payment bookings whose hold
// has not expired. Used by slot computation; no booking details leave here.
// except is a booking to leave out (uuid.Nil for none), so a booking being
// rescheduled does not collide with its own current time.
func (m *Module) BusyPeriods(ctx context.Context, lawyerIDs []uuid.UUID, from, to time.Time, except uuid.UUID) (map[uuid.UUID][]Period, error) {
	out := make(map[uuid.UUID][]Period, len(lawyerIDs))
	if len(lawyerIDs) == 0 {
		return out, nil
	}
	rows, err := m.deps.Tx.Conn(ctx).Query(ctx, `
		SELECT lawyer_id, lower(blocking_period), upper(blocking_period)
		  FROM bookings
		 WHERE lawyer_id = ANY ($1)
		   AND blocking_period && tstzrange($2, $3, '[)')
		   -- Matches the predicate of the ex_bookings_no_overlap GiST index.
		   AND status IN ('PENDING', 'PAYMENT_PENDING', 'CONFIRMED', 'ACCEPTED', 'RESCHEDULE_REQUESTED', 'IN_PROGRESS')
		   AND (status NOT IN ('PENDING', 'PAYMENT_PENDING') OR hold_expires_at > now())
		   AND id <> $4`,
		lawyerIDs, from, to, except)
	if err != nil {
		return nil, err
	}
	type row struct {
		id uuid.UUID
		p  Period
	}
	list, err := pgx.CollectRows(rows, func(r pgx.CollectableRow) (row, error) {
		var x row
		err := r.Scan(&x.id, &x.p.Start, &x.p.End)
		return x, err
	})
	for _, x := range list {
		out[x.id] = append(out[x.id], x.p)
	}
	return out, err
}

// ScheduledPeriods returns the consultation times (without buffer) of one
// lawyer's bookings that hold time and overlap [from, to). Availability uses
// it to refuse blocking time that is already booked.
func (m *Module) ScheduledPeriods(ctx context.Context, lawyerID uuid.UUID, from, to time.Time) ([]Period, error) {
	rows, err := m.deps.Tx.Conn(ctx).Query(ctx, `
		SELECT lower(scheduled_period), upper(scheduled_period) FROM bookings
		 WHERE lawyer_id = $1
		   AND blocking_period && tstzrange($2, $3, '[)')
		   AND scheduled_period && tstzrange($2, $3, '[)')
		   AND status IN ('PENDING', 'PAYMENT_PENDING', 'CONFIRMED', 'ACCEPTED', 'RESCHEDULE_REQUESTED', 'IN_PROGRESS')
		   AND (status NOT IN ('PENDING', 'PAYMENT_PENDING') OR hold_expires_at > now())`, lawyerID, from, to)
	if err != nil {
		return nil, err
	}
	return pgx.CollectRows(rows, func(r pgx.CollectableRow) (Period, error) {
		var p Period
		err := r.Scan(&p.Start, &p.End)
		return p, err
	})
}
