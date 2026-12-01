//go:build integration

package tests

import (
	"bytes"
	"context"
	"crypto/ed25519"
	"crypto/rand"
	"encoding/json"
	"fmt"
	"math/big"
	"net/http"
	"net/http/httptest"
	"os"
	"sync"
	"testing"
	"time"

	"github.com/google/uuid"
	"github.com/redis/go-redis/v9"

	"github.com/trilineum/legaladvisory/backend/internal/app"
	"github.com/trilineum/legaladvisory/backend/internal/audit"
	"github.com/trilineum/legaladvisory/backend/internal/auth"
	"github.com/trilineum/legaladvisory/backend/internal/config"
	"github.com/trilineum/legaladvisory/backend/internal/module"
	"github.com/trilineum/legaladvisory/backend/internal/server"
	"github.com/trilineum/legaladvisory/backend/pkg/cache"
	"github.com/trilineum/legaladvisory/backend/pkg/database"
	"github.com/trilineum/legaladvisory/backend/pkg/password"
	"github.com/trilineum/legaladvisory/backend/pkg/ratelimit"
	"github.com/trilineum/legaladvisory/backend/pkg/storage"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// captureSender records OTP codes instead of sending SMS.
type captureSender struct {
	mu    sync.Mutex
	codes map[string]string // purpose|phone -> code
}

func (c *captureSender) SendOTP(_ context.Context, phone, code string, purpose auth.Purpose) error {
	c.mu.Lock()
	defer c.mu.Unlock()
	if c.codes == nil {
		c.codes = map[string]string{}
	}
	c.codes[string(purpose)+"|"+phone] = code
	return nil
}

func (c *captureSender) Available() bool { return true }

// code waits for the asynchronously delivered code.
func (c *captureSender) code(t *testing.T, phone string, purpose auth.Purpose) string {
	t.Helper()
	deadline := time.Now().Add(3 * time.Second)
	for time.Now().Before(deadline) {
		c.mu.Lock()
		code, ok := c.codes[string(purpose)+"|"+phone]
		c.mu.Unlock()
		if ok {
			return code
		}
		time.Sleep(10 * time.Millisecond)
	}
	t.Fatalf("no %s code delivered to %s", purpose, phone)
	return ""
}

// forget drops a delivered code so the next code() waits for a fresh one.
func (c *captureSender) forget(phone string, purpose auth.Purpose) {
	c.mu.Lock()
	defer c.mu.Unlock()
	delete(c.codes, string(purpose)+"|"+phone)
}

// sent reports whether a code was delivered (after a short wait).
func (c *captureSender) sent(phone string, purpose auth.Purpose) bool {
	time.Sleep(150 * time.Millisecond)
	c.mu.Lock()
	defer c.mu.Unlock()
	_, ok := c.codes[string(purpose)+"|"+phone]
	return ok
}

type authEnv struct {
	t       *testing.T
	handler http.Handler
	sender  *captureSender
	cfg     config.Config
	key     ed25519.PrivateKey
	rdb     *redis.Client
	ip      string
	modules []module.Module
}

var (
	sharedKey     ed25519.PrivateKey
	sharedKeyOnce sync.Once
	// sharedMessageKey is the chat encryption key of every test environment,
	// so several environments behave like API instances of one deployment.
	sharedMessageKey []byte
)

// newAuthEnv builds the real router (all modules) against the throwaway
// database and Redis. now shifts the auth clock (nil = real time).
func newAuthEnv(t *testing.T, now func() time.Time) *authEnv {
	t.Helper()
	return buildEnv(t, now, nil)
}

// buildEnv is newAuthEnv with an explicit object storage (nil = none).
func buildEnv(t *testing.T, now func() time.Time, st storage.ObjectStorage) *authEnv {
	t.Helper()
	return buildEnvWith(t, now, st, nil)
}

// buildEnvWith also lets a test adjust the configuration and dependencies
// (for example to point payments at a fake Cashfree server).
func buildEnvWith(t *testing.T, now func() time.Time, st storage.ObjectStorage, adjust func(*config.Config, *module.Deps)) *authEnv {
	t.Helper()
	// The application runs with least privilege, as when deployed.
	db := requireAppDB(t)
	redisURL := os.Getenv("TEST_REDIS_URL")
	if redisURL == "" {
		t.Skip("TEST_REDIS_URL not set")
	}
	rdb, err := cache.Connect(context.Background(), cache.Config{URL: redisURL})
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { _ = rdb.Close() })

	sharedKeyOnce.Do(func() {
		_, sharedKey, _ = ed25519.GenerateKey(rand.Reader)
		sharedMessageKey = make([]byte, 32)
		_, _ = rand.Read(sharedMessageKey)
	})
	otpKey := make([]byte, 32)
	_, _ = rand.Read(otpKey)

	cfg := config.Config{AppEnv: config.EnvTest, Auth: config.AuthConfig{
		JWTSigningKey: sharedKey, JWTKeyID: "k1", JWTIssuer: "legaladvisory-api", JWTAudience: "legaladvisory",
		OTPKey: otpKey, AccessTokenTTL: 15 * time.Minute, RefreshTokenTTL: 30 * 24 * time.Hour,
		SessionMaxLifetime: 90 * 24 * time.Hour, OTPTTL: 5 * time.Minute,
	}, Chat: config.ChatConfig{EncryptionKeyID: "test", EncryptionKey: sharedMessageKey, Window: 7 * 24 * time.Hour},
		Consult: config.ConsultationConfig{JoinEarly: 10 * time.Minute, JoinGrace: 15 * time.Minute, AutoCompleteAfter: 2 * time.Hour}}
	tx := database.NewTxManager(db)
	sender := &captureSender{}
	fast := password.Params{Memory: 1024, Iterations: 1, Parallelism: 1, SaltLength: 16, KeyLength: 32}
	deps := module.Deps{
		Config: cfg, DB: db, Tx: tx, Redis: rdb, Validator: validator.New(), Storage: st,
		Limiter: ratelimit.NewRedisLimiter(rdb, "test-rl-"+uuid.NewString()[:8]),
		Audit:   audit.NewRecorder(tx),
	}
	if adjust != nil {
		adjust(&cfg, &deps)
		deps.Config = cfg
	}
	modules := app.Modules(deps, auth.Options{Sender: sender, Now: now, PasswordParams: &fast})
	h := server.NewRouter(server.Options{
		MaxBodyBytes: 1 << 20, RequestTimeout: 10 * time.Second,
		Modules: modules,
	})
	return &authEnv{t: t, handler: h, sender: sender, cfg: cfg, key: sharedKey, rdb: rdb, ip: randomIP(), modules: modules}
}

func randomIP() string {
	a, _ := rand.Int(rand.Reader, big.NewInt(250))
	b, _ := rand.Int(rand.Reader, big.NewInt(250))
	c, _ := rand.Int(rand.Reader, big.NewInt(250))
	return fmt.Sprintf("10.%d.%d.%d", a.Int64()+1, b.Int64()+1, c.Int64()+1)
}

type apiResponse struct {
	Status  int
	Success bool            `json:"success"`
	Data    json.RawMessage `json:"data"`
	Message string          `json:"message"`
	Error   struct {
		Code    string         `json:"code"`
		Message string         `json:"message"`
		Details map[string]any `json:"details"`
	} `json:"error"`
	Header http.Header
	Raw    string
}

func (e *authEnv) call(method, path, token string, body any) apiResponse {
	e.t.Helper()
	var buf bytes.Buffer
	if body != nil {
		if s, ok := body.(string); ok {
			buf.WriteString(s)
		} else {
			_ = json.NewEncoder(&buf).Encode(body)
		}
	}
	req := httptest.NewRequest(method, path, &buf)
	req.RemoteAddr = e.ip + ":40000"
	req.Header.Set("User-Agent", "auth-integration-test")
	if body != nil {
		req.Header.Set("Content-Type", "application/json")
	}
	if token != "" {
		req.Header.Set("Authorization", "Bearer "+token)
	}
	rec := httptest.NewRecorder()
	e.handler.ServeHTTP(rec, req)
	var out apiResponse
	out.Raw = rec.Body.String()
	if err := json.Unmarshal(rec.Body.Bytes(), &out); err != nil {
		e.t.Fatalf("%s %s: invalid JSON response %q", method, path, rec.Body.String())
	}
	out.Status = rec.Code
	out.Header = rec.Header()
	return out
}

func (r apiResponse) decode(t *testing.T, v any) {
	t.Helper()
	if err := json.Unmarshal(r.Data, v); err != nil {
		t.Fatalf("decode data: %v (%s)", err, r.Raw)
	}
}

func expectStatus(t *testing.T, r apiResponse, status int, code string) {
	t.Helper()
	if r.Status != status {
		t.Fatalf("status = %d, want %d: %s", r.Status, status, r.Raw)
	}
	if code != "" && r.Error.Code != code {
		t.Fatalf("code = %q, want %q: %s", r.Error.Code, code, r.Raw)
	}
}

type tokens struct {
	AccessToken  string    `json:"access_token"`
	RefreshToken string    `json:"refresh_token"`
	SessionID    uuid.UUID `json:"session_id"`
	User         struct {
		ID          uuid.UUID `json:"id"`
		Roles       []string  `json:"roles"`
		AccountType string    `json:"account_type"`
		Lawyer      *struct {
			VerificationStatus string `json:"verification_status"`
		} `json:"lawyer"`
	} `json:"user"`
}

const testPassword = "plum-orbit-candle-42"

func newPhone() string { return randomPhone() }

func newEmail() string { return fmt.Sprintf("user-%s@example.test", uuid.NewString()[:12]) }

// verify runs OTP send + verify and returns the verification token.
func (e *authEnv) verify(phone string, purpose auth.Purpose) string {
	e.t.Helper()
	// Simulate the 30 s resend cooldown having passed (it is tested separately).
	_ = e.rdb.Del(context.Background(), "auth:otp:cooldown:"+phone).Err()
	// Codes arrive asynchronously; never read a code from an earlier send.
	e.sender.forget(phone, purpose)
	var sendPath = "/api/v1/auth/otp/send"
	if purpose == auth.PurposePasswordReset {
		r := e.call(http.MethodPost, "/api/v1/auth/password/forgot", "", map[string]string{"phone": phone})
		expectStatus(e.t, r, http.StatusAccepted, "")
	} else {
		r := e.call(http.MethodPost, sendPath, "", map[string]string{"phone": phone, "purpose": string(purpose)})
		expectStatus(e.t, r, http.StatusAccepted, "")
	}
	code := e.sender.code(e.t, phone, purpose)
	r := e.call(http.MethodPost, "/api/v1/auth/otp/verify", "", map[string]string{"phone": phone, "purpose": string(purpose), "code": code})
	expectStatus(e.t, r, http.StatusOK, "")
	var v struct {
		VerificationToken string `json:"verification_token"`
	}
	r.decode(e.t, &v)
	return v.VerificationToken
}

// register creates an account of kind "client" or "lawyer".
func (e *authEnv) register(kind, phone, email string) tokens {
	e.t.Helper()
	body := map[string]string{
		"verification_token": e.verify(phone, auth.PurposeRegister),
		"full_name":          "Test Person", "password": testPassword, "terms_version": "2026-10",
	}
	if email != "" {
		body["email"] = email
	}
	r := e.call(http.MethodPost, "/api/v1/auth/register/"+kind, "", body)
	expectStatus(e.t, r, http.StatusCreated, "")
	var tk tokens
	r.decode(e.t, &tk)
	return tk
}

func (e *authEnv) login(identifier, pw string) apiResponse {
	e.t.Helper()
	return e.call(http.MethodPost, "/api/v1/auth/login", "", map[string]string{"identifier": identifier, "password": pw})
}

// staffToken creates a STAFF user with role, starts a session directly in the
// database and signs an access token with the test key (staff password
// sign-in requires MFA, which arrives with the admin console).
func (e *authEnv) staffToken(role string) (string, uuid.UUID) {
	e.t.Helper()
	db := requireDB(e.t)
	ctx := context.Background()
	userID, family := uuid.New(), uuid.New()
	mustExec(e.t, db, `INSERT INTO users (id, email, full_name, account_type) VALUES ($1, $2, 'Staff Member', 'STAFF')`, userID, newEmail())
	mustExec(e.t, db, `INSERT INTO user_roles (user_id, role_id) SELECT $1, id FROM roles WHERE code = $2`, userID, role)
	hash := make([]byte, 32)
	_, _ = rand.Read(hash)
	mustExec(e.t, db, `INSERT INTO refresh_tokens (user_id, family_id, token_hash, expires_at) VALUES ($1, $2, $3, now() + interval '1 day')`,
		userID, family, hash)
	ts := auth.NewTokenService(e.key, "k1", "legaladvisory-api", "legaladvisory", 15*time.Minute, nil)
	tok, _, err := ts.IssueAccess(userID, family)
	if err != nil {
		e.t.Fatal(err)
	}
	_ = ctx
	return tok, userID
}

func auditCount(t *testing.T, action string, resource uuid.UUID) int {
	t.Helper()
	var n int
	if err := requireDB(t).QueryRow(context.Background(),
		`SELECT count(*) FROM audit_logs WHERE action = $1 AND (resource_id = $2 OR actor_id = $2)`, action, resource).Scan(&n); err != nil {
		t.Fatal(err)
	}
	return n
}

func hashWithFastParams(t *testing.T, plain string) string {
	t.Helper()
	h, err := password.NewHasher(password.Params{Memory: 1024, Iterations: 1, Parallelism: 1, SaltLength: 16, KeyLength: 32}).Hash(plain)
	if err != nil {
		t.Fatal(err)
	}
	return h
}
