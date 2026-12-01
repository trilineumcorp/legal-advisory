package chat

import (
	"testing"
	"time"

	"github.com/trilineum/legaladvisory/backend/internal/bookings"
)

func TestChatAvailability(t *testing.T) {
	now := time.Date(2026, 10, 13, 12, 0, 0, 0, time.UTC)
	paid := now.Add(-48 * time.Hour)
	week := 7 * 24 * time.Hour
	at := func(d time.Duration) *time.Time { t := now.Add(d); return &t }

	cases := []struct {
		name      string
		b         bookings.Facts
		exists    bool
		status    string
		closesSet bool
	}{
		{"unpaid hold", bookings.Facts{Status: bookings.StatusPending}, false, "", false},
		{"payment pending", bookings.Facts{Status: bookings.StatusPaymentPending}, false, "", false},
		{"cancelled before payment", bookings.Facts{Status: bookings.StatusCancelled}, false, "", false},
		{"confirmed", bookings.Facts{Status: bookings.StatusConfirmed, PaidAt: &paid}, true, StatusOpen, false},
		{"accepted", bookings.Facts{Status: bookings.StatusAccepted, PaidAt: &paid}, true, StatusOpen, false},
		{"reschedule requested", bookings.Facts{Status: bookings.StatusRescheduleRequested, PaidAt: &paid}, true, StatusOpen, false},
		{"in progress", bookings.Facts{Status: bookings.StatusInProgress, PaidAt: &paid}, true, StatusOpen, false},
		{"completed yesterday", bookings.Facts{Status: bookings.StatusCompleted, PaidAt: &paid, CompletedAt: at(-24 * time.Hour)}, true, StatusOpen, true},
		{"completed 8 days ago", bookings.Facts{Status: bookings.StatusCompleted, PaidAt: &paid, CompletedAt: at(-8 * 24 * time.Hour)}, true, StatusReadOnly, true},
		{"completed exactly at the window", bookings.Facts{Status: bookings.StatusCompleted, PaidAt: &paid, CompletedAt: at(-week)}, true, StatusReadOnly, true},
		{"completed without timestamp uses the end", bookings.Facts{Status: bookings.StatusCompleted, PaidAt: &paid, EndAt: now.Add(-time.Hour)}, true, StatusOpen, true},
		{"cancelled after payment", bookings.Facts{Status: bookings.StatusCancelled, PaidAt: &paid}, true, StatusReadOnly, false},
		{"rejected", bookings.Facts{Status: bookings.StatusRejected, PaidAt: &paid}, true, StatusReadOnly, false},
		{"refund pending", bookings.Facts{Status: bookings.StatusRefundPending, PaidAt: &paid}, true, StatusReadOnly, false},
		{"refunded", bookings.Facts{Status: bookings.StatusRefunded, PaidAt: &paid}, true, StatusReadOnly, false},
		{"no-show", bookings.Facts{Status: bookings.StatusNoShow, PaidAt: &paid}, true, StatusReadOnly, false},
	}
	for _, c := range cases {
		got := chatAvailability(&c.b, now, week)
		if got.Exists != c.exists || got.Status != c.status || (got.ClosesAt != nil) != c.closesSet {
			t.Errorf("%s: got %+v", c.name, got)
		}
		if got.Status == StatusReadOnly && got.Reason == "" {
			t.Errorf("%s: read-only without a reason", c.name)
		}
	}
}

func TestWindowText(t *testing.T) {
	for d, want := range map[time.Duration]string{24 * time.Hour: "1 day", 7 * 24 * time.Hour: "7 days", 36 * time.Hour: "36h0m0s"} {
		if got := windowText(d); got != want {
			t.Errorf("windowText(%v) = %q, want %q", d, got, want)
		}
	}
}
