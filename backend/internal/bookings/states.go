package bookings

import (
	"encoding/json"
	"fmt"
	"sort"
	"time"
)

// Booking statuses (docs/BOOKINGS.md).
const (
	StatusPending             = "PENDING"
	StatusPaymentPending      = "PAYMENT_PENDING"
	StatusConfirmed           = "CONFIRMED"
	StatusAccepted            = "ACCEPTED"
	StatusRejected            = "REJECTED"
	StatusRescheduleRequested = "RESCHEDULE_REQUESTED"
	StatusInProgress          = "IN_PROGRESS"
	StatusCompleted           = "COMPLETED"
	StatusCancelled           = "CANCELLED"
	StatusNoShow              = "NO_SHOW"
	StatusRefundPending       = "REFUND_PENDING"
	StatusRefunded            = "REFUNDED"
)

// Statuses lists every status.
var Statuses = []string{StatusPending, StatusPaymentPending, StatusConfirmed, StatusAccepted, StatusRejected,
	StatusRescheduleRequested, StatusInProgress, StatusCompleted, StatusCancelled, StatusNoShow, StatusRefundPending, StatusRefunded}

// Transitions is the booking state machine. It mirrors the database function
// booking_transition_allowed (migration 000020), which rejects anything else;
// TestBookingStateMachineMatchesDatabase checks that the two agree.
var Transitions = map[string][]string{
	StatusPending:             {StatusPaymentPending, StatusConfirmed, StatusCancelled, StatusRejected},
	StatusPaymentPending:      {StatusConfirmed, StatusPending, StatusCancelled, StatusRejected},
	StatusConfirmed:           {StatusAccepted, StatusRejected, StatusCancelled, StatusRescheduleRequested},
	StatusAccepted:            {StatusInProgress, StatusCancelled, StatusRescheduleRequested, StatusNoShow},
	StatusRescheduleRequested: {StatusConfirmed, StatusAccepted, StatusCancelled},
	StatusInProgress:          {StatusCompleted, StatusNoShow},
	StatusRejected:            {StatusRefundPending},
	StatusCancelled:           {StatusRefundPending},
	StatusNoShow:              {StatusRefundPending},
	StatusRefundPending:       {StatusRefunded},
	StatusCompleted:           {StatusRefundPending}, // only when a dispute decides a refund
	StatusRefunded:            nil,
}

// Allowed reports whether from -> to is a legal transition.
func Allowed(from, to string) bool {
	for _, s := range Transitions[from] {
		if s == to {
			return true
		}
	}
	return false
}

// holdsTime reports whether a booking in this status occupies its slot
// (the statuses covered by ex_bookings_no_overlap).
func holdsTime(status string) bool {
	switch status {
	case StatusPending, StatusPaymentPending, StatusConfirmed, StatusAccepted, StatusRescheduleRequested, StatusInProgress:
		return true
	}
	return false
}

// paid reports whether the client has paid for a booking in this status.
func paid(status string) bool {
	switch status {
	case StatusConfirmed, StatusAccepted, StatusRescheduleRequested, StatusInProgress:
		return true
	}
	return false
}

// PolicyTier is one tier of a cancellation policy snapshot.
type PolicyTier struct {
	MinHoursBefore float64 `json:"min_hours_before"`
	RefundBPS      int     `json:"refund_bps"`
}

// RefundFor returns the refund for a client cancellation `before` the start,
// using the booking's policy snapshot: the first tier (highest notice first)
// whose minimum notice is met. Amounts round half-up to whole paise.
func RefundFor(total int64, policy []byte, before time.Duration) (int64, error) {
	var tiers []PolicyTier
	if err := json.Unmarshal(policy, &tiers); err != nil {
		return 0, fmt.Errorf("bookings: invalid policy snapshot: %w", err)
	}
	sort.Slice(tiers, func(i, j int) bool { return tiers[i].MinHoursBefore > tiers[j].MinHoursBefore })
	hours := before.Hours()
	for _, t := range tiers {
		if hours >= t.MinHoursBefore {
			if t.RefundBPS < 0 || t.RefundBPS > 10_000 {
				return 0, fmt.Errorf("bookings: invalid refund tier %d", t.RefundBPS)
			}
			return (total*int64(t.RefundBPS) + 5_000) / 10_000, nil
		}
	}
	return 0, nil
}
