package reviews

import (
	"context"
	"errors"
	"net/http"
	"time"
	"unicode/utf8"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/database"
	"github.com/trilineum/legaladvisory/backend/pkg/notify"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// record is a reviews row.
type record struct {
	ID, BookingID, ClientID, LawyerID            uuid.UUID
	Rating, Professionalism, Communication, Time int16
	Comment, LawyerResponse                      *string
	Status                                       string
	ModerationReason                             *string
	EditableUntil, CreatedAt                     time.Time
	EditedAt, ModeratedAt                        *time.Time
}

const recordCols = `id, booking_id, client_id, lawyer_id, rating, professionalism_rating, communication_rating, timeliness_rating,
	comment, lawyer_response, status, moderation_reason, editable_until, created_at, edited_at, moderated_at`

func scanRecord(row pgx.Row) (*record, error) {
	var x record
	err := row.Scan(&x.ID, &x.BookingID, &x.ClientID, &x.LawyerID, &x.Rating, &x.Professionalism, &x.Communication, &x.Time,
		&x.Comment, &x.LawyerResponse, &x.Status, &x.ModerationReason, &x.EditableUntil, &x.CreatedAt, &x.EditedAt, &x.ModeratedAt)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, nil
	}
	return &x, err
}

func (m *Module) byID(ctx context.Context, id uuid.UUID, lock bool) (*record, error) {
	q := `SELECT ` + recordCols + ` FROM reviews WHERE id = $1`
	if lock {
		q += ` FOR UPDATE`
	}
	return scanRecord(m.deps.Tx.Conn(ctx).QueryRow(ctx, q, id))
}

// OwnReview is a review as its author sees it.
type OwnReview struct {
	ID              uuid.UUID  `json:"id"`
	BookingID       uuid.UUID  `json:"booking_id"`
	Rating          int        `json:"rating"`
	Professionalism int        `json:"professionalism"`
	Communication   int        `json:"communication"`
	Timeliness      int        `json:"timeliness"`
	Comment         *string    `json:"comment"`
	Status          string     `json:"status"`
	CanEdit         bool       `json:"can_edit"`
	EditableUntil   time.Time  `json:"editable_until"`
	EditedAt        *time.Time `json:"edited_at"`
	CreatedAt       time.Time  `json:"created_at"`
}

func (m *Module) ownView(x *record) *OwnReview {
	return &OwnReview{ID: x.ID, BookingID: x.BookingID, Rating: int(x.Rating), Professionalism: int(x.Professionalism),
		Communication: int(x.Communication), Timeliness: int(x.Time), Comment: x.Comment, Status: x.Status,
		CanEdit: x.Status == StatusVisible && m.now().Before(x.EditableUntil), EditableUntil: x.EditableUntil,
		EditedAt: x.EditedAt, CreatedAt: x.CreatedAt}
}

// BookingReview answers GET /bookings/{id}/review.
type BookingReview struct {
	Review    *OwnReview `json:"review"`
	CanReview bool       `json:"can_review"`
	// BlockedReason is NOT_COMPLETED or WINDOW_CLOSED when it cannot be reviewed.
	BlockedReason *string    `json:"blocked_reason"`
	ReviewUntil   *time.Time `json:"review_until"`
}

// clientBooking returns the caller's booking; anyone else's looks unknown.
func (m *Module) clientBooking(ctx context.Context, r *http.Request) (uuid.UUID, *authz.Principal, error) {
	id, err := validator.PathUUID(r, "bookingID")
	if err != nil {
		return uuid.Nil, nil, err
	}
	p, err := authz.MustPrincipal(ctx)
	if err != nil {
		return uuid.Nil, nil, err
	}
	return id, p, nil
}

func (m *Module) forBooking(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	id, p, err := m.clientBooking(ctx, r)
	if err != nil {
		return err
	}
	fs, err := m.bookings.FactsFor(ctx, []uuid.UUID{id})
	if err != nil {
		return err
	}
	b := fs[id]
	if b == nil || b.ClientID != p.UserID {
		return response.NotFound()
	}
	x, err := scanRecord(m.deps.Tx.Conn(ctx).QueryRow(ctx, `SELECT `+recordCols+` FROM reviews WHERE booking_id = $1 AND status <> 'DELETED'`, id))
	if err != nil {
		return err
	}
	out := BookingReview{}
	if x != nil {
		out.Review = m.ownView(x)
	} else {
		blocked, until := reviewability(b, m.now())
		out.ReviewUntil = until
		if blocked == "" {
			out.CanReview = true
		} else {
			out.BlockedReason = &blocked
		}
	}
	response.OK(w, out, "")
	return nil
}

type createRequest struct {
	Rating          int     `json:"rating" validate:"required,min=1,max=5"`
	Professionalism int     `json:"professionalism" validate:"required,min=1,max=5"`
	Communication   int     `json:"communication" validate:"required,min=1,max=5"`
	Timeliness      int     `json:"timeliness" validate:"required,min=1,max=5"`
	Comment         *string `json:"comment"`
}

func commentError() error {
	return response.Validation([]response.FieldError{{Field: "comment", Code: "max", Message: "must be at most 2000 characters"}})
}

// create stores the only review of a completed booking. The body carries
// ratings and text only: who is reviewing whom comes from the booking.
func (m *Module) create(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	id, p, err := m.clientBooking(ctx, r)
	if err != nil {
		return err
	}
	var in createRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	var comment *string
	if in.Comment != nil {
		comment = cleanComment(*in.Comment)
		if comment != nil && utf8.RuneCountInString(*comment) > MaxCommentRunes {
			return commentError()
		}
	}
	fs, err := m.bookings.FactsFor(ctx, []uuid.UUID{id})
	if err != nil {
		return err
	}
	b := fs[id]
	if b == nil || b.ClientID != p.UserID {
		return response.NotFound()
	}
	switch blocked, _ := reviewability(b, m.now()); blocked {
	case BlockedNotCompleted:
		return response.NewError(http.StatusUnprocessableEntity, CodeBookingNotCompleted, "Only a completed consultation can be reviewed.")
	case BlockedWindowClosed:
		return response.NewError(http.StatusUnprocessableEntity, CodeWindowClosed, "Reviews can be written for 30 days after the consultation.")
	}
	reviewID, err := uuid.NewV7()
	if err != nil {
		return err
	}
	var x *record
	err = m.deps.Tx.WithTx(ctx, func(ctx context.Context) error {
		var err error
		x, err = scanRecord(m.deps.Tx.Conn(ctx).QueryRow(ctx, `
			INSERT INTO reviews (id, booking_id, client_id, lawyer_id, rating, professionalism_rating, communication_rating,
			                     timeliness_rating, comment, editable_until)
			VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)
			RETURNING `+recordCols, reviewID, id, b.ClientID, b.LawyerID, in.Rating, in.Professionalism, in.Communication, in.Timeliness,
			comment, m.now().Add(EditWindow)))
		if err != nil {
			return err
		}
		users, err := m.lawyers.UserIDsForProfiles(ctx, []uuid.UUID{b.LawyerID})
		if err != nil {
			return err
		}
		if user, ok := users[b.LawyerID]; ok {
			if err := m.deps.Notify.Notify(ctx, notify.Event{UserID: user, Type: notify.NewReview}); err != nil {
				return err
			}
		}
		// Ratings only: the text is the client's private opinion until published.
		return m.audit.Record(ctx, auditlog.Entry{Action: "review.created", ActorID: auditlog.ID(p.UserID), ActorRoles: p.RoleNames(),
			ResourceType: "review", ResourceID: auditlog.ID(reviewID),
			Changes: map[string]any{"booking_id": id, "lawyer_id": b.LawyerID, "rating": in.Rating}})
	})
	switch {
	case database.IsSQLState(err, database.SQLStateUniqueViolation):
		return response.Conflict(CodeExists, "You have already reviewed this consultation.")
	case database.IsSQLState(err, "23514"):
		// The database refused it (the booking changed, or a self-review).
		return response.NewError(http.StatusUnprocessableEntity, CodeBookingNotCompleted, "This consultation cannot be reviewed.")
	case err != nil:
		return err
	}
	response.Created(w, m.ownView(x), "Thank you for your review.")
	return nil
}

type editRequest struct {
	Rating          *int    `json:"rating" validate:"omitempty,min=1,max=5"`
	Professionalism *int    `json:"professionalism" validate:"omitempty,min=1,max=5"`
	Communication   *int    `json:"communication" validate:"omitempty,min=1,max=5"`
	Timeliness      *int    `json:"timeliness" validate:"omitempty,min=1,max=5"`
	Comment         *string `json:"comment"`
}

// edit changes the author's own review within the edit window. A review under
// moderation cannot be edited, so reported text cannot be swapped away.
func (m *Module) edit(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	id, err := validator.PathUUID(r, "reviewID")
	if err != nil {
		return err
	}
	p, err := authz.MustPrincipal(ctx)
	if err != nil {
		return err
	}
	var in editRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	var x *record
	err = m.deps.Tx.WithTx(ctx, func(ctx context.Context) error {
		cur, err := m.byID(ctx, id, true)
		if err != nil {
			return err
		}
		if cur == nil || cur.ClientID != p.UserID || cur.Status == StatusDeleted {
			return response.NotFound()
		}
		if cur.Status != StatusVisible {
			return response.Conflict(CodeNotEditable, "This review is being moderated and cannot be edited.")
		}
		var open bool
		if err := m.deps.Tx.Conn(ctx).QueryRow(ctx, `SELECT EXISTS (SELECT 1 FROM review_reports WHERE review_id = $1 AND status = 'OPEN')`, id).Scan(&open); err != nil {
			return err
		}
		if open {
			return response.Conflict(CodeNotEditable, "This review is being moderated and cannot be edited.")
		}
		if !m.now().Before(cur.EditableUntil) {
			return response.Conflict(CodeEditWindowClosed, "Reviews can be edited for 7 days after they are written.")
		}
		comment := cur.Comment
		if in.Comment != nil {
			comment = cleanComment(*in.Comment)
			if comment != nil && utf8.RuneCountInString(*comment) > MaxCommentRunes {
				return commentError()
			}
		}
		pick := func(v *int, old int16) int {
			if v != nil {
				return *v
			}
			return int(old)
		}
		rating := pick(in.Rating, cur.Rating)
		x, err = scanRecord(m.deps.Tx.Conn(ctx).QueryRow(ctx, `
			UPDATE reviews SET rating = $2, professionalism_rating = $3, communication_rating = $4, timeliness_rating = $5,
			       comment = $6, edited_at = $7
			 WHERE id = $1 RETURNING `+recordCols, id, rating, pick(in.Professionalism, cur.Professionalism),
			pick(in.Communication, cur.Communication), pick(in.Timeliness, cur.Time), comment, m.now()))
		if err != nil {
			return err
		}
		return m.audit.Record(ctx, auditlog.Entry{Action: "review.edited", ActorID: auditlog.ID(p.UserID), ActorRoles: p.RoleNames(),
			ResourceType: "review", ResourceID: auditlog.ID(id), Changes: map[string]any{"rating_from": cur.Rating, "rating_to": rating}})
	})
	if err != nil {
		return err
	}
	response.OK(w, m.ownView(x), "Review updated.")
	return nil
}

type reportRequest struct {
	ReasonCode string  `json:"reason_code" validate:"required,oneof=SPAM ABUSIVE FALSE_INFO PRIVACY OTHER"`
	Details    *string `json:"details" validate:"omitempty,max=1000"`
}

// mayReport limits who can report. The lawyer reviewed can, and so can clients
// who have completed a consultation. Other lawyers cannot, nor can new
// accounts, so neither competitors nor throwaway accounts can get a review
// hidden. Authors cannot report their own review.
func (m *Module) mayReport(ctx context.Context, p *authz.Principal, x *record) error {
	denied := func(msg string) error { return response.NewError(http.StatusForbidden, response.CodeForbidden, msg) }
	if p.UserID == x.ClientID {
		return denied("You cannot report your own review. You can edit it instead.")
	}
	if p.HasRole(authz.RoleLawyer) {
		id, err := m.lawyers.ProfileIDForUser(ctx, p.UserID)
		if err != nil {
			return err
		}
		if id != nil && *id == x.LawyerID {
			return nil
		}
		return denied("Lawyers can report only reviews of themselves.")
	}
	done, err := m.bookings.HasCompletedBooking(ctx, p.UserID)
	if err != nil {
		return err
	}
	if !done {
		return denied("You can report reviews after completing a consultation.")
	}
	return nil
}

// report records a report, once per person per review. Enough open reports
// hide the review until a moderator decides.
func (m *Module) report(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	id, err := validator.PathUUID(r, "reviewID")
	if err != nil {
		return err
	}
	p, err := authz.MustPrincipal(ctx)
	if err != nil {
		return err
	}
	var in reportRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	var details *string
	if in.Details != nil {
		details = cleanComment(*in.Details)
	}
	err = m.deps.Tx.WithTx(ctx, func(ctx context.Context) error {
		x, err := m.byID(ctx, id, true)
		if err != nil {
			return err
		}
		// Only what the public can see can be reported.
		if x == nil || x.Status != StatusVisible {
			return response.NotFound()
		}
		if err := m.mayReport(ctx, p, x); err != nil {
			return err
		}
		reportID, err := uuid.NewV7()
		if err != nil {
			return err
		}
		db := m.deps.Tx.Conn(ctx)
		if _, err := db.Exec(ctx, `INSERT INTO review_reports (id, review_id, reporter_id, reason_code, details)
			VALUES ($1, $2, $3, $4, $5)`, reportID, id, p.UserID, in.ReasonCode, details); err != nil {
			return err
		}
		if err := m.audit.Record(ctx, auditlog.Entry{Action: "review.reported", ActorID: auditlog.ID(p.UserID), ActorRoles: p.RoleNames(),
			ResourceType: "review", ResourceID: auditlog.ID(id), Changes: map[string]any{"reason_code": in.ReasonCode}}); err != nil {
			return err
		}
		var open int
		if err := db.QueryRow(ctx, `SELECT count(*) FROM review_reports WHERE review_id = $1 AND status = 'OPEN'`, id).Scan(&open); err != nil {
			return err
		}
		if open < AutoHideReports {
			return nil
		}
		if _, err := db.Exec(ctx, `UPDATE reviews SET status = 'HIDDEN_PENDING_REVIEW' WHERE id = $1`, id); err != nil {
			return err
		}
		return m.audit.Record(ctx, auditlog.Entry{Action: "review.auto_hidden", ResourceType: "review", ResourceID: auditlog.ID(id),
			Changes: map[string]any{"open_reports": open}})
	})
	if database.IsSQLState(err, database.SQLStateUniqueViolation) {
		return response.Conflict(CodeAlreadyReported, "You have already reported this review.")
	}
	if err != nil {
		return err
	}
	response.Created(w, map[string]string{"status": "RECEIVED"}, "Thank you. Our team will review your report.")
	return nil
}
