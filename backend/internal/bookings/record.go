package bookings

import (
	"context"
	"errors"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/pkg/pricing"
)

// record is a booking row as the engine works with it.
type record struct {
	ID, ClientID, LawyerID, LawyerServiceID uuid.UUID
	Reference, Status, Mode, ServiceTitle   string
	Start, End, BlockEnd                    time.Time
	HoldExpiresAt, PaidAt, AcceptBy         *time.Time
	AcceptedAt, RejectedAt, StartedAt       *time.Time
	CompletedAt, CancelledAt, RefundedAt    *time.Time
	CancelledBy, CancellationReason         *string
	RejectionReason, PaymentReference       *string
	Price                                   pricing.ClientPrice
	RefundAmount                            int64
	Policy                                  []byte
	RescheduleCount                         int
	ProposedStart, ProposedEnd              *time.Time
	ProposedBy, ProposalReason              *string
	ProposedAt                              *time.Time
	StatusBefore                            *string
	IdempotencyKey                          string
	CreatedAt, UpdatedAt                    time.Time
}

const recordCols = `id, client_id, lawyer_id, lawyer_service_id, reference, status, mode, coalesce(service_snapshot->>'title', ''),
	lower(scheduled_period), upper(scheduled_period), upper(blocking_period),
	hold_expires_at, paid_at, accept_by, accepted_at, rejected_at, started_at, completed_at, cancelled_at, refunded_at,
	cancelled_by_role, cancellation_reason, rejection_reason, payment_reference,
	price_amount, platform_fee_amount, tax_amount, total_amount, currency, refund_amount, cancellation_policy_snapshot,
	reschedule_count, lower(reschedule_period), upper(reschedule_period), reschedule_requested_by, reschedule_reason,
	reschedule_requested_at, status_before_reschedule, idempotency_key, created_at, updated_at`

func scanRecord(row pgx.Row) (*record, error) { return scanRecordWith(row) }

// scanRecordWith scans [recordCols] followed by [extra] columns.
func scanRecordWith(row pgx.Row, extra ...any) (*record, error) {
	var b record
	var count int16
	dest := []any{&b.ID, &b.ClientID, &b.LawyerID, &b.LawyerServiceID, &b.Reference, &b.Status, &b.Mode, &b.ServiceTitle,
		&b.Start, &b.End, &b.BlockEnd,
		&b.HoldExpiresAt, &b.PaidAt, &b.AcceptBy, &b.AcceptedAt, &b.RejectedAt, &b.StartedAt, &b.CompletedAt, &b.CancelledAt, &b.RefundedAt,
		&b.CancelledBy, &b.CancellationReason, &b.RejectionReason, &b.PaymentReference,
		&b.Price.ConsultationFee, &b.Price.PlatformFee, &b.Price.Tax, &b.Price.Total, &b.Price.Currency, &b.RefundAmount, &b.Policy,
		&count, &b.ProposedStart, &b.ProposedEnd, &b.ProposedBy, &b.ProposalReason,
		&b.ProposedAt, &b.StatusBefore, &b.IdempotencyKey, &b.CreatedAt, &b.UpdatedAt}
	err := row.Scan(append(dest, extra...)...)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, nil
	}
	b.RescheduleCount = int(count)
	return &b, err
}

// load reads a booking; lock takes the row lock for a state change.
func (m *Module) load(ctx context.Context, id uuid.UUID, lock bool) (*record, error) {
	q := `SELECT ` + recordCols + ` FROM bookings WHERE id = $1`
	if lock {
		q += ` FOR UPDATE`
	}
	return scanRecord(m.deps.Tx.Conn(ctx).QueryRow(ctx, q, id))
}

// Party is who is looking at or acting on a booking.
type Party string

// Parties.
const (
	PartyClient Party = "CLIENT"
	PartyLawyer Party = "LAWYER"
)

// Booking is a booking as its client or lawyer sees it. The platform's
// commission is never part of it.
type Booking struct {
	ID              uuid.UUID           `json:"id"`
	Reference       string              `json:"reference"`
	Status          string              `json:"status"`
	LawyerID        uuid.UUID           `json:"lawyer_id"`
	LawyerName      string              `json:"lawyer_name"`
	ClientName      *string             `json:"client_name"` // shown to the lawyer only
	LawyerServiceID uuid.UUID           `json:"lawyer_service_id"`
	ServiceTitle    string              `json:"service_title"`
	Mode            string              `json:"mode"`
	StartAt         time.Time           `json:"start_at"`
	EndAt           time.Time           `json:"end_at"`
	HoldExpiresAt   *time.Time          `json:"hold_expires_at"`
	AcceptBy        *time.Time          `json:"accept_by"`
	Price           pricing.ClientPrice `json:"price"`
	RefundAmount    int64               `json:"refund_amount"`
	Cancellation    *Cancellation       `json:"cancellation"`
	RejectionReason *string             `json:"rejection_reason"`
	Reschedule      *Proposal           `json:"reschedule"`
	RescheduleCount int                 `json:"reschedule_count"`
	PaidAt          *time.Time          `json:"paid_at"`
	AcceptedAt      *time.Time          `json:"accepted_at"`
	StartedAt       *time.Time          `json:"started_at"`
	CompletedAt     *time.Time          `json:"completed_at"`
	RefundedAt      *time.Time          `json:"refunded_at"`
	AllowedActions  []string            `json:"allowed_actions"`
	CreatedAt       time.Time           `json:"created_at"`
	clientID        uuid.UUID
	idempotencyKey  string
}

// Cancellation describes who cancelled and why.
type Cancellation struct {
	By     string    `json:"by"`
	Reason *string   `json:"reason"`
	At     time.Time `json:"at"`
}

// Proposal is an open reschedule request.
type Proposal struct {
	StartAt     time.Time `json:"start_at"`
	EndAt       time.Time `json:"end_at"`
	RequestedBy string    `json:"requested_by"`
	RequestedAt time.Time `json:"requested_at"`
	Reason      *string   `json:"reason"`
}

func utc(t *time.Time) *time.Time {
	if t == nil {
		return nil
	}
	u := t.UTC()
	return &u
}

// view renders a booking for one party.
func (b *record) view(p Party, now time.Time, lawyerName string, clientName *string) *Booking {
	v := &Booking{ID: b.ID, Reference: b.Reference, Status: b.Status, LawyerID: b.LawyerID, LawyerName: lawyerName,
		LawyerServiceID: b.LawyerServiceID, ServiceTitle: b.ServiceTitle, Mode: b.Mode, StartAt: b.Start.UTC(), EndAt: b.End.UTC(),
		HoldExpiresAt: utc(b.HoldExpiresAt), AcceptBy: utc(b.AcceptBy), Price: b.Price, RefundAmount: b.RefundAmount,
		RejectionReason: b.RejectionReason, RescheduleCount: b.RescheduleCount, PaidAt: utc(b.PaidAt),
		AcceptedAt: utc(b.AcceptedAt), StartedAt: utc(b.StartedAt), CompletedAt: utc(b.CompletedAt), RefundedAt: utc(b.RefundedAt),
		AllowedActions: b.allowedActions(p, now), CreatedAt: b.CreatedAt.UTC(), clientID: b.ClientID, idempotencyKey: b.IdempotencyKey}
	if p == PartyLawyer {
		v.ClientName = clientName
	}
	if b.CancelledAt != nil && b.CancelledBy != nil {
		v.Cancellation = &Cancellation{By: *b.CancelledBy, Reason: b.CancellationReason, At: b.CancelledAt.UTC()}
	}
	if b.ProposedStart != nil && b.ProposedEnd != nil && b.ProposedBy != nil && b.ProposedAt != nil {
		v.Reschedule = &Proposal{StartAt: b.ProposedStart.UTC(), EndAt: b.ProposedEnd.UTC(), RequestedBy: *b.ProposedBy,
			RequestedAt: b.ProposedAt.UTC(), Reason: b.ProposalReason}
	}
	return v
}

// Actions a party may take (shown to the app; every action re-checks on the server).
const (
	ActionCancel            = "cancel"
	ActionReschedule        = "reschedule"
	ActionRespondReschedule = "respond_reschedule"
	ActionAccept            = "accept"
	ActionReject            = "reject"
	ActionStart             = "start"
	ActionComplete          = "complete"
)

func (b *record) allowedActions(p Party, now time.Time) []string {
	out := []string{}
	beforeStart := now.Before(b.Start)
	if beforeStart && holdsTime(b.Status) && b.Status != StatusInProgress {
		out = append(out, ActionCancel)
	}
	if (b.Status == StatusConfirmed || b.Status == StatusAccepted) && b.RescheduleCount < maxReschedules && b.Start.Sub(now) > rescheduleCutoff {
		out = append(out, ActionReschedule)
	}
	if b.Status == StatusRescheduleRequested && b.ProposedBy != nil {
		out = append(out, ActionRespondReschedule)
	}
	if p == PartyLawyer {
		if b.Status == StatusConfirmed && beforeStart {
			out = append(out, ActionAccept)
		}
		if (b.Status == StatusPending || b.Status == StatusPaymentPending || b.Status == StatusConfirmed) && beforeStart {
			out = append(out, ActionReject)
		}
		if b.Status == StatusAccepted && !now.Before(b.Start.Add(-startEarly)) && now.Before(b.End) {
			out = append(out, ActionStart)
		}
		if b.Status == StatusInProgress {
			out = append(out, ActionComplete)
		}
	}
	return out
}
