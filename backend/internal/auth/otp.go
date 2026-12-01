package auth

import (
	"context"
	"crypto/hmac"
	"crypto/rand"
	"crypto/sha256"
	"encoding/hex"
	"errors"
	"fmt"
	"log/slog"
	"math/big"
	"strconv"
	"strings"
	"time"

	"github.com/redis/go-redis/v9"

	"github.com/trilineum/legaladvisory/backend/pkg/logger"
)

// Purpose scopes an OTP or verification token to one flow, so a code
// requested for login can never be used to reset a password.
type Purpose string

// OTP purposes.
const (
	PurposeRegister      Purpose = "REGISTER"
	PurposeLogin         Purpose = "LOGIN"
	PurposePasswordReset Purpose = "PASSWORD_RESET"
)

// OTP errors.
var (
	ErrOTPInvalid      = errors.New("auth: otp invalid or expired")
	ErrOTPCooldown     = errors.New("auth: otp requested too recently")
	ErrVerificationBad = errors.New("auth: verification token invalid")
	ErrSMSUnavailable  = errors.New("auth: sms provider not configured")
)

// OTP parameters.
const (
	otpDigits          = 6
	otpMaxAttempts     = 5
	otpResendCooldown  = 30 * time.Second
	verificationTTL    = 10 * time.Minute
	verificationPrefix = "auth:vt:"
)

// Sender delivers OTP codes. Implementations must never log the code
// (except DevLogSender, which is refused outside development).
type Sender interface {
	SendOTP(ctx context.Context, phone, code string, purpose Purpose) error
	// Available reports whether codes can actually be delivered.
	Available() bool
}

// DevLogSender writes codes to the log for local development. Config
// validation refuses OTP_DEV_LOG outside development/test.
type DevLogSender struct{}

// SendOTP implements Sender.
func (DevLogSender) SendOTP(ctx context.Context, phone, code string, purpose Purpose) error {
	logger.FromContext(ctx).WarnContext(ctx, "DEVELOPMENT ONLY: OTP code (never enabled in staging/production)",
		slog.String("phone", logger.MaskPhone(phone)), slog.String("purpose", string(purpose)),
		slog.String("dev_otp_code", code))
	return nil
}

// Available implements Sender.
func (DevLogSender) Available() bool { return true }

// UnavailableSender is used until an SMS provider is integrated (decision D-09).
type UnavailableSender struct{}

// SendOTP implements Sender.
func (UnavailableSender) SendOTP(context.Context, string, string, Purpose) error {
	return ErrSMSUnavailable
}

// Available implements Sender.
func (UnavailableSender) Available() bool { return false }

// OTPStore keeps OTP state in Redis. Codes are stored only as HMACs.
type OTPStore struct {
	rdb redis.UniversalClient
	key []byte
	ttl time.Duration
}

// NewOTPStore returns an OTPStore.
func NewOTPStore(rdb redis.UniversalClient, hmacKey []byte, ttl time.Duration) *OTPStore {
	return &OTPStore{rdb: rdb, key: hmacKey, ttl: ttl}
}

func otpKey(phone string, p Purpose) string { return "auth:otp:" + string(p) + ":" + phone }

func cooldownKey(phone string) string { return "auth:otp:cooldown:" + phone }

func (o *OTPStore) mac(phone string, p Purpose, code string) string {
	m := hmac.New(sha256.New, o.key)
	m.Write([]byte(string(p) + "|" + phone + "|" + code))
	return hex.EncodeToString(m.Sum(nil))
}

// Reserve enforces the per-phone resend cooldown. It is called for every
// request, whether or not a code is sent, so responses do not reveal
// whether an account exists.
func (o *OTPStore) Reserve(ctx context.Context, phone string) (time.Duration, error) {
	ok, err := o.rdb.SetNX(ctx, cooldownKey(phone), 1, otpResendCooldown).Result()
	if err != nil {
		return 0, err
	}
	if !ok {
		ttl, _ := o.rdb.PTTL(ctx, cooldownKey(phone)).Result()
		if ttl <= 0 {
			ttl = otpResendCooldown
		}
		return ttl, ErrOTPCooldown
	}
	return 0, nil
}

// Issue creates a new code for phone and purpose, replacing any previous one.
func (o *OTPStore) Issue(ctx context.Context, phone string, p Purpose) (string, error) {
	code, err := randomDigits(otpDigits)
	if err != nil {
		return "", err
	}
	key := otpKey(phone, p)
	pipe := o.rdb.TxPipeline()
	pipe.Del(ctx, key)
	pipe.HSet(ctx, key, "h", o.mac(phone, p, code), "a", 0)
	pipe.Expire(ctx, key, o.ttl)
	if _, err := pipe.Exec(ctx); err != nil {
		return "", fmt.Errorf("otp: store: %w", err)
	}
	return code, nil
}

// Verify checks code. Each attempt is counted before comparison; after
// otpMaxAttempts the code is destroyed. A correct code is single-use.
func (o *OTPStore) Verify(ctx context.Context, phone string, p Purpose, code string) error {
	key := otpKey(phone, p)
	attempts, err := o.rdb.HIncrBy(ctx, key, "a", 1).Result()
	if err != nil {
		return err
	}
	stored, err := o.rdb.HGet(ctx, key, "h").Result()
	if errors.Is(err, redis.Nil) || stored == "" {
		_ = o.rdb.Del(ctx, key) // HIncrBy may have created an empty hash
		return ErrOTPInvalid
	}
	if err != nil {
		return err
	}
	if attempts > otpMaxAttempts {
		_ = o.rdb.Del(ctx, key)
		return ErrOTPInvalid
	}
	if !hmac.Equal([]byte(stored), []byte(o.mac(phone, p, code))) {
		if attempts >= otpMaxAttempts {
			_ = o.rdb.Del(ctx, key)
		}
		return ErrOTPInvalid
	}
	return o.rdb.Del(ctx, key).Err()
}

// CreateVerification returns a short-lived, single-use token proving that
// the caller controls phone for purpose.
func (o *OTPStore) CreateVerification(ctx context.Context, phone string, p Purpose) (string, error) {
	plain, hash, err := newOpaqueToken()
	if err != nil {
		return "", err
	}
	if err := o.rdb.Set(ctx, verificationPrefix+hex.EncodeToString(hash), string(p)+"|"+phone, verificationTTL).Err(); err != nil {
		return "", err
	}
	return plain, nil
}

// PeekVerification returns the phone for a valid token without consuming it.
func (o *OTPStore) PeekVerification(ctx context.Context, token string, p Purpose) (string, error) {
	v, err := o.rdb.Get(ctx, verificationPrefix+hex.EncodeToString(hashToken(token))).Result()
	return parseVerification(v, err, p)
}

// ConsumeVerification returns the phone and destroys the token.
func (o *OTPStore) ConsumeVerification(ctx context.Context, token string, p Purpose) (string, error) {
	v, err := o.rdb.GetDel(ctx, verificationPrefix+hex.EncodeToString(hashToken(token))).Result()
	return parseVerification(v, err, p)
}

func parseVerification(v string, err error, p Purpose) (string, error) {
	if errors.Is(err, redis.Nil) {
		return "", ErrVerificationBad
	}
	if err != nil {
		return "", err
	}
	purpose, phone, ok := strings.Cut(v, "|")
	if !ok || Purpose(purpose) != p {
		return "", ErrVerificationBad
	}
	return phone, nil
}

func randomDigits(n int) (string, error) {
	upper := big.NewInt(1)
	for i := 0; i < n; i++ {
		upper.Mul(upper, big.NewInt(10))
	}
	x, err := rand.Int(rand.Reader, upper)
	if err != nil {
		return "", err
	}
	s := strconv.FormatInt(x.Int64(), 10)
	return strings.Repeat("0", n-len(s)) + s, nil
}
