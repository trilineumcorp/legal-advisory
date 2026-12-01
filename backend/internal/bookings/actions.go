package bookings

import (
	"context"
	"net/http"
	"strconv"
	"strings"
	"time"

	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/database"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

const (
	maxReschedules   = 2
	rescheduleCutoff = 2 * time.Hour    // no new reschedule request closer than this to the start
	startEarly       = 10 * time.Minute // a lawyer may start this early
	acceptWindow     = 24 * time.Hour   // a paid booking must be accepted within this…
	acceptLead       = 30 * time.Minute // …and at least this long before the start
	proposalTTL      = 24 * time.Hour   // an unanswered reschedule request lapses after this…
	proposalLead     = time.Hour        // …or this long before the current start
)

// ---------------------------------------------------------------------------
// Who is acting
// ---------------------------------------------------------------------------

// viewer is the authenticated party.
type viewer struct {
	p         *authz.Principal
	party     Party
	profileID uuid.UUID // lawyer profile when party is LAWYER
}

func (m *Module) viewerOf(ctx context.Context) (*viewer, error) {
	p, err := authz.MustPrincipal(ctx)
	if err != nil {
		return nil, err
	}
	switch {
	case p.HasRole(authz.RoleClient):
		return &viewer{p: p, party: PartyClient}, nil
	case p.HasRole(authz.RoleLawyer):
		id, err := m.lawyers.ProfileIDForUser(ctx, p.UserID)
		if err != nil {
			return nil, err
		}
		if id == nil {
			return nil, response.Forbidden()
		}
		return &viewer{p: p, party: PartyLawyer, profileID: *id}, nil
	}
	return nil, response.Forbidden()
}

// owns reports whether the viewer is a party to the booking. Bookings of
// other people are reported as not found (no enumeration).
func (v *viewer) owns(b *record) bool {
	if v.party == PartyClient {
		return b.ClientID == v.p.UserID
	}
	return b.LawyerID == v.profileID
}

func (v *viewer) actor() actor {
	id := v.p.UserID
	return actor{Type: string(v.party), UserID: &id, Roles: v.p.RoleNames()}
}

// actor is who caused a transition (history and audit).
type actor struct {
	Type   string // CLIENT, LAWYER, ADMIN or SYSTEM
	UserID *uuid.UUID
	Roles  []string
}

var systemActor = actor{Type: "SYSTEM"}

// ---------------------------------------------------------------------------
// Transitions
// ---------------------------------------------------------------------------

// change is one status transition plus the columns that change with it.
type change struct {
	to     string
	sets   []string // "column = ?" with ? replaced in order by args
	args   []any
	reason *string
	meta   map[string]any
}

func (c *change) set(column string, v any) *change {
	c.sets = append(c.sets, column)
	c.args = append(c.args, v)
	return c
}

// apply performs a transition on a locked booking: the state machine is
// checked here and again by the database trigger, the row is updated only if
// its status is still the one read, and history and audit are written in the
// same transaction.
func (m *Module) apply(ctx context.Context, b *record, a actor, c *change) error {
	if !Allowed(b.Status, c.to) {
		return errTransition(b.Status, c.to)
	}
	args := []any{b.ID, b.Status, c.to}
	set := []string{"status = $3", "version = version + 1"}
	for i, col := range c.sets {
		args = append(args, c.args[i])
		set = append(set, col+" = $"+strconv.Itoa(len(args)))
	}
	db := m.deps.Tx.Conn(ctx)
	tag, err := db.Exec(ctx, `UPDATE bookings SET `+strings.Join(set, ", ")+` WHERE id = $1 AND status = $2`, args...)
	if err != nil {
		return err
	}
	if tag.RowsAffected() != 1 {
		return errTransition(b.Status, c.to)
	}
	meta := c.meta
	if meta == nil {
		meta = map[string]any{}
	}
	// Several transitions can happen in one transaction (cancel, then
	// refund): clock_timestamp() and time-ordered IDs keep them in order.
	historyID, err := uuid.NewV7()
	if err != nil {
		return err
	}
	if _, err := db.Exec(ctx, `INSERT INTO booking_status_history (id, booking_id, from_status, to_status, actor_type, actor_id, reason, metadata, created_at)
		VALUES ($1, $2, $3, $4, $5, $6, $7, $8, clock_timestamp())`, historyID, b.ID, b.Status, c.to, a.Type, a.UserID, c.reason, meta); err != nil {
		return err
	}
	changes := map[string]any{"from": b.Status, "to": c.to}
	for k, v := range meta {
		changes[k] = v
	}
	if err := m.audit.Record(ctx, auditlog.Entry{Action: "booking." + strings.ToLower(c.to), ActorID: a.UserID, ActorRoles: a.Roles,
		ResourceType: "booking", ResourceID: auditlog.ID(b.ID), Reason: deref(c.reason), Changes: changes}); err != nil {
		return err
	}
	from := b.Status
	b.Status = c.to
	return m.announce(ctx, b, from, a)
}

func deref(s *string) string {
	if s == nil {
		return ""
	}
	return *s
}

// clearProposal resets the reschedule columns (required whenever a booking
// leaves RESCHEDULE_REQUESTED).
func (c *change) clearProposal() *change {
	return c.set("reschedule_period", nil).set("reschedule_requested_by", nil).set("reschedule_requested_at", nil).
		set("reschedule_reason", nil).set("status_before_reschedule", nil)
}

// refund moves a cancelled, rejected or no-show booking to REFUND_PENDING.
func (m *Module) refund(ctx context.Context, b *record, amount int64, why string) error {
	if amount <= 0 {
		return nil
	}
	reason := why
	return m.apply(ctx, b, systemActor, (&change{to: StatusRefundPending, reason: &reason,
		meta: map[string]any{"refund_amount": amount}}).set("refund_amount", amount))
}

// ---------------------------------------------------------------------------
// HTTP plumbing for actions
// ---------------------------------------------------------------------------

type actOptions struct {
	lockCalendar bool // take the lawyer's calendar lock first (time changes)
	lawyerOnly   bool
}

// act runs fn on a locked booking the caller is a party to, then returns the
// fresh booking. Lock order is always: calendar lock (if any), then the row.
func (m *Module) act(w http.ResponseWriter, r *http.Request, opts actOptions, fn func(ctx context.Context, v *viewer, b *record) (string, error)) error {
	id, err := validator.PathUUID(r, "bookingID")
	if err != nil {
		return err
	}
	v, err := m.viewerOf(r.Context())
	if err != nil {
		return err
	}
	var msg string
	var out *record
	err = m.deps.Tx.WithTx(r.Context(), func(ctx context.Context) error {
		if opts.lockCalendar {
			pre, err := m.load(ctx, id, false)
			if err != nil {
				return err
			}
			if pre == nil || !v.owns(pre) {
				return response.NotFound()
			}
			if err := database.LockLawyerCalendar(ctx, m.deps.Tx.Conn(ctx), pre.LawyerID); err != nil {
				return err
			}
		}
		b, err := m.load(ctx, id, true)
		if err != nil {
			return err
		}
		if b == nil || !v.owns(b) {
			return response.NotFound()
		}
		if opts.lawyerOnly && v.party != PartyLawyer {
			return response.NewError(http.StatusForbidden, response.CodeForbidden, "Only the lawyer can do this.")
		}
		if msg, err = fn(ctx, v, b); err != nil {
			return err
		}
		out, err = m.load(ctx, id, false)
		return err
	})
	if database.IsSQLState(err, database.SQLStateExclusionViolation) {
		return errSlotUnavailable()
	}
	if err != nil {
		return err
	}
	view, err := m.render(r.Context(), v.party, out)
	if err != nil {
		return err
	}
	response.OK(w, view, msg)
	return nil
}

type reasonRequest struct {
	Reason *string `json:"reason" validate:"omitempty,min=5,max=1000"`
}

// optionalBody decodes a JSON body if one was sent.
func (m *Module) optionalBody(w http.ResponseWriter, r *http.Request, dst any) error {
	if r.ContentLength == 0 {
		return nil
	}
	return m.v.DecodeAndValidate(w, r, dst)
}

func trimmed(s *string) *string {
	if s == nil {
		return nil
	}
	t := strings.TrimSpace(*s)
	if t == "" {
		return nil
	}
	return &t
}

// ---------------------------------------------------------------------------
// Cancel
// ---------------------------------------------------------------------------

func (m *Module) cancel(w http.ResponseWriter, r *http.Request) error {
	var in reasonRequest
	if err := m.optionalBody(w, r, &in); err != nil {
		return err
	}
	reason := trimmed(in.Reason)
	return m.act(w, r, actOptions{}, func(ctx context.Context, v *viewer, b *record) (string, error) {
		if !holdsTime(b.Status) || b.Status == StatusInProgress {
			return "", errTransition(b.Status, StatusCancelled)
		}
		now := m.now()
		if !now.Before(b.Start) {
			return "", errTimeWindow("A booking cannot be cancelled once its start time has passed.")
		}
		if v.party == PartyLawyer && reason == nil {
			return "", response.Validation([]response.FieldError{{Field: "reason", Code: "required", Message: "is required when a lawyer cancels"}})
		}
		var refund int64
		if paid(b.Status) {
			refund = b.Price.Total // a lawyer cancellation refunds everything
			if v.party == PartyClient {
				var err error
				if refund, err = RefundFor(b.Price.Total, b.Policy, b.Start.Sub(now)); err != nil {
					return "", err
				}
			}
		}
		c := (&change{to: StatusCancelled, reason: reason, meta: map[string]any{"refund_amount": refund}}).
			set("cancelled_at", now).set("cancelled_by_role", string(v.party)).set("cancellation_reason", reason)
		if b.Status == StatusRescheduleRequested {
			c.clearProposal()
		}
		if err := m.apply(ctx, b, v.actor(), c); err != nil {
			return "", err
		}
		if err := m.refund(ctx, b, refund, "refund for cancellation"); err != nil {
			return "", err
		}
		if refund > 0 {
			return "Booking cancelled. A refund of " + rupees(refund) + " is on its way.", nil
		}
		return "Booking cancelled.", nil
	})
}

func rupees(paise int64) string {
	return "₹" + strconv.FormatInt(paise/100, 10) + "." + strconv.FormatInt(100+paise%100, 10)[1:]
}

// ---------------------------------------------------------------------------
// Lawyer decisions
// ---------------------------------------------------------------------------

func (m *Module) accept(w http.ResponseWriter, r *http.Request) error {
	return m.act(w, r, actOptions{lawyerOnly: true}, func(ctx context.Context, v *viewer, b *record) (string, error) {
		if b.Status != StatusConfirmed {
			return "", errTransition(b.Status, StatusAccepted)
		}
		if !m.now().Before(b.Start) {
			return "", errTimeWindow("This booking's start time has passed.")
		}
		return "Booking accepted.", m.apply(ctx, b, v.actor(), (&change{to: StatusAccepted}).set("accepted_at", m.now()))
	})
}

func (m *Module) reject(w http.ResponseWriter, r *http.Request) error {
	var in reasonRequest
	if err := m.optionalBody(w, r, &in); err != nil {
		return err
	}
	reason := trimmed(in.Reason)
	if reason == nil {
		return response.Validation([]response.FieldError{{Field: "reason", Code: "required", Message: "is required"}})
	}
	return m.act(w, r, actOptions{lawyerOnly: true}, func(ctx context.Context, v *viewer, b *record) (string, error) {
		wasPaid := paid(b.Status)
		if b.Status != StatusPending && b.Status != StatusPaymentPending && b.Status != StatusConfirmed {
			return "", errTransition(b.Status, StatusRejected)
		}
		if err := m.apply(ctx, b, v.actor(), (&change{to: StatusRejected, reason: reason}).
			set("rejected_at", m.now()).set("rejection_reason", reason)); err != nil {
			return "", err
		}
		if wasPaid {
			return "Booking rejected. The client will be refunded in full.", m.refund(ctx, b, b.Price.Total, "rejected by the lawyer")
		}
		return "Booking rejected.", nil
	})
}

func (m *Module) start(w http.ResponseWriter, r *http.Request) error {
	return m.act(w, r, actOptions{lawyerOnly: true}, func(ctx context.Context, v *viewer, b *record) (string, error) {
		return "Consultation started.", m.applyStart(ctx, b, v.actor())
	})
}

func (m *Module) complete(w http.ResponseWriter, r *http.Request) error {
	return m.act(w, r, actOptions{lawyerOnly: true}, func(ctx context.Context, v *viewer, b *record) (string, error) {
		return "Consultation completed.", m.applyComplete(ctx, b, v.actor())
	})
}

// applyStart is the one place a consultation starts (ACCEPTED -> IN_PROGRESS).
func (m *Module) applyStart(ctx context.Context, b *record, a actor) error {
	if b.Status != StatusAccepted {
		return errTransition(b.Status, StatusInProgress)
	}
	now := m.now()
	if now.Before(b.Start.Add(-startEarly)) || !now.Before(b.End) {
		return errTimeWindow("A consultation can start from 10 minutes before its time until its end.")
	}
	return m.apply(ctx, b, a, (&change{to: StatusInProgress}).set("started_at", now))
}

// applyComplete is the one place a consultation completes (IN_PROGRESS -> COMPLETED).
func (m *Module) applyComplete(ctx context.Context, b *record, a actor) error {
	if b.Status != StatusInProgress {
		return errTransition(b.Status, StatusCompleted)
	}
	return m.apply(ctx, b, a, (&change{to: StatusCompleted}).set("completed_at", m.now()))
}

// ---------------------------------------------------------------------------
// Reschedule
// ---------------------------------------------------------------------------

// rescheduleRequest either proposes a new time (start_at) or answers an
// open proposal (response: accept or decline by the other party, withdraw
// by the party who asked).
type rescheduleRequest struct {
	StartAt  *time.Time `json:"start_at"`
	Reason   *string    `json:"reason" validate:"omitempty,max=500"`
	Response *string    `json:"response" validate:"omitempty,oneof=accept decline withdraw"`
}

func (m *Module) reschedule(w http.ResponseWriter, r *http.Request) error {
	var in rescheduleRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	if (in.StartAt == nil) == (in.Response == nil) {
		return response.Validation([]response.FieldError{{Field: "start_at", Code: "required",
			Message: "send start_at to propose a new time, or response to answer a proposal"}})
	}
	return m.act(w, r, actOptions{lockCalendar: true}, func(ctx context.Context, v *viewer, b *record) (string, error) {
		if in.StartAt != nil {
			return m.propose(ctx, v, b, in.StartAt.UTC(), trimmed(in.Reason))
		}
		return m.respond(ctx, v, b, *in.Response)
	})
}

func (m *Module) propose(ctx context.Context, v *viewer, b *record, start time.Time, reason *string) (string, error) {
	if b.Status != StatusConfirmed && b.Status != StatusAccepted {
		return "", errTransition(b.Status, StatusRescheduleRequested)
	}
	now := m.now()
	if b.RescheduleCount >= maxReschedules {
		return "", response.Conflict(CodeRescheduleLimit, "This booking has already been rescheduled the maximum number of times.")
	}
	if err := m.requireApprovedLawyer(ctx, b.LawyerID); err != nil {
		return "", err
	}
	if b.Start.Sub(now) <= rescheduleCutoff {
		return "", errTimeWindow("A booking can be rescheduled until 2 hours before it starts.")
	}
	duration := b.End.Sub(b.Start)
	if !start.After(now) || start.Equal(b.Start) {
		return "", response.Validation([]response.FieldError{{Field: "start_at", Code: "range", Message: "must be a different, future time"}})
	}
	decision, err := m.slots.CheckSlot(ctx, b.LawyerID, start, duration, b.ID)
	if err != nil {
		return "", err
	}
	if !decision.Bookable {
		return "", errSlotUnavailable()
	}
	end := start.Add(duration)
	c := (&change{to: StatusRescheduleRequested, reason: reason, meta: map[string]any{"proposed_start": start}}).
		set("reschedule_period", periodLiteral(start, end)).set("reschedule_requested_by", string(v.party)).
		set("reschedule_requested_at", now).set("reschedule_reason", reason).set("status_before_reschedule", b.Status)
	return "New time proposed. The booking keeps its current time until the other party accepts.", m.apply(ctx, b, v.actor(), c)
}

func (m *Module) respond(ctx context.Context, v *viewer, b *record, answer string) (string, error) {
	if b.Status != StatusRescheduleRequested || b.ProposedBy == nil || b.StatusBefore == nil {
		return "", errTransition(b.Status, "answer a reschedule request")
	}
	mine := *b.ProposedBy == string(v.party)
	switch {
	case answer == "withdraw" && !mine, answer != "withdraw" && mine:
		return "", response.NewError(http.StatusForbidden, response.CodeForbidden,
			"Only the other party can accept or decline; the party who asked can withdraw.")
	case answer == "accept":
		if err := m.requireApprovedLawyer(ctx, b.LawyerID); err != nil {
			return "", err
		}
		start, end := b.ProposedStart.UTC(), b.ProposedEnd.UTC()
		decision, err := m.slots.CheckSlot(ctx, b.LawyerID, start, end.Sub(start), b.ID)
		if err != nil {
			return "", err
		}
		if !decision.Bookable {
			return "", errSlotUnavailable()
		}
		c := (&change{to: StatusAccepted, meta: map[string]any{"from_start": b.Start.UTC(), "to_start": start}}).
			set("scheduled_period", periodLiteral(start, end)).set("blocking_period", periodLiteral(start, end.Add(decision.Buffer))).
			set("reschedule_count", b.RescheduleCount+1).set("accepted_at", coalesceTime(b.AcceptedAt, m.now())).clearProposal()
		return "Rescheduled.", m.apply(ctx, b, v.actor(), c)
	default: // decline or withdraw: back to where it was
		reason := "reschedule " + answer + "d"
		if answer == "withdraw" {
			reason = "reschedule withdrawn"
		}
		return "The booking keeps its original time.", m.apply(ctx, b, v.actor(), (&change{to: *b.StatusBefore, reason: &reason}).clearProposal())
	}
}

func coalesceTime(t *time.Time, def time.Time) time.Time {
	if t != nil {
		return *t
	}
	return def
}

// periodLiteral renders a [start, end) tstzrange literal for a bound parameter.
func periodLiteral(start, end time.Time) string {
	return "[" + start.UTC().Format(time.RFC3339Nano) + "," + end.UTC().Format(time.RFC3339Nano) + ")"
}

// ---------------------------------------------------------------------------
// Errors
// ---------------------------------------------------------------------------

func errTransition(from, to string) *response.Error {
	e := response.Conflict(CodeInvalidTransition, "This booking is "+from+"; that action is not possible now.")
	e.Details = map[string]any{"status": from, "requested": to}
	return e
}

func errTimeWindow(msg string) *response.Error {
	return response.Conflict(CodeTimeWindow, msg)
}
