package totp

import (
	"strings"
	"testing"
	"time"
)

// RFC 6238 appendix B, SHA-1, truncated to 6 digits.
func TestRFC6238Vectors(t *testing.T) {
	secret := []byte("12345678901234567890")
	for _, tc := range []struct {
		unix int64
		code string
	}{
		{59, "287082"}, {1111111109, "081804"}, {1111111111, "050471"},
		{1234567890, "005924"}, {2000000000, "279037"}, {20000000000, "353130"},
	} {
		if got := Code(secret, Step(time.Unix(tc.unix, 0))); got != tc.code {
			t.Errorf("t=%d: %s, want %s", tc.unix, got, tc.code)
		}
	}
}

func TestVerify(t *testing.T) {
	secret := []byte("12345678901234567890")
	now := time.Unix(1234567890, 0)
	step := Step(now)
	if got, ok := Verify(secret, Code(secret, step), now, 0); !ok || got != step {
		t.Fatalf("current code refused: %d %v", got, ok)
	}
	if _, ok := Verify(secret, Code(secret, step-1), now, 0); !ok {
		t.Fatal("a code from the previous step is refused")
	}
	if _, ok := Verify(secret, Code(secret, step-2), now, 0); ok {
		t.Fatal("a code from two steps ago is accepted")
	}
	if _, ok := Verify(secret, Code(secret, step), now, step); ok {
		t.Fatal("a code is accepted twice")
	}
	if _, ok := Verify(secret, " "+Code(secret, step)+" ", now, 0); !ok {
		t.Fatal("spaces around a code are refused")
	}
	for _, bad := range []string{"", "12345", "1234567", "abcdef"} {
		if _, ok := Verify(secret, bad, now, 0); ok {
			t.Fatalf("%q accepted", bad)
		}
	}
}

func TestURI(t *testing.T) {
	s, err := NewSecret()
	if err != nil || len(s) != SecretSize {
		t.Fatalf("secret: %v %d", err, len(s))
	}
	u := URI(s, "Legal Advisory", "admin@example.com")
	if !strings.HasPrefix(u, "otpauth://totp/Legal%20Advisory:admin@example.com?") || !strings.Contains(u, "secret="+Encode(s)) {
		t.Fatalf("uri: %s", u)
	}
}
