// Package support is the support module: support tickets opened by clients
// and lawyers, their message threads with attachments, the staff queue
// (assignment, status, priority, replies and internal notes), and booking
// disputes.
//
// Owned tables: support_tickets, support_ticket_messages,
// support_ticket_attachments, support_ticket_events, booking_disputes.
//
// Every action writes an audit entry and a row in the ticket's append-only
// timeline (support_ticket_events); internal events are shown to staff only.
// docs/SUPPORT.md describes the workflow.
package support

import (
	"context"
	"net/http"
	"strings"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/internal/auth"
	"github.com/trilineum/legaladvisory/backend/internal/bookings"
	"github.com/trilineum/legaladvisory/backend/internal/documents"
	"github.com/trilineum/legaladvisory/backend/internal/module"
	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/middleware"
	"github.com/trilineum/legaladvisory/backend/pkg/notify"
	"github.com/trilineum/legaladvisory/backend/pkg/ratelimit"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/storage"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// Name is the module's stable identifier.
const Name = "support"

// Ticket statuses.
const (
	StatusOpen       = "OPEN"
	StatusInProgress = "IN_PROGRESS"
	StatusWaiting    = "WAITING_FOR_USER"
	StatusResolved   = "RESOLVED"
	StatusClosed     = "CLOSED"
)

var (
	// Categories of a ticket.
	Categories = []string{"BOOKING", "PAYMENT", "REFUND", "LAWYER", "TECHNICAL", "OTHER"}
	// Statuses of a ticket.
	Statuses = []string{StatusOpen, StatusInProgress, StatusWaiting, StatusResolved, StatusClosed}
	// Priorities of a ticket.
	Priorities   = []string{"LOW", "NORMAL", "HIGH", "URGENT"}
	openStatuses = []string{StatusOpen, StatusInProgress, StatusWaiting}
)

// slaFor is how soon a ticket of each priority should get its first reply.
var slaFor = map[string]time.Duration{
	"URGENT": 2 * time.Hour,
	"HIGH":   8 * time.Hour,
	"NORMAL": 24 * time.Hour,
	"LOW":    72 * time.Hour,
}

const (
	// autoCloseAfter closes a resolved ticket nobody has written to since.
	autoCloseAfter = 7 * 24 * time.Hour
	// maxFilesPerMessage caps the files attached to one message.
	maxFilesPerMessage = 5
	// DisputeRefundThreshold is the largest dispute refund (paise, ₹10,000)
	// that refund.create allows; larger ones need refund.create.unlimited.
	DisputeRefundThreshold int64 = 1_000_000
)

// Error codes owned by the support module.
const (
	CodeTicketClosed     = "TICKET_CLOSED"
	CodeDisputeExists    = "DISPUTE_EXISTS"
	CodeNotDisputable    = "BOOKING_NOT_DISPUTABLE"
	CodeDisputeClosed    = "DISPUTE_CLOSED"
	CodeAlreadyResponded = "DISPUTE_ALREADY_ANSWERED"
	CodeAttachment       = "ATTACHMENT_INVALID"
)

// Codes lists the module's error codes.
var Codes = []string{CodeTicketClosed, CodeDisputeExists, CodeNotDisputable, CodeDisputeClosed, CodeAlreadyResponded, CodeAttachment}

// Collaborators (consumer-defined interfaces).

// People names users (users module).
type People interface {
	DisplayNames(ctx context.Context, ids []uuid.UUID) (map[uuid.UUID]string, error)
}

// Bookings provides what disputes and booking-linked tickets need.
type Bookings interface {
	FactsFor(ctx context.Context, ids []uuid.UUID) (map[uuid.UUID]*bookings.Facts, error)
	DisputeTarget(ctx context.Context, id uuid.UUID) (*bookings.DisputeTarget, error)
	RefundForDispute(ctx context.Context, id uuid.UUID, amount int64, staffID uuid.UUID, roles []string, note string) error
}

// Lawyers maps lawyer accounts and profiles (lawyers module).
type Lawyers interface {
	ProfileIDForUser(ctx context.Context, userID uuid.UUID) (*uuid.UUID, error)
	UserIDsForProfiles(ctx context.Context, profileIDs []uuid.UUID) (map[uuid.UUID]uuid.UUID, error)
	DisplayNames(ctx context.Context, profileIDs []uuid.UUID) (map[uuid.UUID]string, error)
}

// Files stores ticket attachments (documents module).
type Files interface {
	StartUpload(ctx context.Context, in documents.UploadRequest) (*documents.Upload, error)
	CompleteTicketUpload(ctx context.Context, id, ownerID, ticketID uuid.UUID) (*documents.Document, error)
	TicketDownloadURL(ctx context.Context, id, ticketID uuid.UUID, actor documents.Actor, reason string) (storage.PresignedRequest, error)
	Documents(ctx context.Context, ids []uuid.UUID) (map[uuid.UUID]*documents.Document, error)
}

// Agents lists the staff tickets can be assigned to (auth module).
type Agents interface {
	SupportAgents(ctx context.Context) ([]auth.SupportAgent, error)
	IsSupportAgent(ctx context.Context, id uuid.UUID) (bool, error)
}

// Options are the module's collaborators.
type Options struct {
	People   People
	Bookings Bookings
	Lawyers  Lawyers
	Files    Files
	Agents   Agents
}

// Module is the support module.
type Module struct {
	deps  module.Deps
	v     *validator.Validator
	audit auditlog.Recorder
	o     Options
	now   func() time.Time
}

var (
	_ module.Module     = (*Module)(nil)
	_ module.Background = (*Module)(nil)
)

// New constructs the module.
func New(deps module.Deps, o Options) *Module {
	rec := deps.Audit
	if rec == nil {
		rec = auditlog.Discard{}
	}
	return &Module{deps: deps, v: deps.Validator, audit: rec, o: o, now: time.Now}
}

// Name implements module.Module.
func (m *Module) Name() string { return Name }

// SetNow replaces the clock (tests).
func (m *Module) SetNow(now func() time.Time) { m.now = now }

var (
	limitCreatePerUser = ratelimit.Limit{Rate: 10, Burst: 10, Period: time.Hour}
	limitWritePerUser  = ratelimit.Limit{Rate: 60, Burst: 30, Period: time.Hour}
)

func (m *Module) limit(scope string, l ratelimit.Limit) func(http.Handler) http.Handler {
	if m.deps.Limiter == nil {
		return func(next http.Handler) http.Handler { return next }
	}
	return middleware.RateLimit(m.deps.Limiter, middleware.ByUser(scope, l), middleware.RateLimitOptions{FailOpen: false})
}

// RegisterRoutes implements module.Module.
func (m *Module) RegisterRoutes(r chi.Router) {
	if m.deps.Authenticate == nil {
		return
	}
	w := response.Wrap
	r.Group(func(r chi.Router) {
		r.Use(m.deps.Authenticate)

		// Clients and lawyers: their own tickets.
		r.Group(func(r chi.Router) {
			r.Use(authz.RequireRoles(authz.RoleClient, authz.RoleLawyer))
			r.Get("/support/tickets", w(m.userList))
			r.With(m.limit("support-create", limitCreatePerUser)).Post("/support/tickets", w(m.userCreate))
			r.Get("/support/tickets/{ticketID}", w(m.userGet))
			r.With(m.limit("support-write", limitWritePerUser)).Post("/support/tickets/{ticketID}/messages", w(m.userReply))
			r.Post("/support/tickets/{ticketID}/close", w(m.userClose))
			r.With(m.limit("support-write", limitWritePerUser)).Post("/support/tickets/{ticketID}/attachments/upload-url", w(m.userUploadURL))
			r.Post("/support/tickets/{ticketID}/attachments/{documentID}/complete", w(m.userCompleteUpload))
			r.Get("/support/tickets/{ticketID}/attachments/{documentID}/download-url", w(m.userDownloadURL))

			r.Get("/bookings/{bookingID}/dispute", w(m.partyDispute))
		})
		r.Group(func(r chi.Router) {
			r.Use(authz.RequireRoles(authz.RoleClient))
			r.With(m.limit("support-create", limitCreatePerUser)).Post("/bookings/{bookingID}/dispute", w(m.openDispute))
			r.Post("/bookings/{bookingID}/dispute/withdraw", w(m.withdrawDispute))
		})
		r.Group(func(r chi.Router) {
			r.Use(authz.RequireRoles(authz.RoleLawyer))
			r.Post("/bookings/{bookingID}/dispute/response", w(m.lawyerRespond))
		})

		// Staff.
		r.Group(func(r chi.Router) {
			r.Use(authz.RequirePermission("support.read"))
			r.Get("/admin/support/tickets", w(m.adminList))
			r.Get("/admin/support/tickets/{ticketID}", w(m.adminGet))
			r.Get("/admin/support/agents", w(m.adminAgents))
			r.Get("/admin/support/tickets/{ticketID}/attachments/{documentID}/download-url", w(m.adminDownloadURL))
			r.Get("/admin/disputes", w(m.adminDisputes))
		})
		r.Group(func(r chi.Router) {
			r.Use(authz.RequirePermission("support.manage"))
			r.Post("/admin/support/tickets/{ticketID}/status", w(m.adminSetStatus))
			r.Post("/admin/support/tickets/{ticketID}/messages", w(m.adminReply))
			r.Post("/admin/support/tickets/{ticketID}/assign", w(m.adminAssign))
			r.Post("/admin/support/tickets/{ticketID}/priority", w(m.adminPriority))
			r.Post("/admin/support/tickets/{ticketID}/attachments/upload-url", w(m.adminUploadURL))
			r.Post("/admin/support/tickets/{ticketID}/attachments/{documentID}/complete", w(m.adminCompleteUpload))
			r.Post("/admin/disputes/{disputeID}/review", w(m.adminStartReview))
		})
		r.Group(func(r chi.Router) {
			// Deciding a dispute; refunds also need refund.create (and
			// refund.create.unlimited above the threshold), checked in the handler.
			r.Use(authz.RequirePermission("booking.manage"))
			r.Post("/admin/disputes/{disputeID}/resolve", w(m.adminResolve))
		})
	})
}

// RunBackground closes resolved tickets nobody has written to for a week.
func (m *Module) RunBackground(ctx context.Context) {
	tick := time.NewTicker(time.Hour)
	defer tick.Stop()
	for {
		if _, err := m.CloseStale(ctx); err != nil && ctx.Err() == nil && m.deps.Logger != nil {
			m.deps.Logger.ErrorContext(ctx, "support: closing stale tickets failed", "error", err.Error())
		}
		select {
		case <-ctx.Done():
			return
		case <-tick.C:
		}
	}
}

// ---------------------------------------------------------------------------
// The timeline, audit and notifications
// ---------------------------------------------------------------------------

// Actor types in the timeline.
const (
	actorRequester = "REQUESTER"
	actorLawyer    = "LAWYER"
	actorStaff     = "STAFF"
	actorSystem    = "SYSTEM"
)

// who is the person (or the system) doing something.
type who struct {
	kind  string // actor* constant
	id    *uuid.UUID
	roles []string
}

func staffOf(p *authz.Principal) who {
	id := p.UserID
	return who{kind: actorStaff, id: &id, roles: p.RoleNames()}
}

func requesterOf(p *authz.Principal) who {
	id := p.UserID
	return who{kind: actorRequester, id: &id, roles: p.RoleNames()}
}

var system = who{kind: actorSystem}

// event is one entry of a ticket's timeline.
type event struct {
	ticket   uuid.UUID
	by       who
	action   string // CREATED, REPLIED, ... (support_ticket_events.action)
	from, to string
	internal bool           // shown to staff only
	extra    map[string]any // more audit detail (never text people wrote)
}

// record writes one timeline event and its audit entry. Text people wrote is
// never put in either: the conversation is the record of what was said.
func (m *Module) record(ctx context.Context, e event) error {
	id, err := uuid.NewV7()
	if err != nil {
		return err
	}
	var fromV, toV *string
	if e.from != "" {
		fromV = &e.from
	}
	if e.to != "" {
		toV = &e.to
	}
	if _, err := m.deps.Tx.Conn(ctx).Exec(ctx, `INSERT INTO support_ticket_events
		(id, ticket_id, actor_type, actor_id, action, from_value, to_value, internal) VALUES ($1, $2, $3, $4, $5, $6, $7, $8)`,
		id, e.ticket, e.by.kind, e.by.id, e.action, fromV, toV, e.internal); err != nil {
		return err
	}
	changes := map[string]any{"internal": e.internal}
	if e.from != "" {
		changes["from"] = e.from
	}
	if e.to != "" {
		changes["to"] = e.to
	}
	for k, v := range e.extra {
		changes[k] = v
	}
	return m.audit.Record(ctx, auditlog.Entry{Action: "support.ticket." + strings.ToLower(e.action), ActorID: e.by.id,
		ActorRoles: e.by.roles, ResourceType: "support_ticket", ResourceID: auditlog.ID(e.ticket), Changes: changes})
}

// touch records activity on a ticket (for auto-closing and sorting).
func (m *Module) touch(ctx context.Context, ticketID uuid.UUID) error {
	_, err := m.deps.Tx.Conn(ctx).Exec(ctx, `UPDATE support_tickets SET last_activity_at = now() WHERE id = $1`, ticketID)
	return err
}

func (m *Module) notifyRequester(ctx context.Context, t *ticketRow) error {
	id := t.ID
	return m.deps.Notify.Notify(ctx, notify.Event{UserID: t.RequesterID, Type: notify.SupportUpdate, TicketID: &id})
}
