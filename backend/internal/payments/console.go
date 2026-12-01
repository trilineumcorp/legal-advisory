package payments

import (
	"context"
	"net/http"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/pkg/listing"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// Admin console: payments (payment.read) and refunds (refund.read).
// Read-only; card details are never stored, so there are none to show.

// AdminPayment is a payment as staff see it.
type AdminPayment struct {
	ID                uuid.UUID  `json:"id"`
	BookingID         uuid.UUID  `json:"booking_id"`
	Provider          string     `json:"provider"` // CASHFREE, or RAZORPAY for payments made before the gateway changed
	ProviderOrderID   string     `json:"provider_order_id"`
	ProviderPaymentID *string    `json:"provider_payment_id"`
	Amount            int64      `json:"amount"`
	RefundedAmount    int64      `json:"refunded_amount"`
	Currency          string     `json:"currency"`
	Status            string     `json:"status"`
	Method            *string    `json:"method"`
	FailureCode       *string    `json:"failure_code"`
	FailedAttempts    int        `json:"failed_attempts"`
	CapturedAt        *time.Time `json:"captured_at"`
	CreatedAt         time.Time  `json:"created_at"`
}

var adminPaymentSorts = listing.Sorts{
	"-created": "created_at DESC, id DESC",
	"created":  "created_at, id",
	"-amount":  "amount DESC, id DESC",
	"amount":   "amount, id",
}

func (m *Module) adminListPayments(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	q, err := listing.Parse(r, adminPaymentSorts, "-created")
	if err != nil {
		return err
	}
	status, err := validator.QueryEnum(r, "status", StatusCreated, StatusAuthorized, StatusCaptured, StatusFailed, StatusRefundPending, StatusRefunded)
	if err != nil {
		return err
	}
	var where listing.Where
	if status != "" {
		where.Add("status = ?", status)
	}
	if q.Search != "" {
		where.Add("(provider_order_id ILIKE ? OR provider_payment_id ILIKE ?)", q.Like(), q.Like())
	}
	if raw := r.URL.Query().Get("booking_id"); raw != "" {
		id, err := uuid.Parse(raw)
		if err != nil {
			return response.Validation([]response.FieldError{{Field: "booking_id", Code: "uuid", Message: "must be a UUID"}})
		}
		where.Add("booking_id = ?", id)
	}
	var total int
	if err := m.db(ctx).QueryRow(ctx, `SELECT count(*) FROM payments`+where.SQL(), where.Args...).Scan(&total); err != nil {
		return err
	}
	rows, err := m.db(ctx).Query(ctx, `SELECT id, booking_id, provider, provider_order_id, provider_payment_id, amount, refunded_amount, currency, status,
		method, failure_code, failed_attempts, captured_at, created_at FROM payments`+where.SQL()+` ORDER BY `+q.OrderBy+where.Limit(q), where.Args...)
	if err != nil {
		return err
	}
	items, err := pgx.CollectRows(rows, pgx.RowToStructByPos[AdminPayment])
	if err != nil {
		return err
	}
	response.OK(w, listing.NewPage(q, items, total), "")
	return nil
}

// AdminRefund is a refund as staff see it.
type AdminRefund struct {
	ID            uuid.UUID  `json:"id"`
	PaymentID     uuid.UUID  `json:"payment_id"`
	BookingID     uuid.UUID  `json:"booking_id"`
	Amount        int64      `json:"amount"`
	Currency      string     `json:"currency"`
	ReasonCode    string     `json:"reason_code"`
	Status        string     `json:"status"`
	FailureReason *string    `json:"failure_reason"`
	CreatedAt     time.Time  `json:"created_at"`
	ProcessedAt   *time.Time `json:"processed_at"`
}

var adminRefundSorts = listing.Sorts{
	"-created": "created_at DESC, id DESC",
	"created":  "created_at, id",
	"-amount":  "amount DESC, id DESC",
}

func (m *Module) adminListRefunds(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	q, err := listing.Parse(r, adminRefundSorts, "-created")
	if err != nil {
		return err
	}
	status, err := validator.QueryEnum(r, "status", "REQUESTED", "INITIATED", "PROCESSED", "FAILED")
	if err != nil {
		return err
	}
	reason, err := validator.QueryEnum(r, "reason", "BOOKING_REFUND", "CLIENT_CANCEL", "LAWYER_CANCEL", "LAWYER_NO_SHOW", "ADMIN",
		"LATE_CAPTURE_CONFLICT", "AMOUNT_MISMATCH", "DUPLICATE_PAYMENT", "DISPUTE", "TECHNICAL_FAILURE")
	if err != nil {
		return err
	}
	var where listing.Where
	if status != "" {
		where.Add("status = ?", status)
	}
	if reason != "" {
		where.Add("reason_code = ?", reason)
	}
	var total int
	if err := m.db(ctx).QueryRow(ctx, `SELECT count(*) FROM refunds`+where.SQL(), where.Args...).Scan(&total); err != nil {
		return err
	}
	rows, err := m.db(ctx).Query(ctx, `SELECT id, payment_id, booking_id, amount, currency, reason_code, status, failure_reason, created_at, processed_at
		FROM refunds`+where.SQL()+` ORDER BY `+q.OrderBy+where.Limit(q), where.Args...)
	if err != nil {
		return err
	}
	items, err := pgx.CollectRows(rows, pgx.RowToStructByPos[AdminRefund])
	if err != nil {
		return err
	}
	response.OK(w, listing.NewPage(q, items, total), "")
	return nil
}

// RefundTotals sums processed refunds, optionally processed in [from, to).
func (m *Module) RefundTotals(ctx context.Context, from, to *time.Time) (amount int64, count int, err error) {
	q := `SELECT coalesce(sum(amount), 0), count(*) FROM refunds WHERE status = 'PROCESSED'`
	args := []any{}
	if from != nil {
		q += ` AND processed_at >= $1 AND processed_at < $2`
		args = append(args, *from, *to)
	}
	err = m.db(ctx).QueryRow(ctx, q, args...).Scan(&amount, &count)
	return amount, count, err
}
