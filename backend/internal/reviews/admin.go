package reviews

import (
	"context"
	"encoding/base64"
	"net/http"
	"strings"
	"time"

	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// AdminReview is a review as a moderator sees it. Unlike public reviews it
// identifies the author.
type AdminReview struct {
	ID               uuid.UUID  `json:"id"`
	BookingID        uuid.UUID  `json:"booking_id"`
	BookingReference string     `json:"booking_reference"`
	LawyerID         uuid.UUID  `json:"lawyer_id"`
	LawyerName       string     `json:"lawyer_name"`
	ClientID         uuid.UUID  `json:"client_id"`
	ClientName       string     `json:"client_name"`
	Rating           int        `json:"rating"`
	Professionalism  int        `json:"professionalism"`
	Communication    int        `json:"communication"`
	Timeliness       int        `json:"timeliness"`
	Comment          *string    `json:"comment"`
	Status           string     `json:"status"`
	ModerationReason *string    `json:"moderation_reason"`
	ModeratedAt      *time.Time `json:"moderated_at"`
	OpenReports      int        `json:"open_reports"`
	CreatedAt        time.Time  `json:"created_at"`
	EditedAt         *time.Time `json:"edited_at"`
}

// AdminReport is one report on a review.
type AdminReport struct {
	ID         uuid.UUID `json:"id"`
	ReporterID uuid.UUID `json:"reporter_id"`
	ReasonCode string    `json:"reason_code"`
	Details    *string   `json:"details"`
	Status     string    `json:"status"`
	CreatedAt  time.Time `json:"created_at"`
}

// Evidence helps a moderator judge whether a review is genuine.
type Evidence struct {
	BookingCompletedAt *time.Time `json:"booking_completed_at"`
	// ClientAttended is whether attendance records show the client joining.
	ClientAttended bool `json:"client_attended"`
	ClientSeconds  int  `json:"client_seconds"`
	// ReviewsByClientOfLawyer counts this client's reviews of this lawyer; many
	// from one account deserve a closer look.
	ReviewsByClientOfLawyer int `json:"reviews_by_client_of_lawyer"`
}

// AdminReviewDetail is GET /admin/reviews/{id}.
type AdminReviewDetail struct {
	AdminReview
	Reports  []AdminReport `json:"reports"`
	Evidence Evidence      `json:"evidence"`
}

func (m *Module) adminViews(ctx context.Context, rows []*record) ([]*AdminReview, error) {
	out := make([]*AdminReview, 0, len(rows))
	if len(rows) == 0 {
		return out, nil
	}
	bookingIDs, lawyerIDs, clientIDs, ids := []uuid.UUID{}, []uuid.UUID{}, []uuid.UUID{}, []uuid.UUID{}
	for _, x := range rows {
		bookingIDs, lawyerIDs, clientIDs, ids = append(bookingIDs, x.BookingID), append(lawyerIDs, x.LawyerID), append(clientIDs, x.ClientID), append(ids, x.ID)
	}
	facts, err := m.bookings.FactsFor(ctx, bookingIDs)
	if err != nil {
		return nil, err
	}
	lawyers, err := m.lawyers.DisplayNames(ctx, lawyerIDs)
	if err != nil {
		return nil, err
	}
	clients, err := m.people.DisplayNames(ctx, clientIDs)
	if err != nil {
		return nil, err
	}
	open := map[uuid.UUID]int{}
	counts, err := m.deps.Tx.Conn(ctx).Query(ctx, `SELECT review_id, count(*) FROM review_reports
		 WHERE review_id = ANY ($1) AND status = 'OPEN' GROUP BY review_id`, ids)
	if err != nil {
		return nil, err
	}
	defer counts.Close()
	for counts.Next() {
		var id uuid.UUID
		var n int
		if err := counts.Scan(&id, &n); err != nil {
			return nil, err
		}
		open[id] = n
	}
	if err := counts.Err(); err != nil {
		return nil, err
	}
	for _, x := range rows {
		v := &AdminReview{ID: x.ID, BookingID: x.BookingID, LawyerID: x.LawyerID, LawyerName: lawyers[x.LawyerID], ClientID: x.ClientID,
			ClientName: clients[x.ClientID], Rating: int(x.Rating), Professionalism: int(x.Professionalism), Communication: int(x.Communication),
			Timeliness: int(x.Time), Comment: x.Comment, Status: x.Status, ModerationReason: x.ModerationReason, ModeratedAt: x.ModeratedAt,
			OpenReports: open[x.ID], CreatedAt: x.CreatedAt, EditedAt: x.EditedAt}
		if b := facts[x.BookingID]; b != nil {
			v.BookingReference = b.Reference
		}
		out = append(out, v)
	}
	return out, nil
}

// adminList is the moderation queue by default: hidden pending review or with
// open reports. ?status=VISIBLE, HIDDEN or ALL shows others. Newest first.
func (m *Module) adminList(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	page, err := validator.ParsePage(r)
	if err != nil {
		return err
	}
	filter, err := validator.QueryEnum(r, "status", "QUEUE", "VISIBLE", "HIDDEN", "ALL")
	if err != nil {
		return err
	}
	var where string
	switch filter {
	case "VISIBLE":
		where = `status = 'VISIBLE'`
	case "HIDDEN":
		where = `status = 'HIDDEN'`
	case "ALL":
		where = `status <> 'DELETED'`
	default:
		// Held for review, or reported: both come from small partial indexes,
		// so the queue costs the same however many reviews there are.
		where = `id IN (SELECT id FROM reviews WHERE status = 'HIDDEN_PENDING_REVIEW'
			UNION SELECT review_id FROM review_reports WHERE status = 'OPEN')`
	}
	args := []any{page.Limit + 1}
	if page.Cursor != "" {
		t, id, err := decodeCursor(page.Cursor)
		if err != nil {
			return err
		}
		args = append(args, t, id)
		where += ` AND (created_at, id) < ($2, $3)`
	}
	rows, err := m.deps.Tx.Conn(ctx).Query(ctx, `SELECT `+recordCols+` FROM reviews WHERE `+where+`
		 ORDER BY created_at DESC, id DESC LIMIT $1`, args...)
	if err != nil {
		return err
	}
	var records []*record
	for rows.Next() {
		x, err := scanRecord(rows)
		if err != nil {
			rows.Close()
			return err
		}
		records = append(records, x)
	}
	rows.Close()
	if err := rows.Err(); err != nil {
		return err
	}
	var next *string
	if len(records) > page.Limit {
		records = records[:page.Limit]
		c := encodeCursor(records[len(records)-1].CreatedAt, records[len(records)-1].ID)
		next = &c
	}
	views, err := m.adminViews(ctx, records)
	if err != nil {
		return err
	}
	response.OK(w, map[string]any{"items": views, "next_cursor": next}, "")
	return nil
}

func (m *Module) adminGet(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	id, err := validator.PathUUID(r, "reviewID")
	if err != nil {
		return err
	}
	x, err := m.byID(ctx, id, false)
	if err != nil {
		return err
	}
	if x == nil {
		return response.NotFound()
	}
	detail, err := m.adminDetail(ctx, x)
	if err != nil {
		return err
	}
	response.OK(w, detail, "")
	return nil
}

func (m *Module) adminDetail(ctx context.Context, x *record) (*AdminReviewDetail, error) {
	views, err := m.adminViews(ctx, []*record{x})
	if err != nil {
		return nil, err
	}
	d := &AdminReviewDetail{AdminReview: *views[0], Reports: []AdminReport{}}
	db := m.deps.Tx.Conn(ctx)
	rows, err := db.Query(ctx, `SELECT id, reporter_id, reason_code, details, status, created_at FROM review_reports
		 WHERE review_id = $1 ORDER BY created_at`, x.ID)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	for rows.Next() {
		var a AdminReport
		if err := rows.Scan(&a.ID, &a.ReporterID, &a.ReasonCode, &a.Details, &a.Status, &a.CreatedAt); err != nil {
			return nil, err
		}
		d.Reports = append(d.Reports, a)
	}
	if err := rows.Err(); err != nil {
		return nil, err
	}
	facts, err := m.bookings.FactsFor(ctx, []uuid.UUID{x.BookingID})
	if err != nil {
		return nil, err
	}
	if b := facts[x.BookingID]; b != nil {
		d.Evidence.BookingCompletedAt = b.CompletedAt
	}
	if m.attendance != nil {
		if d.Evidence.ClientAttended, d.Evidence.ClientSeconds, err = m.attendance.ClientAttendance(ctx, x.BookingID); err != nil {
			return nil, err
		}
	}
	err = db.QueryRow(ctx, `SELECT count(*) FROM reviews WHERE client_id = $1 AND lawyer_id = $2 AND status <> 'DELETED'`,
		x.ClientID, x.LawyerID).Scan(&d.Evidence.ReviewsByClientOfLawyer)
	return d, err
}

type moderateRequest struct {
	Action string `json:"action" validate:"required,oneof=HIDE RESTORE"`
	Reason string `json:"reason" validate:"required,min=5,max=1000"`
}

// adminModerate hides a review or restores it, with a reason, and resolves its
// open reports: HIDE actions them, RESTORE dismisses them. Dismissed reports
// do not count again, and the same people cannot report it twice, so a review
// that was cleared stays up. The rating aggregates follow through the database
// trigger.
func (m *Module) adminModerate(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	id, err := validator.PathUUID(r, "reviewID")
	if err != nil {
		return err
	}
	p, err := authz.MustPrincipal(ctx)
	if err != nil {
		return err
	}
	var in moderateRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	reason := strings.TrimSpace(in.Reason)
	status, reportStatus, action := StatusHidden, "ACTIONED", "review.hidden"
	if in.Action == "RESTORE" {
		status, reportStatus, action = StatusVisible, "DISMISSED", "review.restored"
	}
	var out *AdminReviewDetail
	err = m.deps.Tx.WithTx(ctx, func(ctx context.Context) error {
		x, err := m.byID(ctx, id, true)
		if err != nil {
			return err
		}
		if x == nil || x.Status == StatusDeleted {
			return response.NotFound()
		}
		db := m.deps.Tx.Conn(ctx)
		now := m.now()
		if _, err := db.Exec(ctx, `UPDATE reviews SET status = $2, moderated_by = $3, moderated_at = $4, moderation_reason = $5 WHERE id = $1`,
			id, status, p.UserID, now, reason); err != nil {
			return err
		}
		tag, err := db.Exec(ctx, `UPDATE review_reports SET status = $2, resolved_by = $3, resolved_at = $4
			 WHERE review_id = $1 AND status = 'OPEN'`, id, reportStatus, p.UserID, now)
		if err != nil {
			return err
		}
		if err := m.audit.Record(ctx, auditlog.Entry{Action: action, ActorID: auditlog.ID(p.UserID), ActorRoles: p.RoleNames(),
			ResourceType: "review", ResourceID: auditlog.ID(id), Reason: reason,
			Changes: map[string]any{"from": x.Status, "to": status, "reports_resolved": tag.RowsAffected()}}); err != nil {
			return err
		}
		fresh, err := m.byID(ctx, id, false)
		if err != nil {
			return err
		}
		out, err = m.adminDetail(ctx, fresh)
		return err
	})
	if err != nil {
		return err
	}
	response.OK(w, out, "")
	return nil
}

func encodeCursor(t time.Time, id uuid.UUID) string {
	return base64.RawURLEncoding.EncodeToString([]byte(t.UTC().Format(time.RFC3339Nano) + "|" + id.String()))
}

func decodeCursor(c string) (time.Time, uuid.UUID, error) {
	bad := response.Validation([]response.FieldError{{Field: "cursor", Code: "invalid", Message: "is not a valid cursor"}})
	raw, err := base64.RawURLEncoding.DecodeString(c)
	if err != nil {
		return time.Time{}, uuid.Nil, bad
	}
	ts, idPart, ok := strings.Cut(string(raw), "|")
	if !ok {
		return time.Time{}, uuid.Nil, bad
	}
	t, err1 := time.Parse(time.RFC3339Nano, ts)
	id, err2 := uuid.Parse(idPart)
	if err1 != nil || err2 != nil {
		return time.Time{}, uuid.Nil, bad
	}
	return t, id, nil
}
