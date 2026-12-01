// Package cache wraps Redis. Redis holds only ephemeral data (cache entries,
// OTP state, rate-limit counters, pub/sub); it is never a system of record.
package cache

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"strings"
	"time"

	"github.com/redis/go-redis/v9"

	"github.com/trilineum/legaladvisory/backend/pkg/backoff"
)

// ErrMiss is returned when a key does not exist.
var ErrMiss = errors.New("cache: miss")

// Config configures the Redis client.
type Config struct {
	// URL is a redis:// or rediss:// URL (rediss enables TLS).
	URL         string
	DialTimeout time.Duration
	// StartupWait keeps retrying the first PING this long while Redis is
	// unreachable. 0: one attempt.
	StartupWait time.Duration
	// OnRetry, if set, is told about each failed start-up attempt.
	OnRetry func(attempt int, err error, wait time.Duration)
}

// Connect creates a client and verifies connectivity (PING), retrying
// transient failures for up to cfg.StartupWait. After start-up the client
// reconnects on its own; callers decide per use whether a Redis failure
// fails open (caches, general rate limits) or closed (auth limits, OTPs).
func Connect(ctx context.Context, cfg Config) (*redis.Client, error) {
	if cfg.URL == "" {
		return nil, errors.New("cache: URL is required")
	}
	opts, err := redis.ParseURL(cfg.URL)
	if err != nil {
		// Do not wrap: the error may contain the password.
		return nil, errors.New("cache: invalid redis URL")
	}
	timeout := cfg.DialTimeout
	if timeout <= 0 {
		timeout = 5 * time.Second
	}
	opts.DialTimeout = timeout
	// Fail fast instead of hanging requests when Redis is unreachable.
	opts.ReadTimeout = 3 * time.Second
	opts.WriteTimeout = 3 * time.Second
	opts.PoolTimeout = 4 * time.Second
	client := redis.NewClient(opts)
	err = backoff.Retry(ctx, backoff.Policy{MaxWait: cfg.StartupWait}, func(ctx context.Context) error {
		pingCtx, cancel := context.WithTimeout(ctx, timeout)
		defer cancel()
		err := client.Ping(pingCtx).Err()
		if err != nil && isAuthError(err) {
			return backoff.Permanent(err)
		}
		return err
	}, cfg.OnRetry)
	if err != nil {
		_ = client.Close()
		return nil, fmt.Errorf("cache: ping: %w", err)
	}
	return client, nil
}

// isAuthError reports a wrong password or user, which retrying cannot fix.
func isAuthError(err error) bool {
	msg := err.Error()
	return strings.HasPrefix(msg, "WRONGPASS") || strings.HasPrefix(msg, "NOAUTH") || strings.Contains(msg, "invalid password")
}

// Cache stores JSON values under a namespace prefix.
type Cache struct {
	client redis.UniversalClient
	prefix string
}

// New returns a Cache whose keys are prefixed with prefix + ":".
func New(client redis.UniversalClient, prefix string) *Cache {
	return &Cache{client: client, prefix: prefix}
}

// Key returns the namespaced key for k.
func (c *Cache) Key(k string) string {
	if c.prefix == "" {
		return k
	}
	return c.prefix + ":" + k
}

// GetJSON loads key into dst. It returns ErrMiss when the key is absent.
func (c *Cache) GetJSON(ctx context.Context, key string, dst any) error {
	b, err := c.client.Get(ctx, c.Key(key)).Bytes()
	if errors.Is(err, redis.Nil) {
		return ErrMiss
	}
	if err != nil {
		return fmt.Errorf("cache: get: %w", err)
	}
	if err := json.Unmarshal(b, dst); err != nil {
		return fmt.Errorf("cache: decode: %w", err)
	}
	return nil
}

// SetJSON stores v under key with ttl. A ttl of zero is rejected so that
// nothing is cached forever by accident.
func (c *Cache) SetJSON(ctx context.Context, key string, v any, ttl time.Duration) error {
	if ttl <= 0 {
		return errors.New("cache: ttl must be positive")
	}
	b, err := json.Marshal(v)
	if err != nil {
		return fmt.Errorf("cache: encode: %w", err)
	}
	return c.client.Set(ctx, c.Key(key), b, ttl).Err()
}

// Delete removes keys.
func (c *Cache) Delete(ctx context.Context, keys ...string) error {
	if len(keys) == 0 {
		return nil
	}
	full := make([]string, len(keys))
	for i, k := range keys {
		full[i] = c.Key(k)
	}
	return c.client.Del(ctx, full...).Err()
}

// Ping checks connectivity (used by readiness probes).
func (c *Cache) Ping(ctx context.Context) error { return c.client.Ping(ctx).Err() }
