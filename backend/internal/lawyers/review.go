package lawyers

import (
	"context"
	"encoding/json"
	"net/http"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/internal/availability"
	"github.com/trilineum/legaladvisory/backend/internal/services"
	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/notify"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// ReviewChecklist items a reviewer must confirm before approving.
var ReviewChecklist = []string{"identity_matches_documents", "enrolment_verified_with_bar_council", "documents_legible_and_valid", "profile_content_appropriate"}

// QueueItem is an entry in the admin verification queue.
type QueueItem struct {
	ID          uuid.UUID  `json:"id"`
	LawyerID    uuid.UUID  `json:"lawyer_id"`
	DisplayName string     `json:"display_name"`
	AttemptNo   int        `json:"attempt_no"`
	Status      string     `json:"status"`
	SubmittedAt time.Time  `json:"submitted_at"`
	AssignedTo  *uuid.UUID `json:"assigned_to"`
}

func (m *Module) adminQueue(w http.ResponseWriter, r *http.Request) error {
	page, err := validator.ParsePage(r)
	if err != nil {
		return err
	}
	status, err := validator.QueryEnum(r, "status", "SUBMITTED", "UNDER_REVIEW", "MORE_INFORMATION_REQUIRED", "APPROVED", "REJECTED")
	if err != nil {
		return err
	}
	statuses := []string{"SUBMITTED", "UNDER_REVIEW"}
	if status != "" {
		statuses = []string{status}
	}
	afterTime, afterID := time.Time{}, uuid.Nil
	if page.Cursor != "" {
		if afterTime, afterID, err = decodeTimeCursor(page.Cursor); err != nil {
			return err
		}
	}
	// Oldest first (FIFO), keyset pagination on (submitted_at, id).
	rows, err := m.store.db(r.Context()).Query(r.Context(), `
		SELECT v.id, v.lawyer_id, lp.display_name, v.attempt_no, v.status, v.submitted_at, v.assigned_to
		  FROM lawyer_verifications v JOIN lawyer_profiles lp ON lp.id = v.lawyer_id
		 WHERE v.status = ANY($1) AND (v.submitted_at, v.id) > ($2, $3)
		 ORDER BY v.submitted_at, v.id LIMIT $4`, statuses, afterTime, afterID, page.Limit+1)
	if err != nil {
		return err
	}
	items, err := pgx.CollectRows(rows, func(row pgx.CollectableRow) (QueueItem, error) {
		var q QueueItem
		err := row.Scan(&q.ID, &q.LawyerID, &q.DisplayName, &q.AttemptNo, &q.Status, &q.SubmittedAt, &q.AssignedTo)
		return q, err
	})
	if err != nil {
		return err
	}
	var next *string
	if len(items) > page.Limit {
		items = items[:page.Limit]
		last := items[len(items)-1]
		c := encodeTimeCursor(last.SubmittedAt, last.ID)
		next = &c
	}
	if items == nil {
		items = []QueueItem{}
	}
	response.OK(w, map[string]any{"items": items, "next_cursor": next}, "")
	return nil
}

// AdminVerification is the full review record for staff: the application as
// submitted, the lawyer's current state, every attempt and the status history.
type AdminVerification struct {
	ID              uuid.UUID       `json:"id"`
	LawyerID        uuid.UUID       `json:"lawyer_id"`
	AttemptNo       int             `json:"attempt_no"`
	Status          string          `json:"status"`
	ProfileStatus   string          `json:"profile_status"`
	SubmittedAt     time.Time       `json:"submitted_at"`
	ReviewStartedAt *time.Time      `json:"review_started_at"`
	AssignedTo      *uuid.UUID      `json:"assigned_to"`
	AssignedToName  *string         `json:"assigned_to_name"`
	DecidedAt       *time.Time      `json:"decided_at"`
	DecidedBy       *uuid.UUID      `json:"decided_by"`
	DecidedByName   *string         `json:"decided_by_name"`
	DecisionReason  *string         `json:"decision_reason"`
	InternalNotes   *string         `json:"internal_notes"`
	Checklist       json.RawMessage `json:"checklist"`
	// Application is what the lawyer submitted in this attempt.
	Application Application    `json:"application"`
	Documents   []Document     `json:"documents"`
	Lawyer      ReviewedLawyer `json:"lawyer"`
	Attempts    []AttemptView  `json:"attempts"`
	History     []StatusEvent  `json:"history"`
}

// Application is a submitted application, from the attempt's snapshot.
type Application struct {
	Profile      *PrivateProfile          `json:"profile"`
	Services     []services.LawyerService `json:"services"`
	Availability []availability.Rule      `json:"availability"`
}

// ReviewedLawyer is the lawyer's current state, for the reviewer.
type ReviewedLawyer struct {
	ID                 uuid.UUID       `json:"id"`
	UserID             uuid.UUID       `json:"user_id"`
	DisplayName        string          `json:"display_name"`
	VerificationStatus string          `json:"verification_status"`
	SuspendedFrom      *string         `json:"suspended_from"`
	VerifiedAt         *time.Time      `json:"verified_at"`
	CreatedAt          time.Time       `json:"created_at"`
	Account            *AccountContact `json:"account"`
	UpcomingBookings   int             `json:"upcoming_bookings"`
}

// AttemptView summarises one verification attempt.
type AttemptView struct {
	ID             uuid.UUID  `json:"id"`
	AttemptNo      int        `json:"attempt_no"`
	Status         string     `json:"status"`
	SubmittedAt    time.Time  `json:"submitted_at"`
	DecidedAt      *time.Time `json:"decided_at"`
	DecidedByName  *string    `json:"decided_by_name"`
	DecisionReason *string    `json:"decision_reason"`
}

func (m *Module) adminVerification(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	id, err := validator.PathUUID(r, "verificationID")
	if err != nil {
		return err
	}
	v, err := m.store.verification(ctx, id, false)
	if err != nil {
		return err
	}
	if v == nil {
		return response.NotFound()
	}
	prof, err := m.store.profileByID(ctx, v.LawyerID, false)
	if err != nil {
		return err
	}
	if prof == nil {
		return response.NotFound()
	}
	docs, err := m.store.documentsForVerification(ctx, v.ID)
	if err != nil {
		return err
	}
	if docs == nil {
		docs = []Document{}
	}
	out := AdminVerification{ID: v.ID, LawyerID: v.LawyerID, AttemptNo: v.AttemptNo, Status: v.Status,
		ProfileStatus: prof.Status, SubmittedAt: v.SubmittedAt, ReviewStartedAt: v.ReviewStartedAt,
		AssignedTo: v.AssignedTo, DecidedAt: v.DecidedAt, DecidedBy: v.DecidedBy, DecisionReason: v.DecisionReason,
		InternalNotes: v.InternalNotes, Checklist: v.Checklist, Documents: docs,
		Application: Application{Services: []services.LawyerService{}, Availability: []availability.Rule{}}}
	if len(v.Snapshot) > 0 {
		if err := json.Unmarshal(v.Snapshot, &out.Application); err != nil {
			return err
		}
	}
	if out.Lawyer, err = m.reviewedLawyer(ctx, prof); err != nil {
		return err
	}
	if err := m.attachAttempts(ctx, &out, v); err != nil {
		return err
	}
	if out.History, err = m.statusHistory(ctx, prof.ID); err != nil {
		return err
	}
	w.Header().Set("Cache-Control", "no-store")
	response.OK(w, out, "")
	return nil
}

// attachAttempts adds every attempt of the lawyer and the reviewers' names.
func (m *Module) attachAttempts(ctx context.Context, out *AdminVerification, v *verificationRecord) error {
	attempts, err := m.store.verificationsOf(ctx, v.LawyerID)
	if err != nil {
		return err
	}
	staff := []uuid.UUID{}
	for _, a := range append(attempts, *v) {
		staff = appendIDs(staff, a.AssignedTo, a.DecidedBy)
	}
	names, err := m.names(ctx, staff)
	if err != nil {
		return err
	}
	out.AssignedToName, out.DecidedByName = nameOf(names, v.AssignedTo), nameOf(names, v.DecidedBy)
	out.Attempts = make([]AttemptView, 0, len(attempts))
	for _, a := range attempts {
		out.Attempts = append(out.Attempts, AttemptView{ID: a.ID, AttemptNo: a.AttemptNo, Status: a.Status,
			SubmittedAt: a.SubmittedAt, DecidedAt: a.DecidedAt, DecidedByName: nameOf(names, a.DecidedBy),
			DecisionReason: a.DecisionReason})
	}
	return nil
}

func appendIDs(list []uuid.UUID, ids ...*uuid.UUID) []uuid.UUID {
	for _, id := range ids {
		if id != nil {
			list = append(list, *id)
		}
	}
	return list
}

func nameOf(names map[uuid.UUID]string, id *uuid.UUID) *string {
	if id == nil {
		return nil
	}
	if n, ok := names[*id]; ok {
		return &n
	}
	return nil
}

// reviewedLawyer is the lawyer's current state with account contact.
func (m *Module) reviewedLawyer(ctx context.Context, prof *profileRecord) (ReviewedLawyer, error) {
	l := ReviewedLawyer{ID: prof.ID, UserID: prof.UserID, DisplayName: prof.DisplayName, VerificationStatus: prof.Status,
		SuspendedFrom: prof.SuspendedFrom, VerifiedAt: prof.VerifiedAt, CreatedAt: prof.CreatedAt}
	if m.people != nil {
		contacts, err := m.people.AccountContacts(ctx, []uuid.UUID{prof.UserID})
		if err != nil {
			return l, err
		}
		if c, ok := contacts[prof.UserID]; ok {
			l.Account = &c
		}
	}
	var err error
	l.UpcomingBookings, err = m.upcoming(ctx, prof.ID)
	return l, err
}

// decision runs a verification state change with both rows locked.
func (m *Module) decision(r *http.Request, fn func(ctx context.Context, p *authz.Principal, v *verificationRecord, prof *profileRecord) error) error {
	id, err := validator.PathUUID(r, "verificationID")
	if err != nil {
		return err
	}
	return m.deps.Tx.WithTx(r.Context(), func(ctx context.Context) error {
		p, err := authz.MustPrincipal(ctx)
		if err != nil {
			return err
		}
		v, err := m.store.verification(ctx, id, true)
		if err != nil {
			return err
		}
		if v == nil {
			return response.NotFound()
		}
		prof, err := m.store.profileByID(ctx, v.LawyerID, true)
		if err != nil {
			return err
		}
		if prof == nil {
			return response.NotFound()
		}
		return fn(ctx, p, v, prof)
	})
}

func (m *Module) adminStartReview(w http.ResponseWriter, r *http.Request) error {
	err := m.decision(r, func(ctx context.Context, p *authz.Principal, v *verificationRecord, prof *profileRecord) error {
		if v.Status != StatusSubmitted || prof.Status != StatusSubmitted {
			return errTransition(v.Status, "start review")
		}
		if err := m.store.exec(ctx, `UPDATE lawyer_verifications SET status = 'UNDER_REVIEW', assigned_to = $2, review_started_at = now() WHERE id = $1`, v.ID, p.UserID); err != nil {
			return err
		}
		if err := m.store.exec(ctx, `UPDATE lawyer_profiles SET verification_status = 'UNDER_REVIEW', version = version + 1 WHERE id = $1`, prof.ID); err != nil {
			return err
		}
		return m.recordStatus(ctx, statusChange{lawyerID: prof.ID, verificationID: &v.ID, action: EventReviewStarted,
			from: prof.Status, to: StatusUnderReview, actorType: actorStaff, actor: p,
			auditAction: "lawyer.verification.review_started", resourceType: "lawyer_verification", resourceID: v.ID,
			changes: map[string]any{"attempt_no": v.AttemptNo}})
	})
	if err != nil {
		return err
	}
	response.OK(w, nil, "Review started.")
	return nil
}

// requireReviewer allows decisions only by the assigned reviewer (or a super admin).
func requireReviewer(p *authz.Principal, v *verificationRecord) error {
	if v.Status != StatusUnderReview {
		return errTransition(v.Status, "decide")
	}
	if v.AssignedTo == nil || (*v.AssignedTo != p.UserID && !p.HasRole(authz.RoleSuperAdmin)) {
		return response.Conflict(CodeReviewAssigned, "This review is assigned to another reviewer.")
	}
	return nil
}

type approveRequest struct {
	Checklist     map[string]bool `json:"checklist" validate:"required"`
	InternalNotes *string         `json:"internal_notes" validate:"omitempty,max=2000"`
}

func (m *Module) adminApprove(w http.ResponseWriter, r *http.Request) error {
	var in approveRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	var fields []response.FieldError
	for _, item := range ReviewChecklist {
		if !in.Checklist[item] {
			fields = append(fields, response.FieldError{Field: "checklist." + item, Code: "required", Message: "must be confirmed before approval"})
		}
	}
	for k := range in.Checklist {
		if !contains(ReviewChecklist, k) {
			fields = append(fields, response.FieldError{Field: "checklist." + k, Code: "unknown", Message: "is not a checklist item"})
		}
	}
	if len(fields) > 0 {
		return response.Validation(fields)
	}
	checklist, _ := json.Marshal(in.Checklist)
	err := m.decision(r, func(ctx context.Context, p *authz.Principal, v *verificationRecord, prof *profileRecord) error {
		if err := requireReviewer(p, v); err != nil {
			return err
		}
		if err := m.store.exec(ctx, `UPDATE lawyer_verifications SET status = 'APPROVED', checklist = $2, internal_notes = $3,
			decided_at = now(), decided_by = $4 WHERE id = $1`, v.ID, checklist, in.InternalNotes, p.UserID); err != nil {
			return err
		}
		if err := m.store.exec(ctx, `UPDATE lawyer_profiles SET verification_status = 'APPROVED', verified_at = now(), version = version + 1 WHERE id = $1`, prof.ID); err != nil {
			return err
		}
		if err := m.deps.Notify.Notify(ctx, notify.Event{UserID: prof.UserID, Type: notify.VerificationUpdate}); err != nil {
			return err
		}
		// The optional note is the reason of record (staff-only, like the history).
		var note string
		if in.InternalNotes != nil {
			note = *in.InternalNotes
		}
		return m.recordStatus(ctx, statusChange{lawyerID: prof.ID, verificationID: &v.ID, action: EventApproved,
			from: prof.Status, to: StatusApproved, actorType: actorStaff, actor: p, reason: note,
			auditAction: "lawyer.verification.approved", resourceType: "lawyer_verification", resourceID: v.ID,
			changes: map[string]any{"attempt_no": v.AttemptNo, "checklist": in.Checklist}})
	})
	if err != nil {
		return err
	}
	response.OK(w, nil, "Lawyer approved. The profile is now publicly discoverable.")
	return nil
}

type reasonRequest struct {
	Reason        string  `json:"reason" validate:"required,min=10,max=2000"`
	InternalNotes *string `json:"internal_notes" validate:"omitempty,max=2000"`
}

func (m *Module) adminRequestInformation(w http.ResponseWriter, r *http.Request) error {
	return m.rejectOrRequest(w, r, StatusMoreInfo, EventMoreInfo, "lawyer.verification.more_information_required", "More information requested from the lawyer.")
}

func (m *Module) adminReject(w http.ResponseWriter, r *http.Request) error {
	return m.rejectOrRequest(w, r, StatusRejected, EventRejected, "lawyer.verification.rejected", "Verification rejected.")
}

func (m *Module) rejectOrRequest(w http.ResponseWriter, r *http.Request, to, event, action, message string) error {
	var in reasonRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	reason := strings.TrimSpace(in.Reason)
	err := m.decision(r, func(ctx context.Context, p *authz.Principal, v *verificationRecord, prof *profileRecord) error {
		if err := requireReviewer(p, v); err != nil {
			return err
		}
		if err := m.store.exec(ctx, `UPDATE lawyer_verifications SET status = $2, decision_reason = $3, internal_notes = $4,
			decided_at = now(), decided_by = $5 WHERE id = $1`, v.ID, to, reason, in.InternalNotes, p.UserID); err != nil {
			return err
		}
		if err := m.store.exec(ctx, `UPDATE lawyer_profiles SET verification_status = $2, onboarding_step = 'SUBMISSION', version = version + 1 WHERE id = $1`, prof.ID, to); err != nil {
			return err
		}
		if err := m.deps.Notify.Notify(ctx, notify.Event{UserID: prof.UserID, Type: notify.VerificationUpdate}); err != nil {
			return err
		}
		return m.recordStatus(ctx, statusChange{lawyerID: prof.ID, verificationID: &v.ID, action: event,
			from: prof.Status, to: to, actorType: actorStaff, actor: p, reason: reason,
			auditAction: action, resourceType: "lawyer_verification", resourceID: v.ID,
			changes: map[string]any{"attempt_no": v.AttemptNo}})
	})
	if err != nil {
		return err
	}
	response.OK(w, nil, message)
	return nil
}

type viewDocumentRequest struct {
	Reason string `json:"reason" validate:"required,min=10,max=500"`
}

// adminDocumentURL issues a short-lived URL for a verification document.
// Staff must state a reason; every view is audited.
func (m *Module) adminDocumentURL(w http.ResponseWriter, r *http.Request) error {
	lawyerID, err := validator.PathUUID(r, "lawyerID")
	if err != nil {
		return err
	}
	docID, err := validator.PathUUID(r, "documentID")
	if err != nil {
		return err
	}
	var in viewDocumentRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	p, err := authz.MustPrincipal(r.Context())
	if err != nil {
		return err
	}
	doc, err := m.store.document(r.Context(), lawyerID, docID, false)
	if err != nil {
		return err
	}
	if doc == nil {
		return response.NotFound()
	}
	if err := m.audit.Record(r.Context(), auditlog.Entry{Action: "lawyer.document.viewed", ActorID: auditlog.ID(p.UserID),
		ActorRoles: roleNames(p), ResourceType: "lawyer_document", ResourceID: auditlog.ID(doc.ID),
		Reason: strings.TrimSpace(in.Reason), Changes: map[string]any{"lawyer_id": lawyerID, "doc_type": doc.DocType}}); err != nil {
		return err
	}
	return m.writeDocumentURL(w, r, doc)
}

func contains(list []string, s string) bool {
	for _, x := range list {
		if x == s {
			return true
		}
	}
	return false
}

func truncate(s string, n int) string {
	if len(s) <= n {
		return s
	}
	return s[:n]
}
