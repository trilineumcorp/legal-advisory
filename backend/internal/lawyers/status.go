package lawyers

import (
	"context"
	"errors"
	"net/http"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/notify"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// Status history. Every change of a lawyer's verification status writes one
// lawyer_status_events row (who, when, from, to, why) and one audit entry, in
// the transaction of the change. The table is append-only.

// Status event actions (lawyer_status_events.action).
const (
	EventSubmitted     = "SUBMITTED"
	EventReviewStarted = "REVIEW_STARTED"
	EventApproved      = "APPROVED"
	EventMoreInfo      = "MORE_INFORMATION_REQUESTED"
	EventRejected      = "REJECTED"
	EventSuspended     = "SUSPENDED"
	EventReinstated    = "REINSTATED"

	actorLawyer = "LAWYER"
	actorStaff  = "STAFF"
)

// closedBySuspension is the decision reason of a review closed because the
// applicant was suspended. The lawyer sees it; the staff reason stays internal.
const closedBySuspension = "This application was closed because the account was suspended. Please contact support."

// AccountContact is the account behind a lawyer profile, for reviewers.
type AccountContact struct {
	Email    *string   `json:"email"`
	Phone    *string   `json:"phone"`
	Status   string    `json:"status"`
	JoinedAt time.Time `json:"joined_at"`
}

// People names staff and lawyers and returns account contacts (users module).
type People interface {
	DisplayNames(ctx context.Context, ids []uuid.UUID) (map[uuid.UUID]string, error)
	AccountContacts(ctx context.Context, ids []uuid.UUID) (map[uuid.UUID]AccountContact, error)
}

// BookingCounter counts a lawyer's upcoming confirmed consultations (bookings
// module), so staff see what a suspension affects.
type BookingCounter interface {
	UpcomingForLawyer(ctx context.Context, lawyerID uuid.UUID) (int, error)
}

// SetPeople attaches the users and bookings modules for the admin views.
func (m *Module) SetPeople(p People, b BookingCounter) {
	m.people, m.bookings = p, b
}

// statusChange is one change of a lawyer's verification status.
type statusChange struct {
	lawyerID       uuid.UUID
	verificationID *uuid.UUID
	action         string // Event*
	from, to       string
	actorType      string // actorLawyer or actorStaff
	actor          *authz.Principal
	reason         string // optional
	// The audit entry: action, resource and extra fields.
	auditAction  string
	resourceType string
	resourceID   uuid.UUID
	changes      map[string]any
}

// recordStatus writes the history row and the audit entry of a status change.
// The caller has already changed the status in the same transaction.
func (m *Module) recordStatus(ctx context.Context, c statusChange) error {
	id, err := uuid.NewV7()
	if err != nil {
		return err
	}
	var reason *string
	if r := strings.TrimSpace(c.reason); r != "" {
		r = truncate(r, 2000)
		reason = &r
	}
	if err := m.store.exec(ctx, `INSERT INTO lawyer_status_events
		(id, lawyer_id, verification_id, action, from_status, to_status, actor_type, actor_id, reason)
		VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)`,
		id, c.lawyerID, c.verificationID, c.action, c.from, c.to, c.actorType, c.actor.UserID, reason); err != nil {
		return err
	}
	changes := map[string]any{"lawyer_id": c.lawyerID, "from": c.from, "to": c.to}
	for k, v := range c.changes {
		changes[k] = v
	}
	entry := auditlog.Entry{Action: c.auditAction, ActorID: auditlog.ID(c.actor.UserID), ActorRoles: roleNames(c.actor),
		ResourceType: c.resourceType, ResourceID: auditlog.ID(c.resourceID), Changes: changes}
	if reason != nil {
		entry.Reason = truncate(*reason, 1000)
	}
	return m.audit.Record(ctx, entry)
}

// StatusEvent is one entry of a lawyer's status history, for staff.
type StatusEvent struct {
	ID             uuid.UUID  `json:"id"`
	VerificationID *uuid.UUID `json:"verification_id"`
	Action         string     `json:"action"`
	FromStatus     *string    `json:"from_status"`
	ToStatus       string     `json:"to_status"`
	ActorType      string     `json:"actor_type"`
	ActorID        *uuid.UUID `json:"actor_id"`
	ActorName      *string    `json:"actor_name"`
	Reason         *string    `json:"reason"`
	OccurredAt     time.Time  `json:"occurred_at"`
	// Backfilled entries were rebuilt from older records when the history
	// was introduced; their earlier status may be unknown.
	Backfilled bool `json:"backfilled"`
}

// statusHistory returns a lawyer's status changes, newest first.
func (m *Module) statusHistory(ctx context.Context, lawyerID uuid.UUID) ([]StatusEvent, error) {
	rows, err := m.store.db(ctx).Query(ctx, `
		SELECT id, verification_id, action, from_status, to_status, actor_type, actor_id, reason, occurred_at, backfilled
		  FROM lawyer_status_events WHERE lawyer_id = $1 ORDER BY occurred_at DESC, id DESC LIMIT 200`, lawyerID)
	if err != nil {
		return nil, err
	}
	events, err := pgx.CollectRows(rows, func(r pgx.CollectableRow) (StatusEvent, error) {
		var e StatusEvent
		err := r.Scan(&e.ID, &e.VerificationID, &e.Action, &e.FromStatus, &e.ToStatus, &e.ActorType, &e.ActorID,
			&e.Reason, &e.OccurredAt, &e.Backfilled)
		return e, err
	})
	if err != nil {
		return nil, err
	}
	ids := make([]uuid.UUID, 0, len(events))
	for _, e := range events {
		ids = appendIDs(ids, e.ActorID)
	}
	names, err := m.names(ctx, ids)
	if err != nil {
		return nil, err
	}
	for i, e := range events {
		events[i].ActorName = nameOf(names, e.ActorID)
	}
	if events == nil {
		events = []StatusEvent{}
	}
	return events, nil
}

// names looks up display names (none without the users module).
func (m *Module) names(ctx context.Context, ids []uuid.UUID) (map[uuid.UUID]string, error) {
	if m.people == nil || len(ids) == 0 {
		return map[uuid.UUID]string{}, nil
	}
	return m.people.DisplayNames(ctx, ids)
}

// upcoming counts the lawyer's upcoming consultations (0 without bookings).
func (m *Module) upcoming(ctx context.Context, lawyerID uuid.UUID) (int, error) {
	if m.bookings == nil {
		return 0, nil
	}
	return m.bookings.UpcomingForLawyer(ctx, lawyerID)
}

// ---------------------------------------------------------------------------
// Suspension and reinstatement (lawyer.manage)
// ---------------------------------------------------------------------------

type managementRequest struct {
	Reason string `json:"reason" validate:"required,min=10,max=1000"`
}

// adminSuspend suspends a lawyer: approved lawyers leave the directory and
// cannot be booked; applicants cannot resubmit. An open review is closed as
// REJECTED, which needs lawyer.verify as well. Existing bookings are not
// cancelled; the response says how many are upcoming.
func (m *Module) adminSuspend(w http.ResponseWriter, r *http.Request) error {
	lawyerID, err := validator.PathUUID(r, "lawyerID")
	if err != nil {
		return err
	}
	var in managementRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	reason := strings.TrimSpace(in.Reason)
	err = m.deps.Tx.WithTx(r.Context(), func(ctx context.Context) error {
		p, err := authz.MustPrincipal(ctx)
		if err != nil {
			return err
		}
		prof, err := m.store.profileByID(ctx, lawyerID, true)
		if err != nil {
			return err
		}
		if prof == nil {
			return response.NotFound()
		}
		returnTo := prof.Status
		var closed *uuid.UUID
		switch prof.Status {
		case StatusApproved, StatusMoreInfo, StatusRejected:
		case StatusSubmitted, StatusUnderReview:
			if !p.Can("lawyer.verify") {
				return response.Forbidden()
			}
			if closed, err = m.closeOpenReview(ctx, p, prof.ID, reason); err != nil {
				return err
			}
			returnTo = StatusRejected
		default:
			return errTransition(prof.Status, "suspend")
		}
		if err := m.store.exec(ctx, `UPDATE lawyer_profiles SET verification_status = 'SUSPENDED', suspended_from = $2,
			version = version + 1 WHERE id = $1`, prof.ID, returnTo); err != nil {
			return err
		}
		if err := m.deps.Notify.Notify(ctx, notify.Event{UserID: prof.UserID, Type: notify.VerificationUpdate}); err != nil {
			return err
		}
		changes := map[string]any{"returns_to": returnTo}
		if closed != nil {
			changes["closed_verification_id"] = *closed
		}
		return m.recordStatus(ctx, statusChange{lawyerID: prof.ID, verificationID: closed, action: EventSuspended,
			from: prof.Status, to: StatusSuspended, actorType: actorStaff, actor: p, reason: reason,
			auditAction: "lawyer.suspended", resourceType: "lawyer_profile", resourceID: prof.ID, changes: changes})
	})
	if err != nil {
		return err
	}
	n, err := m.upcoming(r.Context(), lawyerID)
	if err != nil {
		return err
	}
	response.OK(w, map[string]any{"upcoming_bookings": n}, "Lawyer suspended. They cannot be found or booked.")
	return nil
}

// closeOpenReview closes the lawyer's open verification attempt as REJECTED.
func (m *Module) closeOpenReview(ctx context.Context, p *authz.Principal, lawyerID uuid.UUID, reason string) (*uuid.UUID, error) {
	var id uuid.UUID
	err := m.store.db(ctx).QueryRow(ctx, `SELECT id FROM lawyer_verifications
		WHERE lawyer_id = $1 AND status IN ('SUBMITTED', 'UNDER_REVIEW') FOR UPDATE`, lawyerID).Scan(&id)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, nil
	}
	if err != nil {
		return nil, err
	}
	notes := truncate("Closed by suspension: "+reason, 2000)
	if err := m.store.exec(ctx, `UPDATE lawyer_verifications SET status = 'REJECTED', decision_reason = $2,
		internal_notes = CASE WHEN internal_notes IS NULL THEN $3 ELSE left(internal_notes || E'\n' || $3, 2000) END,
		decided_at = now(), decided_by = $4 WHERE id = $1`, id, closedBySuspension, notes, p.UserID); err != nil {
		return nil, err
	}
	return &id, nil
}

// adminReinstate returns a suspended lawyer to the status they had before.
func (m *Module) adminReinstate(w http.ResponseWriter, r *http.Request) error {
	lawyerID, err := validator.PathUUID(r, "lawyerID")
	if err != nil {
		return err
	}
	var in managementRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	var to string
	err = m.deps.Tx.WithTx(r.Context(), func(ctx context.Context) error {
		p, err := authz.MustPrincipal(ctx)
		if err != nil {
			return err
		}
		prof, err := m.store.profileByID(ctx, lawyerID, true)
		if err != nil {
			return err
		}
		if prof == nil {
			return response.NotFound()
		}
		if prof.Status != StatusSuspended || prof.SuspendedFrom == nil {
			return errTransition(prof.Status, "reinstate")
		}
		to = *prof.SuspendedFrom
		if err := m.store.exec(ctx, `UPDATE lawyer_profiles SET verification_status = $2, suspended_from = NULL,
			version = version + 1 WHERE id = $1`, prof.ID, to); err != nil {
			return err
		}
		if err := m.deps.Notify.Notify(ctx, notify.Event{UserID: prof.UserID, Type: notify.VerificationUpdate}); err != nil {
			return err
		}
		return m.recordStatus(ctx, statusChange{lawyerID: prof.ID, action: EventReinstated, from: StatusSuspended, to: to,
			actorType: actorStaff, actor: p, reason: in.Reason, auditAction: "lawyer.reinstated",
			resourceType: "lawyer_profile", resourceID: prof.ID})
	})
	if err != nil {
		return err
	}
	msg := "Lawyer reinstated. They can be found and booked again."
	if to != StatusApproved {
		msg = "Lawyer reinstated. They can submit their application again."
	}
	response.OK(w, map[string]any{"verification_status": to}, msg)
	return nil
}
