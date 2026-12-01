//go:build integration

package tests

import (
	"context"
	"os"
	"testing"
	"time"

	"github.com/trilineum/legaladvisory/backend/pkg/cache"
	"github.com/trilineum/legaladvisory/backend/pkg/database"
	"github.com/trilineum/legaladvisory/backend/pkg/ratelimit"
)

// Run with the local Docker environment up:
//
//	docker compose up -d postgres redis
//	go test -tags integration ./tests/...
//
// TEST_DATABASE_URL and TEST_REDIS_URL must point at disposable instances.

func requireEnv(t *testing.T, key string) string {
	t.Helper()
	v := os.Getenv(key)
	if v == "" {
		t.Skipf("%s not set", key)
	}
	return v
}

func TestPostgresConnectivityAndTx(t *testing.T) {
	ctx, cancel := context.WithTimeout(context.Background(), 15*time.Second)
	defer cancel()

	pool, err := database.Connect(ctx, database.Config{URL: requireEnv(t, "TEST_DATABASE_URL")})
	if err != nil {
		t.Fatal(err)
	}
	defer pool.Close()

	tx := database.NewTxManager(pool)
	err = tx.WithTx(ctx, func(ctx context.Context) error {
		if _, err := tx.Conn(ctx).Exec(ctx, `CREATE TEMP TABLE it_probe (id int) ON COMMIT DROP`); err != nil {
			return err
		}
		_, err := tx.Conn(ctx).Exec(ctx, `INSERT INTO it_probe VALUES (1)`)
		return err
	})
	if err != nil {
		t.Fatal(err)
	}
}

func TestRedisRoundTrip(t *testing.T) {
	ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
	defer cancel()

	client, err := cache.Connect(ctx, cache.Config{URL: requireEnv(t, "TEST_REDIS_URL")})
	if err != nil {
		t.Fatal(err)
	}
	defer func() { _ = client.Close() }()

	c := cache.New(client, "it")
	if err := c.SetJSON(ctx, "probe", map[string]int{"n": 1}, time.Minute); err != nil {
		t.Fatal(err)
	}
	var got map[string]int
	if err := c.GetJSON(ctx, "probe", &got); err != nil || got["n"] != 1 {
		t.Fatalf("got %v err %v", got, err)
	}
	_ = c.Delete(ctx, "probe")
}

func TestRedisRateLimiter(t *testing.T) {
	ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
	defer cancel()

	client, err := cache.Connect(ctx, cache.Config{URL: requireEnv(t, "TEST_REDIS_URL")})
	if err != nil {
		t.Fatal(err)
	}
	defer func() { _ = client.Close() }()

	lim := ratelimit.NewRedisLimiter(client, "it-rl")
	key := "ip:" + time.Now().Format("150405.000000000")
	limit := ratelimit.Limit{Rate: 3, Burst: 3, Period: time.Minute}
	defer func() { _ = lim.Reset(ctx, key) }()

	for i := 0; i < 3; i++ {
		res, err := lim.Allow(ctx, key, limit)
		if err != nil || !res.Allowed {
			t.Fatalf("request %d: allowed=%v err=%v", i, res.Allowed, err)
		}
		if res.Remaining != 2-i {
			t.Fatalf("request %d: remaining=%d", i, res.Remaining)
		}
	}
	res, err := lim.Allow(ctx, key, limit)
	if err != nil || res.Allowed || res.RetryAfter <= 0 {
		t.Fatalf("4th request should be refused with RetryAfter: %+v err=%v", res, err)
	}

	other, err := lim.Allow(ctx, key+"-other", limit)
	if err != nil || !other.Allowed {
		t.Fatalf("separate key must have its own budget: %+v %v", other, err)
	}
	_ = lim.Reset(ctx, key+"-other")

	if err := lim.Reset(ctx, key); err != nil {
		t.Fatal(err)
	}
	if res, _ := lim.Allow(ctx, key, limit); !res.Allowed {
		t.Fatal("reset should restore the budget")
	}
}
