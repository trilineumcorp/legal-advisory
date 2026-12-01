package payouts

import (
	"context"
	"errors"
	"net/http"
	"strconv"
	"strings"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/database"
	"github.com/trilineum/legaladvisory/backend/pkg/notify"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// Payout statuses.
const (
	StatusPending    = "PENDING"
	StatusProcessing = "PROCESSING"
	StatusCompleted  = "COMPLETED"
	StatusFailed     = "FAILED"
	StatusReversed   = "REVERSED"
)

// AdminPayout is a payout as staff see it.
type AdminPayout struct {
	PayoutView
	LawyerID       uuid.UUID  `json:"lawyer_id"`
	LawyerName     string     `json:"lawyer_name"`
	Note           *string    `json:"note"`
	ReversalReason *string    `json:"reversal_reason"`
	CreatedBy      *uuid.UUID `json:"created_by"`
	ApprovedBy     *uuid.UUID `json:"approved_by"`
}

const adminPayoutCols = payoutViewCols + `, lawyer_id, note, reversal_reason, created_by, approved_by`

func scanAdminPayout(row pgx.Row) (*AdminPayout, error) {
	var p AdminPayout
	v := &p.PayoutView
	err := row.Scan(&v.ID, &v.Amount, &v.Currency, &v.Status, &v.UTR, &v.FailureReason, &v.CreatedAt, &v.ProcessingAt, &v.PaidAt,
		&v.FailedAt, &v.ReversedAt, &p.LawyerID, &p.Note, &p.ReversalReason, &p.CreatedBy, &p.ApprovedBy)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, nil
	}
	return &p, err
}

func (m *Module) payoutByID(ctx context.Context, id uuid.UUID, lock bool) (*AdminPayout, error) {
	q := `SELECT ` + adminPayoutCols + ` FROM payouts WHERE id = $1`
	if lock {
		q += ` FOR UPDATE`
	}
	return scanAdminPayout(m.deps.Tx.Conn(ctx).QueryRow(ctx, q, id))
}

func (m *Module) named(ctx context.Context, list []*AdminPayout) error {
	ids := make([]uuid.UUID, 0, len(list))
	for _, p := range list {
		ids = append(ids, p.LawyerID)
	}
	names, err := m.lawyers.DisplayNames(ctx, ids)
	for _, p := range list {
		p.LawyerName = names[p.LawyerID]
	}
	return err
}

// adminListPayouts lists payouts, newest first, optionally by ?status= and
// ?lawyer_id=.
func (m *Module) adminListPayouts(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	page, err := validator.ParsePage(r)
	if err != nil {
		return err
	}
	status, err := validator.QueryEnum(r, "status", StatusPending, StatusProcessing, StatusCompleted, StatusFailed, StatusReversed)
	if err != nil {
		return err
	}
	args := []any{page.Limit + 1}
	var where []string
	if status != "" {
		args = append(args, status)
		where = append(where, `status = $2`)
	}
	if raw := r.URL.Query().Get("lawyer_id"); raw != "" {
		id, err := uuid.Parse(raw)
		if err != nil {
			return response.Validation([]response.FieldError{{Field: "lawyer_id", Code: "uuid", Message: "must be a UUID"}})
		}
		args = append(args, id)
		where = append(where, `lawyer_id = $`+strconv.Itoa(len(args)))
	}
	if page.Cursor != "" {
		t, id, err := decodeCursor(page.Cursor)
		if err != nil {
			return err
		}
		args = append(args, t, id)
		where = append(where, `(created_at, id) < ($`+strconv.Itoa(len(args)-1)+`, $`+strconv.Itoa(len(args))+`)`)
	}
	q := `SELECT ` + adminPayoutCols + ` FROM payouts`
	if len(where) > 0 {
		q += ` WHERE ` + strings.Join(where, " AND ")
	}
	rows, err := m.deps.Tx.Conn(ctx).Query(ctx, q+` ORDER BY created_at DESC, id DESC LIMIT $1`, args...)
	if err != nil {
		return err
	}
	var list []*AdminPayout
	for rows.Next() {
		p, err := scanAdminPayout(rows)
		if err != nil {
			rows.Close()
			return err
		}
		list = append(list, p)
	}
	rows.Close()
	if err := rows.Err(); err != nil {
		return err
	}
	var next *string
	if len(list) > page.Limit {
		list = list[:page.Limit]
		c := encodeCursor(list[len(list)-1].CreatedAt, list[len(list)-1].ID)
		next = &c
	}
	if err := m.named(ctx, list); err != nil {
		return err
	}
	if list == nil {
		list = []*AdminPayout{}
	}
	response.OK(w, map[string]any{"items": list, "next_cursor": next}, "")
	return nil
}

// adminLawyerEarnings shows staff a lawyer's balances before paying them.
func (m *Module) adminLawyerEarnings(w http.ResponseWriter, r *http.Request) error {
	id, err := validator.PathUUID(r, "lawyerID")
	if err != nil {
		return err
	}
	out, err := m.summary(r.Context(), id)
	if err != nil {
		return err
	}
	response.OK(w, out, "")
	return nil
}

type createPayoutRequest struct {
	LawyerID uuid.UUID `json:"lawyer_id" validate:"required"`
	// Amount defaults to the whole available balance.
	Amount         *int64  `json:"amount" validate:"omitempty,min=1"`
	Note           *string `json:"note" validate:"omitempty,max=1000"`
	IdempotencyKey string  `json:"idempotency_key" validate:"required,min=8,max=128"`
}

// lockLawyer serialises balance-changing work for one lawyer.
func (m *Module) lockLawyer(ctx context.Context, lawyerID uuid.UUID) error {
	_, err := m.deps.Tx.Conn(ctx).Exec(ctx, `SELECT pg_advisory_xact_lock(hashtextextended('payout:' || $1::text, 0))`, lawyerID)
	return err
}

// adminCreatePayout sets money aside for a payout (PENDING). The amount is
// checked against the available balance here, under a per-lawyer lock, and
// again by the database at commit.
//
//	DEBIT  LAWYER_AVAILABLE  amount
//	CREDIT LAWYER_IN_PAYOUT  amount  (PAYOUT)
func (m *Module) adminCreatePayout(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	p, err := m.principal(r)
	if err != nil {
		return err
	}
	var in createPayoutRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	var out *AdminPayout
	created := false
	err = m.deps.Tx.WithTx(ctx, func(ctx context.Context) error {
		existing, err := scanAdminPayout(m.deps.Tx.Conn(ctx).QueryRow(ctx, `SELECT `+adminPayoutCols+` FROM payouts WHERE idempotency_key = $1`,
			in.IdempotencyKey))
		if err != nil {
			return err
		}
		if existing != nil {
			if existing.LawyerID != in.LawyerID {
				return response.NewError(http.StatusUnprocessableEntity, CodeIdempotencyUsed, "This idempotency key was used for another payout.")
			}
			out = existing
			return nil
		}
		if err := m.lockLawyer(ctx, in.LawyerID); err != nil {
			return err
		}
		b, err := m.balances(ctx, in.LawyerID)
		if err != nil {
			return err
		}
		amount := b.Available
		if in.Amount != nil {
			amount = *in.Amount
		}
		switch {
		case b.Available <= 0:
			return response.NewError(http.StatusUnprocessableEntity, CodeNothingToPay, "This lawyer has no available balance to pay out.")
		case amount > b.Available:
			return response.NewError(http.StatusUnprocessableEntity, CodeExceedsBalance, "The amount is more than the available balance.").
				WithDetails("available", b.Available)
		}
		id, err := uuid.NewV7()
		if err != nil {
			return err
		}
		if _, err := m.deps.Tx.Conn(ctx).Exec(ctx, `INSERT INTO payouts (id, lawyer_id, amount, status, created_by, note, idempotency_key)
			VALUES ($1, $2, $3, 'PENDING', $4, $5, $6)`, id, in.LawyerID, amount, p.UserID, in.Note, in.IdempotencyKey); err != nil {
			return err
		}
		lawyer := in.LawyerID
		if _, err := m.post(ctx, journal{Key: "payout:" + id.String(), Payout: &id, CreatedBy: &p.UserID, Lines: []line{
			{AccountLawyerAvailable, &lawyer, debit, amount, EventPayout},
			{AccountLawyerInPayout, &lawyer, credit, amount, EventPayout},
		}}); err != nil {
			return err
		}
		if err := m.audit.Record(ctx, auditlog.Entry{Action: "payout.created", ActorID: auditlog.ID(p.UserID), ActorRoles: p.RoleNames(),
			ResourceType: "payout", ResourceID: auditlog.ID(id), Changes: map[string]any{"lawyer_id": lawyer, "amount": amount}}); err != nil {
			return err
		}
		created = true
		out, err = m.payoutByID(ctx, id, false)
		return err
	})
	if database.IsSQLState(err, database.SQLStateForeignKeyViolation) {
		return response.NotFound()
	}
	if err != nil {
		return err
	}
	if err := m.named(ctx, []*AdminPayout{out}); err != nil {
		return err
	}
	if created {
		response.Created(w, out, "Payout created.")
	} else {
		response.OK(w, out, "")
	}
	return nil
}

// transition changes a payout's status with the row locked, posts what the
// change means for the ledger, audits it and tells the lawyer when it ends.
func (m *Module) transition(w http.ResponseWriter, r *http.Request, fn func(ctx context.Context, p *authz.Principal, po *AdminPayout) (string, error)) error {
	ctx := r.Context()
	id, err := validator.PathUUID(r, "payoutID")
	if err != nil {
		return err
	}
	p, err := m.principal(r)
	if err != nil {
		return err
	}
	var out *AdminPayout
	err = m.deps.Tx.WithTx(ctx, func(ctx context.Context) error {
		po, err := m.payoutByID(ctx, id, true)
		if err != nil {
			return err
		}
		if po == nil {
			return response.NotFound()
		}
		from := po.Status
		to, err := fn(ctx, p, po)
		if err != nil {
			return err
		}
		if err := m.audit.Record(ctx, auditlog.Entry{Action: "payout." + strings.ToLower(to), ActorID: auditlog.ID(p.UserID),
			ActorRoles: p.RoleNames(), ResourceType: "payout", ResourceID: auditlog.ID(id),
			Changes: map[string]any{"from": from, "to": to, "amount": po.Amount, "lawyer_id": po.LawyerID}}); err != nil {
			return err
		}
		if to != StatusProcessing {
			users, err := m.lawyers.UserIDsForProfiles(ctx, []uuid.UUID{po.LawyerID})
			if err != nil {
				return err
			}
			if user, ok := users[po.LawyerID]; ok {
				if err := m.deps.Notify.Notify(ctx, notify.Event{UserID: user, Type: notify.PayoutUpdate}); err != nil {
					return err
				}
			}
		}
		out, err = m.payoutByID(ctx, id, false)
		return err
	})
	if err != nil {
		return err
	}
	if err := m.named(ctx, []*AdminPayout{out}); err != nil {
		return err
	}
	response.OK(w, out, "")
	return nil
}

func errPayoutTransition(from, to string) error {
	return response.Conflict(CodeInvalidPayout, "This payout is "+from+"; it cannot become "+to+".")
}

// adminPayoutProcessing records that the money has been sent to the bank. A
// different person from the one who created the payout must do it.
func (m *Module) adminPayoutProcessing(w http.ResponseWriter, r *http.Request) error {
	return m.transition(w, r, func(ctx context.Context, p *authz.Principal, po *AdminPayout) (string, error) {
		if po.Status != StatusPending {
			return "", errPayoutTransition(po.Status, StatusProcessing)
		}
		if po.CreatedBy != nil && *po.CreatedBy == p.UserID {
			return "", response.NewError(http.StatusForbidden, CodeSamePerson, "Another person must send a payout you created.")
		}
		now := m.now()
		_, err := m.deps.Tx.Conn(ctx).Exec(ctx, `UPDATE payouts SET status = 'PROCESSING', approved_by = $2, approved_at = $3, processing_at = $3
			WHERE id = $1`, po.ID, p.UserID, now)
		return StatusProcessing, err
	})
}

type completeRequest struct {
	UTR string `json:"utr" validate:"required,alphanum,min=6,max=40"`
}

// adminPayoutComplete records that the bank paid the lawyer.
//
//	DEBIT  LAWYER_IN_PAYOUT  amount  (PAYOUT)
//	CREDIT PLATFORM_CASH     amount
func (m *Module) adminPayoutComplete(w http.ResponseWriter, r *http.Request) error {
	var in completeRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	return m.transition(w, r, func(ctx context.Context, p *authz.Principal, po *AdminPayout) (string, error) {
		if po.Status != StatusProcessing {
			return "", errPayoutTransition(po.Status, StatusCompleted)
		}
		if _, err := m.deps.Tx.Conn(ctx).Exec(ctx, `UPDATE payouts SET status = 'COMPLETED', paid_at = $2, utr = $3 WHERE id = $1`,
			po.ID, m.now(), in.UTR); err != nil {
			return "", err
		}
		lawyer := po.LawyerID
		_, err := m.post(ctx, journal{Key: "payout-completed:" + po.ID.String(), Payout: &po.ID, CreatedBy: &p.UserID, Lines: []line{
			{AccountLawyerInPayout, &lawyer, debit, po.Amount, EventPayout},
			{AccountCash, nil, credit, po.Amount, EventPayout},
		}})
		return StatusCompleted, err
	})
}

type reasonRequest struct {
	Reason string `json:"reason" validate:"required,min=5,max=1000"`
}

// adminPayoutFail records that a payout was not paid; the money becomes
// available again.
//
//	DEBIT  LAWYER_IN_PAYOUT  amount
//	CREDIT LAWYER_AVAILABLE  amount  (PAYOUT_FAILED)
func (m *Module) adminPayoutFail(w http.ResponseWriter, r *http.Request) error {
	var in reasonRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	return m.transition(w, r, func(ctx context.Context, p *authz.Principal, po *AdminPayout) (string, error) {
		if po.Status != StatusPending && po.Status != StatusProcessing {
			return "", errPayoutTransition(po.Status, StatusFailed)
		}
		if _, err := m.deps.Tx.Conn(ctx).Exec(ctx, `UPDATE payouts SET status = 'FAILED', failed_at = $2, failure_reason = $3 WHERE id = $1`,
			po.ID, m.now(), strings.TrimSpace(in.Reason)); err != nil {
			return "", err
		}
		lawyer := po.LawyerID
		_, err := m.post(ctx, journal{Key: "payout-failed:" + po.ID.String(), Payout: &po.ID, CreatedBy: &p.UserID, Lines: []line{
			{AccountLawyerInPayout, &lawyer, debit, po.Amount, EventPayoutFailed},
			{AccountLawyerAvailable, &lawyer, credit, po.Amount, EventPayoutFailed},
		}})
		return StatusFailed, err
	})
}

// adminPayoutReverse records that a completed payout came back (the bank
// returned it); the money is owed to the lawyer again.
//
//	DEBIT  PLATFORM_CASH     amount
//	CREDIT LAWYER_AVAILABLE  amount  (PAYOUT_REVERSED)
func (m *Module) adminPayoutReverse(w http.ResponseWriter, r *http.Request) error {
	var in reasonRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	return m.transition(w, r, func(ctx context.Context, p *authz.Principal, po *AdminPayout) (string, error) {
		if po.Status != StatusCompleted {
			return "", errPayoutTransition(po.Status, StatusReversed)
		}
		if _, err := m.deps.Tx.Conn(ctx).Exec(ctx, `UPDATE payouts SET status = 'REVERSED', reversed_at = $2, reversal_reason = $3 WHERE id = $1`,
			po.ID, m.now(), strings.TrimSpace(in.Reason)); err != nil {
			return "", err
		}
		lawyer := po.LawyerID
		_, err := m.post(ctx, journal{Key: "payout-reversed:" + po.ID.String(), Payout: &po.ID, CreatedBy: &p.UserID, Lines: []line{
			{AccountCash, nil, debit, po.Amount, EventPayoutReversed},
			{AccountLawyerAvailable, &lawyer, credit, po.Amount, EventPayoutReversed},
		}})
		return StatusReversed, err
	})
}

type adjustRequest struct {
	// Amount in paise: positive pays the lawyer more, negative recovers money.
	Amount         int64  `json:"amount" validate:"required,ne=0,min=-100000000,max=100000000"`
	Reason         string `json:"reason" validate:"required,min=10,max=1000"`
	IdempotencyKey string `json:"idempotency_key" validate:"required,min=8,max=128"`
}

// adminAdjust corrects a lawyer's available balance with a new entry and a
// reason; nothing earlier is changed.
//
//	amount > 0: DEBIT PLATFORM_ADJUSTMENTS, CREDIT LAWYER_AVAILABLE
//	amount < 0: DEBIT LAWYER_AVAILABLE, CREDIT PLATFORM_ADJUSTMENTS
func (m *Module) adminAdjust(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	lawyerID, err := validator.PathUUID(r, "lawyerID")
	if err != nil {
		return err
	}
	p, err := m.principal(r)
	if err != nil {
		return err
	}
	var in adjustRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	reason := strings.TrimSpace(in.Reason)
	toLawyer, toPlatform := credit, debit
	amount := in.Amount
	if amount < 0 {
		toLawyer, toPlatform, amount = debit, credit, -amount
	}
	err = m.deps.Tx.WithTx(ctx, func(ctx context.Context) error {
		if err := m.lockLawyer(ctx, lawyerID); err != nil {
			return err
		}
		posted, err := m.post(ctx, journal{Key: "adjustment:" + lawyerID.String() + ":" + in.IdempotencyKey, Description: &reason, CreatedBy: &p.UserID,
			Lines: []line{
				{AccountLawyerAvailable, &lawyerID, toLawyer, amount, EventAdjustment},
				{AccountAdjustments, nil, toPlatform, amount, EventAdjustment},
			}})
		if err != nil || !posted {
			return err
		}
		return m.audit.Record(ctx, auditlog.Entry{Action: "ledger.adjustment", ActorID: auditlog.ID(p.UserID), ActorRoles: p.RoleNames(),
			ResourceType: "lawyer", ResourceID: auditlog.ID(lawyerID), Reason: reason, Changes: map[string]any{"amount": in.Amount}})
	})
	if database.IsSQLState(err, database.SQLStateForeignKeyViolation) {
		return response.NotFound()
	}
	if err != nil {
		return err
	}
	out, err := m.summary(ctx, lawyerID)
	if err != nil {
		return err
	}
	response.OK(w, out, "Adjustment recorded.")
	return nil
}
