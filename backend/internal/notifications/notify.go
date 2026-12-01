package notifications

import (
	"context"
	"errors"
	"fmt"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/pkg/notify"
)

// Notify implements notify.Notifier. Every notification goes in the inbox;
// push deliveries are queued for active devices if the user allows them.
func (m *Module) Notify(ctx context.Context, events ...notify.Event) error {
	for _, e := range events {
		if err := m.notifyOne(ctx, e); err != nil {
			return fmt.Errorf("notify %s: %w", e.Type, err)
		}
	}
	return nil
}

func (m *Module) notifyOne(ctx context.Context, e notify.Event) error {
	tpl, ok := templates[e.Type]
	if !ok {
		return errors.New("unknown notification type")
	}
	push, err := m.pushAllowed(ctx, e.UserID, tpl.Category)
	if err != nil {
		return err
	}
	data := map[string]string{}
	if e.BookingID != nil {
		data["booking_id"] = e.BookingID.String()
	}
	if e.TicketID != nil {
		data["ticket_id"] = e.TicketID.String()
	}
	channels := []string{"IN_APP"}
	if push {
		channels = append(channels, "PUSH")
	}
	var dedupe *string
	if e.DedupeKey != "" {
		dedupe = &e.DedupeKey
	}
	id, err := uuid.NewV7()
	if err != nil {
		return err
	}
	db := m.deps.Tx.Conn(ctx)
	var inserted uuid.UUID
	err = db.QueryRow(ctx, `
		INSERT INTO notifications (id, user_id, type, title, body, data, channels, dedupe_key, created_at)
		VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)
		ON CONFLICT (user_id, dedupe_key) WHERE dedupe_key IS NOT NULL DO NOTHING
		RETURNING id`, id, e.UserID, string(e.Type), tpl.Title, tpl.Body, data, channels, dedupe, m.now()).Scan(&inserted)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil // already notified
	}
	if err != nil || !push {
		return err
	}
	_, err = db.Exec(ctx, `
		INSERT INTO notification_deliveries (notification_id, user_id, channel, template_code, device_id, next_attempt_at)
		SELECT $1, $2, 'PUSH', $3, d.id, $4
		  FROM notification_devices d WHERE d.user_id = $2 AND d.revoked_at IS NULL`,
		inserted, e.UserID, string(e.Type), m.now())
	return err
}

// pushAllowed checks that push is configured, the user's master switch is on
// and the category is not turned off.
func (m *Module) pushAllowed(ctx context.Context, userID uuid.UUID, category string) (bool, error) {
	if m.sender == nil {
		return false, nil
	}
	if m.people != nil {
		on, err := m.people.PushEnabled(ctx, userID)
		if err != nil || !on {
			return false, err
		}
	}
	var on bool
	err := m.deps.Tx.Conn(ctx).QueryRow(ctx, `SELECT push_enabled FROM notification_preferences WHERE user_id = $1 AND category = $2`,
		userID, category).Scan(&on)
	if errors.Is(err, pgx.ErrNoRows) {
		return true, nil
	}
	return on, err
}

// SessionEnded stops pushes to the device of a session that was signed out.
func (m *Module) SessionEnded(ctx context.Context, userID, sessionID uuid.UUID) error {
	_, err := m.deps.Tx.Conn(ctx).Exec(ctx, `UPDATE notification_devices SET revoked_at = now()
		 WHERE user_id = $1 AND session_id = $2 AND revoked_at IS NULL`, userID, sessionID)
	return err
}

// AllSessionsEnded stops pushes to all of a user's devices (signed out
// everywhere, password changed, account suspended).
func (m *Module) AllSessionsEnded(ctx context.Context, userID uuid.UUID) error {
	_, err := m.deps.Tx.Conn(ctx).Exec(ctx, `UPDATE notification_devices SET revoked_at = now()
		 WHERE user_id = $1 AND revoked_at IS NULL`, userID)
	return err
}
