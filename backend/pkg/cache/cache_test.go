package cache

import (
	"context"
	"strings"
	"testing"
	"time"
)

func TestKeyPrefix(t *testing.T) {
	if got := New(nil, "la").Key("user:1"); got != "la:user:1" {
		t.Fatalf("got %q", got)
	}
	if got := New(nil, "").Key("x"); got != "x" {
		t.Fatalf("got %q", got)
	}
}

func TestSetJSONRejectsNonPositiveTTL(t *testing.T) {
	if err := New(nil, "la").SetJSON(context.Background(), "k", 1, 0); err == nil {
		t.Fatal("expected error for zero ttl")
	}
}

func TestConnectDoesNotLeakPassword(t *testing.T) {
	_, err := Connect(context.Background(), Config{URL: "redis://:s3cr3t@host:notaport", DialTimeout: time.Millisecond})
	if err == nil || strings.Contains(err.Error(), "s3cr3t") {
		t.Fatalf("error must not contain password: %v", err)
	}
}
