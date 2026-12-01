package lawyers

import (
	"context"
	"errors"
	"net/http"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/pkg/listing"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// Admin console: the lawyer directory (lawyer.read). Suspension and
// verification decisions have their own endpoints.

// AdminLawyer is a lawyer profile as staff see it in a list.
type AdminLawyer struct {
	ID                 uuid.UUID  `json:"id"`
	UserID             uuid.UUID  `json:"user_id"`
	DisplayName        string     `json:"display_name"`
	Slug               string     `json:"slug"`
	City               *string    `json:"city"`
	EnrolmentNumber    *string    `json:"enrolment_number"`
	VerificationStatus string     `json:"verification_status"`
	VerifiedAt         *time.Time `json:"verified_at"`
	RatingAvg          *float64   `json:"rating_avg"`
	RatingCount        int        `json:"rating_count"`
	CompletedBookings  int        `json:"completed_bookings"`
	AcceptingBookings  bool       `json:"accepting_bookings"`
	CreatedAt          time.Time  `json:"created_at"`
}

var adminLawyerSorts = listing.Sorts{
	"-created": "created_at DESC, id DESC",
	"created":  "created_at, id",
	"name":     "display_name, id",
	"-rating":  "rating_avg DESC NULLS LAST, id DESC",
	"-busy":    "completed_bookings_count DESC, id DESC",
}

var verificationStatuses = []string{"DRAFT", "SUBMITTED", "UNDER_REVIEW", "MORE_INFORMATION_REQUIRED", "APPROVED", "REJECTED", "SUSPENDED"}

func (m *Module) adminListLawyers(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	q, err := listing.Parse(r, adminLawyerSorts, "-created")
	if err != nil {
		return err
	}
	status, err := validator.QueryEnum(r, "status", verificationStatuses...)
	if err != nil {
		return err
	}
	var where listing.Where
	where.Add("deleted_at IS NULL")
	if status != "" {
		where.Add("verification_status = ?", status)
	}
	if q.Search != "" {
		where.Add("(display_name ILIKE ? OR enrolment_number ILIKE ? OR city ILIKE ?)", q.Like(), q.Like(), q.Like())
	}
	db := m.store.db(ctx)
	var total int
	if err := db.QueryRow(ctx, `SELECT count(*) FROM lawyer_profiles`+where.SQL(), where.Args...).Scan(&total); err != nil {
		return err
	}
	rows, err := db.Query(ctx, `SELECT id, user_id, display_name, slug::text, city, enrolment_number, verification_status, verified_at,
		rating_avg::float8, rating_count, completed_bookings_count, is_accepting_bookings, created_at
		FROM lawyer_profiles`+where.SQL()+` ORDER BY `+q.OrderBy+where.Limit(q), where.Args...)
	if err != nil {
		return err
	}
	items, err := pgx.CollectRows(rows, pgx.RowToStructByPos[AdminLawyer])
	if err != nil {
		return err
	}
	response.OK(w, listing.NewPage(q, items, total), "")
	return nil
}

func (m *Module) adminGetLawyer(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	id, err := validator.PathUUID(r, "lawyerID")
	if err != nil {
		return err
	}
	rows, err := m.store.db(ctx).Query(ctx, `SELECT id, user_id, display_name, slug::text, city, enrolment_number, verification_status, verified_at,
		rating_avg::float8, rating_count, completed_bookings_count, is_accepting_bookings, created_at
		FROM lawyer_profiles WHERE id = $1 AND deleted_at IS NULL`, id)
	if err != nil {
		return err
	}
	l, err := pgx.CollectOneRow(rows, pgx.RowToStructByPos[AdminLawyer])
	if errors.Is(err, pgx.ErrNoRows) {
		return response.NotFound()
	}
	if err != nil {
		return err
	}
	verifications, err := m.store.verificationsOf(ctx, id)
	if err != nil {
		return err
	}
	type attempt struct {
		ID          uuid.UUID  `json:"id"`
		AttemptNo   int        `json:"attempt_no"`
		Status      string     `json:"status"`
		SubmittedAt time.Time  `json:"submitted_at"`
		DecidedAt   *time.Time `json:"decided_at"`
	}
	attempts := make([]attempt, 0, len(verifications))
	for _, v := range verifications {
		attempts = append(attempts, attempt{ID: v.ID, AttemptNo: v.AttemptNo, Status: v.Status, SubmittedAt: v.SubmittedAt, DecidedAt: v.DecidedAt})
	}
	prof, err := m.store.profileByID(ctx, id, false)
	if err != nil {
		return err
	}
	if prof == nil {
		return response.NotFound()
	}
	state, err := m.reviewedLawyer(ctx, prof)
	if err != nil {
		return err
	}
	history, err := m.statusHistory(ctx, id)
	if err != nil {
		return err
	}
	response.OK(w, map[string]any{"lawyer": l, "verifications": attempts, "state": state, "history": history}, "")
	return nil
}

// LawyerCounts returns how many lawyer profiles exist (not deleted) and how
// many verifications wait for a decision.
func (m *Module) LawyerCounts(ctx context.Context) (total, pending int, err error) {
	err = m.store.db(ctx).QueryRow(ctx, `SELECT
		(SELECT count(*) FROM lawyer_profiles WHERE deleted_at IS NULL),
		(SELECT count(*) FROM lawyer_verifications WHERE status IN ('SUBMITTED', 'UNDER_REVIEW'))`).Scan(&total, &pending)
	return total, pending, err
}
