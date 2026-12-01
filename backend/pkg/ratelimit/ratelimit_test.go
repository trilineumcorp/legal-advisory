package ratelimit

import (
	"context"
	"testing"
	"time"
)

func TestLimitValidate(t *testing.T) {
	if err := PerMinute(60).Validate(); err != nil {
		t.Fatal(err)
	}
	for _, l := range []Limit{{}, {Rate: 1, Burst: 0, Period: time.Second}, {Rate: 1, Burst: 1}} {
		if l.Validate() == nil {
			t.Errorf("expected invalid: %+v", l)
		}
	}
}

func TestAllowRejectsBadInputWithoutRedis(t *testing.T) {
	r := &RedisLimiter{prefix: "rl"}
	if _, err := r.Allow(context.Background(), "k", Limit{}); err == nil {
		t.Fatal("invalid limit must error")
	}
	if _, err := r.Allow(context.Background(), "", PerMinute(1)); err == nil {
		t.Fatal("empty key must error")
	}
}
