package consultations

import (
	"time"

	"github.com/trilineum/legaladvisory/backend/internal/bookings"
)

// Consultation statuses (docs/CONSULTATIONS.md §2).
const (
	StatusScheduled = "SCHEDULED"
	StatusStarted   = "STARTED"
	StatusCompleted = "COMPLETED"
	StatusCancelled = "CANCELLED"
	StatusNoShow    = "NO_SHOW"
)

// Modes.
const (
	ModeVideo    = "VIDEO"
	ModeAudio    = "AUDIO"
	ModeChat     = "CHAT"
	ModeInPerson = "IN_PERSON"
)

// Providers (consultation_sessions.provider).
const (
	ProviderLiveKit  = "LIVEKIT"
	ProviderChat     = "CHAT"
	ProviderInPerson = "IN_PERSON"
)

// providerFor returns how a mode is delivered.
func providerFor(mode string) string {
	switch mode {
	case ModeChat:
		return ProviderChat
	case ModeInPerson:
		return ProviderInPerson
	default:
		return ProviderLiveKit
	}
}

// statusOf derives the consultation status from its booking.
func statusOf(b *bookings.Facts) string {
	switch b.Status {
	case bookings.StatusInProgress:
		return StatusStarted
	case bookings.StatusCompleted:
		return StatusCompleted
	case bookings.StatusNoShow:
		return StatusNoShow
	case bookings.StatusCancelled, bookings.StatusRejected:
		return StatusCancelled
	case bookings.StatusRefundPending, bookings.StatusRefunded:
		if b.CancelledAt == nil && b.RejectedAt == nil {
			return StatusNoShow // only a no-show reaches a refund without either
		}
		return StatusCancelled
	default:
		return StatusScheduled
	}
}

// Why joining is not possible right now.
const (
	BlockedNone        = ""
	BlockedNotAccepted = "NOT_ACCEPTED" // the lawyer has not accepted yet
	BlockedTooEarly    = "TOO_EARLY"    // before the window opens
	BlockedTimePassed  = "TIME_PASSED"  // the window has closed
	BlockedFinished    = "FINISHED"     // completed, cancelled or no-show
)

// Window holds the configured join rules.
type Window struct {
	Early time.Duration
	Grace time.Duration
}

// JoinState is whether a booking's consultation can be joined at a moment.
type JoinState struct {
	Blocked  string
	OpensAt  time.Time
	ClosesAt time.Time
}

// Open reports whether joining is possible.
func (j JoinState) Open() bool { return j.Blocked == BlockedNone }

// joinState applies the join window:
//
//   - the room opens Early before the scheduled start, for an accepted booking;
//   - a consultation not yet started can be joined until the scheduled end
//     (a lawyer cannot start one after that);
//   - a started one can be joined until Grace after the scheduled end, so a
//     late or dropped participant can still get back in;
//   - anything else cannot be joined.
func (w Window) joinState(b *bookings.Facts, now time.Time) JoinState {
	j := JoinState{OpensAt: b.StartAt.Add(-w.Early), ClosesAt: b.EndAt.Add(w.Grace)}
	switch b.Status {
	case bookings.StatusConfirmed, bookings.StatusRescheduleRequested:
		j.Blocked = BlockedNotAccepted
	case bookings.StatusAccepted:
		switch {
		case now.Before(j.OpensAt):
			j.Blocked = BlockedTooEarly
		case !now.Before(b.EndAt):
			j.Blocked = BlockedTimePassed
		}
	case bookings.StatusInProgress:
		if !now.Before(j.ClosesAt) {
			j.Blocked = BlockedTimePassed
		}
	default:
		j.Blocked = BlockedFinished
	}
	return j
}

// lateThreshold and earlyThreshold ignore small differences (clock drift,
// a moment to connect).
const (
	lateThreshold  = time.Minute
	earlyThreshold = time.Minute
)

// lateBy is how late someone first joined (0 when on time or not joined).
func lateBy(b *bookings.Facts, firstJoined *time.Time) time.Duration {
	if firstJoined == nil {
		return 0
	}
	if d := firstJoined.Sub(b.StartAt); d > lateThreshold {
		return d
	}
	return 0
}

// leftEarlyBy is how long before the consultation ended someone left and
// stayed away (0 when they are still there, or left at the end). The end is
// the scheduled end, or the moment the lawyer completed it if sooner.
func leftEarlyBy(b *bookings.Facts, inRoom bool, lastLeft *time.Time) time.Duration {
	if inRoom || lastLeft == nil {
		return 0
	}
	end := b.EndAt
	if b.CompletedAt != nil && b.CompletedAt.Before(end) {
		end = *b.CompletedAt
	}
	if d := end.Sub(*lastLeft); d > earlyThreshold {
		return d
	}
	return 0
}

// Reasons a consultation is flagged for no-show handling.
const (
	ReviewClientAbsent = "CLIENT_ABSENT"
	ReviewLawyerAbsent = "LAWYER_ABSENT"
	ReviewBothAbsent   = "BOTH_ABSENT"
)

// reviewReason decides what happens to a consultation past its auto-complete
// time (BR-B7): "" when both attended (it auto-completes); otherwise who was
// absent. Money is not moved here: staff decide no-shows on this evidence.
func reviewReason(clientJoined, lawyerJoined bool) string {
	switch {
	case clientJoined && lawyerJoined:
		return ""
	case lawyerJoined:
		return ReviewClientAbsent
	case clientJoined:
		return ReviewLawyerAbsent
	default:
		return ReviewBothAbsent
	}
}
