package logger

import (
	"bytes"
	"encoding/json"
	"fmt"
	"log/slog"
	"strings"
	"testing"
)

func TestRedactsSensitiveKeys(t *testing.T) {
	var buf bytes.Buffer
	log := New(Options{Writer: &buf, Level: "debug"})

	log.Info("event",
		"password", "hunter2",
		"refresh_token", "rt-abc",
		"webhook_secret", "whsec",
		"Authorization", "Bearer xyz",
		slog.Group("req", slog.String("otp", "123456"), slog.String("path", "/v1/x")),
		"user_id", "u-1",
	)

	out := buf.String()
	for _, leaked := range []string{"hunter2", "rt-abc", "whsec", "Bearer xyz", "123456"} {
		if strings.Contains(out, leaked) {
			t.Fatalf("log output leaked %q: %s", leaked, out)
		}
	}
	var rec map[string]any
	if err := json.Unmarshal(buf.Bytes(), &rec); err != nil {
		t.Fatalf("invalid json: %v", err)
	}
	if rec["user_id"] != "u-1" {
		t.Fatalf("non-sensitive attribute was altered: %v", rec["user_id"])
	}
	if req, _ := rec["req"].(map[string]any); req["path"] != "/v1/x" {
		t.Fatalf("grouped non-sensitive attribute was altered: %v", rec["req"])
	}
}

func TestSecretType(t *testing.T) {
	var buf bytes.Buffer
	log := New(Options{Writer: &buf})
	s := Secret("top-secret")
	log.Info("x", "value", s)
	if strings.Contains(buf.String(), "top-secret") {
		t.Fatalf("Secret leaked: %s", buf.String())
	}
	if got := fmt.Sprintf("%v %s", s, s); strings.Contains(got, "top-secret") {
		t.Fatalf("Secret leaked through fmt: %s", got)
	}
	if s.Reveal() != "top-secret" {
		t.Fatal("Reveal must return the raw value")
	}
}

func TestMasking(t *testing.T) {
	cases := map[string]string{
		MaskPhone("+919876543210"):    "+91******3210",
		MaskPhone("123"):              "***",
		MaskEmail("jane@example.com"): "j***@example.com",
		MaskEmail("invalid"):          "*******",
	}
	for got, want := range cases {
		if got != want {
			t.Errorf("got %q want %q", got, want)
		}
	}
}

func TestParseLevel(t *testing.T) {
	if ParseLevel("DEBUG") != slog.LevelDebug || ParseLevel("bogus") != slog.LevelInfo {
		t.Fatal("unexpected level parsing")
	}
}
