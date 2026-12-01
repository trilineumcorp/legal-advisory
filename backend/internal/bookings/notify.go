package bookings

import (
	"context"
	"fmt"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/pkg/notify"
)

// reminderOffsets are how long before a consultation both parties are reminded
// (PRD C-18).
var reminderOffsets = []time.Duration{24 * time.Hour, time.Hour, 10 * time.Minute}

// reminderWindow is how late a reminder may still go out. A booking made
// after its window (say 30 minutes ahead) gets only the later reminders.
const reminderWindow = 5 * time.Minute

func (m *Module) lawyerUser(ctx context.Context, profileID uuid.UUID) (uuid.UUID, error) {
	users, err := m.lawyers.UserIDsForProfiles(ctx, []uuid.UUID{profileID})
	if err != nil {
		return uuid.Nil, err
	}
	id, ok := users[profileID]
	if !ok {
		return uuid.Nil, fmt.Errorf("no user for lawyer profile %s", profileID)
	}
	return id, nil
}

// announce notifies the right people of a transition, in its transaction.
func (m *Module) announce(ctx context.Context, b *record, from string, a actor) error {
	event := func(user uuid.UUID, t notify.Type) notify.Event {
		return notify.Event{UserID: user, Type: t, BookingID: &b.ID}
	}
	toClient := func(t notify.Type) error { return m.deps.Notify.Notify(ctx, event(b.ClientID, t)) }
	toLawyer := func(t notify.Type) error {
		user, err := m.lawyerUser(ctx, b.LawyerID)
		if err != nil {
			return err
		}
		return m.deps.Notify.Notify(ctx, event(user, t))
	}
	both := func(t notify.Type) error {
		if err := toClient(t); err != nil {
			return err
		}
		return toLawyer(t)
	}
	settled := from == StatusRescheduleRequested && (b.Status == StatusConfirmed || b.Status == StatusAccepted)
	switch {
	case b.Status == StatusRescheduleRequested || settled:
		// Whoever acted knows already.
		switch a.Type {
		case "CLIENT":
			return toLawyer(notify.BookingRescheduled)
		case "LAWYER":
			return toClient(notify.BookingRescheduled)
		}
		return both(notify.BookingRescheduled)
	case b.Status == StatusConfirmed:
		return toLawyer(notify.NewBooking)
	case b.Status == StatusAccepted:
		return toClient(notify.BookingConfirmed)
	case b.Status == StatusRejected:
		return toClient(notify.BookingRejected)
	case b.Status == StatusInProgress:
		return toClient(notify.ConsultationStarted)
	case b.Status == StatusCompleted:
		return both(notify.ConsultationCompleted)
	}
	return nil
}

// sendReminders queues reminders for accepted bookings that have reached a
// reminder time. The dedupe key includes the start time, so sweeps can overlap
// and a rescheduled booking is reminded again.
func (m *Module) sendReminders(ctx context.Context, now time.Time) error {
	for _, offset := range reminderOffsets {
		upTo := now.Add(offset)
		rows, err := m.deps.Tx.Conn(ctx).Query(ctx, `SELECT id, client_id, lawyer_id, lower(scheduled_period) FROM bookings
			 WHERE status = 'ACCEPTED' AND lower(scheduled_period) > $1 AND lower(scheduled_period) <= $2`, upTo.Add(-reminderWindow), upTo)
		if err != nil {
			return err
		}
		type due struct {
			ID, Client, Lawyer uuid.UUID
			Start              time.Time
		}
		bookings, err := pgx.CollectRows(rows, func(r pgx.CollectableRow) (due, error) {
			var d due
			err := r.Scan(&d.ID, &d.Client, &d.Lawyer, &d.Start)
			return d, err
		})
		if err != nil {
			return err
		}
		for _, d := range bookings {
			lawyer, err := m.lawyerUser(ctx, d.Lawyer)
			if err != nil {
				return err
			}
			key := fmt.Sprintf("%s:%s:%s:%d", notify.BookingReminder, d.ID, offset, d.Start.Unix())
			id := d.ID
			err = m.deps.Tx.WithTx(ctx, func(ctx context.Context) error {
				return m.deps.Notify.Notify(ctx,
					notify.Event{UserID: d.Client, Type: notify.BookingReminder, BookingID: &id, DedupeKey: key},
					notify.Event{UserID: lawyer, Type: notify.BookingReminder, BookingID: &id, DedupeKey: key})
			})
			if err != nil {
				return err
			}
		}
	}
	return nil
}
