package reviews

import (
	"testing"
	"time"

	"github.com/trilineum/legaladvisory/backend/internal/bookings"
)

func TestReviewability(t *testing.T) {
	now := time.Date(2026, 11, 1, 12, 0, 0, 0, time.UTC)
	paid := now.Add(-40 * 24 * time.Hour)
	at := func(d time.Duration) *time.Time { x := now.Add(d); return &x }
	day := 24 * time.Hour
	cases := []struct {
		name string
		b    bookings.Facts
		want string
	}{
		{"completed yesterday", bookings.Facts{Status: bookings.StatusCompleted, PaidAt: &paid, CompletedAt: at(-day)}, ""},
		{"just inside the window", bookings.Facts{Status: bookings.StatusCompleted, PaidAt: &paid, CompletedAt: at(-30*day + time.Second)}, ""},
		{"window ends", bookings.Facts{Status: bookings.StatusCompleted, PaidAt: &paid, CompletedAt: at(-30 * day)}, BlockedWindowClosed},
		{"no completion time uses the end", bookings.Facts{Status: bookings.StatusCompleted, PaidAt: &paid, EndAt: now.Add(-40 * day)}, BlockedWindowClosed},
		{"completed but unpaid", bookings.Facts{Status: bookings.StatusCompleted, CompletedAt: at(-day)}, BlockedNotCompleted},
		{"accepted", bookings.Facts{Status: bookings.StatusAccepted, PaidAt: &paid}, BlockedNotCompleted},
		{"in progress", bookings.Facts{Status: bookings.StatusInProgress, PaidAt: &paid}, BlockedNotCompleted},
		{"cancelled", bookings.Facts{Status: bookings.StatusCancelled, PaidAt: &paid}, BlockedNotCompleted},
		{"refunded", bookings.Facts{Status: bookings.StatusRefunded, PaidAt: &paid}, BlockedNotCompleted},
		{"no-show", bookings.Facts{Status: bookings.StatusNoShow, PaidAt: &paid}, BlockedNotCompleted},
	}
	for _, c := range cases {
		if got, _ := reviewability(&c.b, now); got != c.want {
			t.Errorf("%s: %q, want %q", c.name, got, c.want)
		}
	}
}

func TestCleanComment(t *testing.T) {
	if got := cleanComment("  \n \t "); got != nil {
		t.Errorf("blank = %q", *got)
	}
	bell, rlo := string(rune(7)), string(rune(0x202E))
	got := cleanComment(" Very" + bell + " helpful" + rlo + "\nThank\tyou ")
	if got == nil || *got != "Very helpful\nThank you" {
		t.Errorf("cleaned = %v", got)
	}
}
