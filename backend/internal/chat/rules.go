package chat

import (
	"strconv"
	"time"

	"github.com/trilineum/legaladvisory/backend/internal/bookings"
)

// Conversation statuses.
const (
	StatusOpen     = "OPEN"
	StatusReadOnly = "READ_ONLY"
)

// Participant roles.
const (
	RoleClient = "CLIENT"
	RoleLawyer = "LAWYER"
)

// availability is what the booking allows for its conversation.
type availability struct {
	// Exists is false when the booking has no chat at all (never paid).
	Exists bool
	// Status is OPEN (both parties may write) or READ_ONLY (history only).
	Status string
	// ClosesAt is when an OPEN conversation becomes read-only, if known.
	ClosesAt *time.Time
	// Reason explains a READ_ONLY status to the user.
	Reason string
}

// chatAvailability applies the booking's sharing rules to its conversation
// (docs/CHAT.md §2, [bookings.SharingFor]).
func chatAvailability(b *bookings.Facts, now time.Time, window time.Duration) availability {
	sh := bookings.SharingFor(b, now, window)
	a := availability{Exists: sh.Exists, Status: StatusReadOnly, ClosesAt: sh.ClosesAt}
	switch {
	case !sh.Exists:
		return availability{}
	case sh.Open:
		a.Status = StatusOpen
	case sh.Why == bookings.ClosedWindowPassed:
		a.Reason = "The chat closed " + windowText(window) + " after the consultation."
	default:
		a.Reason = "This booking has ended, so the chat is read-only."
	}
	return a
}

func windowText(d time.Duration) string {
	if days := int(d / (24 * time.Hour)); days >= 1 && d%(24*time.Hour) == 0 {
		if days == 1 {
			return "1 day"
		}
		return strconv.Itoa(days) + " days"
	}
	return d.String()
}
