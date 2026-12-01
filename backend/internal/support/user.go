package support

import (
	"context"
	"net/http"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/internal/documents"
	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/listing"
	"github.com/trilineum/legaladvisory/backend/pkg/middleware"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// Clients and lawyers: their own tickets. Another person's ticket is 404,
// like one that does not exist.

// UserTicket is a ticket as its requester sees it.
type UserTicket struct {
	ID             uuid.UUID  `json:"id"`
	Reference      string     `json:"reference"`
	Category       string     `json:"category"`
	Subject        string     `json:"subject"`
	Status         string     `json:"status"`
	BookingID      *uuid.UUID `json:"booking_id"`
	HasDispute     bool       `json:"has_dispute"`
	CreatedAt      time.Time  `json:"created_at"`
	LastActivityAt time.Time  `json:"last_activity_at"`
}

func userView(t *ticketRow, dispute bool) UserTicket {
	return UserTicket{ID: t.ID, Reference: t.Reference, Category: t.Category, Subject: t.Subject, Status: t.Status,
		BookingID: t.BookingID, HasDispute: dispute, CreatedAt: t.CreatedAt, LastActivityAt: t.LastActivityAt}
}

func requesterType(p *authz.Principal) string {
	if p.HasRole(authz.RoleLawyer) {
		return "LAWYER"
	}
	return "CLIENT"
}

func fileActor(r *http.Request, p *authz.Principal, role string) documents.Actor {
	return documents.Actor{UserID: p.UserID, Role: role, IP: middleware.ClientIPFromContext(r.Context()), UserAgent: r.UserAgent()}
}

// own loads the caller's ticket (404 for anyone else's).
func (m *Module) own(ctx context.Context, p *authz.Principal, id uuid.UUID, lock bool) (*ticketRow, error) {
	t, err := m.loadTicket(ctx, id, lock)
	if err != nil {
		return nil, err
	}
	if t == nil || t.RequesterID != p.UserID {
		return nil, response.NotFound()
	}
	return t, nil
}

var userSorts = listing.Sorts{
	"-activity": "last_activity_at DESC, id DESC",
	"-created":  "created_at DESC, id DESC",
}

func (m *Module) userList(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	p, err := authz.MustPrincipal(ctx)
	if err != nil {
		return err
	}
	q, err := listing.Parse(r, userSorts, "-activity")
	if err != nil {
		return err
	}
	status, err := validator.QueryEnum(r, "status", append([]string{"ALL_OPEN"}, Statuses...)...)
	if err != nil {
		return err
	}
	var where listing.Where
	where.Add("requester_id = ?", p.UserID)
	switch status {
	case "":
	case "ALL_OPEN":
		where.Add("status = ANY (?)", openStatuses)
	default:
		where.Add("status = ?", status)
	}
	db := m.deps.Tx.Conn(ctx)
	var total int
	if err := db.QueryRow(ctx, `SELECT count(*) FROM support_tickets`+where.SQL(), where.Args...).Scan(&total); err != nil {
		return err
	}
	rows, err := db.Query(ctx, `SELECT `+ticketCols+`, EXISTS (SELECT 1 FROM booking_disputes d WHERE d.ticket_id = support_tickets.id)
		FROM support_tickets`+where.SQL()+` ORDER BY `+q.OrderBy+where.Limit(q), where.Args...)
	if err != nil {
		return err
	}
	items, err := pgx.CollectRows(rows, func(r pgx.CollectableRow) (UserTicket, error) {
		var t ticketRow
		var dispute bool
		err := r.Scan(&t.ID, &t.Reference, &t.RequesterID, &t.RequesterType, &t.BookingID, &t.Category, &t.Subject, &t.Status,
			&t.Priority, &t.AssignedTo, &t.FirstResponseAt, &t.SLADueAt, &t.ResolvedAt, &t.ClosedAt, &t.CreatedAt, &t.UpdatedAt,
			&t.LastActivityAt, &dispute)
		return userView(&t, dispute), err
	})
	if err != nil {
		return err
	}
	response.OK(w, listing.NewPage(q, items, total), "")
	return nil
}

type createRequest struct {
	Category  string     `json:"category" validate:"required,oneof=BOOKING PAYMENT REFUND LAWYER TECHNICAL OTHER"`
	Subject   string     `json:"subject" validate:"required,min=5,max=200"`
	Message   string     `json:"message" validate:"required,min=10,max=5000"`
	BookingID *uuid.UUID `json:"booking_id"`
}

// userCreate opens a ticket. A booking it mentions must be the caller's.
func (m *Module) userCreate(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	p, err := authz.MustPrincipal(ctx)
	if err != nil {
		return err
	}
	var in createRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	subject, body := strings.TrimSpace(in.Subject), strings.TrimSpace(in.Message)
	if len(subject) < 5 || len(body) < 10 {
		return response.Validation([]response.FieldError{{Field: "message", Code: "min", Message: "say a little more"}})
	}
	if in.BookingID != nil {
		if err := m.requireOwnBooking(ctx, p, *in.BookingID); err != nil {
			return err
		}
	}
	var t *ticketRow
	err = m.deps.Tx.WithTx(ctx, func(ctx context.Context) error {
		t, err = m.open(ctx, newTicket{requester: requesterOf(p), requesterType: requesterType(p), bookingID: in.BookingID,
			category: in.Category, subject: subject, body: body, priority: "NORMAL"})
		return err
	})
	if err != nil {
		return err
	}
	out, err := m.userDetail(ctx, t)
	if err != nil {
		return err
	}
	response.Created(w, out, "We have received your request. Our team will reply here.")
	return nil
}

// requireOwnBooking checks that the caller is the booking's client or lawyer
// (404 otherwise).
func (m *Module) requireOwnBooking(ctx context.Context, p *authz.Principal, bookingID uuid.UUID) error {
	facts, err := m.o.Bookings.FactsFor(ctx, []uuid.UUID{bookingID})
	if err != nil {
		return err
	}
	b := facts[bookingID]
	notFound := response.Validation([]response.FieldError{{Field: "booking_id", Code: "not_found", Message: "is not one of your bookings"}})
	if b == nil {
		return notFound
	}
	if b.ClientID == p.UserID {
		return nil
	}
	if p.HasRole(authz.RoleLawyer) {
		profile, err := m.o.Lawyers.ProfileIDForUser(ctx, p.UserID)
		if err != nil {
			return err
		}
		if profile != nil && *profile == b.LawyerID {
			return nil
		}
	}
	return notFound
}

// userDetail is the ticket with its visible thread and timeline, and its
// dispute if it has one.
func (m *Module) userDetail(ctx context.Context, t *ticketRow) (map[string]any, error) {
	msgs, events, err := m.thread(ctx, t.ID, false)
	if err != nil {
		return nil, err
	}
	d, err := m.disputeByTicket(ctx, t.ID)
	if err != nil {
		return nil, err
	}
	out := map[string]any{"ticket": userView(t, d != nil), "messages": msgs, "events": events, "dispute": nil}
	if d != nil {
		out["dispute"] = d.partyView(true)
	}
	return out, nil
}

func (m *Module) userGet(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	p, err := authz.MustPrincipal(ctx)
	if err != nil {
		return err
	}
	id, err := validator.PathUUID(r, "ticketID")
	if err != nil {
		return err
	}
	t, err := m.own(ctx, p, id, false)
	if err != nil {
		return err
	}
	out, err := m.userDetail(ctx, t)
	if err != nil {
		return err
	}
	w.Header().Set("Cache-Control", "no-store")
	response.OK(w, out, "")
	return nil
}

type userReplyRequest struct {
	Body        string      `json:"body" validate:"max=5000"`
	DocumentIDs []uuid.UUID `json:"document_ids" validate:"max=5"`
}

// userReply adds the requester's message. A ticket waiting for them, or
// resolved, opens again; a closed one cannot be replied to.
func (m *Module) userReply(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	p, err := authz.MustPrincipal(ctx)
	if err != nil {
		return err
	}
	id, err := validator.PathUUID(r, "ticketID")
	if err != nil {
		return err
	}
	var in userReplyRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	var t *ticketRow
	err = m.deps.Tx.WithTx(ctx, func(ctx context.Context) error {
		if t, err = m.own(ctx, p, id, true); err != nil {
			return err
		}
		if t.Status == StatusClosed {
			return errClosed()
		}
		by := requesterOf(p)
		if err := m.post(ctx, t, by, in.Body, false, in.DocumentIDs); err != nil {
			return err
		}
		if t.Status == StatusWaiting || t.Status == StatusResolved {
			return m.setStatus(ctx, t, by, StatusOpen)
		}
		return nil
	})
	if err != nil {
		return err
	}
	if t, err = m.loadTicket(ctx, id, false); err != nil {
		return err
	}
	out, err := m.userDetail(ctx, t)
	if err != nil {
		return err
	}
	response.Created(w, out, "")
	return nil
}

// userClose lets the requester close their ticket (it cannot be reopened).
func (m *Module) userClose(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	p, err := authz.MustPrincipal(ctx)
	if err != nil {
		return err
	}
	id, err := validator.PathUUID(r, "ticketID")
	if err != nil {
		return err
	}
	var t *ticketRow
	err = m.deps.Tx.WithTx(ctx, func(ctx context.Context) error {
		if t, err = m.own(ctx, p, id, true); err != nil {
			return err
		}
		if d, err := m.disputeByTicket(ctx, t.ID); err != nil {
			return err
		} else if d != nil && d.open() {
			return response.Conflict(CodeDisputeExists, "This ticket has an open dispute. Withdraw the dispute to close it.")
		}
		return m.setStatus(ctx, t, requesterOf(p), StatusClosed)
	})
	if err != nil {
		return err
	}
	out, err := m.userDetail(ctx, t)
	if err != nil {
		return err
	}
	response.OK(w, out, "Ticket closed.")
	return nil
}

// ---------------------------------------------------------------------------
// Attachments
// ---------------------------------------------------------------------------

type uploadRequest struct {
	ContentType string `json:"content_type" validate:"required,max=100"`
	SizeBytes   int64  `json:"size_bytes" validate:"required,min=1"`
	Filename    string `json:"filename" validate:"required,max=255"`
}

func (m *Module) userUploadURL(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	p, err := authz.MustPrincipal(ctx)
	if err != nil {
		return err
	}
	id, err := validator.PathUUID(r, "ticketID")
	if err != nil {
		return err
	}
	var in uploadRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	t, err := m.own(ctx, p, id, false)
	if err != nil {
		return err
	}
	if t.Status == StatusClosed {
		return errClosed()
	}
	up, err := m.o.Files.StartUpload(ctx, documents.UploadRequest{Actor: fileActor(r, p, requesterType(p)),
		Context: documents.ContextSupport, TicketID: t.ID, ContentType: in.ContentType, SizeBytes: in.SizeBytes, Filename: in.Filename})
	if err != nil {
		return err
	}
	w.Header().Set("Cache-Control", "no-store")
	response.Created(w, up, "")
	return nil
}

func (m *Module) userCompleteUpload(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	p, err := authz.MustPrincipal(ctx)
	if err != nil {
		return err
	}
	id, err := validator.PathUUID(r, "ticketID")
	if err != nil {
		return err
	}
	docID, err := validator.PathUUID(r, "documentID")
	if err != nil {
		return err
	}
	if _, err := m.own(ctx, p, id, false); err != nil {
		return err
	}
	d, err := m.o.Files.CompleteTicketUpload(ctx, docID, p.UserID, id)
	if err != nil {
		return err
	}
	response.OK(w, Attachment{ID: d.ID, Filename: d.Filename, ContentType: d.MimeType, SizeBytes: d.SizeBytes, Status: d.Status}, "")
	return nil
}

func (m *Module) userDownloadURL(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	p, err := authz.MustPrincipal(ctx)
	if err != nil {
		return err
	}
	id, err := validator.PathUUID(r, "ticketID")
	if err != nil {
		return err
	}
	docID, err := validator.PathUUID(r, "documentID")
	if err != nil {
		return err
	}
	if _, err := m.own(ctx, p, id, false); err != nil {
		return err
	}
	ok, err := m.visibleToRequester(ctx, id, docID)
	if err != nil {
		return err
	}
	if !ok {
		return response.NotFound()
	}
	req, err := m.o.Files.TicketDownloadURL(ctx, docID, id, fileActor(r, p, requesterType(p)), "")
	if err != nil {
		return err
	}
	w.Header().Set("Cache-Control", "no-store")
	response.OK(w, req, "")
	return nil
}
