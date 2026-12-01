package reviews

import (
	"context"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/pkg/notify"
)

const (
	reminderInterval = 15 * time.Minute
	// ReminderAfter is how long after completion a client is reminded.
	ReminderAfter = 24 * time.Hour
	// reminderCatchUp is how far back reminders are still sent after downtime.
	reminderCatchUp = 7 * 24 * time.Hour
	reminderBatch   = 200
)

// SendReminders reminds clients who have not reviewed a recently completed
// consultation, once per booking. Reports nothing about who has reviewed.
func (m *Module) SendReminders(ctx context.Context) error {
	now := m.now()
	after := uuid.Nil
	for {
		done, err := m.bookings.CompletedBetween(ctx, now.Add(-reminderCatchUp), now.Add(-ReminderAfter), after, reminderBatch)
		if err != nil || len(done) == 0 {
			return err
		}
		ids := make([]uuid.UUID, 0, len(done))
		for _, b := range done {
			ids = append(ids, b.ID)
		}
		rows, err := m.deps.Tx.Conn(ctx).Query(ctx, `SELECT booking_id FROM reviews WHERE booking_id = ANY ($1)`, ids)
		if err != nil {
			return err
		}
		reviewed, err := pgx.CollectRows(rows, pgx.RowTo[uuid.UUID])
		if err != nil {
			return err
		}
		skip := make(map[uuid.UUID]bool, len(reviewed))
		for _, id := range reviewed {
			skip[id] = true
		}
		for _, b := range done {
			if skip[b.ID] {
				continue
			}
			id := b.ID
			if err := m.deps.Notify.Notify(ctx, notify.Event{UserID: b.ClientID, Type: notify.ReviewReminder, BookingID: &id,
				DedupeKey: string(notify.ReviewReminder) + ":" + id.String()}); err != nil {
				return err
			}
		}
		after = done[len(done)-1].ID
	}
}
