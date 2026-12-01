package consultations

import (
	"context"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/internal/bookings"
	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
)

// SweepResult counts what one sweep did.
type SweepResult struct {
	Closed    int
	Completed int
	Flagged   int
}

const sweepBatch = 200

// Sweep closes rooms that are over, completes attended consultations left
// open past the auto-complete time, and flags the rest (BR-B7). Every step
// is safe to repeat and to run on several instances.
func (m *Module) Sweep(ctx context.Context) (SweepResult, error) {
	var res SweepResult
	closed, err := m.closeFinished(ctx)
	res.Closed = closed
	if err != nil {
		return res, err
	}
	res.Completed, res.Flagged, err = m.settleOverdue(ctx)
	return res, err
}

// closeFinished ends sessions whose booking finished or whose window closed.
func (m *Module) closeFinished(ctx context.Context) (int, error) {
	rows, err := m.db(ctx).Query(ctx, `SELECT `+sessionCols+` FROM consultation_sessions
		 WHERE ended_at IS NULL ORDER BY created_at LIMIT $1`, sweepBatch)
	if err != nil {
		return 0, err
	}
	sessions, err := pgx.CollectRows(rows, func(r pgx.CollectableRow) (*session, error) { return scanSession(r) })
	if err != nil {
		return 0, err
	}
	ids := make([]uuid.UUID, len(sessions))
	for i, s := range sessions {
		ids[i] = s.BookingID
	}
	facts, err := m.opts.Bookings.FactsFor(ctx, ids)
	if err != nil {
		return 0, err
	}
	now, closed := m.now(), 0
	for _, s := range sessions {
		b := facts[s.BookingID]
		if b == nil || !m.isOver(b, now) {
			continue
		}
		if err := m.closeSession(ctx, s); err != nil {
			// The room could not be closed: try again next time.
			m.log.WarnContext(ctx, "consultation room not closed", "booking_id", s.BookingID.String(), "error", err)
			continue
		}
		closed++
	}
	return closed, nil
}

// isOver reports whether nobody can join any more.
func (m *Module) isOver(b *bookings.Facts, now time.Time) bool {
	switch m.window.joinState(b, now).Blocked {
	case BlockedFinished, BlockedTimePassed:
		return true
	}
	return false
}

// closeSession disconnects everyone from the room, closes open attendance
// and marks the session ended.
func (m *Module) closeSession(ctx context.Context, s *session) error {
	if s.EndedAt != nil {
		return nil
	}
	if s.RoomName != nil && m.rooms != nil {
		if err := m.rooms.DeleteRoom(ctx, *s.RoomName); err != nil {
			return err
		}
	}
	now := m.now()
	return m.deps.Tx.WithTx(ctx, func(ctx context.Context) error {
		locked, err := m.sessionFor(ctx, s.BookingID, true)
		if err != nil || locked == nil || locked.EndedAt != nil {
			return err
		}
		if err := m.closeBothPresences(ctx, locked, now); err != nil {
			return err
		}
		_, err = m.db(ctx).Exec(ctx, `UPDATE consultation_sessions SET ended_at = $2 WHERE id = $1`, locked.ID, now)
		return err
	})
}

// settleOverdue handles bookings still open past the auto-complete time:
// both attended → completed; otherwise flagged for staff, with who was
// absent. No money moves here (no-shows decide refunds; staff decide those).
func (m *Module) settleOverdue(ctx context.Context) (completed, flagged int, err error) {
	before := m.now().Add(-m.after)
	var after uuid.UUID
	for {
		ids, err := m.opts.Bookings.EndedUnfinished(ctx, before, after, sweepBatch)
		if err != nil {
			return completed, flagged, err
		}
		if len(ids) == 0 {
			return completed, flagged, nil
		}
		after = ids[len(ids)-1]
		facts, err := m.opts.Bookings.FactsFor(ctx, ids)
		if err != nil {
			return completed, flagged, err
		}
		for _, id := range ids {
			b := facts[id]
			if b == nil {
				continue
			}
			s, err := m.ensureSession(ctx, id, b.Mode)
			if err != nil {
				return completed, flagged, err
			}
			if s.ReviewReason != nil {
				continue // already with staff
			}
			reason := reviewReason(s.Client.JoinedAt != nil, s.Lawyer.JoinedAt != nil)
			if reason == "" {
				if err := m.opts.Bookings.AutoComplete(ctx, id); err != nil {
					m.log.WarnContext(ctx, "consultation not auto-completed", "booking_id", id.String(), "error", err)
					continue
				}
				completed++
				continue
			}
			if err := m.flag(ctx, s, reason); err != nil {
				return completed, flagged, err
			}
			flagged++
		}
	}
}

func (m *Module) flag(ctx context.Context, s *session, reason string) error {
	return m.deps.Tx.WithTx(ctx, func(ctx context.Context) error {
		tag, err := m.db(ctx).Exec(ctx, `UPDATE consultation_sessions SET review_reason = $2, review_flagged_at = $3
			 WHERE id = $1 AND review_reason IS NULL`, s.ID, reason, m.now())
		if err != nil || tag.RowsAffected() == 0 {
			return err
		}
		return m.audit.Record(ctx, auditlog.Entry{Action: "consultation.flagged", ResourceType: "booking", ResourceID: auditlog.ID(s.BookingID),
			Changes: map[string]any{"reason": reason}})
	})
}
