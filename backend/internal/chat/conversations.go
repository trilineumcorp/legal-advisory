package chat

import (
	"context"
	"encoding/base64"
	"net/http"
	"strings"
	"time"

	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/internal/bookings"
	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// ---------------------------------------------------------------------------
// Views
// ---------------------------------------------------------------------------

// BookingSummary identifies the booking a conversation belongs to.
type BookingSummary struct {
	ID           uuid.UUID `json:"id"`
	Reference    string    `json:"reference"`
	Status       string    `json:"status"`
	ServiceTitle string    `json:"service_title"`
	Mode         string    `json:"mode"`
	StartAt      time.Time `json:"start_at"`
	EndAt        time.Time `json:"end_at"`
}

// Participant is one side of a conversation.
type Participant struct {
	UserID            uuid.UUID  `json:"user_id"`
	Role              string     `json:"role"`
	Name              string     `json:"name"`
	LastReadMessageID *uuid.UUID `json:"last_read_message_id"`
}

// Conversation is a booking conversation as one participant sees it.
type Conversation struct {
	ID             uuid.UUID      `json:"id"`
	Booking        BookingSummary `json:"booking"`
	Status         string         `json:"status"`
	CanSend        bool           `json:"can_send"`
	ReadOnlyReason *string        `json:"read_only_reason"`
	ClosesAt       *time.Time     `json:"closes_at"`
	MyRole         string         `json:"my_role"`
	Participants   []Participant  `json:"participants"`
	UnreadCount    int            `json:"unread_count"`
	LastMessage    *Message       `json:"last_message"`
	LastMessageAt  *time.Time     `json:"last_message_at"`
	CreatedAt      time.Time      `json:"created_at"`
}

// ---------------------------------------------------------------------------
// Access
// ---------------------------------------------------------------------------

// session is an authorized participant looking at one conversation.
type session struct {
	p       *authz.Principal
	me      partRow
	parts   []partRow
	conv    *convRow
	booking *bookings.Facts
	avail   availability
}

// roleFor returns the caller's role on a booking ("" if they are not a party).
func (m *Module) roleFor(ctx context.Context, p *authz.Principal, b *bookings.Facts) (string, error) {
	switch {
	case p.HasRole(authz.RoleClient) && b.ClientID == p.UserID:
		return RoleClient, nil
	case p.HasRole(authz.RoleLawyer):
		id, err := m.opts.Lawyers.ProfileIDForUser(ctx, p.UserID)
		if err != nil {
			return "", err
		}
		if id != nil && *id == b.LawyerID {
			return RoleLawyer, nil
		}
	}
	return "", nil
}

// open authorizes the caller for a conversation. Anyone who is not one of
// its two participants gets 404, the same as for a conversation that does
// not exist, so IDs cannot be probed.
func (m *Module) open(ctx context.Context, conversationID uuid.UUID) (*session, error) {
	p, err := authz.MustPrincipal(ctx)
	if err != nil {
		return nil, err
	}
	c, err := m.conversation(ctx, conversationID, false)
	if err != nil {
		return nil, err
	}
	if c == nil {
		return nil, response.NotFound()
	}
	parts, err := m.participants(ctx, []uuid.UUID{c.ID})
	if err != nil {
		return nil, err
	}
	s := &session{p: p, conv: c, parts: parts[c.ID]}
	found := false
	for _, pr := range s.parts {
		if pr.UserID == p.UserID {
			s.me, found = pr, true
		}
	}
	if !found {
		return nil, response.NotFound()
	}
	bs, err := m.opts.Bookings.FactsFor(ctx, []uuid.UUID{c.BookingID})
	if err != nil {
		return nil, err
	}
	b := bs[c.BookingID]
	if b == nil {
		return nil, response.NotFound()
	}
	// The participant must still be the booking's party in the same role.
	if role, err := m.roleFor(ctx, p, b); err != nil {
		return nil, err
	} else if role != s.me.Role {
		return nil, response.NotFound()
	}
	s.booking, s.avail = b, chatAvailability(b, m.now(), m.window)
	if !s.avail.Exists {
		return nil, response.NotFound()
	}
	if err := m.syncStatus(ctx, c, s.avail); err != nil {
		return nil, err
	}
	return s, nil
}

// requireOpen refuses writes to a read-only conversation.
func (s *session) requireOpen() error {
	if s.avail.Status != StatusOpen {
		return response.Conflict(CodeReadOnly, s.avail.Reason)
	}
	return nil
}

// ---------------------------------------------------------------------------
// Rendering
// ---------------------------------------------------------------------------

// render builds conversation views for one viewer.
func (m *Module) render(ctx context.Context, viewer uuid.UUID, convs []*convRow) ([]*Conversation, error) {
	if len(convs) == 0 {
		return []*Conversation{}, nil
	}
	ids := make([]uuid.UUID, len(convs))
	bookingIDs := make([]uuid.UUID, len(convs))
	for i, c := range convs {
		ids[i], bookingIDs[i] = c.ID, c.BookingID
	}
	parts, err := m.participants(ctx, ids)
	if err != nil {
		return nil, err
	}
	bs, err := m.opts.Bookings.FactsFor(ctx, bookingIDs)
	if err != nil {
		return nil, err
	}
	lasts, err := m.lastMessages(ctx, ids)
	if err != nil {
		return nil, err
	}
	names, err := m.names(ctx, bs)
	if err != nil {
		return nil, err
	}
	var lastList []*msgRow
	for _, l := range lasts {
		lastList = append(lastList, l)
	}
	attachments, err := m.attachments(ctx, lastList)
	if err != nil {
		return nil, err
	}

	out := make([]*Conversation, 0, len(convs))
	for _, c := range convs {
		b := bs[c.BookingID]
		if b == nil {
			continue
		}
		a := chatAvailability(b, m.now(), m.window)
		if !a.Exists {
			continue
		}
		if err := m.syncStatus(ctx, c, a); err != nil {
			return nil, err
		}
		v := &Conversation{
			ID: c.ID, Status: a.Status, CanSend: a.Status == StatusOpen, ClosesAt: a.ClosesAt,
			LastMessageAt: c.LastMessageAt, CreatedAt: c.CreatedAt,
			Booking: BookingSummary{ID: b.ID, Reference: b.Reference, Status: b.Status, ServiceTitle: b.ServiceTitle,
				Mode: b.Mode, StartAt: b.StartAt, EndAt: b.EndAt},
			Participants: []Participant{},
		}
		if a.Reason != "" {
			reason := a.Reason
			v.ReadOnlyReason = &reason
		}
		for _, pr := range parts[c.ID] {
			name := names.client[b.ClientID]
			if pr.Role == RoleLawyer {
				name = names.lawyer[b.LawyerID]
			}
			v.Participants = append(v.Participants, Participant{UserID: pr.UserID, Role: pr.Role, Name: name, LastReadMessageID: pr.LastRead})
			if pr.UserID == viewer {
				v.MyRole = pr.Role
				if v.UnreadCount, err = m.unread(ctx, pr); err != nil {
					return nil, err
				}
			}
		}
		if l := lasts[c.ID]; l != nil {
			v.LastMessage = m.messageView(l, viewer, parts[c.ID], attachments)
		}
		out = append(out, v)
	}
	return out, nil
}

type partyNames struct {
	client map[uuid.UUID]string // by client user ID
	lawyer map[uuid.UUID]string // by lawyer profile ID
}

func (m *Module) names(ctx context.Context, bs map[uuid.UUID]*bookings.Facts) (partyNames, error) {
	var clients, lawyers []uuid.UUID
	for _, b := range bs {
		clients = append(clients, b.ClientID)
		lawyers = append(lawyers, b.LawyerID)
	}
	var n partyNames
	var err error
	if n.client, err = m.opts.People.DisplayNames(ctx, clients); err != nil {
		return n, err
	}
	n.lawyer, err = m.opts.Lawyers.DisplayNames(ctx, lawyers)
	return n, err
}

// ---------------------------------------------------------------------------
// Handlers
// ---------------------------------------------------------------------------

// forBooking returns the conversation of a booking, creating it the first
// time either party opens it.
func (m *Module) forBooking(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	bookingID, err := validator.PathUUID(r, "bookingID")
	if err != nil {
		return err
	}
	p, err := authz.MustPrincipal(ctx)
	if err != nil {
		return err
	}
	bs, err := m.opts.Bookings.FactsFor(ctx, []uuid.UUID{bookingID})
	if err != nil {
		return err
	}
	b := bs[bookingID]
	if b == nil {
		return response.NotFound()
	}
	role, err := m.roleFor(ctx, p, b)
	if err != nil {
		return err
	}
	if role == "" {
		return response.NotFound()
	}
	a := chatAvailability(b, m.now(), m.window)
	if !a.Exists {
		return response.Conflict(CodeChatNotAvailable, "Chat opens once the booking is paid.")
	}
	c, err := m.conversationForBooking(ctx, bookingID)
	if err != nil {
		return err
	}
	if c == nil {
		users, err := m.opts.Lawyers.UserIDsForProfiles(ctx, []uuid.UUID{b.LawyerID})
		if err != nil {
			return err
		}
		lawyerUser, ok := users[b.LawyerID]
		if !ok {
			return response.NotFound()
		}
		if c, err = m.ensureConversation(ctx, b.ID, b.ClientID, lawyerUser, a); err != nil {
			return err
		}
	}
	views, err := m.render(ctx, p.UserID, []*convRow{c})
	if err != nil {
		return err
	}
	if len(views) == 0 {
		return response.NotFound()
	}
	response.OK(w, views[0], "")
	return nil
}

func (m *Module) get(w http.ResponseWriter, r *http.Request) error {
	id, err := validator.PathUUID(r, "conversationID")
	if err != nil {
		return err
	}
	s, err := m.open(r.Context(), id)
	if err != nil {
		return err
	}
	views, err := m.render(r.Context(), s.p.UserID, []*convRow{s.conv})
	if err != nil {
		return err
	}
	response.OK(w, views[0], "")
	return nil
}

// inbox lists the caller's conversations, most recent activity first.
func (m *Module) inbox(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	p, err := authz.MustPrincipal(ctx)
	if err != nil {
		return err
	}
	page, err := validator.ParsePage(r)
	if err != nil {
		return err
	}
	args := []any{p.UserID, page.Limit + 1}
	where := ""
	if page.Cursor != "" {
		t, id, err := decodeCursor(page.Cursor)
		if err != nil {
			return err
		}
		args = append(args, t, id)
		where = ` AND (coalesce(c.last_message_at, c.created_at), c.id) < ($3, $4)`
	}
	rows, err := m.db(ctx).Query(ctx, `
		SELECT c.id, c.booking_id, c.status, c.closes_at, c.last_message_at, c.created_at
		  FROM conversation_participants p JOIN conversations c ON c.id = p.conversation_id
		 WHERE p.user_id = $1`+where+`
		 ORDER BY coalesce(c.last_message_at, c.created_at) DESC, c.id DESC
		 LIMIT $2`, args...)
	if err != nil {
		return err
	}
	var convs []*convRow
	for rows.Next() {
		c, err := scanConv(rows)
		if err != nil {
			rows.Close()
			return err
		}
		convs = append(convs, c)
	}
	rows.Close()
	if err := rows.Err(); err != nil {
		return err
	}
	var next *string
	if len(convs) > page.Limit {
		convs = convs[:page.Limit]
		last := convs[len(convs)-1]
		at := last.CreatedAt
		if last.LastMessageAt != nil {
			at = *last.LastMessageAt
		}
		c := encodeCursor(at, last.ID)
		next = &c
	}
	views, err := m.render(ctx, p.UserID, convs)
	if err != nil {
		return err
	}
	response.OK(w, map[string]any{"items": views, "next_cursor": next}, "")
	return nil
}

// UnreadTotals is the badge count across all of a user's conversations.
type UnreadTotals struct {
	Conversations int `json:"conversations"`
	Messages      int `json:"messages"`
}

func (m *Module) unreadTotals(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	p, err := authz.MustPrincipal(ctx)
	if err != nil {
		return err
	}
	var t UnreadTotals
	err = m.db(ctx).QueryRow(ctx, `
		SELECT count(*) FILTER (WHERE n > 0), coalesce(sum(n), 0) FROM (
		  SELECT (SELECT count(*) FROM messages m
		           WHERE m.conversation_id = p.conversation_id AND m.deleted_at IS NULL
		             AND m.sender_id IS DISTINCT FROM p.user_id
		             AND NOT EXISTS (SELECT 1 FROM messages lr WHERE lr.id = p.last_read_message_id
		                              AND (m.created_at, m.id) <= (lr.created_at, lr.id))) AS n
		    FROM conversation_participants p WHERE p.user_id = $1) per`, p.UserID).Scan(&t.Conversations, &t.Messages)
	if err != nil {
		return err
	}
	response.OK(w, t, "")
	return nil
}

func encodeCursor(t time.Time, id uuid.UUID) string {
	return base64.RawURLEncoding.EncodeToString([]byte(t.UTC().Format(time.RFC3339Nano) + "|" + id.String()))
}

func decodeCursor(c string) (time.Time, uuid.UUID, error) {
	bad := response.Validation([]response.FieldError{{Field: "cursor", Code: "invalid", Message: "is not a valid cursor"}})
	raw, err := base64.RawURLEncoding.DecodeString(c)
	if err != nil {
		return time.Time{}, uuid.Nil, bad
	}
	ts, idPart, ok := strings.Cut(string(raw), "|")
	if !ok {
		return time.Time{}, uuid.Nil, bad
	}
	t, err1 := time.Parse(time.RFC3339Nano, ts)
	id, err2 := uuid.Parse(idPart)
	if err1 != nil || err2 != nil {
		return time.Time{}, uuid.Nil, bad
	}
	return t, id, nil
}
