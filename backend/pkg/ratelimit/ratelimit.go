// Package ratelimit provides Redis-backed rate limiting (GCRA, via
// go-redis/redis_rate). Limits are shared by every API task because the state
// lives in Redis.
package ratelimit

import (
	"context"
	"errors"
	"fmt"
	"time"

	"github.com/go-redis/redis_rate/v10"
	"github.com/redis/go-redis/v9"
)

// Limit allows Rate events per Period with bursts up to Burst.
type Limit struct {
	Rate   int
	Burst  int
	Period time.Duration
}

// PerMinute returns a limit of rate events per minute with an equal burst.
func PerMinute(rate int) Limit { return Limit{Rate: rate, Burst: rate, Period: time.Minute} }

// PerHour returns a limit of rate events per hour with an equal burst.
func PerHour(rate int) Limit { return Limit{Rate: rate, Burst: rate, Period: time.Hour} }

// Validate reports whether the limit is usable.
func (l Limit) Validate() error {
	if l.Rate <= 0 || l.Burst <= 0 || l.Period <= 0 {
		return fmt.Errorf("ratelimit: invalid limit %+v", l)
	}
	return nil
}

// Result is the outcome of one check.
type Result struct {
	Allowed    bool
	Limit      Limit
	Remaining  int
	RetryAfter time.Duration // > 0 only when not allowed
	ResetAfter time.Duration // time until the bucket is full again
}

// Limiter checks whether an event for key is allowed under limit.
type Limiter interface {
	Allow(ctx context.Context, key string, limit Limit) (Result, error)
}

// RedisLimiter implements Limiter on Redis.
type RedisLimiter struct {
	l      *redis_rate.Limiter
	prefix string
}

// NewRedisLimiter returns a limiter storing state under "<prefix>:<key>".
func NewRedisLimiter(client redis.UniversalClient, prefix string) *RedisLimiter {
	return &RedisLimiter{l: redis_rate.NewLimiter(client), prefix: prefix}
}

// Allow implements Limiter.
func (r *RedisLimiter) Allow(ctx context.Context, key string, limit Limit) (Result, error) {
	if err := limit.Validate(); err != nil {
		return Result{}, err
	}
	if key == "" {
		return Result{}, errors.New("ratelimit: empty key")
	}
	res, err := r.l.Allow(ctx, r.prefix+":"+key, redis_rate.Limit{Rate: limit.Rate, Burst: limit.Burst, Period: limit.Period})
	if err != nil {
		return Result{}, fmt.Errorf("ratelimit: %w", err)
	}
	out := Result{
		Allowed:    res.Allowed > 0,
		Limit:      limit,
		Remaining:  res.Remaining,
		ResetAfter: res.ResetAfter,
	}
	if !out.Allowed {
		out.RetryAfter = res.RetryAfter
	}
	return out, nil
}

// Reset clears the state for key (e.g. after a successful login).
func (r *RedisLimiter) Reset(ctx context.Context, key string) error {
	return r.l.Reset(ctx, r.prefix+":"+key)
}
