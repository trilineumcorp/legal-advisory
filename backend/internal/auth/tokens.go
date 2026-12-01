package auth

import (
	"crypto/ed25519"
	"crypto/rand"
	"crypto/sha256"
	"encoding/base64"
	"errors"
	"fmt"
	"time"

	"github.com/golang-jwt/jwt/v5"
	"github.com/google/uuid"
)

// Token errors.
var (
	ErrTokenExpired = errors.New("auth: token expired")
	ErrTokenInvalid = errors.New("auth: token invalid")
)

const accessTokenUse = "access"

// accessClaims are the claims of an access token. Roles are deliberately not
// included: authorization always uses server-side state.
type accessClaims struct {
	jwt.RegisteredClaims
	SessionID string `json:"sid"`
	TokenUse  string `json:"token_use"`
}

// TokenService issues and verifies Ed25519-signed access tokens.
type TokenService struct {
	key      ed25519.PrivateKey
	pub      ed25519.PublicKey
	keyID    string
	issuer   string
	audience string
	ttl      time.Duration
	now      func() time.Time
}

// NewTokenService builds a TokenService.
func NewTokenService(key ed25519.PrivateKey, keyID, issuer, audience string, ttl time.Duration, now func() time.Time) *TokenService {
	if now == nil {
		now = time.Now
	}
	s := &TokenService{key: key, keyID: keyID, issuer: issuer, audience: audience, ttl: ttl, now: now}
	if len(key) == ed25519.PrivateKeySize {
		s.pub = key.Public().(ed25519.PublicKey)
	}
	return s
}

// IssueAccess returns a signed access token for the user's session.
func (s *TokenService) IssueAccess(userID, sessionID uuid.UUID) (string, time.Time, error) {
	if s.pub == nil {
		return "", time.Time{}, errors.New("auth: signing key not configured")
	}
	now := s.now().UTC()
	exp := now.Add(s.ttl)
	jti, err := uuid.NewV7()
	if err != nil {
		return "", time.Time{}, err
	}
	claims := accessClaims{
		RegisteredClaims: jwt.RegisteredClaims{
			Issuer:    s.issuer,
			Subject:   userID.String(),
			Audience:  jwt.ClaimStrings{s.audience},
			IssuedAt:  jwt.NewNumericDate(now),
			NotBefore: jwt.NewNumericDate(now),
			ExpiresAt: jwt.NewNumericDate(exp),
			ID:        jti.String(),
		},
		SessionID: sessionID.String(),
		TokenUse:  accessTokenUse,
	}
	tok := jwt.NewWithClaims(jwt.SigningMethodEdDSA, claims)
	tok.Header["kid"] = s.keyID
	signed, err := tok.SignedString(s.key)
	if err != nil {
		return "", time.Time{}, fmt.Errorf("auth: sign: %w", err)
	}
	return signed, exp, nil
}

// ParseAccess verifies a token and returns its user and session IDs.
// Only EdDSA tokens from this issuer, for this audience, with the expected
// key ID are accepted.
func (s *TokenService) ParseAccess(raw string) (userID, sessionID uuid.UUID, err error) {
	userID, sessionID, _, err = s.ParseAccessExpiry(raw)
	return userID, sessionID, err
}

// ParseAccessExpiry is ParseAccess that also returns when the token expires.
func (s *TokenService) ParseAccessExpiry(raw string) (userID, sessionID uuid.UUID, expiresAt time.Time, err error) {
	if s.pub == nil {
		return uuid.Nil, uuid.Nil, time.Time{}, ErrTokenInvalid
	}
	var claims accessClaims
	_, err = jwt.ParseWithClaims(raw, &claims, func(t *jwt.Token) (any, error) {
		if kid, _ := t.Header["kid"].(string); kid != s.keyID {
			return nil, ErrTokenInvalid
		}
		return s.pub, nil
	},
		jwt.WithValidMethods([]string{jwt.SigningMethodEdDSA.Alg()}),
		jwt.WithIssuer(s.issuer),
		jwt.WithAudience(s.audience),
		jwt.WithExpirationRequired(),
		jwt.WithIssuedAt(),
		jwt.WithTimeFunc(s.now),
	)
	if err != nil {
		if errors.Is(err, jwt.ErrTokenExpired) {
			return uuid.Nil, uuid.Nil, time.Time{}, ErrTokenExpired
		}
		return uuid.Nil, uuid.Nil, time.Time{}, ErrTokenInvalid
	}
	if claims.TokenUse != accessTokenUse {
		return uuid.Nil, uuid.Nil, time.Time{}, ErrTokenInvalid
	}
	userID, err1 := uuid.Parse(claims.Subject)
	sessionID, err2 := uuid.Parse(claims.SessionID)
	if err1 != nil || err2 != nil {
		return uuid.Nil, uuid.Nil, time.Time{}, ErrTokenInvalid
	}
	if claims.ExpiresAt == nil {
		return uuid.Nil, uuid.Nil, time.Time{}, ErrTokenInvalid
	}
	return userID, sessionID, claims.ExpiresAt.Time, nil
}

// TTL returns the access token lifetime.
func (s *TokenService) TTL() time.Duration { return s.ttl }

// newOpaqueToken returns a random URL-safe token and its SHA-256 hash.
// Only the hash is ever stored.
func newOpaqueToken() (plain string, hash []byte, err error) {
	b := make([]byte, 32)
	if _, err := rand.Read(b); err != nil {
		return "", nil, err
	}
	plain = base64.RawURLEncoding.EncodeToString(b)
	return plain, hashToken(plain), nil
}

func hashToken(plain string) []byte {
	sum := sha256.Sum256([]byte(plain))
	return sum[:]
}
