package support

import (
	"context"
	"crypto/rand"
	"errors"
	"strconv"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/internal/documents"
	"github.com/trilineum/legaladvisory/backend/pkg/database"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
)

// ticketRow is a support ticket as stored.
type ticketRow struct {
	ID              uuid.UUID
	Reference       string
	RequesterID     uuid.UUID
	RequesterType   string
	BookingID       *uuid.UUID
	Category        string
	Subject         string
	Status          string
	Priority        string
	AssignedTo      *uuid.UUID
	FirstResponseAt *time.Time
	SLADueAt        *time.Time
	ResolvedAt      *time.Time
	ClosedAt        *time.Time
	CreatedAt       time.Time
	UpdatedAt       time.Time
	LastActivityAt  time.Time
}

const ticketCols = `id, reference, requester_id, requester_type, booking_id, category, subject, status, priority, assigned_to,
	first_response_at, sla_due_at, resolved_at, closed_at, created_at, updated_at, last_activity_at`

func (m *Module) loadTicket(ctx context.Context, id uuid.UUID, lock bool) (*ticketRow, error) {
	q := `SELECT ` + ticketCols + ` FROM support_tickets WHERE id = $1`
	if lock {
		q += ` FOR UPDATE`
	}
	rows, err := m.deps.Tx.Conn(ctx).Query(ctx, q, id)
	if err != nil {
		return nil, err
	}
	t, err := pgx.CollectOneRow(rows, pgx.RowToStructByPos[ticketRow])
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, nil
	}
	return &t, err
}

func errClosed() error {
	return response.Conflict(CodeTicketClosed, "This ticket is closed. Open a new one if you still need help.")
}

// ---------------------------------------------------------------------------
// Creating tickets
// ---------------------------------------------------------------------------

const refAlphabet = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"

func newReference() (string, error) {
	b := make([]byte, 8)
	if _, err := rand.Read(b); err != nil {
		return "", err
	}
	for i := range b {
		b[i] = refAlphabet[int(b[i])%len(refAlphabet)]
	}
	return "LA-ST-" + string(b), nil
}

// newTicket is a ticket to open, with its first message.
type newTicket struct {
	requester     who
	requesterType string // CLIENT or LAWYER
	bookingID     *uuid.UUID
	category      string
	subject       string
	body          string
	priority      string
}

// open creates a ticket, its first message and its CREATED event, in the
// transaction in ctx.
func (m *Module) open(ctx context.Context, in newTicket) (*ticketRow, error) {
	id, err := uuid.NewV7()
	if err != nil {
		return nil, err
	}
	db := m.deps.Tx.Conn(ctx)
	for attempt := 0; ; attempt++ {
		ref, err := newReference()
		if err != nil {
			return nil, err
		}
		_, err = db.Exec(ctx, `INSERT INTO support_tickets
			(id, reference, requester_id, requester_type, booking_id, category, subject, status, priority, sla_due_at)
			VALUES ($1, $2, $3, $4, $5, $6, $7, 'OPEN', $8, now() + make_interval(secs => $9))`,
			id, ref, *in.requester.id, in.requesterType, in.bookingID, in.category, in.subject, in.priority,
			slaFor[in.priority].Seconds())
		if database.IsSQLState(err, database.SQLStateUniqueViolation) && attempt < 3 {
			continue // reference collision: draw again
		}
		if err != nil {
			return nil, err
		}
		break
	}
	if _, err := m.addMessage(ctx, id, in.requester, in.body, false); err != nil {
		return nil, err
	}
	if err := m.record(ctx, event{ticket: id, by: in.requester, action: "CREATED", to: StatusOpen,
		extra: map[string]any{"category": in.category, "priority": in.priority, "booking_id": in.bookingID}}); err != nil {
		return nil, err
	}
	return m.loadTicket(ctx, id, false)
}

// ---------------------------------------------------------------------------
// Messages and attachments
// ---------------------------------------------------------------------------

func authorType(by who) string {
	if by.kind == actorStaff || by.kind == actorSystem {
		return by.kind
	}
	return actorRequester
}

// addMessage inserts a message (no event; callers record the right one).
func (m *Module) addMessage(ctx context.Context, ticketID uuid.UUID, by who, body string, internal bool) (uuid.UUID, error) {
	id, err := uuid.NewV7()
	if err != nil {
		return id, err
	}
	_, err = m.deps.Tx.Conn(ctx).Exec(ctx, `INSERT INTO support_ticket_messages
		(id, ticket_id, author_id, author_type, is_internal_note, body, created_at) VALUES ($1, $2, $3, $4, $5, $6, clock_timestamp())`,
		id, ticketID, by.id, authorType(by), internal, body)
	return id, err
}

// attach links uploaded files to a message. Each must belong to the ticket,
// have been uploaded by `owner`, be checked (or still being scanned) and not
// be attached elsewhere.
func (m *Module) attach(ctx context.Context, ticketID, messageID, owner uuid.UUID, ids []uuid.UUID) error {
	if len(ids) == 0 {
		return nil
	}
	if len(ids) > maxFilesPerMessage {
		return response.Validation([]response.FieldError{{Field: "document_ids", Code: "max", Message: "at most 5 files per message"}})
	}
	docs, err := m.o.Files.Documents(ctx, ids)
	if err != nil {
		return err
	}
	for _, id := range ids {
		d := docs[id]
		if d == nil || d.Context != documents.ContextSupport || d.TicketID != ticketID || d.OwnerID != owner ||
			(d.Status != documents.StatusAvailable && d.Status != documents.StatusScanning) {
			return response.NewError(422, CodeAttachment, "A file could not be attached. Upload it again.")
		}
		_, err := m.deps.Tx.Conn(ctx).Exec(ctx, `INSERT INTO support_ticket_attachments (message_id, document_id) VALUES ($1, $2)`,
			messageID, id)
		if database.IsSQLState(err, database.SQLStateUniqueViolation) {
			return response.NewError(422, CodeAttachment, "A file is already attached to another message.")
		}
		if err != nil {
			return err
		}
	}
	return nil
}

// post adds a reply or note with files and records it in the timeline.
func (m *Module) post(ctx context.Context, t *ticketRow, by who, body string, internal bool, files []uuid.UUID) error {
	body = strings.TrimSpace(body)
	if body == "" && len(files) == 0 {
		return response.Validation([]response.FieldError{{Field: "body", Code: "required", Message: "write a message or attach a file"}})
	}
	msg, err := m.addMessage(ctx, t.ID, by, body, internal)
	if err != nil {
		return err
	}
	if err := m.attach(ctx, t.ID, msg, *by.id, files); err != nil {
		return err
	}
	if by.kind == actorStaff && !internal {
		if _, err := m.deps.Tx.Conn(ctx).Exec(ctx, `UPDATE support_tickets SET first_response_at = coalesce(first_response_at, now())
			WHERE id = $1`, t.ID); err != nil {
			return err
		}
	}
	action := "REPLIED"
	if internal {
		action = "NOTE_ADDED"
	}
	if err := m.record(ctx, event{ticket: t.ID, by: by, action: action, internal: internal,
		extra: map[string]any{"files": len(files)}}); err != nil {
		return err
	}
	if len(files) > 0 {
		if err := m.record(ctx, event{ticket: t.ID, by: by, action: "FILE_ATTACHED", to: strconv.Itoa(len(files)), internal: internal,
			extra: map[string]any{"document_ids": files}}); err != nil {
			return err
		}
	}
	return m.touch(ctx, t.ID)
}

// ---------------------------------------------------------------------------
// Status
// ---------------------------------------------------------------------------

// setStatus changes a ticket's status and records it. Closing is final;
// resolving records when.
func (m *Module) setStatus(ctx context.Context, t *ticketRow, by who, to string) error {
	if t.Status == to {
		return nil
	}
	if t.Status == StatusClosed {
		return errClosed()
	}
	if _, err := m.deps.Tx.Conn(ctx).Exec(ctx, `UPDATE support_tickets SET status = $2,
		resolved_at = CASE WHEN $2 IN ('RESOLVED', 'CLOSED') THEN coalesce(resolved_at, now()) ELSE NULL END,
		closed_at = CASE WHEN $2 = 'CLOSED' THEN now() ELSE NULL END,
		last_activity_at = now()
		WHERE id = $1`, t.ID, to); err != nil {
		return err
	}
	from := t.Status
	t.Status = to
	return m.record(ctx, event{ticket: t.ID, by: by, action: "STATUS_CHANGED", from: from, to: to})
}

// CloseStale closes resolved tickets with no activity for a week. It returns
// how many were closed.
func (m *Module) CloseStale(ctx context.Context) (int, error) {
	rows, err := m.deps.Tx.Conn(ctx).Query(ctx, `SELECT id FROM support_tickets
		WHERE status = 'RESOLVED' AND last_activity_at < $1 ORDER BY last_activity_at LIMIT 200`, m.now().Add(-autoCloseAfter))
	if err != nil {
		return 0, err
	}
	ids, err := pgx.CollectRows(rows, pgx.RowTo[uuid.UUID])
	if err != nil {
		return 0, err
	}
	closed := 0
	for _, id := range ids {
		err := m.deps.Tx.WithTx(ctx, func(ctx context.Context) error {
			t, err := m.loadTicket(ctx, id, true)
			if err != nil || t == nil || t.Status != StatusResolved {
				return err
			}
			closed++
			return m.setStatus(ctx, t, system, StatusClosed)
		})
		if err != nil {
			return closed, err
		}
	}
	return closed, nil
}

// ---------------------------------------------------------------------------
// Views
// ---------------------------------------------------------------------------

// Attachment is a file on a message (metadata only).
type Attachment struct {
	ID          uuid.UUID `json:"id"`
	Filename    string    `json:"filename"`
	ContentType string    `json:"content_type"`
	SizeBytes   int64     `json:"size_bytes"`
	Status      string    `json:"status"`
}

// Message is a reply or internal note.
type Message struct {
	ID          uuid.UUID    `json:"id"`
	AuthorType  string       `json:"author_type"`
	AuthorName  string       `json:"author_name"`
	Internal    bool         `json:"internal"`
	Body        string       `json:"body"`
	Attachments []Attachment `json:"attachments"`
	CreatedAt   time.Time    `json:"created_at"`
}

// Event is one entry of the ticket's timeline.
type Event struct {
	ID        uuid.UUID  `json:"id"`
	ActorType string     `json:"actor_type"`
	ActorID   *uuid.UUID `json:"actor_id,omitempty"`
	ActorName string     `json:"actor_name"`
	Action    string     `json:"action"`
	From      *string    `json:"from"`
	To        *string    `json:"to"`
	Internal  bool       `json:"internal"`
	CreatedAt time.Time  `json:"created_at"`
}

// thread loads the messages and timeline. For the requester, internal notes
// and events are left out and staff appear as "Support team".
func (m *Module) thread(ctx context.Context, ticketID uuid.UUID, staffView bool) ([]Message, []Event, error) {
	db := m.deps.Tx.Conn(ctx)
	rows, err := db.Query(ctx, `SELECT id, author_id, author_type, is_internal_note, body, created_at
		FROM support_ticket_messages WHERE ticket_id = $1 AND ($2 OR NOT is_internal_note) ORDER BY created_at, id`, ticketID, staffView)
	if err != nil {
		return nil, nil, err
	}
	type raw struct {
		ID         uuid.UUID
		AuthorID   *uuid.UUID
		AuthorType string
		Internal   bool
		Body       string
		CreatedAt  time.Time
	}
	msgs, err := pgx.CollectRows(rows, pgx.RowToStructByPos[raw])
	if err != nil {
		return nil, nil, err
	}
	rows, err = db.Query(ctx, `SELECT id, actor_type, actor_id, action, from_value, to_value, internal, created_at
		FROM support_ticket_events WHERE ticket_id = $1 AND ($2 OR NOT internal) ORDER BY created_at, id`, ticketID, staffView)
	if err != nil {
		return nil, nil, err
	}
	events, err := pgx.CollectRows(rows, func(r pgx.CollectableRow) (Event, error) {
		var e Event
		err := r.Scan(&e.ID, &e.ActorType, &e.ActorID, &e.Action, &e.From, &e.To, &e.Internal, &e.CreatedAt)
		return e, err
	})
	if err != nil {
		return nil, nil, err
	}

	// Names (staff names for staff only) and attachments.
	var people []uuid.UUID
	var msgIDs []uuid.UUID
	for _, r := range msgs {
		msgIDs = append(msgIDs, r.ID)
		if r.AuthorID != nil {
			people = append(people, *r.AuthorID)
		}
	}
	for _, e := range events {
		if e.ActorID != nil {
			people = append(people, *e.ActorID)
		}
	}
	names, err := m.o.People.DisplayNames(ctx, people)
	if err != nil {
		return nil, nil, err
	}
	files, err := m.attachments(ctx, msgIDs)
	if err != nil {
		return nil, nil, err
	}
	name := func(kind string, id *uuid.UUID) string {
		switch {
		case kind == actorSystem:
			return "Legal Advisory"
		case kind == actorStaff && !staffView:
			return "Support team"
		case id != nil:
			return names[*id]
		}
		return ""
	}
	out := make([]Message, 0, len(msgs))
	for _, r := range msgs {
		a := files[r.ID]
		if a == nil {
			a = []Attachment{}
		}
		out = append(out, Message{ID: r.ID, AuthorType: r.AuthorType, AuthorName: name(r.AuthorType, r.AuthorID),
			Internal: r.Internal, Body: r.Body, Attachments: a, CreatedAt: r.CreatedAt})
	}
	for i := range events {
		events[i].ActorName = name(events[i].ActorType, events[i].ActorID)
		if !staffView {
			events[i].ActorID = nil
		}
	}
	if events == nil {
		events = []Event{}
	}
	return out, events, nil
}

func (m *Module) attachments(ctx context.Context, messageIDs []uuid.UUID) (map[uuid.UUID][]Attachment, error) {
	out := map[uuid.UUID][]Attachment{}
	if len(messageIDs) == 0 {
		return out, nil
	}
	rows, err := m.deps.Tx.Conn(ctx).Query(ctx, `SELECT message_id, document_id FROM support_ticket_attachments
		WHERE message_id = ANY ($1) ORDER BY document_id`, messageIDs)
	if err != nil {
		return nil, err
	}
	type link struct{ Message, Doc uuid.UUID }
	links, err := pgx.CollectRows(rows, pgx.RowToStructByPos[link])
	if err != nil {
		return nil, err
	}
	ids := make([]uuid.UUID, len(links))
	for i, l := range links {
		ids[i] = l.Doc
	}
	docs, err := m.o.Files.Documents(ctx, ids)
	if err != nil {
		return nil, err
	}
	for _, l := range links {
		if d := docs[l.Doc]; d != nil {
			out[l.Message] = append(out[l.Message], Attachment{ID: d.ID, Filename: d.Filename, ContentType: d.MimeType,
				SizeBytes: d.SizeBytes, Status: d.Status})
		}
	}
	return out, nil
}

// visibleToRequester reports whether a document is attached to a message the
// requester can see.
func (m *Module) visibleToRequester(ctx context.Context, ticketID, docID uuid.UUID) (bool, error) {
	var ok bool
	err := m.deps.Tx.Conn(ctx).QueryRow(ctx, `SELECT EXISTS (SELECT 1 FROM support_ticket_attachments a
		JOIN support_ticket_messages msg ON msg.id = a.message_id
		WHERE a.document_id = $1 AND msg.ticket_id = $2 AND NOT msg.is_internal_note)`, docID, ticketID).Scan(&ok)
	return ok, err
}
