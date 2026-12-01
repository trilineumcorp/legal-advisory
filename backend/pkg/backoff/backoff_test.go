package backoff

import (
	"context"
	"errors"
	"testing"
	"time"
)

var fast = Policy{MaxWait: 200 * time.Millisecond, Initial: time.Millisecond, Max: 5 * time.Millisecond}

func TestRetrySucceedsAfterTransientFailures(t *testing.T) {
	calls, retries := 0, 0
	err := Retry(context.Background(), fast, func(context.Context) error {
		calls++
		if calls < 3 {
			return errors.New("connection refused")
		}
		return nil
	}, func(int, error, time.Duration) { retries++ })
	if err != nil || calls != 3 || retries != 2 {
		t.Fatalf("err=%v calls=%d retries=%d", err, calls, retries)
	}
}

func TestRetryStopsOnPermanentError(t *testing.T) {
	bad := errors.New("invalid URL")
	calls := 0
	err := Retry(context.Background(), fast, func(context.Context) error { calls++; return Permanent(bad) }, nil)
	if !errors.Is(err, bad) || calls != 1 {
		t.Fatalf("err=%v calls=%d", err, calls)
	}
	if Permanent(nil) != nil {
		t.Fatal("Permanent(nil) must be nil")
	}
}

func TestRetryGivesUpAfterMaxWait(t *testing.T) {
	down := errors.New("down")
	start := time.Now()
	err := Retry(context.Background(), fast, func(context.Context) error { return down }, nil)
	if !errors.Is(err, down) {
		t.Fatalf("err = %v", err)
	}
	if d := time.Since(start); d < fast.MaxWait || d > 2*time.Second {
		t.Fatalf("gave up after %v", d)
	}
}

func TestRetryWithoutWaitTriesOnce(t *testing.T) {
	calls := 0
	_ = Retry(context.Background(), Policy{}, func(context.Context) error { calls++; return errors.New("x") }, nil)
	if calls != 1 {
		t.Fatalf("calls = %d", calls)
	}
}

func TestRetryStopsWhenCancelled(t *testing.T) {
	ctx, cancel := context.WithCancel(context.Background())
	calls := 0
	err := Retry(ctx, Policy{MaxWait: time.Minute, Initial: 10 * time.Millisecond}, func(context.Context) error {
		calls++
		cancel() // SIGTERM while waiting for the database
		return errors.New("down")
	}, nil)
	if err == nil || calls != 1 {
		t.Fatalf("err=%v calls=%d", err, calls)
	}
}
