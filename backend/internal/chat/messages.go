package chat

import (
	"context"
	"net/http"
	"regexp"
	"strconv"
	"strings"
	"time"
	"unicode"
	"unicode/utf8"

	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/internal/documents"
	"github.com/trilineum/legaladvisory/backend/pkg/database"
	"github.com/trilineum/legaladvisory/backend/pkg/middleware"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// Message kinds.
const (
	KindText     = "TEXT"
	KindDocument = "DOCUMENT"
	KindSystem   = "SYSTEM"
)

// MaxBodyRunes is the longest message text (and attachment caption).
const MaxBodyRunes = 4000

// Attachment describes a file sent in a message (metadata only).
type Attachment struct {
	ID          uuid.UUID `json:"id"`
	Filename    string    `json:"filename"`
	ContentType string    `json:"content_type"`
	SizeBytes   int64     `json:"size_bytes"`
	IsImage     bool      `json:"is_image"`
}

// Message is a chat message as one participant sees it.
type Message struct {
	ID             uuid.UUID  `json:"id"`
	ConversationID uuid.UUID  `json:"conversation_id"`
	SenderID       *uuid.UUID `json:"sender_id"`
	SenderRole     string     `json:"sender_role"` // CLIENT, LAWYER or SYSTEM
	Kind           string     `json:"kind"`
	Body           *string    `json:"body"`
	// BodyUnavailable is set when stored text cannot be decrypted (for
	// example after a development key was regenerated).
	BodyUnavailable bool        `json:"body_unavailable,omitempty"`
	Attachment      *Attachment `json:"attachment"`
	Deleted         bool        `json:"deleted,omitempty"`
	// ClientMessageID is returned to its sender only.
	ClientMessageID *string   `json:"client_message_id,omitempty"`
	CreatedAt       time.Time `json:"created_at"`
}

// additionalData binds a ciphertext to its message row.
func additionalData(convID, msgID uuid.UUID) []byte {
	return append(convID[:len(convID):len(convID)], msgID[:]...)
}

// messageView renders a stored message for viewer.
func (m *Module) messageView(r *msgRow, viewer uuid.UUID, parts []partRow, files map[uuid.UUID]*documents.Document) *Message {
	v := &Message{ID: r.ID, ConversationID: r.ConversationID, SenderID: r.SenderID, Kind: r.Kind, CreatedAt: r.CreatedAt, SenderRole: KindSystem}
	if r.SenderID != nil {
		for _, p := range parts {
			if p.UserID == *r.SenderID {
				v.SenderRole = p.Role
			}
		}
		if *r.SenderID == viewer {
			v.ClientMessageID = r.ClientMessageID
		}
	}
	if r.DeletedAt != nil {
		v.Deleted = true
		return v
	}
	if r.BodyEnc != nil {
		plain, err := m.box.Open(r.BodyEnc, additionalData(r.ConversationID, r.ID))
		if err != nil {
			// IDs only: never the ciphertext or anything derived from it.
			m.log.Warn("chat message could not be decrypted", "message_id", r.ID.String())
			v.BodyUnavailable = true
		} else {
			body := string(plain)
			v.Body = &body
		}
	}
	if r.DocumentID != nil {
		if d := files[*r.DocumentID]; d != nil {
			v.Attachment = &Attachment{ID: d.ID, Filename: d.Filename, ContentType: d.MimeType, SizeBytes: d.SizeBytes,
				IsImage: documents.IsImage(d.MimeType)}
		}
	}
	return v
}

func (m *Module) attachments(ctx context.Context, rows []*msgRow) (map[uuid.UUID]*documents.Document, error) {
	var ids []uuid.UUID
	for _, r := range rows {
		if r.DocumentID != nil {
			ids = append(ids, *r.DocumentID)
		}
	}
	if len(ids) == 0 {
		return map[uuid.UUID]*documents.Document{}, nil
	}
	return m.opts.Files.Documents(ctx, ids)
}

// views renders messages for viewer.
func (m *Module) views(ctx context.Context, viewer uuid.UUID, parts []partRow, rows []*msgRow) ([]*Message, error) {
	files, err := m.attachments(ctx, rows)
	if err != nil {
		return nil, err
	}
	out := make([]*Message, len(rows))
	for i, r := range rows {
		out[i] = m.messageView(r, viewer, parts, files)
	}
	return out, nil
}

// ---------------------------------------------------------------------------
// History
// ---------------------------------------------------------------------------

// MessagePage is a page of messages, always oldest first.
type MessagePage struct {
	Items []*Message `json:"items"`
	// HasMore reports whether more messages exist in the requested direction.
	HasMore bool `json:"has_more"`
	// NextCursor continues in the same direction: pass it as before= (older
	// history) or after= (newer messages) like the request did.
	NextCursor *uuid.UUID `json:"next_cursor"`
}

const defaultMessageLimit = 30

// messages returns history: the newest messages by default, older ones
// with ?before=<message id>, and newer ones with ?after=<message id> (used
// to catch up after a reconnect).
func (m *Module) messages(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	id, err := validator.PathUUID(r, "conversationID")
	if err != nil {
		return err
	}
	s, err := m.open(ctx, id)
	if err != nil {
		return err
	}
	q := r.URL.Query()
	limit := defaultMessageLimit
	var fields []response.FieldError
	if raw := q.Get("limit"); raw != "" {
		n, err := strconv.Atoi(raw)
		if err != nil || n < 1 || n > validator.MaxPageLimit {
			fields = append(fields, response.FieldError{Field: "limit", Code: "range", Message: "must be between 1 and 100"})
		}
		limit = n
	}
	before, after := q.Get("before"), q.Get("after")
	if before != "" && after != "" {
		fields = append(fields, response.FieldError{Field: "after", Code: "exclusive", Message: "use before or after, not both"})
	}
	var cursor *msgRow
	if c := before + after; c != "" && len(fields) == 0 {
		field := "before"
		if after != "" {
			field = "after"
		}
		cid, err := uuid.Parse(c)
		if err == nil {
			cursor, err = m.message(ctx, s.conv.ID, cid)
			if err != nil {
				return err
			}
		}
		if cursor == nil {
			fields = append(fields, response.FieldError{Field: field, Code: "invalid", Message: "is not a message of this conversation"})
		}
	}
	if len(fields) > 0 {
		return response.Validation(fields)
	}

	var rows []*msgRow
	switch {
	case after != "":
		rows, err = collectMsgs(m.db(ctx).Query(ctx, `SELECT `+msgCols+` FROM messages
			 WHERE conversation_id = $1 AND (created_at, id) > ($2, $3)
			 ORDER BY created_at, id LIMIT $4`, s.conv.ID, cursor.CreatedAt, cursor.ID, limit+1))
	case before != "":
		rows, err = collectMsgs(m.db(ctx).Query(ctx, `SELECT `+msgCols+` FROM messages
			 WHERE conversation_id = $1 AND (created_at, id) < ($2, $3)
			 ORDER BY created_at DESC, id DESC LIMIT $4`, s.conv.ID, cursor.CreatedAt, cursor.ID, limit+1))
	default:
		rows, err = collectMsgs(m.db(ctx).Query(ctx, `SELECT `+msgCols+` FROM messages
			 WHERE conversation_id = $1 ORDER BY created_at DESC, id DESC LIMIT $2`, s.conv.ID, limit+1))
	}
	if err != nil {
		return err
	}
	page := MessagePage{HasMore: len(rows) > limit}
	if page.HasMore {
		rows = rows[:limit]
	}
	if after == "" {
		// Newest-first from the query; return oldest first.
		for i, j := 0, len(rows)-1; i < j; i, j = i+1, j-1 {
			rows[i], rows[j] = rows[j], rows[i]
		}
		if page.HasMore {
			page.NextCursor = &rows[0].ID
		}
	} else if page.HasMore {
		page.NextCursor = &rows[len(rows)-1].ID
	}
	if page.Items, err = m.views(ctx, s.p.UserID, s.parts, rows); err != nil {
		return err
	}
	response.OK(w, page, "")
	return nil
}

// ---------------------------------------------------------------------------
// Sending
// ---------------------------------------------------------------------------

type sendRequest struct {
	ClientMessageID string  `json:"client_message_id" validate:"required,min=8,max=64"`
	Kind            string  `json:"kind" validate:"required,oneof=TEXT DOCUMENT"`
	Body            *string `json:"body"`
	DocumentID      *string `json:"document_id" validate:"omitempty,uuid"`
}

var clientIDPattern = regexp.MustCompile(`^[A-Za-z0-9_-]+$`)

// cleanBody trims a message and removes control characters other than
// line breaks and tabs.
func cleanBody(s string) string {
	s = strings.Map(func(r rune) rune {
		if r == '\n' || r == '\t' || !unicode.IsControl(r) {
			return r
		}
		return -1
	}, s)
	return strings.TrimSpace(s)
}

// send stores a message, then announces it. Retrying with the same
// client_message_id returns the stored message (200) instead of a duplicate.
func (m *Module) send(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	id, err := validator.PathUUID(r, "conversationID")
	if err != nil {
		return err
	}
	var in sendRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	body := ""
	if in.Body != nil {
		body = cleanBody(*in.Body)
	}
	var fields []response.FieldError
	if !clientIDPattern.MatchString(in.ClientMessageID) {
		fields = append(fields, response.FieldError{Field: "client_message_id", Code: "pattern", Message: "may contain only letters, digits, - and _"})
	}
	if utf8.RuneCountInString(body) > MaxBodyRunes {
		fields = append(fields, response.FieldError{Field: "body", Code: "max", Message: "must be at most 4000 characters"})
	}
	var docID uuid.UUID
	switch in.Kind {
	case KindText:
		if body == "" {
			fields = append(fields, response.FieldError{Field: "body", Code: "required", Message: "is required"})
		}
		if in.DocumentID != nil {
			fields = append(fields, response.FieldError{Field: "document_id", Code: "excluded", Message: "is only for DOCUMENT messages"})
		}
	case KindDocument:
		if in.DocumentID == nil {
			fields = append(fields, response.FieldError{Field: "document_id", Code: "required", Message: "is required"})
		} else {
			docID, _ = uuid.Parse(*in.DocumentID)
		}
	}
	if len(fields) > 0 {
		return response.Validation(fields)
	}

	s, err := m.open(ctx, id)
	if err != nil {
		return err
	}
	// A retry of a message that was already stored succeeds even if the
	// conversation has since become read-only.
	if prev, err := m.byClientID(ctx, s, in.ClientMessageID); err != nil {
		return err
	} else if prev != nil {
		return m.replay(ctx, w, s, prev, in.Kind, body, docID)
	}
	if err := s.requireOpen(); err != nil {
		return err
	}
	if in.Kind == KindDocument {
		// Checks the uploaded file (owner, booking, type, size) before it
		// can be sent. Outside the transaction: it reads object storage.
		doc, err := m.opts.Files.Complete(ctx, docID, s.p.UserID, s.conv.BookingID, documents.ContextMessage)
		if err != nil {
			return err
		}
		if !doc.Available() {
			// The scanner could not check it yet; it is never sent unchecked.
			return response.Conflict(documents.CodeDocumentScanning, "This file is still being checked. Try again in a minute.")
		}
	}

	msgID, err := uuid.NewV7()
	if err != nil {
		return err
	}
	var sealed []byte
	if body != "" {
		if sealed, err = m.box.Seal([]byte(body), additionalData(s.conv.ID, msgID)); err != nil {
			return err
		}
	}
	var docRef *uuid.UUID
	if in.Kind == KindDocument {
		docRef = &docID
	}
	var stored *msgRow
	err = m.deps.Tx.WithTx(ctx, func(ctx context.Context) error {
		// One sender at a time per conversation: messages get increasing
		// timestamps in the order they are stored.
		if _, err := m.conversation(ctx, s.conv.ID, true); err != nil {
			return err
		}
		if docRef != nil {
			var used bool
			if err := m.db(ctx).QueryRow(ctx, `SELECT EXISTS (SELECT 1 FROM messages WHERE document_id = $1)`, docID).Scan(&used); err != nil {
				return err
			}
			if used {
				return response.Conflict(CodeAttachmentUsed, "This file has already been sent.")
			}
		}
		var err error
		stored, err = scanMsg(m.db(ctx).QueryRow(ctx, `
			INSERT INTO messages (id, conversation_id, sender_id, kind, body_enc, document_id, client_message_id, created_at)
			VALUES ($1, $2, $3, $4, $5, $6, $7, clock_timestamp())
			RETURNING `+msgCols, msgID, s.conv.ID, s.p.UserID, in.Kind, sealed, docRef, in.ClientMessageID))
		if err != nil {
			return err
		}
		if _, err := m.db(ctx).Exec(ctx, `UPDATE conversations SET last_message_at = $2 WHERE id = $1`, s.conv.ID, stored.CreatedAt); err != nil {
			return err
		}
		// Your own message is read by you.
		_, err = m.db(ctx).Exec(ctx, `UPDATE conversation_participants SET last_read_message_id = $3
			 WHERE conversation_id = $1 AND user_id = $2`, s.conv.ID, s.p.UserID, stored.ID)
		return err
	})
	if database.IsSQLState(err, database.SQLStateUniqueViolation) {
		// A concurrent retry stored it first.
		prev, perr := m.byClientID(ctx, s, in.ClientMessageID)
		if perr != nil || prev == nil {
			return err
		}
		return m.replay(ctx, w, s, prev, in.Kind, body, docID)
	}
	if err != nil {
		return err
	}
	views, err := m.views(ctx, s.p.UserID, s.parts, []*msgRow{stored})
	if err != nil {
		return err
	}
	m.announce(ctx, s, Event{Type: EventMessageCreated, ConversationID: s.conv.ID, MessageID: &stored.ID})
	response.Created(w, views[0], "")
	return nil
}

func (m *Module) byClientID(ctx context.Context, s *session, clientID string) (*msgRow, error) {
	return scanMsg(m.db(ctx).QueryRow(ctx, `SELECT `+msgCols+` FROM messages
		 WHERE conversation_id = $1 AND sender_id = $2 AND client_message_id = $3`, s.conv.ID, s.p.UserID, clientID))
}

// replay answers a retried send. The same client_message_id with different
// content is refused.
func (m *Module) replay(ctx context.Context, w http.ResponseWriter, s *session, prev *msgRow, kind, body string, docID uuid.UUID) error {
	views, err := m.views(ctx, s.p.UserID, s.parts, []*msgRow{prev})
	if err != nil {
		return err
	}
	v := views[0]
	same := v.Kind == kind && (v.Body == nil && body == "" || v.Body != nil && *v.Body == body) &&
		(kind != KindDocument || (prev.DocumentID != nil && *prev.DocumentID == docID))
	if !same {
		return response.NewError(http.StatusUnprocessableEntity, CodeClientMessageUsed,
			"This client_message_id was already used for a different message.")
	}
	response.OK(w, v, "")
	return nil
}

// ---------------------------------------------------------------------------
// Read status
// ---------------------------------------------------------------------------

type readRequest struct {
	LastReadMessageID string `json:"last_read_message_id" validate:"required,uuid"`
}

// ReadState is the caller's read position after marking messages read.
type ReadState struct {
	ConversationID    uuid.UUID  `json:"conversation_id"`
	LastReadMessageID *uuid.UUID `json:"last_read_message_id"`
	UnreadCount       int        `json:"unread_count"`
}

// markRead moves the caller's read position forward (never back) and tells
// the other participant.
func (m *Module) markRead(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	id, err := validator.PathUUID(r, "conversationID")
	if err != nil {
		return err
	}
	var in readRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	s, err := m.open(ctx, id)
	if err != nil {
		return err
	}
	msgID, _ := uuid.Parse(in.LastReadMessageID)
	target, err := m.message(ctx, s.conv.ID, msgID)
	if err != nil {
		return err
	}
	if target == nil {
		return response.Validation([]response.FieldError{{Field: "last_read_message_id", Code: "invalid", Message: "is not a message of this conversation"}})
	}
	tag, err := m.db(ctx).Exec(ctx, `
		UPDATE conversation_participants p SET last_read_message_id = $3
		 WHERE p.conversation_id = $1 AND p.user_id = $2
		   AND (p.last_read_message_id IS NULL OR EXISTS (
		        SELECT 1 FROM messages lr WHERE lr.id = p.last_read_message_id AND (lr.created_at, lr.id) < ($4, $3)))`,
		s.conv.ID, s.p.UserID, target.ID, target.CreatedAt)
	if err != nil {
		return err
	}
	state := ReadState{ConversationID: s.conv.ID, LastReadMessageID: s.me.LastRead}
	if tag.RowsAffected() == 1 {
		state.LastReadMessageID = &target.ID
		m.announce(ctx, s, Event{Type: EventConversationRead, ConversationID: s.conv.ID, UserID: &s.p.UserID, LastReadMessageID: &target.ID})
	}
	me := s.me
	me.LastRead = state.LastReadMessageID
	if state.UnreadCount, err = m.unread(ctx, me); err != nil {
		return err
	}
	response.OK(w, state, "")
	return nil
}

// ---------------------------------------------------------------------------
// Attachments
// ---------------------------------------------------------------------------

type attachmentRequest struct {
	ContentType string `json:"content_type" validate:"required"`
	SizeBytes   int64  `json:"size_bytes" validate:"required"`
	Filename    string `json:"filename" validate:"required,max=255"`
}

func actorOf(r *http.Request, s *session) documents.Actor {
	return documents.Actor{UserID: s.p.UserID, Role: s.me.Role, IP: middleware.ClientIPFromContext(r.Context()), UserAgent: r.UserAgent()}
}

// startAttachment returns a presigned upload for a file to send in this
// conversation. The file is sent with a DOCUMENT message once uploaded.
func (m *Module) startAttachment(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	id, err := validator.PathUUID(r, "conversationID")
	if err != nil {
		return err
	}
	var in attachmentRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	s, err := m.open(ctx, id)
	if err != nil {
		return err
	}
	if err := s.requireOpen(); err != nil {
		return err
	}
	up, err := m.opts.Files.StartUpload(ctx, documents.UploadRequest{
		Actor: actorOf(r, s), Context: documents.ContextMessage, BookingID: s.conv.BookingID,
		ContentType: in.ContentType, SizeBytes: in.SizeBytes, Filename: in.Filename,
	})
	if err != nil {
		return err
	}
	response.Created(w, up, "Upload the file with the returned URL, then send a DOCUMENT message with document_id.")
	return nil
}

// attachmentURL returns a short-lived link to a file sent in this
// conversation (either participant, also when read-only).
func (m *Module) attachmentURL(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	id, err := validator.PathUUID(r, "conversationID")
	if err != nil {
		return err
	}
	docID, err := validator.PathUUID(r, "documentID")
	if err != nil {
		return err
	}
	s, err := m.open(ctx, id)
	if err != nil {
		return err
	}
	var sent bool
	if err := m.db(ctx).QueryRow(ctx, `SELECT EXISTS (SELECT 1 FROM messages
		 WHERE conversation_id = $1 AND document_id = $2 AND deleted_at IS NULL)`, s.conv.ID, docID).Scan(&sent); err != nil {
		return err
	}
	if !sent {
		return response.NotFound()
	}
	req, err := m.opts.Files.DownloadURL(ctx, docID, s.conv.BookingID, actorOf(r, s))
	if err != nil {
		return err
	}
	response.OK(w, req, "")
	return nil
}
