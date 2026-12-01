package bookings

import (
	"context"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
)

// SweepResult counts what one sweep changed.
type SweepResult struct {
	HoldsExpired    int `json:"holds_expired"`
	AutoRejected    int `json:"auto_rejected"`
	ProposalsLapsed int `json:"proposals_lapsed"`
}

const sweepBatch = 200

// SweepInterval is how often the API process runs Sweep.
var SweepInterval = 30 * time.Second

// Sweep applies time-based transitions:
//
//   - unpaid holds past hold_expires_at        -> CANCELLED (by SYSTEM)
//   - paid bookings not accepted by accept_by  -> REJECTED, then REFUND_PENDING (full)
//   - reschedule requests unanswered for 24 h,
//     or within 1 h of the current start      -> back to the previous status
//
// Rows are claimed with FOR UPDATE SKIP LOCKED, so several API instances can
// sweep at once, and a booking being changed by a user is simply picked up
// next time. Each booking is handled in its own transaction.
func (m *Module) Sweep(ctx context.Context) (SweepResult, error) {
	var res SweepResult
	now := m.now()
	jobs := []struct {
		query string
		count *int
		apply func(context.Context, *record) error
	}{
		{`SELECT id FROM bookings WHERE status IN ('PENDING', 'PAYMENT_PENDING') AND hold_expires_at <= $1
		   ORDER BY hold_expires_at LIMIT $2 FOR UPDATE SKIP LOCKED`, &res.HoldsExpired, m.expireHold},
		{`SELECT id FROM bookings WHERE status = 'CONFIRMED' AND accept_by <= $1
		   ORDER BY accept_by LIMIT $2 FOR UPDATE SKIP LOCKED`, &res.AutoRejected, m.autoReject},
		{`SELECT id FROM bookings WHERE status = 'RESCHEDULE_REQUESTED'
		     AND (reschedule_requested_at <= $1::timestamptz - interval '24 hours' OR lower(scheduled_period) <= $1::timestamptz + interval '1 hour')
		   ORDER BY reschedule_requested_at LIMIT $2 FOR UPDATE SKIP LOCKED`, &res.ProposalsLapsed, m.lapseProposal},
	}
	for _, j := range jobs {
		for {
			n, err := m.sweepOne(ctx, j.query, now, j.apply)
			if err != nil {
				return res, err
			}
			*j.count += n
			if n == 0 {
				break
			}
		}
	}
	return res, m.sendReminders(ctx, now)
}

// sweepOne claims and transitions up to one batch, one booking per
// transaction. It returns how many bookings changed.
func (m *Module) sweepOne(ctx context.Context, query string, now time.Time, apply func(context.Context, *record) error) (int, error) {
	var ids []uuid.UUID
	err := m.deps.Tx.WithTx(ctx, func(ctx context.Context) error {
		rows, err := m.deps.Tx.Conn(ctx).Query(ctx, query, now, sweepBatch)
		if err != nil {
			return err
		}
		ids, err = pgx.CollectRows(rows, pgx.RowTo[uuid.UUID])
		return err
	})
	if err != nil {
		return 0, err
	}
	changed := 0
	for _, id := range ids {
		err := m.withLocked(ctx, id, func(ctx context.Context, b *record) error { return apply(ctx, b) })
		if err == nil {
			changed++
		}
	}
	return changed, nil
}

func (m *Module) expireHold(ctx context.Context, b *record) error {
	if (b.Status != StatusPending && b.Status != StatusPaymentPending) || b.HoldExpiresAt == nil || m.now().Before(*b.HoldExpiresAt) {
		return errSkip
	}
	reason := "hold expired before payment"
	return m.apply(ctx, b, systemActor, (&change{to: StatusCancelled, reason: &reason}).
		set("cancelled_at", m.now()).set("cancelled_by_role", "SYSTEM").set("cancellation_reason", reason))
}

func (m *Module) autoReject(ctx context.Context, b *record) error {
	if b.Status != StatusConfirmed || b.AcceptBy == nil || m.now().Before(*b.AcceptBy) {
		return errSkip
	}
	reason := "not accepted by the lawyer in time"
	if err := m.apply(ctx, b, systemActor, (&change{to: StatusRejected, reason: &reason}).
		set("rejected_at", m.now()).set("rejection_reason", reason)); err != nil {
		return err
	}
	return m.refund(ctx, b, b.Price.Total, "not accepted in time; refunded in full")
}

func (m *Module) lapseProposal(ctx context.Context, b *record) error {
	if b.Status != StatusRescheduleRequested || b.StatusBefore == nil {
		return errSkip
	}
	reason := "reschedule request lapsed"
	return m.apply(ctx, b, systemActor, (&change{to: *b.StatusBefore, reason: &reason}).clearProposal())
}

// errSkip leaves a booking unchanged (its state changed since it was claimed).
var errSkip = errNoChange{}

type errNoChange struct{}

func (errNoChange) Error() string { return "no change" }

// RunBackground implements module.Background: Sweep every SweepInterval.
func (m *Module) RunBackground(ctx context.Context) {
	t := time.NewTicker(SweepInterval)
	defer t.Stop()
	for {
		select {
		case <-ctx.Done():
			return
		case <-t.C:
			res, err := m.Sweep(ctx)
			switch {
			case err != nil && ctx.Err() == nil:
				m.deps.Logger.ErrorContext(ctx, "booking sweep failed", "error", err)
			case res.HoldsExpired+res.AutoRejected+res.ProposalsLapsed > 0:
				m.deps.Logger.InfoContext(ctx, "booking sweep", "holds_expired", res.HoldsExpired,
					"auto_rejected", res.AutoRejected, "proposals_lapsed", res.ProposalsLapsed)
			}
		}
	}
}
