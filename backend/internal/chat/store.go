package chat

import (
	"context"
	"errors"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/pkg/database"
)

// Rows of the module's tables.

type convRow struct {
	ID            uuid.UUID
	BookingID     uuid.UUID
	Status        string
	ClosesAt      *time.Time
	LastMessageAt *time.Time
	CreatedAt     time.Time
}

type partRow struct {
	ConversationID uuid.UUID
	UserID         uuid.UUID
	Role           string
	LastRead       *uuid.UUID
}

type msgRow struct {
	ID              uuid.UUID
	ConversationID  uuid.UUID
	SenderID        *uuid.UUID
	Kind            string
	BodyEnc         []byte
	DocumentID      *uuid.UUID
	ClientMessageID *string
	CreatedAt       time.Time
	DeletedAt       *time.Time
}

const convCols = `id, booking_id, status, closes_at, last_message_at, created_at`

func scanConv(row pgx.Row) (*convRow, error) {
	var c convRow
	err := row.Scan(&c.ID, &c.BookingID, &c.Status, &c.ClosesAt, &c.LastMessageAt, &c.CreatedAt)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, nil
	}
	return &c, err
}

const msgCols = `id, conversation_id, sender_id, kind, body_enc, document_id, client_message_id, created_at, deleted_at`

func scanMsg(row pgx.Row) (*msgRow, error) {
	var m msgRow
	err := row.Scan(&m.ID, &m.ConversationID, &m.SenderID, &m.Kind, &m.BodyEnc, &m.DocumentID, &m.ClientMessageID, &m.CreatedAt, &m.DeletedAt)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, nil
	}
	return &m, err
}

func collectMsgs(rows pgx.Rows, err error) ([]*msgRow, error) {
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	var out []*msgRow
	for rows.Next() {
		m, err := scanMsg(rows)
		if err != nil {
			return nil, err
		}
		out = append(out, m)
	}
	return out, rows.Err()
}

func (m *Module) db(ctx context.Context) database.DBTX { return m.deps.Tx.Conn(ctx) }

func (m *Module) conversation(ctx context.Context, id uuid.UUID, lock bool) (*convRow, error) {
	q := `SELECT ` + convCols + ` FROM conversations WHERE id = $1`
	if lock {
		q += ` FOR UPDATE`
	}
	return scanConv(m.db(ctx).QueryRow(ctx, q, id))
}

func (m *Module) conversationForBooking(ctx context.Context, bookingID uuid.UUID) (*convRow, error) {
	return scanConv(m.db(ctx).QueryRow(ctx, `SELECT `+convCols+` FROM conversations WHERE booking_id = $1`, bookingID))
}

// participants returns the participants of the given conversations.
func (m *Module) participants(ctx context.Context, convIDs []uuid.UUID) (map[uuid.UUID][]partRow, error) {
	out := map[uuid.UUID][]partRow{}
	if len(convIDs) == 0 {
		return out, nil
	}
	rows, err := m.db(ctx).Query(ctx, `
		SELECT conversation_id, user_id, role, last_read_message_id FROM conversation_participants
		 WHERE conversation_id = ANY ($1) ORDER BY role`, convIDs)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	for rows.Next() {
		var p partRow
		if err := rows.Scan(&p.ConversationID, &p.UserID, &p.Role, &p.LastRead); err != nil {
			return nil, err
		}
		out[p.ConversationID] = append(out[p.ConversationID], p)
	}
	return out, rows.Err()
}

// ensureConversation creates the conversation of a booking and its two
// participants if they do not exist yet, and returns it.
func (m *Module) ensureConversation(ctx context.Context, bookingID, clientUserID, lawyerUserID uuid.UUID, a availability) (*convRow, error) {
	var c *convRow
	err := m.deps.Tx.WithTx(ctx, func(ctx context.Context) error {
		id, err := uuid.NewV7()
		if err != nil {
			return err
		}
		db := m.db(ctx)
		if _, err := db.Exec(ctx, `
			INSERT INTO conversations (id, booking_id, status, closes_at) VALUES ($1, $2, $3, $4)
			ON CONFLICT (booking_id) DO NOTHING`, id, bookingID, a.Status, a.ClosesAt); err != nil {
			return err
		}
		if c, err = m.conversationForBooking(ctx, bookingID); err != nil {
			return err
		}
		_, err = db.Exec(ctx, `
			INSERT INTO conversation_participants (conversation_id, user_id, role)
			VALUES ($1, $2, 'CLIENT'), ($1, $3, 'LAWYER')
			ON CONFLICT DO NOTHING`, c.ID, clientUserID, lawyerUserID)
		return err
	})
	return c, err
}

// syncStatus stores the status the booking now implies, so the table
// reflects it for reporting and the closing index.
func (m *Module) syncStatus(ctx context.Context, c *convRow, a availability) error {
	if c.Status == a.Status && equalTime(c.ClosesAt, a.ClosesAt) {
		return nil
	}
	if _, err := m.db(ctx).Exec(ctx, `UPDATE conversations SET status = $2, closes_at = $3 WHERE id = $1`, c.ID, a.Status, a.ClosesAt); err != nil {
		return err
	}
	c.Status, c.ClosesAt = a.Status, a.ClosesAt
	return nil
}

func equalTime(a, b *time.Time) bool {
	if a == nil || b == nil {
		return a == b
	}
	return a.Equal(*b)
}

// message returns one message of a conversation.
func (m *Module) message(ctx context.Context, convID, id uuid.UUID) (*msgRow, error) {
	return scanMsg(m.db(ctx).QueryRow(ctx, `SELECT `+msgCols+` FROM messages WHERE id = $1 AND conversation_id = $2`, id, convID))
}

// unreadSQL counts messages from others after the participant's last read
// message ($1 conversation, $2 user, $3 last read message or NULL).
const unreadSQL = `
	SELECT count(*) FROM messages m
	 WHERE m.conversation_id = $1 AND m.deleted_at IS NULL AND m.sender_id IS DISTINCT FROM $2
	   AND NOT EXISTS (SELECT 1 FROM messages lr WHERE lr.id = $3 AND (m.created_at, m.id) <= (lr.created_at, lr.id))`

func (m *Module) unread(ctx context.Context, p partRow) (int, error) {
	var n int
	err := m.db(ctx).QueryRow(ctx, unreadSQL, p.ConversationID, p.UserID, p.LastRead).Scan(&n)
	return n, err
}

// lastMessages returns the newest message of each conversation.
func (m *Module) lastMessages(ctx context.Context, convIDs []uuid.UUID) (map[uuid.UUID]*msgRow, error) {
	out := map[uuid.UUID]*msgRow{}
	if len(convIDs) == 0 {
		return out, nil
	}
	rows, err := collectMsgs(m.db(ctx).Query(ctx, `
		SELECT DISTINCT ON (conversation_id) `+msgCols+` FROM messages
		 WHERE conversation_id = ANY ($1)
		 ORDER BY conversation_id, created_at DESC, id DESC`, convIDs))
	if err != nil {
		return nil, err
	}
	for _, r := range rows {
		out[r.ConversationID] = r
	}
	return out, nil
}
