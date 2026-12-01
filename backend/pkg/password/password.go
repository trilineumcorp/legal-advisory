// Package password hashes passwords with argon2id and enforces the password
// policy (docs/SECURITY.md §2.1).
//
// Hashes use the PHC string format so parameters can be upgraded over time:
//
//	$argon2id$v=19$m=65536,t=3,p=2$<salt>$<hash>
package password

import (
	"crypto/rand"
	"crypto/subtle"
	"encoding/base64"
	"errors"
	"fmt"
	"runtime"
	"strings"
	"sync/atomic"
	"unicode"
	"unicode/utf8"

	"golang.org/x/crypto/argon2"
)

// Params are argon2id cost parameters.
type Params struct {
	Memory      uint32 // KiB
	Iterations  uint32
	Parallelism uint8
	SaltLength  uint32
	KeyLength   uint32
}

// DefaultParams follow OWASP guidance for argon2id (64 MiB, t=3, p=2).
var DefaultParams = Params{Memory: 64 * 1024, Iterations: 3, Parallelism: 2, SaltLength: 16, KeyLength: 32}

// Policy limits.
const (
	MinLength = 10
	MaxLength = 128
)

// ErrMismatch is returned when a password does not match its hash.
var ErrMismatch = errors.New("password: mismatch")

// ErrInvalidHash is returned for malformed or unsupported hashes.
var ErrInvalidHash = errors.New("password: invalid hash")

var b64 = base64.RawStdEncoding

// Each argon2id derivation takes Params.Memory (64 MiB by default), and the
// work is CPU-bound, so running more at once than there are cores only adds
// memory. Derivations wait for one of a few slots: 50 sign-ins arriving
// together use at most MaxConcurrent × 64 MiB instead of 3.2 GB.
var (
	MaxConcurrent = max(1, min(runtime.GOMAXPROCS(0), 4))
	slots         = make(chan struct{}, MaxConcurrent)
	running       atomic.Int32 // derivations in progress (tests)
	peak          atomic.Int32
)

func derive(plain string, salt []byte, p Params, keyLen uint32) []byte {
	slots <- struct{}{}
	defer func() { <-slots }()
	n := running.Add(1)
	defer running.Add(-1)
	for {
		if old := peak.Load(); n <= old || peak.CompareAndSwap(old, n) {
			break
		}
	}
	return argon2.IDKey([]byte(plain), salt, p.Iterations, p.Memory, p.Parallelism, keyLen)
}

// Hasher hashes and verifies passwords.
type Hasher struct {
	params Params
	// dummy is a valid hash used to equalise timing for unknown accounts.
	dummy string
}

// NewHasher returns a Hasher using p.
func NewHasher(p Params) *Hasher {
	h := &Hasher{params: p}
	h.dummy, _ = h.Hash("dummy-password-for-timing-equalisation")
	return h
}

// Hash returns the PHC-encoded argon2id hash of plain.
func (h *Hasher) Hash(plain string) (string, error) {
	salt := make([]byte, h.params.SaltLength)
	if _, err := rand.Read(salt); err != nil {
		return "", fmt.Errorf("password: salt: %w", err)
	}
	key := derive(plain, salt, h.params, h.params.KeyLength)
	return fmt.Sprintf("$argon2id$v=%d$m=%d,t=%d,p=%d$%s$%s",
		argon2.Version, h.params.Memory, h.params.Iterations, h.params.Parallelism,
		b64.EncodeToString(salt), b64.EncodeToString(key)), nil
}

// Verify checks plain against encoded in constant time. needsRehash reports
// whether the hash uses weaker parameters than the hasher's and should be
// replaced after a successful login.
func (h *Hasher) Verify(plain, encoded string) (needsRehash bool, err error) {
	p, salt, key, err := decode(encoded)
	if err != nil {
		return false, err
	}
	other := derive(plain, salt, p, uint32(len(key))) //nolint:gosec // key length is ≤ 64 bytes
	if subtle.ConstantTimeCompare(key, other) != 1 {
		return false, ErrMismatch
	}
	needsRehash = p.Memory < h.params.Memory || p.Iterations < h.params.Iterations ||
		p.Parallelism < h.params.Parallelism || uint32(len(key)) < h.params.KeyLength //nolint:gosec // as above
	return needsRehash, nil
}

// VerifyDummy spends the same time as a real verification. Call it when the
// account does not exist so response timing does not reveal that.
func (h *Hasher) VerifyDummy(plain string) {
	_, _ = h.Verify(plain, h.dummy)
}

func decode(encoded string) (Params, []byte, []byte, error) {
	parts := strings.Split(encoded, "$")
	// "", "argon2id", "v=19", "m=..,t=..,p=..", salt, hash
	if len(parts) != 6 || parts[1] != "argon2id" {
		return Params{}, nil, nil, ErrInvalidHash
	}
	var version int
	if _, err := fmt.Sscanf(parts[2], "v=%d", &version); err != nil || version != argon2.Version {
		return Params{}, nil, nil, ErrInvalidHash
	}
	var p Params
	if _, err := fmt.Sscanf(parts[3], "m=%d,t=%d,p=%d", &p.Memory, &p.Iterations, &p.Parallelism); err != nil {
		return Params{}, nil, nil, ErrInvalidHash
	}
	if p.Memory == 0 || p.Iterations == 0 || p.Parallelism == 0 || p.Memory > 1<<21 || p.Iterations > 20 {
		return Params{}, nil, nil, ErrInvalidHash
	}
	salt, err := b64.DecodeString(parts[4])
	if err != nil || len(salt) < 8 {
		return Params{}, nil, nil, ErrInvalidHash
	}
	key, err := b64.DecodeString(parts[5])
	if err != nil || len(key) < 16 || len(key) > 64 {
		return Params{}, nil, nil, ErrInvalidHash
	}
	return p, salt, key, nil
}

// PolicyError explains why a password is not acceptable. Code is a stable
// machine code; Message is safe to show (it never echoes the password).
type PolicyError struct {
	Code    string
	Message string
}

func (e *PolicyError) Error() string { return "password policy: " + e.Code }

// commonPasswords is a small deny-list of the most frequently breached
// passwords that satisfy the length rule. A breached-password check
// (k-anonymity) can be added later without changing callers.
var commonPasswords = map[string]struct{}{
	"1234567890": {}, "12345678910": {}, "123456789012": {}, "0123456789": {}, "9876543210": {},
	"qwertyuiop": {}, "1q2w3e4r5t": {}, "1qaz2wsx3edc": {}, "password12": {}, "password123": {},
	"password1234": {}, "passw0rd123": {}, "iloveyou123": {}, "qwerty12345": {}, "qwerty123456": {},
	"abcdefghij": {}, "abc1234567": {}, "letmein1234": {}, "welcome123": {}, "welcome1234": {},
	"admin12345": {}, "administrator": {}, "india12345": {}, "india@123": {}, "indian12345": {},
	"secret1234": {}, "changeme123": {}, "11111111111": {}, "1111111111": {}, "0000000000": {},
}

// Validate checks plain against the policy. personal are values the
// password must not contain (e.g. the phone number or email local part).
func Validate(plain string, personal ...string) error {
	n := utf8.RuneCountInString(plain)
	if n < MinLength {
		return &PolicyError{Code: "too_short", Message: fmt.Sprintf("must be at least %d characters", MinLength)}
	}
	if n > MaxLength {
		return &PolicyError{Code: "too_long", Message: fmt.Sprintf("must be at most %d characters", MaxLength)}
	}
	if strings.TrimSpace(plain) == "" || allSameRune(plain) {
		return &PolicyError{Code: "too_weak", Message: "is too easy to guess"}
	}
	lower := strings.ToLower(plain)
	if _, ok := commonPasswords[lower]; ok {
		return &PolicyError{Code: "too_common", Message: "is too common; choose a less predictable password"}
	}
	for _, p := range personal {
		p = strings.ToLower(strings.TrimSpace(p))
		if len(p) >= 4 && strings.Contains(lower, p) {
			return &PolicyError{Code: "contains_personal_info", Message: "must not contain your phone number, email or name"}
		}
	}
	return nil
}

func allSameRune(s string) bool {
	first, _ := utf8.DecodeRuneInString(s)
	for _, r := range s {
		if r != first && !unicode.IsSpace(r) {
			return false
		}
	}
	return true
}
