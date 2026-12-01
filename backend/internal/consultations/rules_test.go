package consultations

import (
	"testing"
	"time"

	"github.com/trilineum/legaladvisory/backend/internal/bookings"
)

var (
	start = time.Date(2026, 11, 3, 10, 0, 0, 0, time.UTC)
	end   = start.Add(30 * time.Minute)
	win   = Window{Early: 10 * time.Minute, Grace: 15 * time.Minute}
)

func facts(status string) *bookings.Facts {
	return &bookings.Facts{Status: status, StartAt: start, EndAt: end}
}

func TestJoinWindow(t *testing.T) {
	cases := []struct {
		name   string
		status string
		at     time.Time
		want   string
	}{
		{"accepted, an hour early", bookings.StatusAccepted, start.Add(-time.Hour), BlockedTooEarly},
		{"accepted, just before the window", bookings.StatusAccepted, start.Add(-10*time.Minute - time.Second), BlockedTooEarly},
		{"accepted, window opens", bookings.StatusAccepted, start.Add(-10 * time.Minute), BlockedNone},
		{"accepted, on time", bookings.StatusAccepted, start, BlockedNone},
		{"accepted, late", bookings.StatusAccepted, start.Add(20 * time.Minute), BlockedNone},
		{"accepted, never started by the end", bookings.StatusAccepted, end, BlockedTimePassed},
		{"started, during", bookings.StatusInProgress, start.Add(time.Minute), BlockedNone},
		{"started, after the end, in grace", bookings.StatusInProgress, end.Add(14 * time.Minute), BlockedNone},
		{"started, grace over", bookings.StatusInProgress, end.Add(15 * time.Minute), BlockedTimePassed},
		{"not accepted", bookings.StatusConfirmed, start, BlockedNotAccepted},
		{"reschedule pending", bookings.StatusRescheduleRequested, start, BlockedNotAccepted},
		{"completed", bookings.StatusCompleted, start.Add(time.Minute), BlockedFinished},
		{"cancelled", bookings.StatusCancelled, start, BlockedFinished},
		{"rejected", bookings.StatusRejected, start, BlockedFinished},
		{"refunded", bookings.StatusRefunded, start, BlockedFinished},
		{"no-show", bookings.StatusNoShow, start, BlockedFinished},
		{"unpaid", bookings.StatusPending, start, BlockedFinished},
	}
	for _, c := range cases {
		if got := win.joinState(facts(c.status), c.at); got.Blocked != c.want {
			t.Errorf("%s: blocked %q, want %q", c.name, got.Blocked, c.want)
		}
	}
	j := win.joinState(facts(bookings.StatusAccepted), start)
	if !j.OpensAt.Equal(start.Add(-10*time.Minute)) || !j.ClosesAt.Equal(end.Add(15*time.Minute)) {
		t.Fatalf("window = %+v", j)
	}
}

func TestStatusOf(t *testing.T) {
	now := start
	cases := []struct {
		b    bookings.Facts
		want string
	}{
		{bookings.Facts{Status: bookings.StatusConfirmed}, StatusScheduled},
		{bookings.Facts{Status: bookings.StatusAccepted}, StatusScheduled},
		{bookings.Facts{Status: bookings.StatusRescheduleRequested}, StatusScheduled},
		{bookings.Facts{Status: bookings.StatusInProgress}, StatusStarted},
		{bookings.Facts{Status: bookings.StatusCompleted}, StatusCompleted},
		{bookings.Facts{Status: bookings.StatusCancelled}, StatusCancelled},
		{bookings.Facts{Status: bookings.StatusRejected}, StatusCancelled},
		{bookings.Facts{Status: bookings.StatusRefundPending, CancelledAt: &now}, StatusCancelled},
		{bookings.Facts{Status: bookings.StatusRefunded, RejectedAt: &now}, StatusCancelled},
		{bookings.Facts{Status: bookings.StatusNoShow}, StatusNoShow},
		{bookings.Facts{Status: bookings.StatusRefundPending}, StatusNoShow},
	}
	for _, c := range cases {
		if got := statusOf(&c.b); got != c.want {
			t.Errorf("%+v: %s, want %s", c.b.Status, got, c.want)
		}
	}
}

func TestLateAndEarly(t *testing.T) {
	b := facts(bookings.StatusInProgress)
	at := func(d time.Duration) *time.Time { x := start.Add(d); return &x }
	if lateBy(b, nil) != 0 || lateBy(b, at(-5*time.Minute)) != 0 || lateBy(b, at(time.Minute)) != 0 {
		t.Error("on time counted as late")
	}
	if got := lateBy(b, at(7*time.Minute)); got != 7*time.Minute {
		t.Errorf("late by %v", got)
	}
	if leftEarlyBy(b, true, at(time.Minute)) != 0 {
		t.Error("someone back in the room counted as having left")
	}
	if leftEarlyBy(b, false, nil) != 0 || leftEarlyBy(b, false, at(30*time.Minute)) != 0 {
		t.Error("leaving at the end counted as early")
	}
	if got := leftEarlyBy(b, false, at(10*time.Minute)); got != 20*time.Minute {
		t.Errorf("left early by %v", got)
	}
	// The lawyer completed it early: leaving then is not leaving early.
	done := facts(bookings.StatusCompleted)
	done.CompletedAt = at(12 * time.Minute)
	if got := leftEarlyBy(done, false, at(12*time.Minute)); got != 0 {
		t.Errorf("left with the lawyer's completion: %v", got)
	}
}

func TestReviewReason(t *testing.T) {
	for _, c := range []struct {
		client, lawyer bool
		want           string
	}{
		{true, true, ""},
		{false, true, ReviewClientAbsent},
		{true, false, ReviewLawyerAbsent},
		{false, false, ReviewBothAbsent},
	} {
		if got := reviewReason(c.client, c.lawyer); got != c.want {
			t.Errorf("%v/%v: %q", c.client, c.lawyer, got)
		}
	}
}

func TestProviderFor(t *testing.T) {
	for mode, want := range map[string]string{ModeVideo: ProviderLiveKit, ModeAudio: ProviderLiveKit, ModeChat: ProviderChat, ModeInPerson: ProviderInPerson} {
		if got := providerFor(mode); got != want {
			t.Errorf("%s: %s", mode, got)
		}
	}
}
