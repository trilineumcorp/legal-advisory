package auth

import (
	"crypto/ed25519"
	"crypto/rand"
	"testing"
	"time"

	"github.com/google/uuid"
)

// BenchmarkParseAccess is the token check every authenticated request makes.
func BenchmarkParseAccess(b *testing.B) {
	_, key, _ := ed25519.GenerateKey(rand.Reader)
	ts := NewTokenService(key, "k1", "legaladvisory-api", "legaladvisory", 15*time.Minute, nil)
	tok, _, err := ts.IssueAccess(uuid.New(), uuid.New())
	if err != nil {
		b.Fatal(err)
	}
	b.ReportAllocs()
	for b.Loop() {
		if _, _, err := ts.ParseAccess(tok); err != nil {
			b.Fatal(err)
		}
	}
}
