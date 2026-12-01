package bookings

import (
	"testing"
	"time"
)

func TestTransitionsCoverEveryStatus(t *testing.T) {
	for _, s := range Statuses {
		if _, ok := Transitions[s]; !ok {
			t.Errorf("status %s missing from Transitions", s)
		}
		for _, to := range Transitions[s] {
			if _, ok := Transitions[to]; !ok {
				t.Errorf("%s -> %s targets an unknown status", s, to)
			}
		}
	}
	if len(Transitions[StatusRefunded]) != 0 {
		t.Errorf("%s must be final", StatusRefunded)
	}
	// A completed booking can only be refunded, when a dispute decides so.
	if got := Transitions[StatusCompleted]; len(got) != 1 || got[0] != StatusRefundPending {
		t.Errorf("COMPLETED may only move to REFUND_PENDING, got %v", got)
	}
	for _, bad := range [][2]string{
		{StatusPending, StatusCompleted}, {StatusCompleted, StatusCancelled}, {StatusRefunded, StatusRefundPending},
		{StatusCancelled, StatusConfirmed}, {StatusConfirmed, StatusInProgress}, {StatusAccepted, StatusCompleted},
		{StatusPending, StatusRefundPending}, {StatusInProgress, StatusCancelled}, {StatusRejected, StatusAccepted},
	} {
		if Allowed(bad[0], bad[1]) {
			t.Errorf("%s -> %s must be rejected", bad[0], bad[1])
		}
	}
}

func TestEveryStatusIsReachableFromPending(t *testing.T) {
	seen := map[string]bool{StatusPending: true}
	queue := []string{StatusPending}
	for len(queue) > 0 {
		s := queue[0]
		queue = queue[1:]
		for _, to := range Transitions[s] {
			if !seen[to] {
				seen[to] = true
				queue = append(queue, to)
			}
		}
	}
	for _, s := range Statuses {
		if !seen[s] {
			t.Errorf("%s is unreachable", s)
		}
	}
}

var policy = []byte(`[{"min_hours_before": 2, "refund_bps": 5000}, {"min_hours_before": 24, "refund_bps": 10000}, {"min_hours_before": 0, "refund_bps": 0}]`)

func TestRefundFor(t *testing.T) {
	for _, c := range []struct {
		before time.Duration
		want   int64
	}{
		{48 * time.Hour, 100001},
		{24 * time.Hour, 100001},
		{23*time.Hour + 59*time.Minute, 50001}, // half of 100001, rounded half-up
		{2 * time.Hour, 50001},
		{time.Hour, 0},
		{-time.Hour, 0},
	} {
		got, err := RefundFor(100001, policy, c.before)
		if err != nil || got != c.want {
			t.Errorf("RefundFor(%v) = %d, %v; want %d", c.before, got, err, c.want)
		}
	}
	if _, err := RefundFor(100, []byte(`not json`), time.Hour); err == nil {
		t.Fatal("invalid policy accepted")
	}
	if _, err := RefundFor(100, []byte(`[{"min_hours_before":0,"refund_bps":20000}]`), time.Hour); err == nil {
		t.Fatal("refund above 100% accepted")
	}
}
