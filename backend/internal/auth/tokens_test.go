package auth

import (
	"crypto/ed25519"
	"crypto/rand"
	"encoding/base64"
	"errors"
	"net/http/httptest"
	"strings"
	"testing"
	"time"

	"github.com/golang-jwt/jwt/v5"
	"github.com/google/uuid"
)

func newKey(t *testing.T) ed25519.PrivateKey {
	t.Helper()
	_, k, err := ed25519.GenerateKey(rand.Reader)
	if err != nil {
		t.Fatal(err)
	}
	return k
}

func svc(key ed25519.PrivateKey, now func() time.Time) *TokenService {
	return NewTokenService(key, "k1", "legaladvisory-api", "legaladvisory", 15*time.Minute, now)
}

func TestIssueAndParse(t *testing.T) {
	s := svc(newKey(t), nil)
	uid, sid := uuid.New(), uuid.New()
	tok, exp, err := s.IssueAccess(uid, sid)
	if err != nil {
		t.Fatal(err)
	}
	if time.Until(exp) > 15*time.Minute || time.Until(exp) < 14*time.Minute {
		t.Fatalf("unexpected expiry %v", exp)
	}
	gotU, gotS, err := s.ParseAccess(tok)
	if err != nil || gotU != uid || gotS != sid {
		t.Fatalf("parse: %v %v %v", gotU, gotS, err)
	}
	// Roles must not be embedded in the token.
	payload, _ := base64.RawURLEncoding.DecodeString(strings.Split(tok, ".")[1])
	if strings.Contains(string(payload), "role") {
		t.Fatalf("token must not carry roles: %s", payload)
	}
}

func TestExpiredToken(t *testing.T) {
	key := newKey(t)
	past := func() time.Time { return time.Now().Add(-time.Hour) }
	tok, _, _ := svc(key, past).IssueAccess(uuid.New(), uuid.New())
	if _, _, err := svc(key, nil).ParseAccess(tok); !errors.Is(err, ErrTokenExpired) {
		t.Fatalf("expected ErrTokenExpired, got %v", err)
	}
}

func TestRejectsForeignAndTamperedTokens(t *testing.T) {
	s := svc(newKey(t), nil)
	other := svc(newKey(t), nil)
	foreign, _, _ := other.IssueAccess(uuid.New(), uuid.New())
	good, _, _ := s.IssueAccess(uuid.New(), uuid.New())

	parts := strings.Split(good, ".")
	tamperedPayload, _ := base64.RawURLEncoding.DecodeString(parts[1])
	tampered := parts[0] + "." + base64.RawURLEncoding.EncodeToString([]byte(strings.Replace(string(tamperedPayload), `"sub":"`, `"sub":"0`, 1))) + "." + parts[2]

	// alg=none token with valid-looking claims.
	none := jwt.NewWithClaims(jwt.SigningMethodNone, jwt.MapClaims{
		"iss": "legaladvisory-api", "aud": "legaladvisory", "sub": uuid.NewString(), "sid": uuid.NewString(),
		"token_use": "access", "exp": time.Now().Add(time.Hour).Unix(), "iat": time.Now().Unix(),
	})
	none.Header["kid"] = "k1"
	noneTok, _ := none.SignedString(jwt.UnsafeAllowNoneSignatureType)

	// Wrong audience / issuer, same key.
	wrongAud := NewTokenService(s.key, "k1", "legaladvisory-api", "someone-else", time.Minute, nil)
	wrongAudTok, _, _ := wrongAud.IssueAccess(uuid.New(), uuid.New())
	wrongIss := NewTokenService(s.key, "k1", "evil", "legaladvisory", time.Minute, nil)
	wrongIssTok, _, _ := wrongIss.IssueAccess(uuid.New(), uuid.New())
	wrongKid := NewTokenService(s.key, "k2", "legaladvisory-api", "legaladvisory", time.Minute, nil)
	wrongKidTok, _, _ := wrongKid.IssueAccess(uuid.New(), uuid.New())

	for name, tok := range map[string]string{
		"foreign key": foreign, "tampered": tampered, "alg none": noneTok, "garbage": "not.a.jwt", "empty": "",
		"wrong audience": wrongAudTok, "wrong issuer": wrongIssTok, "wrong kid": wrongKidTok,
	} {
		if _, _, err := s.ParseAccess(tok); !errors.Is(err, ErrTokenInvalid) {
			t.Errorf("%s: expected ErrTokenInvalid, got %v", name, err)
		}
	}
}

func TestRejectsNonAccessTokenUse(t *testing.T) {
	key := newKey(t)
	claims := accessClaims{
		RegisteredClaims: jwt.RegisteredClaims{
			Issuer: "legaladvisory-api", Subject: uuid.NewString(), Audience: jwt.ClaimStrings{"legaladvisory"},
			IssuedAt: jwt.NewNumericDate(time.Now()), ExpiresAt: jwt.NewNumericDate(time.Now().Add(time.Hour)),
		},
		SessionID: uuid.NewString(), TokenUse: "refresh",
	}
	tok := jwt.NewWithClaims(jwt.SigningMethodEdDSA, claims)
	tok.Header["kid"] = "k1"
	signed, _ := tok.SignedString(key)
	if _, _, err := svc(key, nil).ParseAccess(signed); !errors.Is(err, ErrTokenInvalid) {
		t.Fatalf("expected ErrTokenInvalid, got %v", err)
	}
}

func TestNilKeyFailsClosed(t *testing.T) {
	s := NewTokenService(nil, "k1", "i", "a", time.Minute, nil)
	if _, _, err := s.IssueAccess(uuid.New(), uuid.New()); err == nil {
		t.Fatal("issuing without a key must fail")
	}
	if _, _, err := s.ParseAccess("x.y.z"); !errors.Is(err, ErrTokenInvalid) {
		t.Fatal("parsing without a key must fail closed")
	}
}

func TestOpaqueTokens(t *testing.T) {
	a, ha, err := newOpaqueToken()
	if err != nil {
		t.Fatal(err)
	}
	b, _, _ := newOpaqueToken()
	if a == b || len(a) < 40 || len(ha) != 32 {
		t.Fatalf("weak opaque token: %q", a)
	}
	if string(hashToken(a)) != string(ha) {
		t.Fatal("hash mismatch")
	}
}

func TestBearerToken(t *testing.T) {
	cases := map[string]bool{"Bearer abc": true, "bearer abc": true, "Basic abc": false, "Bearer ": false, "": false, "abc": false}
	for header, want := range cases {
		r := httptest.NewRequest("GET", "/", nil)
		if header != "" {
			r.Header.Set("Authorization", header)
		}
		if _, ok := bearerToken(r); ok != want {
			t.Errorf("%q: got %v want %v", header, ok, want)
		}
	}
}

func TestLawyerSlug(t *testing.T) {
	for name, prefix := range map[string]string{"Asha Rao": "asha-rao-", "  Dr. A.  K. Singh ": "dr-a-k-singh-", "अनिल": "lawyer-"} {
		s := lawyerSlug(name)
		if !strings.HasPrefix(s, prefix) || len(s) > 80 {
			t.Errorf("%q → %q", name, s)
		}
	}
}

func TestRandomDigits(t *testing.T) {
	seen := map[string]bool{}
	for i := 0; i < 50; i++ {
		c, err := randomDigits(6)
		if err != nil || len(c) != 6 || strings.Trim(c, "0123456789") != "" {
			t.Fatalf("bad code %q %v", c, err)
		}
		seen[c] = true
	}
	if len(seen) < 45 {
		t.Fatal("codes are not random enough")
	}
}
