package database

import (
	"context"

	"github.com/google/uuid"
)

// LockLawyerCalendar takes a transaction-scoped advisory lock on one lawyer's
// calendar. Booking creation and availability changes that could conflict
// with bookings (blocking a date or a slot, custom hours) take it first, so
// "check the slot is free, then write" happens one at a time per lawyer. The
// lock is released at COMMIT or ROLLBACK. It must be called inside a
// transaction; other lawyers are not affected.
//
// The exclusion constraint ex_bookings_no_overlap remains the final guarantee
// against double booking even for code paths that skip this lock.
func LockLawyerCalendar(ctx context.Context, db DBTX, lawyerID uuid.UUID) error {
	_, err := db.Exec(ctx, `SELECT pg_advisory_xact_lock(hashtextextended('lawyer-calendar:' || $1::text, 0))`, lawyerID)
	return err
}
