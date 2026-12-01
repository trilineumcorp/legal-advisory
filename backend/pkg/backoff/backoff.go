// Package backoff retries an operation with exponential backoff for a
// bounded time. It is used at start-up, when a dependency (PostgreSQL,
// Redis) may still be starting: a platform restart can start the API before
// its database accepts connections.
package backoff

import (
	"context"
	"errors"
	"time"
)

// Policy bounds the retries.
type Policy struct {
	// MaxWait is the total time to keep retrying; 0 means a single attempt.
	MaxWait time.Duration
	// Initial and Max bound the delay between attempts (defaults 500ms, 5s).
	Initial time.Duration
	Max     time.Duration
}

// permanent wraps an error that must not be retried.
type permanent struct{ err error }

func (p permanent) Error() string { return p.err.Error() }
func (p permanent) Unwrap() error { return p.err }

// Permanent marks err as not worth retrying (a malformed URL, bad
// credentials); Retry returns it at once.
func Permanent(err error) error {
	if err == nil {
		return nil
	}
	return permanent{err}
}

// Retry calls fn until it succeeds, returns a Permanent error, ctx is done
// (for example SIGTERM during start-up), or MaxWait has passed. onRetry, if
// not nil, is told about each failed attempt before the wait. The last error
// is returned, unwrapped from Permanent.
func Retry(ctx context.Context, p Policy, fn func(context.Context) error, onRetry func(attempt int, err error, wait time.Duration)) error {
	initial, maxDelay := p.Initial, p.Max
	if initial <= 0 {
		initial = 500 * time.Millisecond
	}
	if maxDelay <= 0 {
		maxDelay = 5 * time.Second
	}
	deadline := time.Now().Add(p.MaxWait)
	delay := initial
	for attempt := 1; ; attempt++ {
		err := fn(ctx)
		if err == nil {
			return nil
		}
		var perm permanent
		if errors.As(err, &perm) {
			return perm.err
		}
		remaining := time.Until(deadline)
		if remaining <= 0 || ctx.Err() != nil {
			return err
		}
		wait := min(delay, remaining)
		if onRetry != nil {
			onRetry(attempt, err, wait)
		}
		t := time.NewTimer(wait)
		select {
		case <-ctx.Done():
			t.Stop()
			return err
		case <-t.C:
		}
		delay = min(delay*2, maxDelay)
	}
}
