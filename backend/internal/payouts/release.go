package payouts

import (
	"context"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/pkg/database"
)

// ReleaseAfter is how long a booking's earnings stay pending after it
// settles (completed, or ended with any refund paid), leaving time for
// disputes before the money can be paid out.
var ReleaseAfter = 7 * 24 * time.Hour

const releaseBatch = 200

// ReleaseEarnings moves the pending earnings of settled bookings to the
// available balance, once each:
//
//	DEBIT  LAWYER_PENDING    the booking's pending balance
//	CREDIT LAWYER_AVAILABLE  the same                       (EARNING_RELEASED)
//
// Bookings with an open dispute are held until it is decided.
// It returns how many bookings were released. Safe to run on several
// instances at once.
func (m *Module) ReleaseEarnings(ctx context.Context) (int, error) {
	released := 0
	after := uuid.Nil
	for {
		rows, err := m.deps.Tx.Conn(ctx).Query(ctx, `
			SELECT booking_id, lawyer_id, sum(CASE direction WHEN 'CREDIT' THEN amount ELSE -amount END)
			  FROM ledger_entries
			 WHERE account = 'LAWYER_PENDING' AND booking_id IS NOT NULL AND booking_id > $1
			 GROUP BY booking_id, lawyer_id
			HAVING sum(CASE direction WHEN 'CREDIT' THEN amount ELSE -amount END) > 0
			 ORDER BY booking_id LIMIT $2`, after, releaseBatch)
		if err != nil {
			return released, err
		}
		type pending struct {
			Booking, Lawyer uuid.UUID
			Amount          int64
		}
		batch, err := pgx.CollectRows(rows, pgx.RowToStructByPos[pending])
		if err != nil || len(batch) == 0 {
			return released, err
		}
		ids := make([]uuid.UUID, len(batch))
		for i, p := range batch {
			ids[i] = p.Booking
		}
		settled, err := m.bookings.SettledAt(ctx, ids)
		if err != nil {
			return released, err
		}
		held := map[uuid.UUID]bool{}
		if m.holds != nil {
			if held, err = m.holds.HeldBookings(ctx, ids); err != nil {
				return released, err
			}
		}
		now := m.now()
		for _, p := range batch {
			at, ok := settled[p.Booking]
			if !ok || now.Before(at.Add(ReleaseAfter)) || held[p.Booking] {
				continue
			}
			booking, lawyer := p.Booking, p.Lawyer
			var posted bool
			err := m.deps.Tx.WithTx(ctx, func(ctx context.Context) error {
				var err error
				posted, err = m.post(ctx, journal{Key: "release:" + booking.String(), Booking: &booking, Lines: []line{
					{AccountLawyerPending, &lawyer, debit, p.Amount, EventReleased},
					{AccountLawyerAvailable, &lawyer, credit, p.Amount, EventReleased},
				}})
				return err
			})
			switch {
			case database.IsSQLState(err, database.SQLStateUniqueViolation):
				// Another instance released it first.
			case err != nil:
				return released, err
			case posted:
				released++
			}
		}
		after = batch[len(batch)-1].Booking
	}
}
