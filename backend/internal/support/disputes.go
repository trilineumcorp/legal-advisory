package support

import (
	"context"
	"errors"
	"net/http"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/internal/bookings"
	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/database"
	"github.com/trilineum/legaladvisory/backend/pkg/listing"
	"github.com/trilineum/legaladvisory/backend/pkg/notify"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// Booking disputes. The client raises one on a booking that ended without a
// refund, within bookings.DisputeWindow; it opens a high-priority support
// ticket. The lawyer is notified and can answer once. Staff review it and
// decide: full refund, partial refund or no refund. While a dispute is open
// the lawyer's earnings for the booking are held (HeldBookings). A refund
// goes through the booking (REFUND_PENDING), so the payments module pays it
// and the ledger takes it from the lawyer's earnings and the platform's fee.

// Dispute statuses and outcomes.
const (
	DisputeOpen        = "OPEN"
	DisputeUnderReview = "UNDER_REVIEW"
	DisputeResolved    = "RESOLVED"
	DisputeWithdrawn   = "WITHDRAWN"

	OutcomeRefundFull    = "REFUND_FULL"
	OutcomeRefundPartial = "REFUND_PARTIAL"
	OutcomeNoRefund      = "NO_REFUND"
)

type disputeRow struct {
	ID                uuid.UUID
	BookingID         uuid.UUID
	TicketID          uuid.UUID
	RaisedBy          uuid.UUID
	Reason            string
	Description       string
	RequestedOutcome  string
	Status            string
	LawyerResponse    *string
	LawyerRespondedAt *time.Time
	Outcome           *string
	RefundAmount      int64
	Resolution        *string
	DecidedBy         *uuid.UUID
	DecidedAt         *time.Time
	CreatedAt         time.Time
	UpdatedAt         time.Time
}

const disputeCols = `id, booking_id, ticket_id, raised_by, reason, description, requested_outcome, status, lawyer_response,
	lawyer_responded_at, outcome, refund_amount, resolution, decided_by, decided_at, created_at, updated_at`

func (d *disputeRow) open() bool { return d.Status == DisputeOpen || d.Status == DisputeUnderReview }

func (m *Module) disputeWhere(ctx context.Context, cond string, arg any, lock bool) (*disputeRow, error) {
	q := `SELECT ` + disputeCols + ` FROM booking_disputes WHERE ` + cond
	if lock {
		q += ` FOR UPDATE`
	}
	rows, err := m.deps.Tx.Conn(ctx).Query(ctx, q, arg)
	if err != nil {
		return nil, err
	}
	d, err := pgx.CollectOneRow(rows, pgx.RowToStructByPos[disputeRow])
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, nil
	}
	return &d, err
}

func (m *Module) disputeByTicket(ctx context.Context, ticketID uuid.UUID) (*disputeRow, error) {
	return m.disputeWhere(ctx, "ticket_id = $1", ticketID, false)
}

// DisputeView is a dispute as the client or the lawyer sees it. The client
// does not see the lawyer's statement and the lawyer does not see the ticket
// (staff mediate); both see the decision.
type DisputeView struct {
	ID                uuid.UUID  `json:"id"`
	BookingID         uuid.UUID  `json:"booking_id"`
	TicketID          *uuid.UUID `json:"ticket_id,omitempty"`
	Reason            string     `json:"reason"`
	Description       string     `json:"description"`
	RequestedOutcome  string     `json:"requested_outcome"`
	Status            string     `json:"status"`
	LawyerResponse    *string    `json:"lawyer_response,omitempty"`
	LawyerResponded   bool       `json:"lawyer_responded"`
	LawyerRespondedAt *time.Time `json:"lawyer_responded_at"`
	Outcome           *string    `json:"outcome"`
	RefundAmount      int64      `json:"refund_amount"`
	Resolution        *string    `json:"resolution"`
	CreatedAt         time.Time  `json:"created_at"`
	DecidedAt         *time.Time `json:"decided_at"`
}

func (d *disputeRow) partyView(client bool) DisputeView {
	v := DisputeView{ID: d.ID, BookingID: d.BookingID, Reason: d.Reason, Description: d.Description,
		RequestedOutcome: d.RequestedOutcome, Status: d.Status, LawyerResponded: d.LawyerResponse != nil,
		LawyerRespondedAt: d.LawyerRespondedAt, Outcome: d.Outcome, RefundAmount: d.RefundAmount, Resolution: d.Resolution,
		CreatedAt: d.CreatedAt, DecidedAt: d.DecidedAt}
	if client {
		id := d.TicketID
		v.TicketID = &id
	} else {
		v.LawyerResponse = d.LawyerResponse
	}
	return v
}

// HeldBookings reports which bookings have an open dispute: their lawyer's
// earnings are not released until it is decided (payouts module).
func (m *Module) HeldBookings(ctx context.Context, bookingIDs []uuid.UUID) (map[uuid.UUID]bool, error) {
	out := map[uuid.UUID]bool{}
	if len(bookingIDs) == 0 {
		return out, nil
	}
	rows, err := m.deps.Tx.Conn(ctx).Query(ctx, `SELECT booking_id FROM booking_disputes
		WHERE booking_id = ANY ($1) AND status IN ('OPEN', 'UNDER_REVIEW')`, bookingIDs)
	if err != nil {
		return nil, err
	}
	ids, err := pgx.CollectRows(rows, pgx.RowTo[uuid.UUID])
	for _, id := range ids {
		out[id] = true
	}
	return out, err
}

// party identifies the caller on a booking: client, lawyer, or neither (404).
func (m *Module) party(ctx context.Context, p *authz.Principal, bookingID uuid.UUID) (*bookings.DisputeTarget, bool, error) {
	target, err := m.o.Bookings.DisputeTarget(ctx, bookingID)
	if err != nil {
		return nil, false, err
	}
	if target == nil {
		return nil, false, response.NotFound()
	}
	if p.HasRole(authz.RoleClient) && target.ClientID == p.UserID {
		return target, true, nil
	}
	if p.HasRole(authz.RoleLawyer) {
		profile, err := m.o.Lawyers.ProfileIDForUser(ctx, p.UserID)
		if err != nil {
			return nil, false, err
		}
		if profile != nil && *profile == target.LawyerID {
			return target, false, nil
		}
	}
	return nil, false, response.NotFound()
}

func (m *Module) notifyLawyer(ctx context.Context, target *bookings.DisputeTarget) error {
	users, err := m.o.Lawyers.UserIDsForProfiles(ctx, []uuid.UUID{target.LawyerID})
	if err != nil {
		return err
	}
	if u, ok := users[target.LawyerID]; ok {
		id := target.ID
		return m.deps.Notify.Notify(ctx, notify.Event{UserID: u, Type: notify.DisputeUpdate, BookingID: &id})
	}
	return nil
}

// ---------------------------------------------------------------------------
// Client and lawyer
// ---------------------------------------------------------------------------

type openDisputeRequest struct {
	Reason           string `json:"reason" validate:"required,oneof=LAWYER_NO_SHOW CONSULTATION_NOT_DELIVERED QUALITY TECHNICAL_PROBLEM BILLING CONDUCT OTHER"`
	Description      string `json:"description" validate:"required,min=20,max=5000"`
	RequestedOutcome string `json:"requested_outcome" validate:"required,oneof=FULL_REFUND PARTIAL_REFUND OTHER"`
}

// openDispute raises a dispute on the client's booking.
func (m *Module) openDispute(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	p, err := authz.MustPrincipal(ctx)
	if err != nil {
		return err
	}
	bookingID, err := validator.PathUUID(r, "bookingID")
	if err != nil {
		return err
	}
	var in openDisputeRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	description := strings.TrimSpace(in.Description)
	if len(description) < 20 {
		return response.Validation([]response.FieldError{{Field: "description", Code: "min", Message: "must be at least 20 characters"}})
	}
	var d *disputeRow
	err = m.deps.Tx.WithTx(ctx, func(ctx context.Context) error {
		target, isClient, err := m.party(ctx, p, bookingID)
		if err != nil {
			return err
		}
		if !isClient {
			return response.NotFound()
		}
		if existing, err := m.disputeWhere(ctx, "booking_id = $1", bookingID, false); err != nil {
			return err
		} else if existing != nil {
			return response.Conflict(CodeDisputeExists, "This booking has already been disputed.")
		}
		if ok, why := target.Disputable(m.now()); !ok {
			return response.Conflict(CodeNotDisputable, why)
		}
		by := requesterOf(p)
		t, err := m.open(ctx, newTicket{requester: by, requesterType: "CLIENT", bookingID: &bookingID, category: "BOOKING",
			subject: "Dispute about booking " + target.Reference, body: description, priority: "HIGH"})
		if err != nil {
			return err
		}
		id, err := uuid.NewV7()
		if err != nil {
			return err
		}
		_, err = m.deps.Tx.Conn(ctx).Exec(ctx, `INSERT INTO booking_disputes
			(id, booking_id, ticket_id, raised_by, reason, description, requested_outcome) VALUES ($1, $2, $3, $4, $5, $6, $7)`,
			id, bookingID, t.ID, p.UserID, in.Reason, description, in.RequestedOutcome)
		if database.IsSQLState(err, database.SQLStateUniqueViolation) {
			return response.Conflict(CodeDisputeExists, "This booking has already been disputed.")
		}
		if err != nil {
			return err
		}
		if err := m.record(ctx, event{ticket: t.ID, by: by, action: "DISPUTE_OPENED", to: in.Reason,
			extra: map[string]any{"dispute_id": id, "booking_id": bookingID, "requested_outcome": in.RequestedOutcome}}); err != nil {
			return err
		}
		if err := m.notifyLawyer(ctx, target); err != nil {
			return err
		}
		d, err = m.disputeWhere(ctx, "id = $1", id, false)
		return err
	})
	if err != nil {
		return err
	}
	response.Created(w, d.partyView(true),
		"Your dispute has been opened. Our team will review it and reply in your support ticket.")
	return nil
}

// partyDispute shows the booking's dispute to its client or lawyer.
func (m *Module) partyDispute(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	p, err := authz.MustPrincipal(ctx)
	if err != nil {
		return err
	}
	bookingID, err := validator.PathUUID(r, "bookingID")
	if err != nil {
		return err
	}
	target, isClient, err := m.party(ctx, p, bookingID)
	if err != nil {
		return err
	}
	d, err := m.disputeWhere(ctx, "booking_id = $1", bookingID, false)
	if err != nil {
		return err
	}
	out := map[string]any{"dispute": nil, "can_dispute": false, "reason": ""}
	if d != nil {
		out["dispute"] = d.partyView(isClient)
	} else if isClient {
		ok, why := target.Disputable(m.now())
		out["can_dispute"], out["reason"] = ok, why
	}
	w.Header().Set("Cache-Control", "no-store")
	response.OK(w, out, "")
	return nil
}

type lawyerResponseRequest struct {
	Statement string `json:"statement" validate:"required,min=10,max=5000"`
}

// lawyerRespond records the lawyer's side, once, while the dispute is open.
func (m *Module) lawyerRespond(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	p, err := authz.MustPrincipal(ctx)
	if err != nil {
		return err
	}
	bookingID, err := validator.PathUUID(r, "bookingID")
	if err != nil {
		return err
	}
	var in lawyerResponseRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	statement := strings.TrimSpace(in.Statement)
	if len(statement) < 10 {
		return response.Validation([]response.FieldError{{Field: "statement", Code: "min", Message: "must be at least 10 characters"}})
	}
	var d *disputeRow
	err = m.deps.Tx.WithTx(ctx, func(ctx context.Context) error {
		_, isClient, err := m.party(ctx, p, bookingID)
		if err != nil {
			return err
		}
		if isClient {
			return response.NotFound()
		}
		if d, err = m.disputeWhere(ctx, "booking_id = $1", bookingID, true); err != nil {
			return err
		}
		if d == nil {
			return response.NotFound()
		}
		if !d.open() {
			return response.Conflict(CodeDisputeClosed, "This dispute has already been closed.")
		}
		if d.LawyerResponse != nil {
			return response.Conflict(CodeAlreadyResponded, "You have already responded to this dispute.")
		}
		if _, err := m.deps.Tx.Conn(ctx).Exec(ctx, `UPDATE booking_disputes SET lawyer_response = $2, lawyer_responded_at = now()
			WHERE id = $1`, d.ID, statement); err != nil {
			return err
		}
		id := p.UserID
		if err := m.record(ctx, event{ticket: d.TicketID, by: who{kind: actorLawyer, id: &id, roles: p.RoleNames()},
			action: "DISPUTE_LAWYER_RESPONDED", extra: map[string]any{"dispute_id": d.ID}}); err != nil {
			return err
		}
		if err := m.touch(ctx, d.TicketID); err != nil {
			return err
		}
		d, err = m.disputeWhere(ctx, "id = $1", d.ID, false)
		return err
	})
	if err != nil {
		return err
	}
	response.OK(w, d.partyView(false), "Thank you. Our team will consider your response.")
	return nil
}

// withdrawDispute lets the client drop an open dispute.
func (m *Module) withdrawDispute(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	p, err := authz.MustPrincipal(ctx)
	if err != nil {
		return err
	}
	bookingID, err := validator.PathUUID(r, "bookingID")
	if err != nil {
		return err
	}
	var d *disputeRow
	err = m.deps.Tx.WithTx(ctx, func(ctx context.Context) error {
		target, isClient, err := m.party(ctx, p, bookingID)
		if err != nil {
			return err
		}
		if !isClient {
			return response.NotFound()
		}
		if d, err = m.disputeWhere(ctx, "booking_id = $1", bookingID, true); err != nil {
			return err
		}
		if d == nil {
			return response.NotFound()
		}
		if !d.open() {
			return response.Conflict(CodeDisputeClosed, "This dispute has already been closed.")
		}
		if _, err := m.deps.Tx.Conn(ctx).Exec(ctx, `UPDATE booking_disputes SET status = 'WITHDRAWN' WHERE id = $1`, d.ID); err != nil {
			return err
		}
		by := requesterOf(p)
		if err := m.record(ctx, event{ticket: d.TicketID, by: by, action: "DISPUTE_WITHDRAWN", from: d.Status, to: DisputeWithdrawn,
			extra: map[string]any{"dispute_id": d.ID}}); err != nil {
			return err
		}
		t, err := m.loadTicket(ctx, d.TicketID, true)
		if err != nil {
			return err
		}
		if t.Status != StatusClosed {
			if err := m.setStatus(ctx, t, by, StatusResolved); err != nil {
				return err
			}
		}
		if err := m.notifyLawyer(ctx, target); err != nil {
			return err
		}
		d, err = m.disputeWhere(ctx, "id = $1", d.ID, false)
		return err
	})
	if err != nil {
		return err
	}
	response.OK(w, d.partyView(true), "Dispute withdrawn.")
	return nil
}

// ---------------------------------------------------------------------------
// Staff
// ---------------------------------------------------------------------------

// AdminDispute is a dispute as staff see it, with the booking.
type AdminDispute struct {
	ID                uuid.UUID  `json:"id"`
	TicketID          uuid.UUID  `json:"ticket_id"`
	BookingID         uuid.UUID  `json:"booking_id"`
	BookingReference  string     `json:"booking_reference"`
	BookingStatus     string     `json:"booking_status"`
	ServiceTitle      string     `json:"service_title"`
	StartAt           time.Time  `json:"start_at"`
	Total             int64      `json:"total"`
	ClientID          uuid.UUID  `json:"client_id"`
	ClientName        string     `json:"client_name"`
	LawyerID          uuid.UUID  `json:"lawyer_id"`
	LawyerName        string     `json:"lawyer_name"`
	Reason            string     `json:"reason"`
	Description       string     `json:"description"`
	RequestedOutcome  string     `json:"requested_outcome"`
	Status            string     `json:"status"`
	LawyerResponse    *string    `json:"lawyer_response"`
	LawyerRespondedAt *time.Time `json:"lawyer_responded_at"`
	Outcome           *string    `json:"outcome"`
	RefundAmount      int64      `json:"refund_amount"`
	Resolution        *string    `json:"resolution"`
	DecidedBy         *uuid.UUID `json:"decided_by"`
	DecidedByName     *string    `json:"decided_by_name"`
	DecidedAt         *time.Time `json:"decided_at"`
	CreatedAt         time.Time  `json:"created_at"`
	// EarningsHeld: the lawyer's earnings for the booking wait for the decision.
	EarningsHeld bool `json:"earnings_held"`
}

func (m *Module) adminView(ctx context.Context, d *disputeRow) (*AdminDispute, error) {
	target, err := m.o.Bookings.DisputeTarget(ctx, d.BookingID)
	if err != nil {
		return nil, err
	}
	if target == nil {
		return nil, errors.New("support: dispute without booking")
	}
	people := []uuid.UUID{target.ClientID}
	if d.DecidedBy != nil {
		people = append(people, *d.DecidedBy)
	}
	names, err := m.o.People.DisplayNames(ctx, people)
	if err != nil {
		return nil, err
	}
	lawyers, err := m.o.Lawyers.DisplayNames(ctx, []uuid.UUID{target.LawyerID})
	if err != nil {
		return nil, err
	}
	v := &AdminDispute{ID: d.ID, TicketID: d.TicketID, BookingID: d.BookingID, BookingReference: target.Reference,
		BookingStatus: target.Status, ServiceTitle: target.ServiceTitle, StartAt: target.StartAt, Total: target.Total,
		ClientID: target.ClientID, ClientName: names[target.ClientID], LawyerID: target.LawyerID, LawyerName: lawyers[target.LawyerID],
		Reason: d.Reason, Description: d.Description, RequestedOutcome: d.RequestedOutcome, Status: d.Status,
		LawyerResponse: d.LawyerResponse, LawyerRespondedAt: d.LawyerRespondedAt, Outcome: d.Outcome, RefundAmount: d.RefundAmount,
		Resolution: d.Resolution, DecidedBy: d.DecidedBy, DecidedAt: d.DecidedAt, CreatedAt: d.CreatedAt, EarningsHeld: d.open()}
	if d.DecidedBy != nil {
		n := names[*d.DecidedBy]
		v.DecidedByName = &n
	}
	return v, nil
}

// DisputeListItem is a dispute in the staff list.
type DisputeListItem struct {
	ID               uuid.UUID  `json:"id"`
	TicketID         uuid.UUID  `json:"ticket_id"`
	TicketReference  string     `json:"ticket_reference"`
	BookingID        uuid.UUID  `json:"booking_id"`
	Reason           string     `json:"reason"`
	RequestedOutcome string     `json:"requested_outcome"`
	Status           string     `json:"status"`
	LawyerResponded  bool       `json:"lawyer_responded"`
	Outcome          *string    `json:"outcome"`
	RefundAmount     int64      `json:"refund_amount"`
	AssignedTo       *uuid.UUID `json:"assigned_to"`
	CreatedAt        time.Time  `json:"created_at"`
}

var disputeSorts = listing.Sorts{
	"created":  "d.created_at, d.id",
	"-created": "d.created_at DESC, d.id DESC",
}

// adminDisputes lists disputes, oldest open first by default.
func (m *Module) adminDisputes(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	q, err := listing.Parse(r, disputeSorts, "created")
	if err != nil {
		return err
	}
	status, err := validator.QueryEnum(r, "status", "ALL_OPEN", DisputeOpen, DisputeUnderReview, DisputeResolved, DisputeWithdrawn)
	if err != nil {
		return err
	}
	var where listing.Where
	switch status {
	case "":
	case "ALL_OPEN":
		where.Add("d.status IN ('OPEN', 'UNDER_REVIEW')")
	default:
		where.Add("d.status = ?", status)
	}
	db := m.deps.Tx.Conn(ctx)
	var total int
	if err := db.QueryRow(ctx, `SELECT count(*) FROM booking_disputes d`+where.SQL(), where.Args...).Scan(&total); err != nil {
		return err
	}
	rows, err := db.Query(ctx, `SELECT d.id, d.ticket_id, t.reference, d.booking_id, d.reason, d.requested_outcome, d.status,
			d.lawyer_response IS NOT NULL, d.outcome, d.refund_amount, t.assigned_to, d.created_at
		FROM booking_disputes d JOIN support_tickets t ON t.id = d.ticket_id`+where.SQL()+` ORDER BY `+q.OrderBy+where.Limit(q), where.Args...)
	if err != nil {
		return err
	}
	items, err := pgx.CollectRows(rows, pgx.RowToStructByPos[DisputeListItem])
	if err != nil {
		return err
	}
	response.OK(w, listing.NewPage(q, items, total), "")
	return nil
}

// adminStartReview marks a dispute under review, assigns its ticket to the
// reviewer if nobody has it, and moves the ticket in progress.
func (m *Module) adminStartReview(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	p, err := authz.MustPrincipal(ctx)
	if err != nil {
		return err
	}
	id, err := validator.PathUUID(r, "disputeID")
	if err != nil {
		return err
	}
	var ticketID uuid.UUID
	err = m.deps.Tx.WithTx(ctx, func(ctx context.Context) error {
		d, err := m.disputeWhere(ctx, "id = $1", id, true)
		if err != nil {
			return err
		}
		if d == nil {
			return response.NotFound()
		}
		ticketID = d.TicketID
		if d.Status != DisputeOpen {
			return response.Conflict(CodeDisputeClosed, "Only an open dispute can be taken for review.")
		}
		if _, err := m.deps.Tx.Conn(ctx).Exec(ctx, `UPDATE booking_disputes SET status = 'UNDER_REVIEW' WHERE id = $1`, id); err != nil {
			return err
		}
		by := staffOf(p)
		if err := m.record(ctx, event{ticket: d.TicketID, by: by, action: "DISPUTE_REVIEW_STARTED", from: DisputeOpen,
			to: DisputeUnderReview, extra: map[string]any{"dispute_id": id}}); err != nil {
			return err
		}
		t, err := m.loadTicket(ctx, d.TicketID, true)
		if err != nil {
			return err
		}
		if t.AssignedTo == nil {
			if err := m.assign(ctx, t, by, &p.UserID); err != nil {
				return err
			}
		}
		if t.Status == StatusOpen {
			return m.setStatus(ctx, t, by, StatusInProgress)
		}
		return nil
	})
	if err != nil {
		return err
	}
	return m.respondTicket(ctx, w, ticketID, "Review started.")
}

type resolveRequest struct {
	Outcome      string `json:"outcome" validate:"required,oneof=REFUND_FULL REFUND_PARTIAL NO_REFUND"`
	RefundAmount int64  `json:"refund_amount" validate:"min=0"`
	Resolution   string `json:"resolution" validate:"required,min=10,max=2000"`
}

// adminResolve decides a dispute. Refunds need refund.create, and above
// DisputeRefundThreshold refund.create.unlimited. The resolution is shown to
// the client (as a reply on the ticket) and to the lawyer.
func (m *Module) adminResolve(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	p, err := authz.MustPrincipal(ctx)
	if err != nil {
		return err
	}
	id, err := validator.PathUUID(r, "disputeID")
	if err != nil {
		return err
	}
	var in resolveRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	resolution := strings.TrimSpace(in.Resolution)
	if len(resolution) < 10 {
		return response.Validation([]response.FieldError{{Field: "resolution", Code: "min", Message: "must be at least 10 characters"}})
	}
	var ticketID uuid.UUID
	err = m.deps.Tx.WithTx(ctx, func(ctx context.Context) error {
		d, err := m.disputeWhere(ctx, "id = $1", id, true)
		if err != nil {
			return err
		}
		if d == nil {
			return response.NotFound()
		}
		ticketID = d.TicketID
		if !d.open() {
			return response.Conflict(CodeDisputeClosed, "This dispute has already been closed.")
		}
		target, err := m.o.Bookings.DisputeTarget(ctx, d.BookingID)
		if err != nil {
			return err
		}
		amount, err := refundFor(in, target.Total)
		if err != nil {
			return err
		}
		if amount > 0 {
			if !p.Can("refund.create") || (amount > DisputeRefundThreshold && !p.Can("refund.create.unlimited")) {
				return response.Forbidden()
			}
		}
		t, err := m.loadTicket(ctx, d.TicketID, true)
		if err != nil {
			return err
		}
		if amount > 0 {
			if err := m.o.Bookings.RefundForDispute(ctx, d.BookingID, amount, p.UserID, p.RoleNames(),
				"Refund decided on dispute "+t.Reference); err != nil {
				return err
			}
		}
		if _, err := m.deps.Tx.Conn(ctx).Exec(ctx, `UPDATE booking_disputes SET status = 'RESOLVED', outcome = $2, refund_amount = $3,
			resolution = $4, decided_by = $5, decided_at = now() WHERE id = $1`, id, in.Outcome, amount, resolution, p.UserID); err != nil {
			return err
		}
		by := staffOf(p)
		if err := m.post(ctx, t, by, "Decision on your dispute: "+resolution, false, nil); err != nil {
			return err
		}
		if err := m.record(ctx, event{ticket: t.ID, by: by, action: "DISPUTE_RESOLVED", from: d.Status, to: in.Outcome,
			extra: map[string]any{"dispute_id": id, "booking_id": d.BookingID, "refund_amount": amount}}); err != nil {
			return err
		}
		if t.Status != StatusClosed {
			if err := m.setStatus(ctx, t, by, StatusResolved); err != nil {
				return err
			}
		}
		bookingID := d.BookingID
		if err := m.deps.Notify.Notify(ctx, notify.Event{UserID: d.RaisedBy, Type: notify.DisputeUpdate, BookingID: &bookingID}); err != nil {
			return err
		}
		return m.notifyLawyer(ctx, target)
	})
	if err != nil {
		return err
	}
	return m.respondTicket(ctx, w, ticketID, "Dispute resolved.")
}

// refundFor is the refund a decision orders, in paise.
func refundFor(in resolveRequest, total int64) (int64, error) {
	switch in.Outcome {
	case OutcomeRefundFull:
		return total, nil
	case OutcomeRefundPartial:
		if in.RefundAmount <= 0 || in.RefundAmount >= total {
			return 0, response.Validation([]response.FieldError{{Field: "refund_amount", Code: "range",
				Message: "a partial refund must be more than zero and less than the booking total"}})
		}
		return in.RefundAmount, nil
	default:
		return 0, nil
	}
}
