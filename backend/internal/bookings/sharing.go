package bookings

import "time"

// Sharing is what a booking lets its two parties share: chat messages
// (chat module) and documents (documents module). Both follow the same
// rules (docs/CHAT.md §2, docs/DOCUMENTS.md §2).
type Sharing struct {
	// Exists is false when the booking was never paid: nothing is shared.
	Exists bool
	// Open means both parties may add messages and files; otherwise what
	// was shared stays readable but nothing new can be added.
	Open bool
	// ClosesAt is when an open booking stops accepting new items, if known.
	ClosesAt *time.Time
	// Why tells why sharing is closed (when Exists and not Open).
	Why ClosedBecause
}

// ClosedBecause explains closed sharing.
type ClosedBecause int

// Reasons sharing is closed.
const (
	NotClosed ClosedBecause = iota
	// ClosedBookingEnded: cancelled, rejected, refunded or no-show.
	ClosedBookingEnded
	// ClosedWindowPassed: the sharing window after completion has passed.
	ClosedWindowPassed
)

// SharingFor applies the rules to a booking:
//
//   - never paid (unpaid holds, bookings cancelled before payment): none;
//   - paid and still to happen (CONFIRMED, ACCEPTED, RESCHEDULE_REQUESTED,
//     IN_PROGRESS): open;
//   - COMPLETED: open until window after completion, then closed;
//   - cancelled, rejected, refunded or no-show after payment: closed, with
//     what was shared still readable.
func SharingFor(f *Facts, now time.Time, window time.Duration) Sharing {
	if f.PaidAt == nil {
		return Sharing{}
	}
	switch f.Status {
	case StatusConfirmed, StatusAccepted, StatusRescheduleRequested, StatusInProgress:
		return Sharing{Exists: true, Open: true}
	case StatusCompleted:
		done := f.EndAt
		if f.CompletedAt != nil {
			done = *f.CompletedAt
		}
		closes := done.Add(window)
		if now.Before(closes) {
			return Sharing{Exists: true, Open: true, ClosesAt: &closes}
		}
		return Sharing{Exists: true, ClosesAt: &closes, Why: ClosedWindowPassed}
	default:
		return Sharing{Exists: true, Why: ClosedBookingEnded}
	}
}
