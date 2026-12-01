package consultations

import (
	"context"
	"errors"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/pkg/database"
)

// Participant roles.
const (
	RoleClient = "CLIENT"
	RoleLawyer = "LAWYER"
)

// Event types and sources.
const (
	EventJoined      = "PARTICIPANT_JOINED"
	EventLeft        = "PARTICIPANT_LEFT"
	EventTokenIssued = "TOKEN_ISSUED"

	SourceLiveKit = "LIVEKIT"
	SourceApp     = "APP"
	SourceSystem  = "SYSTEM"
)

// appSID stands in for a participant SID when the app reports presence.
const appSID = "app"

// presence is one participant's attendance on a session row.
type presence struct {
	JoinedAt, LeftAt, InSince *time.Time
	Seconds                   int
	SID                       *string
}

func (p presence) totalAt(now time.Time) int {
	total := p.Seconds
	if p.InSince != nil && now.After(*p.InSince) {
		total += int(now.Sub(*p.InSince) / time.Second)
	}
	return total
}

// session is a consultation_sessions row.
type session struct {
	ID, BookingID  uuid.UUID
	Provider       string
	RoomName       *string
	Client, Lawyer presence
	EndedAt        *time.Time
	ReviewReason   *string
}

func (s *session) of(role string) *presence {
	if role == RoleLawyer {
		return &s.Lawyer
	}
	return &s.Client
}

const sessionCols = `id, booking_id, provider, room_name,
	client_joined_at, client_left_at, client_in_since, total_client_seconds, client_participant_sid,
	lawyer_joined_at, lawyer_left_at, lawyer_in_since, total_lawyer_seconds, lawyer_participant_sid,
	ended_at, review_reason`

func scanSession(row pgx.Row) (*session, error) {
	var s session
	err := row.Scan(&s.ID, &s.BookingID, &s.Provider, &s.RoomName,
		&s.Client.JoinedAt, &s.Client.LeftAt, &s.Client.InSince, &s.Client.Seconds, &s.Client.SID,
		&s.Lawyer.JoinedAt, &s.Lawyer.LeftAt, &s.Lawyer.InSince, &s.Lawyer.Seconds, &s.Lawyer.SID,
		&s.EndedAt, &s.ReviewReason)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, nil
	}
	return &s, err
}

func (m *Module) db(ctx context.Context) database.DBTX { return m.deps.Tx.Conn(ctx) }

func (m *Module) sessionFor(ctx context.Context, bookingID uuid.UUID, lock bool) (*session, error) {
	q := `SELECT ` + sessionCols + ` FROM consultation_sessions WHERE booking_id = $1`
	if lock {
		q += ` FOR UPDATE`
	}
	return scanSession(m.db(ctx).QueryRow(ctx, q, bookingID))
}

// roomName is derived from the booking; access needs a signed token anyway.
func roomName(bookingID uuid.UUID) string { return "bk_" + bookingID.String() }

// BookingFromRoom reverses roomName (false for rooms that are not ours).
func bookingFromRoom(room string) (uuid.UUID, bool) {
	if len(room) < 3 || room[:3] != "bk_" {
		return uuid.Nil, false
	}
	id, err := uuid.Parse(room[3:])
	return id, err == nil
}

// ensureSession creates the booking's session on first use and returns it.
func (m *Module) ensureSession(ctx context.Context, bookingID uuid.UUID, mode string) (*session, error) {
	id, err := uuid.NewV7()
	if err != nil {
		return nil, err
	}
	provider := providerFor(mode)
	var room *string
	if provider == ProviderLiveKit {
		r := roomName(bookingID)
		room = &r
	}
	if _, err := m.db(ctx).Exec(ctx, `
		INSERT INTO consultation_sessions (id, booking_id, provider, room_name) VALUES ($1, $2, $3, $4)
		ON CONFLICT (booking_id) DO NOTHING`, id, bookingID, provider, room); err != nil {
		return nil, err
	}
	return m.sessionFor(ctx, bookingID, false)
}

// addEvent appends to the attendance record. A redelivered webhook (same
// external ID) adds nothing and returns false.
func (m *Module) addEvent(ctx context.Context, sessionID uuid.UUID, typ, role string, userID *uuid.UUID, source string, externalID *string, at time.Time) (bool, error) {
	id, err := uuid.NewV7()
	if err != nil {
		return false, err
	}
	tag, err := m.db(ctx).Exec(ctx, `
		INSERT INTO consultation_events (id, session_id, type, role, user_id, source, external_id, occurred_at)
		VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
		ON CONFLICT (external_id) WHERE external_id IS NOT NULL DO NOTHING`,
		id, sessionID, typ, role, userID, source, externalID, at)
	if err != nil {
		return false, err
	}
	return tag.RowsAffected() == 1, nil
}

// presenceColumns returns the fixed column names of a role.
func presenceColumns(role string) (joined, left, since, total, sid string) {
	if role == RoleLawyer {
		return "lawyer_joined_at", "lawyer_left_at", "lawyer_in_since", "total_lawyer_seconds", "lawyer_participant_sid"
	}
	return "client_joined_at", "client_left_at", "client_in_since", "total_client_seconds", "client_participant_sid"
}

// presenceChange is one join or leave to apply.
type presenceChange struct {
	BookingID  uuid.UUID
	Role       string
	UserID     uuid.UUID
	SID        string
	Source     string
	ExternalID *string
	At         time.Time
}

// markJoined records that a participant is present. Joining again while
// already present (a new connection replacing the old) only updates the
// connection, so time in the room is never counted twice.
func (m *Module) markJoined(ctx context.Context, c presenceChange) error {
	return m.deps.Tx.WithTx(ctx, func(ctx context.Context) error {
		s, err := m.sessionFor(ctx, c.BookingID, true)
		if err != nil || s == nil {
			return err
		}
		p := s.of(c.Role)
		// The app repeating itself is not a new join.
		if c.Source == SourceApp && p.InSince != nil {
			return nil
		}
		fresh, err := m.addEvent(ctx, s.ID, EventJoined, c.Role, &c.UserID, c.Source, c.ExternalID, c.At)
		if err != nil || !fresh {
			return err
		}
		joined, _, since, _, sid := presenceColumns(c.Role)
		_, err = m.db(ctx).Exec(ctx, `UPDATE consultation_sessions
			 SET `+joined+` = coalesce(`+joined+`, $2), `+since+` = coalesce(`+since+`, $2), `+sid+` = $3
			 WHERE id = $1`, s.ID, c.At, c.SID)
		return err
	})
}

// markLeft records that a participant left. A departure of an older
// connection (replaced by a newer one on another device, or a reconnect) does
// not end their presence.
func (m *Module) markLeft(ctx context.Context, c presenceChange) error {
	return m.deps.Tx.WithTx(ctx, func(ctx context.Context) error {
		s, err := m.sessionFor(ctx, c.BookingID, true)
		if err != nil || s == nil {
			return err
		}
		p := s.of(c.Role)
		if p.InSince == nil || (p.SID != nil && c.SID != "" && *p.SID != c.SID) {
			return nil
		}
		fresh, err := m.addEvent(ctx, s.ID, EventLeft, c.Role, &c.UserID, c.Source, c.ExternalID, c.At)
		if err != nil || !fresh {
			return err
		}
		return m.closePresence(ctx, s, c.Role, c.At)
	})
}

func (m *Module) closePresence(ctx context.Context, s *session, role string, at time.Time) error {
	p := s.of(role)
	if p.InSince == nil {
		return nil
	}
	secs := 0
	if at.After(*p.InSince) {
		secs = int(at.Sub(*p.InSince) / time.Second)
	}
	_, left, since, total, sid := presenceColumns(role)
	_, err := m.db(ctx).Exec(ctx, `UPDATE consultation_sessions
		 SET `+left+` = $2, `+since+` = NULL, `+sid+` = NULL, `+total+` = `+total+` + $3
		 WHERE id = $1`, s.ID, at, secs)
	return err
}

// timelineEvent is a stored attendance event.
type timelineEvent struct {
	Type, Role string
	At         time.Time
}

func (m *Module) events(ctx context.Context, sessionID uuid.UUID) ([]timelineEvent, error) {
	rows, err := m.db(ctx).Query(ctx, `SELECT type, role, occurred_at FROM consultation_events
		 WHERE session_id = $1 AND type <> 'TOKEN_ISSUED' ORDER BY occurred_at, id LIMIT 200`, sessionID)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	var out []timelineEvent
	for rows.Next() {
		var e timelineEvent
		if err := rows.Scan(&e.Type, &e.Role, &e.At); err != nil {
			return nil, err
		}
		out = append(out, e)
	}
	return out, rows.Err()
}

// ClientAttendance reports whether attendance records show the client joining
// a booking's consultation, and for how long.
func (m *Module) ClientAttendance(ctx context.Context, bookingID uuid.UUID) (bool, int, error) {
	s, err := m.sessionFor(ctx, bookingID, false)
	if err != nil || s == nil {
		return false, 0, err
	}
	return s.Client.JoinedAt != nil, s.Client.totalAt(m.now()), nil
}
