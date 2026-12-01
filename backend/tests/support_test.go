//go:build integration

package tests

import (
	"context"
	"net/http"
	"slices"
	"strings"
	"testing"
	"time"

	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/internal/support"
)

// Phase 26: support tickets and booking disputes. Every action is audited
// and appears in the ticket's timeline; internal notes and events stay with
// staff.

type ticketDetail struct {
	Ticket struct {
		ID            uuid.UUID  `json:"id"`
		Reference     string     `json:"reference"`
		Status        string     `json:"status"`
		Priority      string     `json:"priority"`
		Category      string     `json:"category"`
		RequesterType string     `json:"requester_type"`
		AssignedTo    *uuid.UUID `json:"assigned_to"`
		HasDispute    bool       `json:"has_dispute"`
	} `json:"ticket"`
	Messages []struct {
		AuthorType  string `json:"author_type"`
		AuthorName  string `json:"author_name"`
		Internal    bool   `json:"internal"`
		Body        string `json:"body"`
		Attachments []struct {
			ID       uuid.UUID `json:"id"`
			Filename string    `json:"filename"`
		} `json:"attachments"`
	} `json:"messages"`
	Events []struct {
		ActorType string  `json:"actor_type"`
		Action    string  `json:"action"`
		From      *string `json:"from"`
		To        *string `json:"to"`
		Internal  bool    `json:"internal"`
	} `json:"events"`
	Dispute *struct {
		ID             uuid.UUID `json:"id"`
		Status         string    `json:"status"`
		LawyerResponse *string   `json:"lawyer_response"`
		Outcome        *string   `json:"outcome"`
		RefundAmount   int64     `json:"refund_amount"`
		EarningsHeld   bool      `json:"earnings_held"`
	} `json:"dispute"`
}

func (e *authEnv) ticket(path, token string) ticketDetail {
	e.t.Helper()
	r := e.call(http.MethodGet, path, token, nil)
	expectStatus(e.t, r, http.StatusOK, "")
	var d ticketDetail
	r.decode(e.t, &d)
	return d
}

func actions(d ticketDetail) []string {
	var out []string
	for _, ev := range d.Events {
		out = append(out, ev.Action)
	}
	return out
}

// attachFile uploads a file to a ticket and returns its document ID.
func (e *authEnv) attachFile(base, token string, body []byte, name string) uuid.UUID {
	e.t.Helper()
	r := e.call(http.MethodPost, base+"/attachments/upload-url", token, map[string]any{
		"content_type": "application/pdf", "size_bytes": len(body), "filename": name})
	expectStatus(e.t, r, http.StatusCreated, "")
	var up attachmentUpload
	r.decode(e.t, &up)
	if code := uploadTo(e.t, avatarUpload{UploadID: up.DocumentID, Upload: up.Upload}, body); code != http.StatusOK {
		e.t.Fatalf("direct upload status %d", code)
	}
	expectStatus(e.t, e.call(http.MethodPost, base+"/attachments/"+up.DocumentID.String()+"/complete", token, nil), http.StatusOK, "")
	return up.DocumentID
}

func notificationsOf(t *testing.T, user uuid.UUID, typ string) int {
	t.Helper()
	return countRows(t, `SELECT count(*) FROM notifications WHERE user_id = $1 AND type = $2`, user, typ)
}

func TestSupportTicketLifecycle(t *testing.T) {
	e, _, _ := docEnv(t)
	p := e.parties()
	support, supportID := e.staffToken("SUPPORT")
	admin, _ := e.staffToken("ADMIN")
	_, strangerTok := e.newClient()

	// Validation: categories are fixed; a linked booking must be the caller's.
	expectStatus(t, e.call(http.MethodPost, "/api/v1/support/tickets", p.clientTok, map[string]any{
		"category": "ACCOUNT", "subject": "Help please", "message": "Something is wrong with my account."}),
		http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	other := e.book(p.otherTok, p.lawyer.Services[0], at10(p.slotDay, 12, 0))
	expectStatus(t, e.call(http.MethodPost, "/api/v1/support/tickets", p.clientTok, map[string]any{
		"category": "BOOKING", "subject": "About a booking", "message": "I have a question about this booking.", "booking_id": other.ID}),
		http.StatusUnprocessableEntity, "VALIDATION_FAILED")

	// A client opens a ticket.
	r := e.call(http.MethodPost, "/api/v1/support/tickets", p.clientTok, map[string]any{
		"category": "PAYMENT", "subject": "Charged twice", "message": "My card was charged twice for one consultation."})
	expectStatus(t, r, http.StatusCreated, "")
	var created ticketDetail
	r.decode(t, &created)
	id := created.Ticket.ID
	mine := "/api/v1/support/tickets/" + id.String()
	staff := "/api/v1/admin/support/tickets/" + id.String()
	if created.Ticket.Status != "OPEN" || created.Ticket.Category != "PAYMENT" || !strings.HasPrefix(created.Ticket.Reference, "LA-ST-") {
		t.Fatalf("created = %+v", created.Ticket)
	}
	// Nobody else sees it.
	expectStatus(t, e.call(http.MethodGet, mine, strangerTok, nil), http.StatusNotFound, "NOT_FOUND")
	expectStatus(t, e.call(http.MethodGet, mine, p.lawyerTok, nil), http.StatusNotFound, "NOT_FOUND")
	// A lawyer can open one too.
	r = e.call(http.MethodPost, "/api/v1/support/tickets", p.lawyerTok, map[string]any{
		"category": "TECHNICAL", "subject": "Video does not start", "message": "The call screen stays black on my phone."})
	expectStatus(t, r, http.StatusCreated, "")
	if !strings.Contains(r.Raw, `"status":"OPEN"`) {
		t.Fatalf("lawyer ticket = %s", r.Raw)
	}
	r = e.call(http.MethodGet, "/api/v1/support/tickets?status=ALL_OPEN", p.clientTok, nil)
	expectStatus(t, r, http.StatusOK, "")
	if !strings.Contains(r.Raw, id.String()) || strings.Contains(r.Raw, "Video does not start") {
		t.Fatalf("client list = %s", r.Raw)
	}

	// The client attaches a statement.
	doc := e.attachFile(mine, p.clientTok, pdfBytes("statement"), "statement.pdf")
	expectStatus(t, e.call(http.MethodPost, mine+"/messages", p.clientTok, map[string]any{"document_ids": []uuid.UUID{doc}}),
		http.StatusCreated, "")
	// The same file cannot be attached twice; a stranger's file not at all.
	expectStatus(t, e.call(http.MethodPost, mine+"/messages", p.clientTok, map[string]any{"body": "Again", "document_ids": []uuid.UUID{doc}}),
		http.StatusUnprocessableEntity, "ATTACHMENT_INVALID")

	// Staff: assignment only to support agents; priority; an internal note with a file; a reply.
	expectStatus(t, e.call(http.MethodPost, staff+"/assign", support, map[string]any{"assignee_id": p.clientID}),
		http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	expectStatus(t, e.call(http.MethodPost, staff+"/assign", support, map[string]any{"assignee_id": supportID}), http.StatusOK, "")
	expectStatus(t, e.call(http.MethodPost, staff+"/priority", support, map[string]any{"priority": "HIGH"}), http.StatusOK, "")
	note := e.attachFile(staff, support, pdfBytes("bank"), "bank-statement.pdf")
	expectStatus(t, e.call(http.MethodPost, staff+"/messages", support, map[string]any{
		"body": "Checked the gateway: two captures.", "internal": true, "document_ids": []uuid.UUID{note}}), http.StatusCreated, "")
	expectStatus(t, e.call(http.MethodPost, staff+"/messages", support, map[string]any{
		"body": "We found the second charge. Can you confirm the last four digits of the card?", "status": "WAITING_FOR_USER"}),
		http.StatusCreated, "")
	if n := notificationsOf(t, p.clientID, "SUPPORT_UPDATE"); n != 1 {
		t.Fatalf("SUPPORT_UPDATE notifications = %d", n)
	}
	list := e.consoleList(support, "/admin/support/tickets?status=WAITING_FOR_USER&assignee=me&priority=HIGH&q=Charged")
	if list.Total != 1 {
		t.Fatalf("assigned queue = %+v", list)
	}

	// The requester's view: no internal notes, no internal events, staff as "Support team".
	v := e.ticket(mine, p.clientTok)
	if v.Ticket.Status != "WAITING_FOR_USER" || len(v.Messages) != 3 {
		t.Fatalf("client view = %+v", v)
	}
	for _, msg := range v.Messages {
		if msg.Internal || strings.Contains(msg.Body, "gateway") {
			t.Fatal("an internal note reached the requester")
		}
		if msg.AuthorType == "STAFF" && msg.AuthorName != "Support team" {
			t.Fatalf("staff name shown to the requester: %q", msg.AuthorName)
		}
	}
	for _, ev := range v.Events {
		if ev.Internal || ev.Action == "ASSIGNED" || ev.Action == "PRIORITY_CHANGED" || ev.Action == "NOTE_ADDED" {
			t.Fatalf("internal event shown to the requester: %+v", ev)
		}
	}
	// Files: the requester can open their own; not the internal note's.
	expectStatus(t, e.call(http.MethodGet, mine+"/attachments/"+doc.String()+"/download-url", p.clientTok, nil), http.StatusOK, "")
	expectStatus(t, e.call(http.MethodGet, mine+"/attachments/"+note.String()+"/download-url", p.clientTok, nil), http.StatusNotFound, "NOT_FOUND")
	expectStatus(t, e.call(http.MethodGet, staff+"/attachments/"+doc.String()+"/download-url", support, nil), http.StatusOK, "")
	if !strings.Contains(accessActions(t, doc), "DOWNLOAD_URL_ISSUED") {
		t.Fatal("staff download not logged")
	}

	// The requester replies: the ticket opens again.
	expectStatus(t, e.call(http.MethodPost, mine+"/messages", p.clientTok, map[string]any{"body": "It ends in 4242."}), http.StatusCreated, "")
	if s := e.ticket(mine, p.clientTok).Ticket.Status; s != "OPEN" {
		t.Fatalf("after the requester's reply: %s", s)
	}
	expectStatus(t, e.call(http.MethodPost, staff+"/status", support, map[string]any{"status": "RESOLVED"}), http.StatusOK, "")
	expectStatus(t, e.call(http.MethodPost, mine+"/close", p.clientTok, nil), http.StatusOK, "")
	expectStatus(t, e.call(http.MethodPost, mine+"/messages", p.clientTok, map[string]any{"body": "One more thing"}), http.StatusConflict, "TICKET_CLOSED")
	expectStatus(t, e.call(http.MethodPost, staff+"/status", support, map[string]any{"status": "OPEN"}), http.StatusConflict, "TICKET_CLOSED")

	// Staff see every action, in order, with who did it.
	full := e.ticket(staff, admin)
	if full.Ticket.RequesterType != "CLIENT" || full.Ticket.Priority != "HIGH" || full.Ticket.AssignedTo == nil {
		t.Fatalf("staff view = %+v", full.Ticket)
	}
	want := []string{"CREATED", "REPLIED", "FILE_ATTACHED", "ASSIGNED", "PRIORITY_CHANGED", "NOTE_ADDED", "FILE_ATTACHED",
		"REPLIED", "STATUS_CHANGED", "REPLIED", "STATUS_CHANGED", "STATUS_CHANGED", "STATUS_CHANGED"}
	if got := actions(full); !slices.Equal(got, want) {
		t.Fatalf("timeline = %v\nwant       %v", got, want)
	}
	last := full.Events[len(full.Events)-1]
	if last.ActorType != "REQUESTER" || *last.From != "RESOLVED" || *last.To != "CLOSED" {
		t.Fatalf("last event = %+v", last)
	}
	for _, a := range []string{"support.ticket.created", "support.ticket.assigned", "support.ticket.priority_changed",
		"support.ticket.note_added", "support.ticket.replied", "support.ticket.file_attached", "support.ticket.status_changed"} {
		if auditCount(t, a, id) == 0 {
			t.Errorf("no audit entry %s", a)
		}
	}
	raw := e.call(http.MethodGet, "/api/v1/admin/audit-logs?resource_id="+id.String(), admin, nil).Raw
	// Distinctive phrases only: IDs in the log can contain any digits.
	if strings.Contains(raw, "ends in 4242") || strings.Contains(raw, "Checked the gateway") {
		t.Fatal("message text copied into the audit log")
	}
	// The timeline cannot be edited.
	if _, err := requireDB(t).Exec(context.Background(), `DELETE FROM support_ticket_events WHERE ticket_id = $1`, id); err == nil {
		t.Fatal("timeline rows were deleted")
	}
}

func (e *authEnv) supportModule() *support.Module {
	e.t.Helper()
	for _, m := range e.modules {
		if s, ok := m.(*support.Module); ok {
			return s
		}
	}
	e.t.Fatal("support module not found")
	return nil
}

func TestBookingDisputeWorkflow(t *testing.T) {
	e := newPayEnv(t)
	ctx := context.Background()
	p := e.parties()
	b := e.paidByWebhook(p, 10)
	dispute := "/api/v1/bookings/" + b.ID.String() + "/dispute"
	claim := map[string]any{"reason": "LAWYER_NO_SHOW", "requested_outcome": "FULL_REFUND",
		"description": "The lawyer joined twenty minutes late and left after five minutes."}

	// Only ended bookings can be disputed.
	expectStatus(t, e.call(http.MethodPost, dispute, p.clientTok, claim), http.StatusConflict, "BOOKING_NOT_DISPUTABLE")
	e.completeBooking(p, b)

	r := e.call(http.MethodGet, dispute, p.clientTok, nil)
	expectStatus(t, r, http.StatusOK, "")
	if !strings.Contains(r.Raw, `"can_dispute":true`) {
		t.Fatalf("client view before = %s", r.Raw)
	}
	expectStatus(t, e.call(http.MethodPost, dispute, p.lawyerTok, claim), http.StatusForbidden, "")
	expectStatus(t, e.call(http.MethodPost, dispute, p.otherTok, claim), http.StatusNotFound, "NOT_FOUND")
	expectStatus(t, e.call(http.MethodPost, dispute, p.clientTok, map[string]any{"reason": "OTHER", "requested_outcome": "OTHER",
		"description": "Too short"}), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	// After the window it is too late.
	sm := e.supportModule()
	sm.SetNow(func() time.Time { return b.EndAt.Add(8 * 24 * time.Hour) })
	expectStatus(t, e.call(http.MethodPost, dispute, p.clientTok, claim), http.StatusConflict, "BOOKING_NOT_DISPUTABLE")
	sm.SetNow(time.Now)

	r = e.call(http.MethodPost, dispute, p.clientTok, claim)
	expectStatus(t, r, http.StatusCreated, "")
	var opened struct {
		ID       uuid.UUID `json:"id"`
		TicketID uuid.UUID `json:"ticket_id"`
		Status   string    `json:"status"`
	}
	r.decode(t, &opened)
	expectStatus(t, e.call(http.MethodPost, dispute, p.clientTok, claim), http.StatusConflict, "DISPUTE_EXISTS")
	if n := notificationsOf(t, p.lawyer.UserID, "DISPUTE_UPDATE"); n != 1 {
		t.Fatalf("lawyer DISPUTE_UPDATE notifications = %d", n)
	}
	staffPath := "/api/v1/admin/support/tickets/" + opened.TicketID.String()
	admin, adminID := e.staffToken("ADMIN")
	d := e.ticket(staffPath, admin)
	if d.Ticket.Priority != "HIGH" || d.Ticket.Category != "BOOKING" || !d.Ticket.HasDispute || d.Dispute == nil || !d.Dispute.EarningsHeld {
		t.Fatalf("dispute ticket = %+v", d)
	}

	// The lawyer's earnings are held while the dispute is open.
	e.release(wellAfter)
	if n := countRows(t, `SELECT count(*) FROM ledger_entries WHERE booking_id = $1 AND event_type = 'EARNING_RELEASED'`, b.ID); n != 0 {
		t.Fatal("earnings were released during a dispute")
	}

	// The lawyer answers once; the client never sees the statement.
	expectStatus(t, e.call(http.MethodPost, dispute+"/response", p.lawyerTok, map[string]any{"statement": "short"}),
		http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	statement := "My connection dropped; I offered to reschedule at no cost."
	expectStatus(t, e.call(http.MethodPost, dispute+"/response", p.lawyerTok, map[string]any{"statement": statement}), http.StatusOK, "")
	expectStatus(t, e.call(http.MethodPost, dispute+"/response", p.lawyerTok, map[string]any{"statement": statement}),
		http.StatusConflict, "DISPUTE_ALREADY_ANSWERED")
	if r := e.call(http.MethodGet, dispute, p.clientTok, nil); strings.Contains(r.Raw, "connection dropped") {
		t.Fatal("the client sees the lawyer's statement")
	}
	if r := e.call(http.MethodGet, dispute, p.lawyerTok, nil); !strings.Contains(r.Raw, "connection dropped") || strings.Contains(r.Raw, "ticket_id") {
		t.Fatalf("lawyer view = %s", r.Raw)
	}

	// Support can review but not decide (booking.manage); ADMIN decides.
	support, _ := e.staffToken("SUPPORT")
	review := "/api/v1/admin/disputes/" + opened.ID.String()
	expectStatus(t, e.call(http.MethodPost, review+"/review", support, nil), http.StatusOK, "")
	expectStatus(t, e.call(http.MethodPost, review+"/resolve", support, map[string]any{"outcome": "NO_REFUND",
		"resolution": "The consultation took place."}), http.StatusForbidden, "")
	if e.ticket(staffPath, admin).Ticket.Status != "IN_PROGRESS" {
		t.Fatal("review did not move the ticket in progress")
	}
	// Resolving the ticket waits for the decision.
	expectStatus(t, e.call(http.MethodPost, staffPath+"/status", admin, map[string]any{"status": "RESOLVED"}), http.StatusConflict, "DISPUTE_EXISTS")
	expectStatus(t, e.call(http.MethodPost, review+"/resolve", admin, map[string]any{"outcome": "REFUND_PARTIAL",
		"refund_amount": b.Price.Total, "resolution": "Half of the consultation was lost."}), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	half := b.Price.Total / 2
	r = e.call(http.MethodPost, review+"/resolve", admin, map[string]any{"outcome": "REFUND_PARTIAL", "refund_amount": half,
		"resolution": "Half of the consultation was lost to the late start; we refund half."})
	expectStatus(t, r, http.StatusOK, "")
	expectStatus(t, e.call(http.MethodPost, review+"/resolve", admin, map[string]any{"outcome": "NO_REFUND",
		"resolution": "Changing my mind."}), http.StatusConflict, "DISPUTE_CLOSED")
	expectStatus(t, e.call(http.MethodPost, dispute+"/withdraw", p.clientTok, nil), http.StatusConflict, "DISPUTE_CLOSED")

	// The decision: the booking owes the refund, the ticket is resolved with
	// the decision as a reply, both parties are notified, all recorded.
	if s := statusOf(t, b.ID); s != "REFUND_PENDING" {
		t.Fatalf("booking after decision = %s", s)
	}
	d = e.ticket(staffPath, admin)
	if d.Ticket.Status != "RESOLVED" || d.Dispute.Status != "RESOLVED" || *d.Dispute.Outcome != "REFUND_PARTIAL" ||
		d.Dispute.RefundAmount != half || d.Dispute.EarningsHeld {
		t.Fatalf("after decision = %+v", d)
	}
	client := e.ticket("/api/v1/support/tickets/"+opened.TicketID.String(), p.clientTok)
	if lastMsg := client.Messages[len(client.Messages)-1]; !strings.Contains(lastMsg.Body, "we refund half") {
		t.Fatalf("decision not in the thread: %+v", lastMsg)
	}
	if notificationsOf(t, p.clientID, "DISPUTE_UPDATE") != 1 || notificationsOf(t, p.lawyer.UserID, "DISPUTE_UPDATE") != 2 {
		t.Fatal("parties not notified of the decision")
	}
	want := []string{"CREATED", "DISPUTE_OPENED", "DISPUTE_LAWYER_RESPONDED", "DISPUTE_REVIEW_STARTED", "ASSIGNED",
		"STATUS_CHANGED", "REPLIED", "DISPUTE_RESOLVED", "STATUS_CHANGED"}
	if got := actions(d); !slices.Equal(got, want) {
		t.Fatalf("timeline = %v\nwant       %v", got, want)
	}
	var actor uuid.UUID
	if err := requireDB(t).QueryRow(ctx, `SELECT actor_id FROM audit_logs WHERE action = 'support.ticket.dispute_resolved'
		AND resource_id = $1`, opened.TicketID).Scan(&actor); err != nil || actor != adminID {
		t.Fatalf("decision audit actor = %v (%v)", actor, err)
	}
	if auditCount(t, "booking.refund_pending", b.ID) != 1 {
		t.Fatal("booking refund not audited")
	}

	// The refund is paid like any booking refund; the lawyer's earnings
	// shrink in proportion and the rest is released.
	if _, err := e.payments().Reconcile(ctx); err != nil {
		t.Fatal(err)
	}
	var refunded int64
	if err := requireDB(t).QueryRow(ctx, `SELECT coalesce(sum(amount), 0) FROM refunds WHERE booking_id = $1 AND status = 'PROCESSED'`,
		b.ID).Scan(&refunded); err != nil || refunded != half {
		t.Fatalf("refunded = %d (%v), want %d", refunded, err, half)
	}
	if s := statusOf(t, b.ID); s != "REFUNDED" {
		t.Fatalf("booking after refund = %s", s)
	}
	e.release(wellAfter)
	if n := countRows(t, `SELECT count(*) FROM ledger_entries WHERE booking_id = $1 AND event_type = 'EARNING_RELEASED'`, b.ID); n == 0 {
		t.Fatal("the remaining earnings were not released after the decision")
	}
}

func TestDisputeWithdrawalAndNoRefund(t *testing.T) {
	e := newPayEnv(t)
	p := e.parties()
	admin, _ := e.staffToken("ADMIN")
	claim := map[string]any{"reason": "QUALITY", "requested_outcome": "PARTIAL_REFUND",
		"description": "The advice was generic and did not address my question."}

	// Withdrawn by the client: the ticket is resolved, the earnings released.
	w := e.paidByWebhook(p, 10)
	e.completeBooking(p, w)
	path := "/api/v1/bookings/" + w.ID.String() + "/dispute"
	expectStatus(t, e.call(http.MethodPost, path, p.clientTok, claim), http.StatusCreated, "")
	r := e.call(http.MethodPost, path+"/withdraw", p.clientTok, nil)
	expectStatus(t, r, http.StatusOK, "")
	if !strings.Contains(r.Raw, `"status":"WITHDRAWN"`) {
		t.Fatalf("withdraw = %s", r.Raw)
	}
	e.release(wellAfter)
	if n := countRows(t, `SELECT count(*) FROM ledger_entries WHERE booking_id = $1 AND event_type = 'EARNING_RELEASED'`, w.ID); n == 0 {
		t.Fatal("earnings not released after withdrawal")
	}

	// Decided without a refund: the booking stays completed.
	n := e.paidByWebhook(p, 11)
	e.completeBooking(p, n)
	path = "/api/v1/bookings/" + n.ID.String() + "/dispute"
	r = e.call(http.MethodPost, path, p.clientTok, claim)
	expectStatus(t, r, http.StatusCreated, "")
	var opened struct {
		ID uuid.UUID `json:"id"`
	}
	r.decode(t, &opened)
	expectStatus(t, e.call(http.MethodPost, "/api/v1/admin/disputes/"+opened.ID.String()+"/resolve", admin, map[string]any{
		"outcome": "NO_REFUND", "resolution": "The consultation was delivered as booked."}), http.StatusOK, "")
	if s := statusOf(t, n.ID); s != "COMPLETED" {
		t.Fatalf("booking after no-refund decision = %s", s)
	}
	r = e.call(http.MethodGet, path, p.lawyerTok, nil)
	if !strings.Contains(r.Raw, `"outcome":"NO_REFUND"`) || !strings.Contains(r.Raw, "delivered as booked") {
		t.Fatalf("lawyer sees = %s", r.Raw)
	}
	list := e.consoleList(admin, "/admin/disputes?status=RESOLVED")
	if list.Total < 1 {
		t.Fatalf("disputes list = %+v", list)
	}
	// The database refuses changing a decided dispute.
	if _, err := requireDB(t).Exec(context.Background(), `UPDATE booking_disputes SET outcome = 'REFUND_FULL' WHERE id = $1`, opened.ID); err == nil {
		t.Fatal("a decided dispute was changed")
	}
}
