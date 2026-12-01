package lawyers

import (
	"context"
	"encoding/json"
	"net/http"
	"slices"
	"time"

	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/pkg/response"
)

// ---------------------------------------------------------------------------
// Lawyer side: submission and status
// ---------------------------------------------------------------------------

type submitRequest struct {
	// The lawyer confirms that the information and documents are accurate.
	Declaration *bool `json:"declaration" validate:"required"`
}

// LawyerVerification is a verification attempt as the lawyer sees it.
// Internal reviewer notes, the checklist and the reviewer's identity are not exposed.
type LawyerVerification struct {
	ID          uuid.UUID  `json:"id"`
	AttemptNo   int        `json:"attempt_no"`
	Status      string     `json:"status"`
	SubmittedAt time.Time  `json:"submitted_at"`
	DecidedAt   *time.Time `json:"decided_at"`
	Reason      *string    `json:"reason"`
}

func (m *Module) getVerification(w http.ResponseWriter, r *http.Request) error {
	_, prof, err := m.own(r.Context(), false)
	if err != nil {
		return err
	}
	history, err := m.store.verificationsOf(r.Context(), prof.ID)
	if err != nil {
		return err
	}
	items := make([]LawyerVerification, 0, len(history))
	for _, v := range history {
		items = append(items, LawyerVerification{ID: v.ID, AttemptNo: v.AttemptNo, Status: v.Status,
			SubmittedAt: v.SubmittedAt, DecidedAt: v.DecidedAt, Reason: v.DecisionReason})
	}
	response.OK(w, map[string]any{"verification_status": prof.Status, "attempts": items}, "")
	return nil
}

func (m *Module) submit(w http.ResponseWriter, r *http.Request) error {
	var in submitRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	if !*in.Declaration {
		return response.Validation([]response.FieldError{{Field: "declaration", Code: "required",
			Message: "you must confirm that the information is accurate"}})
	}
	var result LawyerVerification
	err := m.deps.Tx.WithTx(r.Context(), func(ctx context.Context) error {
		p, prof, err := m.own(ctx, true)
		if err != nil {
			return err
		}
		if !slices.Contains([]string{StatusDraft, StatusMoreInfo, StatusRejected}, prof.Status) {
			return errTransition(prof.Status, "submit")
		}
		steps, err := m.progress(ctx, prof)
		if err != nil {
			return err
		}
		if incomplete, ok := readyToSubmit(steps); !ok {
			return errIncomplete(incomplete)
		}
		snapshot, err := m.snapshot(ctx, prof)
		if err != nil {
			return err
		}
		var attempt int
		if err := m.store.db(ctx).QueryRow(ctx, `SELECT COALESCE(max(attempt_no), 0) + 1 FROM lawyer_verifications WHERE lawyer_id = $1`, prof.ID).Scan(&attempt); err != nil {
			return err
		}
		id, err := uuid.NewV7()
		if err != nil {
			return err
		}
		if err := m.store.exec(ctx, `
			INSERT INTO lawyer_verifications (id, lawyer_id, attempt_no, status, submitted_snapshot)
			VALUES ($1, $2, $3, 'SUBMITTED', $4)`, id, prof.ID, attempt, snapshot); err != nil {
			return err
		}
		// The current documents become the evidence for this attempt.
		if err := m.store.exec(ctx, `UPDATE lawyer_documents SET verification_id = $2 WHERE lawyer_id = $1 AND status = 'AVAILABLE'`, prof.ID, id); err != nil {
			return err
		}
		if err := m.store.exec(ctx, `UPDATE lawyer_profiles SET verification_status = 'SUBMITTED', onboarding_step = 'COMPLETE', version = version + 1 WHERE id = $1`, prof.ID); err != nil {
			return err
		}
		if err := m.recordStatus(ctx, statusChange{lawyerID: prof.ID, verificationID: &id, action: EventSubmitted,
			from: prof.Status, to: StatusSubmitted, actorType: actorLawyer, actor: p,
			auditAction: "lawyer.verification.submitted", resourceType: "lawyer_verification", resourceID: id,
			changes: map[string]any{"attempt_no": attempt}}); err != nil {
			return err
		}
		result = LawyerVerification{ID: id, AttemptNo: attempt, Status: StatusSubmitted, SubmittedAt: m.now().UTC()}
		return nil
	})
	if err != nil {
		return err
	}
	response.JSON(w, http.StatusAccepted, result, "Submitted for verification. We will notify you when the review is complete.")
	return nil
}

// snapshot captures exactly what was submitted, so reviewers see the state
// at submission even if the profile changes later.
func (m *Module) snapshot(ctx context.Context, prof *profileRecord) ([]byte, error) {
	view, err := m.privateView(ctx, prof)
	if err != nil {
		return nil, err
	}
	snap := map[string]any{"profile": view}
	if m.services != nil {
		if snap["services"], err = m.services.Snapshot(ctx, prof.ID); err != nil {
			return nil, err
		}
	}
	if m.availability != nil {
		if snap["availability"], err = m.availability.Rules(ctx, prof.ID); err != nil {
			return nil, err
		}
	}
	docs, err := m.store.documents(ctx, prof.ID, true)
	if err != nil {
		return nil, err
	}
	snap["documents"] = docs
	return json.Marshal(snap)
}
