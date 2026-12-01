//go:build integration

package tests

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"

	"github.com/coder/websocket"
	"github.com/coder/websocket/wsjson"
	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/internal/auth"
	"github.com/trilineum/legaladvisory/backend/internal/chat"
)

// ---------------------------------------------------------------------------
// helpers
// ---------------------------------------------------------------------------

type chatMessage struct {
	ID              uuid.UUID  `json:"id"`
	ConversationID  uuid.UUID  `json:"conversation_id"`
	SenderID        *uuid.UUID `json:"sender_id"`
	SenderRole      string     `json:"sender_role"`
	Kind            string     `json:"kind"`
	Body            *string    `json:"body"`
	BodyUnavailable bool       `json:"body_unavailable"`
	ClientMessageID *string    `json:"client_message_id"`
	Attachment      *struct {
		ID          uuid.UUID `json:"id"`
		Filename    string    `json:"filename"`
		ContentType string    `json:"content_type"`
		IsImage     bool      `json:"is_image"`
	} `json:"attachment"`
}

type chatConversation struct {
	ID             uuid.UUID `json:"id"`
	Status         string    `json:"status"`
	CanSend        bool      `json:"can_send"`
	ReadOnlyReason *string   `json:"read_only_reason"`
	MyRole         string    `json:"my_role"`
	UnreadCount    int       `json:"unread_count"`
	Booking        struct {
		ID uuid.UUID `json:"id"`
	} `json:"booking"`
	Participants []struct {
		UserID            uuid.UUID  `json:"user_id"`
		Role              string     `json:"role"`
		Name              string     `json:"name"`
		LastReadMessageID *uuid.UUID `json:"last_read_message_id"`
	} `json:"participants"`
	LastMessage *chatMessage `json:"last_message"`
}

type chatPage struct {
	Items      []chatMessage `json:"items"`
	HasMore    bool          `json:"has_more"`
	NextCursor *uuid.UUID    `json:"next_cursor"`
}

func (e *authEnv) chatModule() *chat.Module {
	e.t.Helper()
	for _, m := range e.modules {
		if c, ok := m.(*chat.Module); ok {
			return c
		}
	}
	e.t.Fatal("chat module not found")
	return nil
}

// paidBooking books and pays a slot of the parties' lawyer at hour (10:00 = 10).
func (e *authEnv) paidBooking(p *bookingParties, hour int) bookingView {
	e.t.Helper()
	b := e.book(p.clientTok, p.lawyer.Services[0], at10(p.slotDay, hour, 0))
	e.pay(b.ID, b.Price.Total)
	return b
}

func (e *authEnv) conversationFor(token string, bookingID uuid.UUID) chatConversation {
	e.t.Helper()
	r := e.call(http.MethodGet, "/api/v1/bookings/"+bookingID.String()+"/conversation", token, nil)
	expectStatus(e.t, r, http.StatusOK, "")
	var c chatConversation
	r.decode(e.t, &c)
	return c
}

func (e *authEnv) sendText(token string, conv uuid.UUID, body string) apiResponse {
	e.t.Helper()
	return e.call(http.MethodPost, "/api/v1/conversations/"+conv.String()+"/messages", token, map[string]any{
		"client_message_id": "c-" + uuid.NewString()[:12], "kind": "TEXT", "body": body,
	})
}

func (e *authEnv) mustSend(token string, conv uuid.UUID, body string) chatMessage {
	e.t.Helper()
	r := e.sendText(token, conv, body)
	expectStatus(e.t, r, http.StatusCreated, "")
	var m chatMessage
	r.decode(e.t, &m)
	return m
}

func (e *authEnv) history(token string, conv uuid.UUID, query string) chatPage {
	e.t.Helper()
	r := e.call(http.MethodGet, "/api/v1/conversations/"+conv.String()+"/messages"+query, token, nil)
	expectStatus(e.t, r, http.StatusOK, "")
	var p chatPage
	r.decode(e.t, &p)
	return p
}

func bodies(ms []chatMessage) []string {
	out := make([]string, len(ms))
	for i, m := range ms {
		if m.Body != nil {
			out[i] = *m.Body
		}
	}
	return out
}

// ---------------------------------------------------------------------------
// Access control
// ---------------------------------------------------------------------------

func TestChatAccessControl(t *testing.T) {
	e := newAuthEnv(t, nil)
	p := e.parties()

	// No payment, no chat.
	unpaid := e.book(p.clientTok, p.lawyer.Services[0], at10(p.slotDay, 10, 0))
	expectStatus(t, e.call(http.MethodGet, "/api/v1/bookings/"+unpaid.ID.String()+"/conversation", p.clientTok, nil),
		http.StatusConflict, chat.CodeChatNotAvailable)

	b := e.paidBooking(p, 12)
	c := e.conversationFor(p.clientTok, b.ID)
	if c.MyRole != "CLIENT" || c.Status != "OPEN" || !c.CanSend || len(c.Participants) != 2 || c.Booking.ID != b.ID {
		t.Fatalf("client view = %+v", c)
	}
	l := e.conversationFor(p.lawyerTok, b.ID)
	if l.ID != c.ID || l.MyRole != "LAWYER" {
		t.Fatalf("lawyer sees a different conversation: %+v", l)
	}
	names := map[string]string{}
	for _, pt := range c.Participants {
		names[pt.Role] = pt.Name
	}
	if names["LAWYER"] != "Engine Advocate" || names["CLIENT"] == "" {
		t.Fatalf("participant names = %v", names)
	}
	msg := e.mustSend(p.clientTok, c.ID, "Hello, I have a question about my lease.")

	// Another client, another lawyer and staff cannot reach it in any way.
	conv := "/api/v1/conversations/" + c.ID.String()
	for _, tok := range []string{p.otherTok, p.otherLawyer} {
		expectStatus(t, e.call(http.MethodGet, "/api/v1/bookings/"+b.ID.String()+"/conversation", tok, nil), http.StatusNotFound, "NOT_FOUND")
		expectStatus(t, e.call(http.MethodGet, conv, tok, nil), http.StatusNotFound, "NOT_FOUND")
		expectStatus(t, e.call(http.MethodGet, conv+"/messages", tok, nil), http.StatusNotFound, "NOT_FOUND")
		expectStatus(t, e.sendText(tok, c.ID, "let me in"), http.StatusNotFound, "NOT_FOUND")
		expectStatus(t, e.call(http.MethodPost, conv+"/read", tok, map[string]any{"last_read_message_id": msg.ID}), http.StatusNotFound, "NOT_FOUND")
		expectStatus(t, e.call(http.MethodPost, conv+"/attachments", tok,
			map[string]any{"content_type": "application/pdf", "size_bytes": 10, "filename": "x.pdf"}), http.StatusNotFound, "NOT_FOUND")
		r := e.call(http.MethodGet, "/api/v1/conversations", tok, nil)
		expectStatus(t, r, http.StatusOK, "")
		if strings.Contains(r.Raw, c.ID.String()) {
			t.Fatal("another user's inbox lists the conversation")
		}
	}
	staffTok, _ := e.staffToken("SUPPORT")
	expectStatus(t, e.call(http.MethodGet, conv+"/messages", staffTok, nil), http.StatusForbidden, "FORBIDDEN")
	expectStatus(t, e.call(http.MethodGet, conv+"/messages", "", nil), http.StatusUnauthorized, "UNAUTHENTICATED")
	// Malformed and unknown IDs look the same as other people's.
	expectStatus(t, e.call(http.MethodGet, "/api/v1/conversations/not-a-uuid", p.clientTok, nil), http.StatusNotFound, "NOT_FOUND")
	expectStatus(t, e.call(http.MethodGet, "/api/v1/conversations/"+uuid.NewString(), p.clientTok, nil), http.StatusNotFound, "NOT_FOUND")

	// The other party's inbox shows it with the unread message.
	r := e.call(http.MethodGet, "/api/v1/conversations", p.lawyerTok, nil)
	expectStatus(t, r, http.StatusOK, "")
	var inbox struct {
		Items []chatConversation `json:"items"`
	}
	r.decode(t, &inbox)
	if len(inbox.Items) != 1 || inbox.Items[0].UnreadCount != 1 || inbox.Items[0].LastMessage == nil ||
		inbox.Items[0].LastMessage.ID != msg.ID {
		t.Fatalf("lawyer inbox = %+v", inbox.Items)
	}
}

// ---------------------------------------------------------------------------
// Messages, idempotency, read status, pagination, encryption
// ---------------------------------------------------------------------------

func TestChatMessaging(t *testing.T) {
	e := newAuthEnv(t, nil)
	p := e.parties()
	c := e.conversationFor(p.clientTok, e.paidBooking(p, 10).ID)
	path := "/api/v1/conversations/" + c.ID.String() + "/messages"

	// Validation.
	for name, body := range map[string]map[string]any{
		"empty text":       {"client_message_id": "c-12345678", "kind": "TEXT", "body": "   \n "},
		"too long":         {"client_message_id": "c-12345678", "kind": "TEXT", "body": strings.Repeat("a", chat.MaxBodyRunes+1)},
		"bad client id":    {"client_message_id": "has spaces!", "kind": "TEXT", "body": "hi"},
		"short client id":  {"client_message_id": "c1", "kind": "TEXT", "body": "hi"},
		"document no file": {"client_message_id": "c-12345678", "kind": "DOCUMENT"},
		"text with file":   {"client_message_id": "c-12345678", "kind": "TEXT", "body": "hi", "document_id": uuid.NewString()},
		"system kind":      {"client_message_id": "c-12345678", "kind": "SYSTEM", "body": "hi"},
	} {
		if r := e.call(http.MethodPost, path, p.clientTok, body); r.Status != http.StatusUnprocessableEntity {
			t.Errorf("%s: status %d %s", name, r.Status, r.Raw)
		}
	}

	// Idempotent sends.
	send := map[string]any{"client_message_id": "retry-0001", "kind": "TEXT", "body": "  Can we meet on Friday?\u0007 "}
	first := e.call(http.MethodPost, path, p.clientTok, send)
	expectStatus(t, first, http.StatusCreated, "")
	var m1 chatMessage
	first.decode(t, &m1)
	if m1.Body == nil || *m1.Body != "Can we meet on Friday?" || m1.SenderRole != "CLIENT" || m1.ClientMessageID == nil {
		t.Fatalf("sent = %+v", m1)
	}
	again := e.call(http.MethodPost, path, p.clientTok, send)
	expectStatus(t, again, http.StatusOK, "")
	var m1b chatMessage
	again.decode(t, &m1b)
	if m1b.ID != m1.ID {
		t.Fatal("a retry created a second message")
	}
	send["body"] = "something else"
	expectStatus(t, e.call(http.MethodPost, path, p.clientTok, send), http.StatusUnprocessableEntity, chat.CodeClientMessageUsed)
	// The same client ID from the other participant is a different message.
	expectStatus(t, e.call(http.MethodPost, path, p.lawyerTok, send), http.StatusCreated, "")

	// The text is encrypted at rest and bound to its row.
	var sealed []byte
	if err := requireDB(t).QueryRow(context.Background(), `SELECT body_enc FROM messages WHERE id = $1`, m1.ID).Scan(&sealed); err != nil {
		t.Fatal(err)
	}
	if len(sealed) == 0 || bytes.Contains(sealed, []byte("Friday")) {
		t.Fatal("message body is not encrypted at rest")
	}
	// A ciphertext moved to another row does not open.
	m2 := e.mustSend(p.clientTok, c.ID, "second")
	mustExec(t, requireDB(t), `UPDATE messages SET body_enc = $2 WHERE id = $1`, m2.ID, sealed)
	page := e.history(p.lawyerTok, c.ID, "")
	for _, m := range page.Items {
		if m.ID == m2.ID && (!m.BodyUnavailable || m.Body != nil) {
			t.Fatalf("moved ciphertext opened: %+v", m)
		}
	}
	// The other participant never sees the sender's client ID.
	for _, m := range page.Items {
		if m.SenderRole == "CLIENT" && m.ClientMessageID != nil {
			t.Fatal("client_message_id leaked to the other participant")
		}
	}

	// Read status and unread counts.
	unread := func(tok string) (conversations, messages int) {
		r := e.call(http.MethodGet, "/api/v1/conversations/unread", tok, nil)
		expectStatus(t, r, http.StatusOK, "")
		var u chat.UnreadTotals
		r.decode(t, &u)
		return u.Conversations, u.Messages
	}
	// The lawyer's own reply counts as having read what came before it, so
	// only the client's second message is unread for the lawyer; the client
	// sent last and has nothing unread.
	if cs, ms := unread(p.lawyerTok); cs != 1 || ms != 1 {
		t.Fatalf("lawyer unread = %d conversations, %d messages", cs, ms)
	}
	if cs, ms := unread(p.clientTok); cs != 0 || ms != 0 {
		t.Fatalf("client unread = %d conversations, %d messages", cs, ms)
	}
	read := func(tok string, id uuid.UUID) chat.ReadState {
		r := e.call(http.MethodPost, "/api/v1/conversations/"+c.ID.String()+"/read", tok, map[string]any{"last_read_message_id": id})
		expectStatus(t, r, http.StatusOK, "")
		var s chat.ReadState
		r.decode(t, &s)
		return s
	}
	if s := read(p.lawyerTok, m2.ID); s.UnreadCount != 0 || *s.LastReadMessageID != m2.ID {
		t.Fatalf("after reading all: %+v", s)
	}
	if cs, ms := unread(p.lawyerTok); cs != 0 || ms != 0 {
		t.Fatalf("lawyer unread after reading = %d, %d", cs, ms)
	}
	// The read position never moves back.
	if s := read(p.lawyerTok, m1.ID); *s.LastReadMessageID != m2.ID || s.UnreadCount != 0 {
		t.Fatalf("read position moved back: %+v", s)
	}
	expectStatus(t, e.call(http.MethodPost, "/api/v1/conversations/"+c.ID.String()+"/read", p.lawyerTok,
		map[string]any{"last_read_message_id": uuid.NewString()}), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	// The client sees how far the lawyer has read.
	cv := e.conversationFor(p.clientTok, c.Booking.ID)
	for _, pt := range cv.Participants {
		if pt.Role == "LAWYER" && (pt.LastReadMessageID == nil || *pt.LastReadMessageID != m2.ID) {
			t.Fatalf("lawyer read position as the client sees it: %+v", pt)
		}
	}

	// Pagination: history is oldest first; before= goes back, after= catches up.
	// Both participants take turns (each stays under the per-user send limit).
	for i := range 33 {
		tok := p.clientTok
		if i%2 == 1 {
			tok = p.lawyerTok
		}
		e.mustSend(tok, c.ID, fmt.Sprintf("msg %02d", i))
	}
	newest := e.history(p.clientTok, c.ID, "?limit=10")
	if got := bodies(newest.Items); len(got) != 10 || got[0] != "msg 23" || got[9] != "msg 32" || !newest.HasMore {
		t.Fatalf("newest page = %v has_more=%v", got, newest.HasMore)
	}
	older := e.history(p.clientTok, c.ID, "?limit=10&before="+newest.NextCursor.String())
	if got := bodies(older.Items); got[0] != "msg 13" || got[9] != "msg 22" {
		t.Fatalf("older page = %v", got)
	}
	all := e.history(p.clientTok, c.ID, "?limit=100")
	if len(all.Items) != 36 || all.HasMore {
		t.Fatalf("all = %d items, has_more=%v", len(all.Items), all.HasMore)
	}
	catchUp := e.history(p.clientTok, c.ID, "?limit=5&after="+all.Items[30].ID.String())
	if got := bodies(catchUp.Items); len(got) != 5 || got[0] != "msg 28" || got[4] != "msg 32" || catchUp.HasMore {
		t.Fatalf("after page = %v has_more=%v", got, catchUp.HasMore)
	}
	partial := e.history(p.clientTok, c.ID, "?limit=2&after="+all.Items[30].ID.String())
	if !partial.HasMore || *partial.NextCursor != partial.Items[1].ID {
		t.Fatalf("after page cursor = %+v", partial)
	}
	for _, q := range []string{"?before=" + uuid.NewString(), "?after=nope", "?limit=0", "?limit=101",
		"?before=" + all.Items[1].ID.String() + "&after=" + all.Items[0].ID.String()} {
		if r := e.call(http.MethodGet, path+q, p.clientTok, nil); r.Status != http.StatusUnprocessableEntity {
			t.Errorf("%s: status %d", q, r.Status)
		}
	}
	// A message ID from another conversation is not a valid cursor here.
	other := e.conversationFor(p.clientTok, e.paidBooking(p, 14).ID)
	foreign := e.mustSend(p.clientTok, other.ID, "elsewhere")
	expectStatus(t, e.call(http.MethodGet, path+"?before="+foreign.ID.String(), p.clientTok, nil), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	expectStatus(t, e.call(http.MethodPost, "/api/v1/conversations/"+c.ID.String()+"/read", p.clientTok,
		map[string]any{"last_read_message_id": foreign.ID}), http.StatusUnprocessableEntity, "VALIDATION_FAILED")

	// The inbox lists the most recently active conversation first.
	r := e.call(http.MethodGet, "/api/v1/conversations?limit=1", p.clientTok, nil)
	expectStatus(t, r, http.StatusOK, "")
	var inbox struct {
		Items      []chatConversation `json:"items"`
		NextCursor *string            `json:"next_cursor"`
	}
	r.decode(t, &inbox)
	if len(inbox.Items) != 1 || inbox.Items[0].ID != other.ID || inbox.NextCursor == nil {
		t.Fatalf("inbox page 1 = %+v", inbox)
	}
	r = e.call(http.MethodGet, "/api/v1/conversations?limit=1&cursor="+*inbox.NextCursor, p.clientTok, nil)
	r.decode(t, &inbox)
	if len(inbox.Items) != 1 || inbox.Items[0].ID != c.ID || inbox.NextCursor != nil {
		t.Fatalf("inbox page 2 = %+v", inbox)
	}
}

func TestChatSendRateLimit(t *testing.T) {
	e := newAuthEnv(t, nil)
	p := e.parties()
	c := e.conversationFor(p.clientTok, e.paidBooking(p, 10).ID)
	for i := range 30 {
		expectStatus(t, e.sendText(p.clientTok, c.ID, fmt.Sprintf("n %d", i)), http.StatusCreated, "")
	}
	expectStatus(t, e.sendText(p.clientTok, c.ID, "one too many"), http.StatusTooManyRequests, "RATE_LIMITED")
	// The limit is per user: the lawyer can still answer.
	expectStatus(t, e.sendText(p.lawyerTok, c.ID, "slow down please"), http.StatusCreated, "")
}

// ---------------------------------------------------------------------------
// Booking rules: read-only after cancellation and after the chat window
// ---------------------------------------------------------------------------

func TestChatFollowsBookingRules(t *testing.T) {
	e := newAuthEnv(t, nil)
	p := e.parties()

	// Cancelled after payment: history stays, nothing new can be sent.
	cancelled := e.paidBooking(p, 10)
	c := e.conversationFor(p.clientTok, cancelled.ID)
	e.mustSend(p.lawyerTok, c.ID, "Please bring your documents.")
	expectStatus(t, e.action(p.clientTok, cancelled.ID, "cancel", nil), http.StatusOK, "")
	ro := e.conversationFor(p.clientTok, cancelled.ID)
	if ro.Status != "READ_ONLY" || ro.CanSend || ro.ReadOnlyReason == nil {
		t.Fatalf("cancelled booking chat = %+v", ro)
	}
	expectStatus(t, e.sendText(p.clientTok, c.ID, "one more thing"), http.StatusConflict, chat.CodeReadOnly)
	expectStatus(t, e.call(http.MethodPost, "/api/v1/conversations/"+c.ID.String()+"/attachments", p.clientTok,
		map[string]any{"content_type": "application/pdf", "size_bytes": 10, "filename": "x.pdf"}), http.StatusConflict, chat.CodeReadOnly)
	if h := e.history(p.clientTok, c.ID, ""); len(h.Items) != 1 {
		t.Fatalf("history after cancellation = %d", len(h.Items))
	}
	var stored string
	if err := requireDB(t).QueryRow(context.Background(), `SELECT status FROM conversations WHERE id = $1`, c.ID).Scan(&stored); err != nil || stored != "READ_ONLY" {
		t.Fatalf("stored status = %q %v", stored, err)
	}

	// Completed: open for the chat window, then read-only.
	done := e.paidBooking(p, 12)
	expectStatus(t, e.action(p.lawyerTok, done.ID, "accept", nil), http.StatusOK, "")
	p.bookingClock.Set(done.StartAt)
	expectStatus(t, e.action(p.lawyerTok, done.ID, "start", nil), http.StatusOK, "")
	expectStatus(t, e.action(p.lawyerTok, done.ID, "complete", nil), http.StatusOK, "")
	dc := e.conversationFor(p.clientTok, done.ID)
	cm := e.chatModule()
	cm.SetNow(func() time.Time { return done.StartAt.Add(6 * 24 * time.Hour) })
	if c := e.conversationFor(p.clientTok, done.ID); c.Status != "OPEN" {
		t.Fatalf("6 days after completion: %+v", c)
	}
	kept := map[string]any{"client_message_id": "kept-0001", "kind": "TEXT", "body": "Thank you for the advice."}
	expectStatus(t, e.call(http.MethodPost, "/api/v1/conversations/"+dc.ID.String()+"/messages", p.clientTok, kept), http.StatusCreated, "")
	cm.SetNow(func() time.Time { return done.StartAt.Add(8 * 24 * time.Hour) })
	if c := e.conversationFor(p.clientTok, done.ID); c.Status != "READ_ONLY" || c.ReadOnlyReason == nil || !strings.Contains(*c.ReadOnlyReason, "7 days") {
		t.Fatalf("8 days after completion: %+v", c)
	}
	expectStatus(t, e.sendText(p.lawyerTok, dc.ID, "late reply"), http.StatusConflict, chat.CodeReadOnly)
	// A retry of a message stored before the chat closed still succeeds
	// (the app may not have seen the first response).
	expectStatus(t, e.call(http.MethodPost, "/api/v1/conversations/"+dc.ID.String()+"/messages", p.clientTok, kept), http.StatusOK, "")
	if h := e.history(p.clientTok, dc.ID, ""); len(h.Items) != 1 {
		t.Fatalf("history after the window = %d messages", len(h.Items))
	}
}

// ---------------------------------------------------------------------------
// Attachments (needs MinIO)
// ---------------------------------------------------------------------------

func (e *authEnv) startAttachment(token string, conv uuid.UUID, contentType string, size int, name string) apiResponse {
	e.t.Helper()
	return e.call(http.MethodPost, "/api/v1/conversations/"+conv.String()+"/attachments", token,
		map[string]any{"content_type": contentType, "size_bytes": size, "filename": name})
}

type attachmentUpload struct {
	DocumentID uuid.UUID `json:"document_id"`
	Upload     struct {
		URL     string            `json:"url"`
		Method  string            `json:"method"`
		Headers map[string]string `json:"headers"`
	} `json:"upload"`
}

// uploadAttachment starts an upload and PUTs the bytes to the presigned URL.
func (e *authEnv) uploadAttachment(token string, conv uuid.UUID, contentType, name string, body []byte) uuid.UUID {
	e.t.Helper()
	r := e.startAttachment(token, conv, contentType, len(body), name)
	expectStatus(e.t, r, http.StatusCreated, "")
	var up attachmentUpload
	r.decode(e.t, &up)
	code := uploadTo(e.t, avatarUpload{UploadID: up.DocumentID, Upload: up.Upload}, body)
	if code != http.StatusOK {
		e.t.Fatalf("direct upload status %d", code)
	}
	return up.DocumentID
}

func (e *authEnv) sendDocument(token string, conv, doc uuid.UUID, caption string) apiResponse {
	e.t.Helper()
	body := map[string]any{"client_message_id": "d-" + uuid.NewString()[:12], "kind": "DOCUMENT", "document_id": doc}
	if caption != "" {
		body["body"] = caption
	}
	return e.call(http.MethodPost, "/api/v1/conversations/"+conv.String()+"/messages", token, body)
}

func TestChatAttachments(t *testing.T) {
	e := buildEnv(t, nil, minioStorage(t))
	p := e.parties()
	c := e.conversationFor(p.clientTok, e.paidBooking(p, 10).ID)
	db := requireDB(t)

	// Only PDF, JPEG and PNG up to 10 MB, with a sane name.
	for name, r := range map[string]apiResponse{
		"docx":      e.startAttachment(p.clientTok, c.ID, "application/vnd.openxmlformats-officedocument.wordprocessingml.document", 100, "a.docx"),
		"too large": e.startAttachment(p.clientTok, c.ID, "application/pdf", 10<<20+1, "a.pdf"),
		"empty":     e.startAttachment(p.clientTok, c.ID, "application/pdf", 0, "a.pdf"),
		"bad name":  e.startAttachment(p.clientTok, c.ID, "application/pdf", 100, ".."),
	} {
		if r.Status != http.StatusUnprocessableEntity {
			t.Errorf("%s: status %d", name, r.Status)
		}
	}

	// A PDF sent by the client, opened by the lawyer.
	pdf := pdfBytes("lease agreement")
	doc := e.uploadAttachment(p.clientTok, c.ID, "application/pdf", "lease.pdf", pdf)
	// The lawyer cannot send a file the client uploaded.
	expectStatus(t, e.sendDocument(p.lawyerTok, c.ID, doc, ""), http.StatusNotFound, "NOT_FOUND")
	// A file is downloadable only once it has been sent.
	expectStatus(t, e.call(http.MethodGet, "/api/v1/conversations/"+c.ID.String()+"/attachments/"+doc.String()+"/url", p.lawyerTok, nil),
		http.StatusNotFound, "NOT_FOUND")
	r := e.sendDocument(p.clientTok, c.ID, doc, "The lease, page 3 matters")
	expectStatus(t, r, http.StatusCreated, "")
	var m chatMessage
	r.decode(t, &m)
	if m.Kind != "DOCUMENT" || m.Attachment == nil || m.Attachment.Filename != "lease.pdf" || m.Attachment.IsImage ||
		m.Body == nil || *m.Body != "The lease, page 3 matters" {
		t.Fatalf("document message = %+v", m)
	}
	// The same file cannot be sent twice.
	expectStatus(t, e.sendDocument(p.clientTok, c.ID, doc, ""), http.StatusConflict, chat.CodeAttachmentUsed)

	r = e.call(http.MethodGet, "/api/v1/conversations/"+c.ID.String()+"/attachments/"+doc.String()+"/url", p.lawyerTok, nil)
	expectStatus(t, r, http.StatusOK, "")
	var link struct {
		URL string `json:"url"`
	}
	r.decode(t, &link)
	resp, err := http.Get(link.URL)
	if err != nil {
		t.Fatal(err)
	}
	got, _ := io.ReadAll(resp.Body)
	_ = resp.Body.Close()
	if resp.StatusCode != http.StatusOK || !bytes.Equal(got, pdf) {
		t.Fatalf("download status %d, %d bytes", resp.StatusCode, len(got))
	}
	// Strangers cannot get a link, even with the document ID.
	expectStatus(t, e.call(http.MethodGet, "/api/v1/conversations/"+c.ID.String()+"/attachments/"+doc.String()+"/url", p.otherTok, nil),
		http.StatusNotFound, "NOT_FOUND")
	var issued []string
	rows, err := db.Query(context.Background(), `SELECT action FROM document_access_logs WHERE document_id = $1 ORDER BY created_at`, doc)
	if err != nil {
		t.Fatal(err)
	}
	for rows.Next() {
		var a string
		_ = rows.Scan(&a)
		issued = append(issued, a)
	}
	rows.Close()
	if strings.Join(issued, ",") != "UPLOAD_URL_ISSUED,DOWNLOAD_URL_ISSUED" {
		t.Fatalf("access log = %v", issued)
	}
	var status, ctxName string
	var bookingID uuid.UUID
	if err := db.QueryRow(context.Background(), `SELECT status, context, booking_id FROM documents WHERE id = $1`, doc).Scan(&status, &ctxName, &bookingID); err != nil ||
		status != "AVAILABLE" || ctxName != "MESSAGE" || bookingID != c.Booking.ID {
		t.Fatalf("document row = %s %s %s %v", status, ctxName, bookingID, err)
	}

	// An image, from the lawyer.
	png := pngBytes(t)
	img := e.uploadAttachment(p.lawyerTok, c.ID, "image/png", "notes.png", png)
	r = e.sendDocument(p.lawyerTok, c.ID, img, "")
	expectStatus(t, r, http.StatusCreated, "")
	r.decode(t, &m)
	if m.Attachment == nil || !m.Attachment.IsImage || m.Body != nil {
		t.Fatalf("image message = %+v", m)
	}

	// Content that does not match the declared type is refused and removed.
	fake := e.uploadAttachment(p.clientTok, c.ID, "image/png", "photo.png", pdfBytes("not an image"))
	expectStatus(t, e.sendDocument(p.clientTok, c.ID, fake, ""), http.StatusUnprocessableEntity, "INVALID_DOCUMENT")
	if err := db.QueryRow(context.Background(), `SELECT status FROM documents WHERE id = $1`, fake).Scan(&status); err != nil || status != "DELETED" {
		t.Fatalf("mismatched upload status = %q %v", status, err)
	}
	// Started but never uploaded.
	r = e.startAttachment(p.clientTok, c.ID, "application/pdf", 100, "later.pdf")
	var up attachmentUpload
	r.decode(t, &up)
	expectStatus(t, e.sendDocument(p.clientTok, c.ID, up.DocumentID, ""), http.StatusUnprocessableEntity, "INVALID_DOCUMENT")

	// A file uploaded for one booking cannot be sent in another.
	other := e.conversationFor(p.clientTok, e.paidBooking(p, 14).ID)
	elsewhere := e.uploadAttachment(p.clientTok, other.ID, "application/pdf", "x.pdf", pdfBytes("x"))
	expectStatus(t, e.sendDocument(p.clientTok, c.ID, elsewhere, ""), http.StatusNotFound, "NOT_FOUND")
	// ...and a file sent in one conversation is not reachable through another.
	expectStatus(t, e.call(http.MethodGet, "/api/v1/conversations/"+other.ID.String()+"/attachments/"+doc.String()+"/url", p.clientTok, nil),
		http.StatusNotFound, "NOT_FOUND")
}

// ---------------------------------------------------------------------------
// WebSocket
// ---------------------------------------------------------------------------

type wsFrame struct {
	Type string          `json:"type"`
	Data json.RawMessage `json:"data"`
}

func wsURL(srv *httptest.Server) string {
	return "ws" + strings.TrimPrefix(srv.URL, "http") + "/api/v1/ws"
}

func dialWS(t *testing.T, srv *httptest.Server) *websocket.Conn {
	t.Helper()
	ctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer cancel()
	c, resp, err := websocket.Dial(ctx, wsURL(srv), nil)
	if resp != nil && resp.Body != nil {
		_ = resp.Body.Close()
	}
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { _ = c.CloseNow() })
	return c
}

func readFrame(t *testing.T, c *websocket.Conn, wait time.Duration) (wsFrame, error) {
	t.Helper()
	ctx, cancel := context.WithTimeout(context.Background(), wait)
	defer cancel()
	var f wsFrame
	err := wsjson.Read(ctx, c, &f)
	return f, err
}

func mustFrame(t *testing.T, c *websocket.Conn, typ string) wsFrame {
	t.Helper()
	for {
		f, err := readFrame(t, c, 5*time.Second)
		if err != nil {
			t.Fatalf("waiting for %s: %v", typ, err)
		}
		if f.Type == typ {
			return f
		}
	}
}

func writeFrame(t *testing.T, c *websocket.Conn, v any) {
	t.Helper()
	ctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer cancel()
	if err := wsjson.Write(ctx, c, v); err != nil {
		t.Fatal(err)
	}
}

// connect opens an authenticated socket.
func connect(t *testing.T, srv *httptest.Server, token string) *websocket.Conn {
	t.Helper()
	c := dialWS(t, srv)
	writeFrame(t, c, map[string]string{"type": "auth", "token": token})
	f := mustFrame(t, c, "ready")
	var ready chat.Ready
	if err := json.Unmarshal(f.Data, &ready); err != nil || ready.HeartbeatSeconds != 25 || ready.ExpiresAt.IsZero() {
		t.Fatalf("ready = %s %v", f.Data, err)
	}
	return c
}

// expectClosed reads until the server closes the socket with code.
func expectClosed(t *testing.T, c *websocket.Conn, code websocket.StatusCode) {
	t.Helper()
	for {
		_, err := readFrame(t, c, 5*time.Second)
		if err == nil {
			continue
		}
		if got := websocket.CloseStatus(err); got != code {
			t.Fatalf("close status %d (%v), want %d", got, err, code)
		}
		return
	}
}

func TestChatWebSocket(t *testing.T) {
	e := newAuthEnv(t, nil)
	p := e.parties()
	srv := httptest.NewServer(e.handler)
	t.Cleanup(srv.Close)
	c := e.conversationFor(p.clientTok, e.paidBooking(p, 10).ID)

	// Authentication is the first message, never the URL.
	bad := dialWS(t, srv)
	writeFrame(t, bad, map[string]string{"type": "auth", "token": "not-a-token"})
	expectClosed(t, bad, 4001)
	noAuth := dialWS(t, srv)
	writeFrame(t, noAuth, map[string]string{"type": "ping"})
	expectClosed(t, noAuth, 4001)
	staffTok, _ := e.staffToken("SUPPORT")
	staff := dialWS(t, srv)
	writeFrame(t, staff, map[string]string{"type": "auth", "token": staffTok})
	expectClosed(t, staff, 4003)

	client := connect(t, srv, p.clientTok)
	lawyer := connect(t, srv, p.lawyerTok)
	stranger := connect(t, srv, p.otherTok)

	// A message reaches the other participant and the sender's own devices.
	sent := e.mustSend(p.clientTok, c.ID, "Is the hearing still on Monday?")
	for _, conn := range []*websocket.Conn{lawyer, client} {
		f := mustFrame(t, conn, "message.created")
		var m chatMessage
		if err := json.Unmarshal(f.Data, &m); err != nil || m.ID != sent.ID || m.Body == nil || *m.Body != "Is the hearing still on Monday?" {
			t.Fatalf("event = %s %v", f.Data, err)
		}
	}
	// Read receipts go to the sender.
	expectStatus(t, e.call(http.MethodPost, "/api/v1/conversations/"+c.ID.String()+"/read", p.lawyerTok,
		map[string]any{"last_read_message_id": sent.ID}), http.StatusOK, "")
	f := mustFrame(t, client, "conversation.read")
	if !strings.Contains(string(f.Data), sent.ID.String()) {
		t.Fatalf("read event = %s", f.Data)
	}
	// Application ping.
	writeFrame(t, client, map[string]string{"type": "ping"})
	mustFrame(t, client, "pong")
	writeFrame(t, client, map[string]string{"type": "subscribe"})
	mustFrame(t, client, "error")
	// Nobody else hears anything.
	if f, err := readFrame(t, stranger, 500*time.Millisecond); err == nil {
		t.Fatalf("a stranger received %s", f.Type)
	}

	// Re-authenticating with another user's token closes the socket.
	writeFrame(t, client, map[string]string{"type": "auth", "token": p.otherTok})
	expectClosed(t, client, 4003)

	// Re-authenticating with a fresh token keeps it open.
	again := connect(t, srv, p.clientTok)
	writeFrame(t, again, map[string]string{"type": "auth", "token": e.tokenFor(p.clientID, "CLIENT")})
	mustFrame(t, again, "ready")

	// The oldest of too many connections is replaced.
	first := connect(t, srv, p.lawyerTok)
	for range chat.MaxConnectionsPerUser {
		connect(t, srv, p.lawyerTok)
	}
	expectClosed(t, first, 4005)
}

func TestChatWebSocketTokenExpiry(t *testing.T) {
	e := newAuthEnv(t, nil)
	p := e.parties()
	srv := httptest.NewServer(e.handler)
	t.Cleanup(srv.Close)

	// A token that is about to expire.
	_ = e.tokenFor(p.clientID, "CLIENT") // gives the user a session
	var family uuid.UUID
	if err := requireDB(t).QueryRow(context.Background(),
		`SELECT family_id FROM refresh_tokens WHERE user_id = $1 ORDER BY created_at DESC LIMIT 1`, p.clientID).Scan(&family); err != nil {
		t.Fatal(err)
	}
	short := auth.NewTokenService(e.key, "k1", "legaladvisory-api", "legaladvisory", 2*time.Second, nil)
	tok, _, err := short.IssueAccess(p.clientID, family)
	if err != nil {
		t.Fatal(err)
	}
	c := connect(t, srv, tok)
	expectClosed(t, c, 4002)

	// An expired token is refused at the start with the same code.
	late := dialWS(t, srv)
	writeFrame(t, late, map[string]string{"type": "auth", "token": tok})
	expectClosed(t, late, 4002)
}

// Two API instances share Redis: a message sent through one reaches a
// socket connected to the other.
func TestChatWebSocketAcrossInstances(t *testing.T) {
	a := newAuthEnv(t, nil)
	b := newAuthEnv(t, nil)
	p := a.parties()
	srvB := httptest.NewServer(b.handler)
	t.Cleanup(srvB.Close)
	c := a.conversationFor(p.clientTok, a.paidBooking(p, 10).ID)

	lawyerOnB := connect(t, srvB, p.lawyerTok)
	sent := a.mustSend(p.clientTok, c.ID, "sent through instance A")
	f := mustFrame(t, lawyerOnB, "message.created")
	var m chatMessage
	if err := json.Unmarshal(f.Data, &m); err != nil || m.ID != sent.ID || m.Body == nil || *m.Body != "sent through instance A" {
		t.Fatalf("cross-instance event = %s %v", f.Data, err)
	}
}

// A plain request to the socket endpoint gets a JSON error, like every
// other endpoint.
func TestChatWebSocketRejectsNonUpgrade(t *testing.T) {
	e := newAuthEnv(t, nil)
	expectStatus(t, e.call(http.MethodGet, "/api/v1/ws", "", nil), http.StatusUpgradeRequired, "BAD_REQUEST")
}
