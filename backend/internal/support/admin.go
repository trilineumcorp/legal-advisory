package support

import (
	"context"
	"net/http"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/internal/documents"
	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/listing"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// Staff: the queue and the actions on a ticket. support.read sees, support.manage acts.

// Ticket is a support ticket as staff see it.
type Ticket struct {
	ID              uuid.UUID  `json:"id"`
	Reference       string     `json:"reference"`
	RequesterID     uuid.UUID  `json:"requester_id"`
	RequesterName   string     `json:"requester_name"`
	RequesterType   string     `json:"requester_type"`
	BookingID       *uuid.UUID `json:"booking_id"`
	Category        string     `json:"category"`
	Subject         string     `json:"subject"`
	Status          string     `json:"status"`
	Priority        string     `json:"priority"`
	AssignedTo      *uuid.UUID `json:"assigned_to"`
	AssigneeName    *string    `json:"assignee_name"`
	HasDispute      bool       `json:"has_dispute"`
	FirstResponseAt *time.Time `json:"first_response_at"`
	SLADueAt        *time.Time `json:"sla_due_at"`
	ResolvedAt      *time.Time `json:"resolved_at"`
	ClosedAt        *time.Time `json:"closed_at"`
	CreatedAt       time.Time  `json:"created_at"`
	UpdatedAt       time.Time  `json:"updated_at"`
	LastActivityAt  time.Time  `json:"last_activity_at"`
}

func (m *Module) staffViews(ctx context.Context, rows []ticketRow, disputes map[uuid.UUID]bool) ([]Ticket, error) {
	var people []uuid.UUID
	for _, t := range rows {
		people = append(people, t.RequesterID)
		if t.AssignedTo != nil {
			people = append(people, *t.AssignedTo)
		}
	}
	names, err := m.o.People.DisplayNames(ctx, people)
	if err != nil {
		return nil, err
	}
	out := make([]Ticket, 0, len(rows))
	for _, t := range rows {
		v := Ticket{ID: t.ID, Reference: t.Reference, RequesterID: t.RequesterID, RequesterName: names[t.RequesterID],
			RequesterType: t.RequesterType, BookingID: t.BookingID, Category: t.Category, Subject: t.Subject, Status: t.Status,
			Priority: t.Priority, AssignedTo: t.AssignedTo, HasDispute: disputes[t.ID], FirstResponseAt: t.FirstResponseAt,
			SLADueAt: t.SLADueAt, ResolvedAt: t.ResolvedAt, ClosedAt: t.ClosedAt, CreatedAt: t.CreatedAt, UpdatedAt: t.UpdatedAt,
			LastActivityAt: t.LastActivityAt}
		if t.AssignedTo != nil {
			n := names[*t.AssignedTo]
			v.AssigneeName = &n
		}
		out = append(out, v)
	}
	return out, nil
}

var ticketSorts = listing.Sorts{
	"-created":  "created_at DESC, id DESC",
	"created":   "created_at, id",
	"priority":  "CASE priority WHEN 'URGENT' THEN 0 WHEN 'HIGH' THEN 1 WHEN 'NORMAL' THEN 2 ELSE 3 END, created_at, id",
	"sla":       "sla_due_at NULLS LAST, id",
	"-updated":  "last_activity_at DESC, id DESC",
	"-activity": "last_activity_at DESC, id DESC",
}

// adminList is the queue: status (or ALL_OPEN), priority, category,
// assignee (me, unassigned or a staff ID), dispute and search.
func (m *Module) adminList(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	p, err := authz.MustPrincipal(ctx)
	if err != nil {
		return err
	}
	q, err := listing.Parse(r, ticketSorts, "-created")
	if err != nil {
		return err
	}
	status, err := validator.QueryEnum(r, "status", append([]string{"ALL_OPEN"}, Statuses...)...)
	if err != nil {
		return err
	}
	priority, err := validator.QueryEnum(r, "priority", Priorities...)
	if err != nil {
		return err
	}
	category, err := validator.QueryEnum(r, "category", Categories...)
	if err != nil {
		return err
	}
	kind, err := validator.QueryEnum(r, "kind", "DISPUTE", "TICKET")
	if err != nil {
		return err
	}
	var where listing.Where
	switch status {
	case "":
	case "ALL_OPEN":
		where.Add("status = ANY (?)", openStatuses)
	default:
		where.Add("status = ?", status)
	}
	if priority != "" {
		where.Add("priority = ?", priority)
	}
	if category != "" {
		where.Add("category = ?", category)
	}
	switch kind {
	case "DISPUTE":
		where.Add("EXISTS (SELECT 1 FROM booking_disputes d WHERE d.ticket_id = support_tickets.id)")
	case "TICKET":
		where.Add("NOT EXISTS (SELECT 1 FROM booking_disputes d WHERE d.ticket_id = support_tickets.id)")
	}
	switch a := r.URL.Query().Get("assignee"); a {
	case "":
	case "me":
		where.Add("assigned_to = ?", p.UserID)
	case "unassigned":
		where.Add("assigned_to IS NULL")
	default:
		id, err := uuid.Parse(a)
		if err != nil {
			return response.Validation([]response.FieldError{{Field: "assignee", Code: "invalid", Message: "must be me, unassigned or a staff ID"}})
		}
		where.Add("assigned_to = ?", id)
	}
	if q.Search != "" {
		where.Add("(reference ILIKE ? OR subject ILIKE ?)", q.Like(), q.Like())
	}
	db := m.deps.Tx.Conn(ctx)
	var total int
	if err := db.QueryRow(ctx, `SELECT count(*) FROM support_tickets`+where.SQL(), where.Args...).Scan(&total); err != nil {
		return err
	}
	rows, err := db.Query(ctx, `SELECT `+ticketCols+` FROM support_tickets`+where.SQL()+` ORDER BY `+q.OrderBy+where.Limit(q), where.Args...)
	if err != nil {
		return err
	}
	list, err := pgx.CollectRows(rows, pgx.RowToStructByPos[ticketRow])
	if err != nil {
		return err
	}
	ids := make([]uuid.UUID, len(list))
	for i, t := range list {
		ids[i] = t.ID
	}
	disputes := map[uuid.UUID]bool{}
	if len(ids) > 0 {
		rows, err := db.Query(ctx, `SELECT ticket_id FROM booking_disputes WHERE ticket_id = ANY ($1)`, ids)
		if err != nil {
			return err
		}
		with, err := pgx.CollectRows(rows, pgx.RowTo[uuid.UUID])
		if err != nil {
			return err
		}
		for _, id := range with {
			disputes[id] = true
		}
	}
	items, err := m.staffViews(ctx, list, disputes)
	if err != nil {
		return err
	}
	response.OK(w, listing.NewPage(q, items, total), "")
	return nil
}

// staffDetail is a ticket with everything: messages and notes, the full
// timeline and the dispute.
func (m *Module) staffDetail(ctx context.Context, id uuid.UUID) (map[string]any, error) {
	t, err := m.loadTicket(ctx, id, false)
	if err != nil || t == nil {
		return nil, err
	}
	d, err := m.disputeByTicket(ctx, t.ID)
	if err != nil {
		return nil, err
	}
	views, err := m.staffViews(ctx, []ticketRow{*t}, map[uuid.UUID]bool{t.ID: d != nil})
	if err != nil {
		return nil, err
	}
	msgs, events, err := m.thread(ctx, t.ID, true)
	if err != nil {
		return nil, err
	}
	out := map[string]any{"ticket": views[0], "messages": msgs, "events": events, "dispute": nil}
	if d != nil {
		v, err := m.adminView(ctx, d)
		if err != nil {
			return nil, err
		}
		out["dispute"] = v
	}
	return out, nil
}

func (m *Module) respondTicket(ctx context.Context, w http.ResponseWriter, id uuid.UUID, msg string) error {
	out, err := m.staffDetail(ctx, id)
	if err != nil {
		return err
	}
	if out == nil {
		return response.NotFound()
	}
	w.Header().Set("Cache-Control", "no-store")
	response.OK(w, out, msg)
	return nil
}

func (m *Module) adminGet(w http.ResponseWriter, r *http.Request) error {
	id, err := validator.PathUUID(r, "ticketID")
	if err != nil {
		return err
	}
	return m.respondTicket(r.Context(), w, id, "")
}

// staffTicket runs fn on a locked ticket for a staff action.
func (m *Module) staffTicket(r *http.Request, fn func(ctx context.Context, p *authz.Principal, t *ticketRow) error) (uuid.UUID, error) {
	id, err := validator.PathUUID(r, "ticketID")
	if err != nil {
		return id, err
	}
	err = m.deps.Tx.WithTx(r.Context(), func(ctx context.Context) error {
		p, err := authz.MustPrincipal(ctx)
		if err != nil {
			return err
		}
		t, err := m.loadTicket(ctx, id, true)
		if err != nil {
			return err
		}
		if t == nil {
			return response.NotFound()
		}
		return fn(ctx, p, t)
	})
	return id, err
}

type statusRequest struct {
	Status string `json:"status" validate:"required,oneof=OPEN IN_PROGRESS WAITING_FOR_USER RESOLVED CLOSED"`
}

// adminSetStatus changes a ticket's status. A ticket with an open dispute
// cannot be resolved or closed until the dispute is decided.
func (m *Module) adminSetStatus(w http.ResponseWriter, r *http.Request) error {
	var in statusRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	id, err := m.staffTicket(r, func(ctx context.Context, p *authz.Principal, t *ticketRow) error {
		if t.Status == StatusClosed {
			return errClosed()
		}
		if in.Status == StatusResolved || in.Status == StatusClosed {
			if d, err := m.disputeByTicket(ctx, t.ID); err != nil {
				return err
			} else if d != nil && d.open() {
				return response.Conflict(CodeDisputeExists, "Decide the dispute before resolving or closing this ticket.")
			}
		}
		before := t.Status
		if err := m.setStatus(ctx, t, staffOf(p), in.Status); err != nil {
			return err
		}
		if before != in.Status && (in.Status == StatusWaiting || in.Status == StatusResolved) {
			return m.notifyRequester(ctx, t)
		}
		return nil
	})
	if err != nil {
		return err
	}
	return m.respondTicket(r.Context(), w, id, "Status changed.")
}

type adminReplyRequest struct {
	Body        string      `json:"body" validate:"max=10000"`
	Internal    bool        `json:"internal"`
	DocumentIDs []uuid.UUID `json:"document_ids" validate:"max=5"`
	// Status optionally changes the status with the reply (e.g. WAITING_FOR_USER).
	Status string `json:"status" validate:"omitempty,oneof=OPEN IN_PROGRESS WAITING_FOR_USER RESOLVED"`
}

// adminReply adds a reply (the requester is notified) or an internal note
// (staff only), with files. A reply to an open ticket moves it in progress
// unless another status is given.
func (m *Module) adminReply(w http.ResponseWriter, r *http.Request) error {
	var in adminReplyRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	id, err := m.staffTicket(r, func(ctx context.Context, p *authz.Principal, t *ticketRow) error {
		if t.Status == StatusClosed {
			return errClosed()
		}
		by := staffOf(p)
		if err := m.post(ctx, t, by, in.Body, in.Internal, in.DocumentIDs); err != nil {
			return err
		}
		if in.Internal {
			return nil
		}
		to := in.Status
		if to == "" && t.Status == StatusOpen {
			to = StatusInProgress
		}
		if to == StatusResolved {
			if d, err := m.disputeByTicket(ctx, t.ID); err != nil {
				return err
			} else if d != nil && d.open() {
				return response.Conflict(CodeDisputeExists, "Decide the dispute before resolving this ticket.")
			}
		}
		if to != "" {
			if err := m.setStatus(ctx, t, by, to); err != nil {
				return err
			}
		}
		return m.notifyRequester(ctx, t)
	})
	if err != nil {
		return err
	}
	out, err := m.staffDetail(r.Context(), id)
	if err != nil {
		return err
	}
	response.Created(w, out, "")
	return nil
}

type assignRequest struct {
	// AssigneeID is the staff member to assign, or null to unassign.
	AssigneeID *uuid.UUID `json:"assignee_id"`
}

// assign changes a ticket's assignee and records it (staff-only event).
func (m *Module) assign(ctx context.Context, t *ticketRow, by who, to *uuid.UUID) error {
	if (t.AssignedTo == nil && to == nil) || (t.AssignedTo != nil && to != nil && *t.AssignedTo == *to) {
		return nil
	}
	if _, err := m.deps.Tx.Conn(ctx).Exec(ctx, `UPDATE support_tickets SET assigned_to = $2 WHERE id = $1`, t.ID, to); err != nil {
		return err
	}
	var from, toS string
	if t.AssignedTo != nil {
		from = t.AssignedTo.String()
	}
	if to != nil {
		toS = to.String()
	}
	t.AssignedTo = to
	return m.record(ctx, event{ticket: t.ID, by: by, action: "ASSIGNED", from: from, to: toS, internal: true})
}

// adminAssign assigns a ticket to a support agent, or unassigns it.
func (m *Module) adminAssign(w http.ResponseWriter, r *http.Request) error {
	var in assignRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	id, err := m.staffTicket(r, func(ctx context.Context, p *authz.Principal, t *ticketRow) error {
		if t.Status == StatusClosed {
			return errClosed()
		}
		if in.AssigneeID != nil {
			ok, err := m.o.Agents.IsSupportAgent(ctx, *in.AssigneeID)
			if err != nil {
				return err
			}
			if !ok {
				return response.Validation([]response.FieldError{{Field: "assignee_id", Code: "invalid",
					Message: "must be an active staff member who handles support"}})
			}
		}
		return m.assign(ctx, t, staffOf(p), in.AssigneeID)
	})
	if err != nil {
		return err
	}
	return m.respondTicket(r.Context(), w, id, "Assignment updated.")
}

type priorityRequest struct {
	Priority string `json:"priority" validate:"required,oneof=LOW NORMAL HIGH URGENT"`
}

// adminPriority changes the priority; an unanswered ticket's response due
// time follows it.
func (m *Module) adminPriority(w http.ResponseWriter, r *http.Request) error {
	var in priorityRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	id, err := m.staffTicket(r, func(ctx context.Context, p *authz.Principal, t *ticketRow) error {
		if t.Status == StatusClosed {
			return errClosed()
		}
		if t.Priority == in.Priority {
			return nil
		}
		if _, err := m.deps.Tx.Conn(ctx).Exec(ctx, `UPDATE support_tickets SET priority = $2,
			sla_due_at = CASE WHEN first_response_at IS NULL THEN created_at + make_interval(secs => $3) ELSE sla_due_at END
			WHERE id = $1`, t.ID, in.Priority, slaFor[in.Priority].Seconds()); err != nil {
			return err
		}
		return m.record(ctx, event{ticket: t.ID, by: staffOf(p), action: "PRIORITY_CHANGED", from: t.Priority, to: in.Priority,
			internal: true})
	})
	if err != nil {
		return err
	}
	return m.respondTicket(r.Context(), w, id, "Priority changed.")
}

// adminAgents lists who tickets can be assigned to.
func (m *Module) adminAgents(w http.ResponseWriter, r *http.Request) error {
	agents, err := m.o.Agents.SupportAgents(r.Context())
	if err != nil {
		return err
	}
	response.OK(w, map[string]any{"items": agents}, "")
	return nil
}

// ---------------------------------------------------------------------------
// Attachments (staff)
// ---------------------------------------------------------------------------

// staffRole is the role written to the document access log.
func staffRole(p *authz.Principal) string {
	for _, r := range []authz.Role{authz.RoleSuperAdmin, authz.RoleAdmin, authz.RoleSupport} {
		if p.HasRole(r) {
			return string(r)
		}
	}
	return string(authz.RoleSupport)
}

func (m *Module) adminUploadURL(w http.ResponseWriter, r *http.Request) error {
	var in uploadRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	ctx := r.Context()
	p, err := authz.MustPrincipal(ctx)
	if err != nil {
		return err
	}
	id, err := validator.PathUUID(r, "ticketID")
	if err != nil {
		return err
	}
	t, err := m.loadTicket(ctx, id, false)
	if err != nil {
		return err
	}
	if t == nil {
		return response.NotFound()
	}
	if t.Status == StatusClosed {
		return errClosed()
	}
	up, err := m.o.Files.StartUpload(ctx, documents.UploadRequest{Actor: fileActor(r, p, staffRole(p)),
		Context: documents.ContextSupport, TicketID: t.ID, ContentType: in.ContentType, SizeBytes: in.SizeBytes,
		Filename: in.Filename, Reason: "Attachment on support ticket " + t.Reference})
	if err != nil {
		return err
	}
	w.Header().Set("Cache-Control", "no-store")
	response.Created(w, up, "")
	return nil
}

func (m *Module) adminCompleteUpload(w http.ResponseWriter, r *http.Request) error {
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
	d, err := m.o.Files.CompleteTicketUpload(ctx, docID, p.UserID, id)
	if err != nil {
		return err
	}
	response.OK(w, Attachment{ID: d.ID, Filename: d.Filename, ContentType: d.MimeType, SizeBytes: d.SizeBytes, Status: d.Status}, "")
	return nil
}

// adminDownloadURL issues a link to a ticket's file; the access log records
// the staff member and the ticket.
func (m *Module) adminDownloadURL(w http.ResponseWriter, r *http.Request) error {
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
	t, err := m.loadTicket(ctx, id, false)
	if err != nil {
		return err
	}
	if t == nil {
		return response.NotFound()
	}
	req, err := m.o.Files.TicketDownloadURL(ctx, docID, id, fileActor(r, p, staffRole(p)), "Viewing attachment on support ticket "+t.Reference)
	if err != nil {
		return err
	}
	w.Header().Set("Cache-Control", "no-store")
	response.OK(w, req, "")
	return nil
}

// OpenTickets counts tickets waiting on someone (dashboard).
func (m *Module) OpenTickets(ctx context.Context) (int, error) {
	var n int
	err := m.deps.Tx.Conn(ctx).QueryRow(ctx, `SELECT count(*) FROM support_tickets WHERE status = ANY ($1)`, openStatuses).Scan(&n)
	return n, err
}
