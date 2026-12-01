package config

import (
	"crypto/rand"
	"crypto/rsa"
	"crypto/x509"
	"encoding/base64"
	"encoding/json"
	"encoding/pem"
	"errors"
	"strings"
	"sync"
	"testing"
	"time"
)

func env(m map[string]string) func(string) string {
	return func(k string) string { return m[k] }
}

func base() map[string]string {
	return map[string]string{
		"DATABASE_URL": "postgres://u:p@localhost:5432/db?sslmode=disable",
		"REDIS_URL":    "redis://localhost:6379/0",
	}
}

func TestDefaults(t *testing.T) {
	cfg, err := LoadFrom(env(base()))
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if cfg.AppEnv != EnvDevelopment || cfg.HTTP.Addr != ":8080" || cfg.HTTP.ReadTimeout != 15*time.Second {
		t.Fatalf("unexpected defaults: %+v", cfg)
	}
}

func TestRequiredValues(t *testing.T) {
	_, err := LoadFrom(env(map[string]string{}))
	if err == nil || !strings.Contains(err.Error(), "DATABASE_URL") || !strings.Contains(err.Error(), "REDIS_URL") {
		t.Fatalf("expected missing-value errors, got %v", err)
	}
}

func TestInvalidValues(t *testing.T) {
	m := base()
	m["HTTP_READ_TIMEOUT"] = "soon"
	m["CORS_ALLOWED_ORIGINS"] = "http://localhost:3000, *"
	if _, err := LoadFrom(env(m)); err == nil {
		t.Fatal("expected error for invalid duration")
	}
	delete(m, "HTTP_READ_TIMEOUT")
	if _, err := LoadFrom(env(m)); err == nil || !strings.Contains(err.Error(), "CORS") {
		t.Fatalf("expected CORS wildcard error, got %v", err)
	}
}

func TestProductionSafetyRules(t *testing.T) {
	m := base()
	m["APP_ENV"] = EnvProduction
	m["LOG_LEVEL"] = "debug"
	_, err := LoadFrom(env(m))
	if err == nil {
		t.Fatal("expected production validation errors")
	}
	for _, want := range []string{"TLS", "rediss", "debug"} {
		if !strings.Contains(err.Error(), want) {
			t.Errorf("missing %q in %v", want, err)
		}
	}

	m = prodEnv()
	if _, err := LoadFrom(env(m)); err != nil {
		t.Fatalf("valid production config rejected: %v", err)
	}
}

func TestDerivedDefaults(t *testing.T) {
	cfg, err := LoadFrom(env(base()))
	if err != nil {
		t.Fatal(err)
	}
	if !cfg.APIDocsEnabled || !cfg.RateLimit.Enabled || cfg.RateLimit.Burst != cfg.RateLimit.PerMinute {
		t.Fatalf("unexpected derived defaults: %+v", cfg)
	}
	if cfg.HTTP.RequestTimeout >= cfg.HTTP.WriteTimeout {
		t.Fatal("request timeout must be shorter than the write timeout")
	}

	m := prodEnv()
	cfg, err = LoadFrom(env(m))
	if err != nil {
		t.Fatal(err)
	}
	if cfg.APIDocsEnabled {
		t.Fatal("API docs must default to off in production")
	}
}

func TestTimeoutAndRateLimitValidation(t *testing.T) {
	m := base()
	m["HTTP_REQUEST_TIMEOUT"] = "60s" // longer than the 30s write timeout
	if _, err := LoadFrom(env(m)); err == nil || !strings.Contains(err.Error(), "HTTP_REQUEST_TIMEOUT") {
		t.Fatalf("expected request timeout error, got %v", err)
	}

	m = base()
	m["RATE_LIMIT_PER_MINUTE"] = "0"
	if _, err := LoadFrom(env(m)); err == nil || !strings.Contains(err.Error(), "RATE_LIMIT") {
		t.Fatalf("expected rate limit error, got %v", err)
	}

	m = withEnv(prodEnv(), "APP_ENV", EnvStaging, "RATE_LIMIT_ENABLED", "false")
	if _, err := LoadFrom(env(m)); err == nil {
		t.Fatal("disabling rate limiting outside development must be rejected")
	}
}

// testServiceAccount is a generated key, for validation only.
var testServiceAccount = sync.OnceValue(func() string {
	key, err := rsa.GenerateKey(rand.Reader, 2048)
	if err != nil {
		panic(err)
	}
	block := pem.EncodeToMemory(&pem.Block{Type: "RSA PRIVATE KEY", Bytes: x509.MarshalPKCS1PrivateKey(key)})
	raw, _ := json.Marshal(map[string]string{"project_id": "p", "client_email": "svc@p.example", "private_key": string(block)})
	return string(raw)
})

// prodEnv is a minimal valid production environment (test-only key material).
func prodEnv() map[string]string {
	return map[string]string{
		"APP_ENV":            EnvProduction,
		"DATABASE_URL":       "postgres://u:p@db:5432/app?sslmode=verify-full",
		"REDIS_URL":          "rediss://cache:6379/0",
		"JWT_SIGNING_KEY":    base64.StdEncoding.EncodeToString(make([]byte, 32)),
		"OTP_HMAC_KEY":       base64.StdEncoding.EncodeToString(make([]byte, 32)),
		"MFA_ENCRYPTION_KEY": base64.StdEncoding.EncodeToString(make([]byte, 32)),
		// All-zero placeholder keys for validation only.
		"MESSAGE_ENCRYPTION_KEY":   base64.StdEncoding.EncodeToString(make([]byte, 32)),
		"STORAGE_DRIVER":           "s3",
		"FCM_SERVICE_ACCOUNT_JSON": testServiceAccount(),
		"LIVEKIT_URL":              "wss://livekit.example.test",
		"LIVEKIT_API_KEY":          "placeholder-key",
		"LIVEKIT_API_SECRET":       "placeholder-secret",
		"ANTIVIRUS_PROVIDER":       "clamav",
		"CLAMAV_ADDRESS":           "clamav.internal:3310",
		"S3_BUCKET":                "legaladvisory-private-prod",
		// Placeholder values for validation only (not credentials).
		"PAYMENTS_PROVIDER":    "cashfree",
		"CASHFREE_APP_ID":      "placeholder-app-id",
		"CASHFREE_SECRET_KEY":  "placeholder-secret",
		"CASHFREE_ENVIRONMENT": "production",
	}
}

func TestPaymentsConfig(t *testing.T) {
	cfg, err := LoadFrom(env(base()))
	if err != nil || cfg.Payments.Provider != PaymentsNone {
		t.Fatalf("development defaults to no payments: %+v %v", cfg.Payments.Provider, err)
	}
	sandbox := func(extra map[string]string) map[string]string {
		m := map[string]string{"PAYMENTS_PROVIDER": "cashfree", "CASHFREE_APP_ID": "app", "CASHFREE_SECRET_KEY": "s",
			"CASHFREE_ENVIRONMENT": "sandbox"}
		for k, v := range extra {
			m[k] = v
		}
		return m
	}
	cases := []struct {
		name    string
		prod    bool
		set     map[string]string
		wantErr string
	}{
		{"missing secret", false, map[string]string{"PAYMENTS_PROVIDER": "cashfree", "CASHFREE_APP_ID": "app"}, "are required"},
		{"unknown environment", false, sandbox(map[string]string{"CASHFREE_ENVIRONMENT": "live"}), "sandbox or production"},
		{"production keys outside production", false, sandbox(map[string]string{"CASHFREE_ENVIRONMENT": "production"}), "sandbox outside production"},
		{"sandbox in production", true, map[string]string{"CASHFREE_ENVIRONMENT": "sandbox"}, "must be production in production"},
		{"bad API version", false, sandbox(map[string]string{"CASHFREE_API_VERSION": "latest"}), "CASHFREE_API_VERSION"},
		{"short webhook secret", false, sandbox(map[string]string{"CASHFREE_WEBHOOK_SECRET": "short"}), "at least 16"},
		{"base URL override in production", true, map[string]string{"CASHFREE_BASE_URL": "https://evil.example"}, "cannot be overridden"},
		{"plain http base URL", false, sandbox(map[string]string{"CASHFREE_BASE_URL": "http://api.example"}), "https"},
		{"plain http notify URL", false, sandbox(map[string]string{"CASHFREE_NOTIFY_URL": "http://api.example/hook"}), "https"},
		{"unknown provider", false, map[string]string{"PAYMENTS_PROVIDER": "razorpay"}, "cashfree or none"},
		{"payments off in production", true, map[string]string{"PAYMENTS_PROVIDER": "none"}, "must be cashfree"},
	}
	for _, c := range cases {
		m := base()
		if c.prod {
			m = prodEnv()
		}
		for k, v := range c.set {
			m[k] = v
		}
		if _, err := LoadFrom(env(m)); err == nil || !strings.Contains(err.Error(), c.wantErr) {
			t.Errorf("%s: err = %v, want %q", c.name, err, c.wantErr)
		}
	}
	m := base()
	for k, v := range sandbox(map[string]string{"CASHFREE_BASE_URL": "http://127.0.0.1:9999"}) {
		m[k] = v
	}
	cfg, err = LoadFrom(env(m))
	if err != nil {
		t.Fatalf("valid test configuration rejected: %v", err)
	}
	if cfg.Payments.APIVersion != "2026-01-01" || len(cfg.Payments.WebhookKeys()) != 1 || cfg.Payments.WebhookKeys()[0] != "s" {
		t.Fatalf("defaults = %+v", cfg.Payments)
	}
	cfg.Payments.WebhookSecret = "previous-secret-key"
	if keys := cfg.Payments.WebhookKeys(); len(keys) != 2 || keys[0] != "previous-secret-key" {
		t.Fatalf("rotation keys = %v", keys)
	}
}

func TestStorageConfig(t *testing.T) {
	cfg, err := LoadFrom(env(base()))
	if err != nil || cfg.Storage.Driver != StorageNone {
		t.Fatalf("development defaults to no storage: %+v %v", cfg.Storage, err)
	}

	m := base()
	m["STORAGE_DRIVER"] = "s3"
	if _, err := LoadFrom(env(m)); err == nil || !strings.Contains(err.Error(), "S3_BUCKET") {
		t.Fatalf("s3 without bucket must fail, got %v", err)
	}

	m = base()
	m["STORAGE_DRIVER"] = "ftp"
	if _, err := LoadFrom(env(m)); err == nil {
		t.Fatal("unknown driver must fail")
	}

	m = prodEnv()
	m["S3_ACCESS_KEY_ID"] = "AKIA-local"
	m["S3_SECRET_ACCESS_KEY"] = "secret"
	if _, err := LoadFrom(env(m)); err == nil || !strings.Contains(err.Error(), "ambient credentials") {
		t.Fatalf("static keys in production must fail, got %v", err)
	}

	m = prodEnv()
	m["STORAGE_DRIVER"] = "none"
	if _, err := LoadFrom(env(m)); err == nil || !strings.Contains(err.Error(), "STORAGE_DRIVER") {
		t.Fatalf("production without storage must fail, got %v", err)
	}
}

func TestAuthKeys(t *testing.T) {
	cfg, err := LoadFrom(env(base()))
	if err != nil {
		t.Fatal(err)
	}
	if !cfg.Auth.EphemeralKeys || cfg.Auth.JWTSigningKey == nil || len(cfg.Auth.OTPKey) != 32 {
		t.Fatal("development must generate ephemeral keys when none are configured")
	}

	m := prodEnv()
	delete(m, "JWT_SIGNING_KEY")
	if _, err := LoadFrom(env(m)); err == nil || !strings.Contains(err.Error(), "JWT_SIGNING_KEY") {
		t.Fatalf("production without signing key must fail, got %v", err)
	}

	m = prodEnv()
	m["OTP_DEV_LOG"] = "true"
	if _, err := LoadFrom(env(m)); err == nil || !strings.Contains(err.Error(), "OTP_DEV_LOG") {
		t.Fatalf("OTP_DEV_LOG in production must fail, got %v", err)
	}

	m = prodEnv()
	m["JWT_SIGNING_KEY"] = base64.StdEncoding.EncodeToString([]byte("short"))
	_, err = LoadFrom(env(m))
	if err == nil || strings.Contains(err.Error(), m["JWT_SIGNING_KEY"]) {
		t.Fatalf("bad key must fail without echoing it: %v", err)
	}

	m = prodEnv()
	m["ACCESS_TOKEN_TTL"] = "2h"
	if _, err := LoadFrom(env(m)); err == nil || !strings.Contains(err.Error(), "ACCESS_TOKEN_TTL") {
		t.Fatalf("long access TTL must fail, got %v", err)
	}
}

func withEnv(m map[string]string, kv ...string) map[string]string {
	for i := 0; i+1 < len(kv); i += 2 {
		m[kv[i]] = kv[i+1]
	}
	return m
}

func TestChatConfig(t *testing.T) {
	cfg, err := LoadFrom(env(base()))
	if err != nil {
		t.Fatal(err)
	}
	if !cfg.Chat.EphemeralKey || len(cfg.Chat.EncryptionKey) != 32 || cfg.Chat.Window != 7*24*time.Hour {
		t.Fatalf("development chat defaults: ephemeral=%v key=%d window=%v", cfg.Chat.EphemeralKey, len(cfg.Chat.EncryptionKey), cfg.Chat.Window)
	}

	m := prodEnv()
	delete(m, "MESSAGE_ENCRYPTION_KEY")
	if _, err := LoadFrom(env(m)); err == nil || !strings.Contains(err.Error(), "MESSAGE_ENCRYPTION_KEY must be configured") {
		t.Fatalf("production without a message key: %v", err)
	}

	key := func(n int) string { return base64.StdEncoding.EncodeToString(make([]byte, n)) }
	bad := []map[string]string{
		{"MESSAGE_ENCRYPTION_KEY": key(48)},
		{"MESSAGE_ENCRYPTION_PREVIOUS_KEYS": "old:" + key(16)},
		{"MESSAGE_ENCRYPTION_PREVIOUS_KEYS": "nocolon"},
		{"MESSAGE_ENCRYPTION_PREVIOUS_KEYS": "m1:" + key(32)}, // repeats the active ID
		{"CHAT_WINDOW": "10m"},
	}
	for _, set := range bad {
		m := base()
		for k, v := range set {
			m[k] = v
		}
		if _, err := LoadFrom(env(m)); err == nil {
			t.Errorf("accepted %v", set)
		}
	}

	m = base()
	m["MESSAGE_ENCRYPTION_KEY_ID"] = "m2"
	m["MESSAGE_ENCRYPTION_KEY"] = key(32)
	m["MESSAGE_ENCRYPTION_PREVIOUS_KEYS"] = "m1:" + key(32)
	cfg, err = LoadFrom(env(m))
	if err != nil || cfg.Chat.EphemeralKey || len(cfg.Chat.PreviousKeys) != 1 || cfg.Chat.PreviousKeys[0].ID != "m1" {
		t.Fatalf("rotation config: %+v %v", cfg.Chat.PreviousKeys, err)
	}
}

func TestAntivirusConfig(t *testing.T) {
	cfg, err := LoadFrom(env(base()))
	if err != nil || cfg.Antivirus.Provider != AntivirusNone || cfg.Antivirus.Timeout != 30*time.Second {
		t.Fatalf("development default: %+v %v", cfg.Antivirus, err)
	}
	m := prodEnv()
	m["ANTIVIRUS_PROVIDER"] = "none"
	if _, err := LoadFrom(env(m)); err == nil || !strings.Contains(err.Error(), "ANTIVIRUS_PROVIDER must be clamav") {
		t.Fatalf("production without scanning: %v", err)
	}
	for _, set := range []map[string]string{
		{"ANTIVIRUS_PROVIDER": "clamav"}, // no address
		{"ANTIVIRUS_PROVIDER": "virustotal"},
		{"ANTIVIRUS_TIMEOUT": "10m"},
	} {
		m := base()
		for k, v := range set {
			m[k] = v
		}
		if _, err := LoadFrom(env(m)); err == nil {
			t.Errorf("accepted %v", set)
		}
	}
}

func TestConsultationConfig(t *testing.T) {
	cfg, err := LoadFrom(env(base()))
	if err != nil {
		t.Fatal(err)
	}
	c := cfg.Consult
	if c.LiveKitConfigured() || c.JoinEarly != 10*time.Minute || c.JoinGrace != 15*time.Minute || c.AutoCompleteAfter != 2*time.Hour {
		t.Fatalf("defaults: %+v", c)
	}
	for _, set := range []map[string]string{
		{"LIVEKIT_URL": "https://lk.example.test", "LIVEKIT_API_KEY": "k", "LIVEKIT_API_SECRET": "s"},
		{"LIVEKIT_URL": "wss://lk.example.test"}, // no credentials
		{"CONSULTATION_JOIN_EARLY": "11m"},
		{"CONSULTATION_JOIN_GRACE": "2h"},
		{"CONSULTATION_AUTO_COMPLETE_AFTER": "10m"},
	} {
		m := base()
		for k, v := range set {
			m[k] = v
		}
		if _, err := LoadFrom(env(m)); err == nil {
			t.Errorf("accepted %v", set)
		}
	}
	m := prodEnv()
	delete(m, "LIVEKIT_URL")
	if _, err := LoadFrom(env(m)); err == nil || !strings.Contains(err.Error(), "LIVEKIT_URL must be configured") {
		t.Fatalf("production without LiveKit: %v", err)
	}
	m = prodEnv()
	m["LIVEKIT_URL"] = "ws://lk.example.test"
	if _, err := LoadFrom(env(m)); err == nil || !strings.Contains(err.Error(), "wss://") {
		t.Fatalf("production over plain ws: %v", err)
	}
}

func TestSecretFiles(t *testing.T) {
	files := map[string]string{"/run/secrets/db": "postgres://api:s3cret@db/app?sslmode=verify-full\n"}
	read := func(p string) ([]byte, error) {
		if v, ok := files[p]; ok {
			return []byte(v), nil
		}
		return nil, errors.New("no such file")
	}
	vars := map[string]string{
		"DATABASE_URL_FILE": "/run/secrets/db",
		"REDIS_URL":         "rediss://cache:6380/0",
		"JWT_SIGNING_KEY":   "inline", "JWT_SIGNING_KEY_FILE": "/run/secrets/jwt",
		"OTP_HMAC_KEY_FILE": "/run/secrets/missing",
	}
	lookup, errs := WithSecretFiles(func(k string) string { return vars[k] }, read)
	if got := lookup("DATABASE_URL"); got != "postgres://api:s3cret@db/app?sslmode=verify-full" {
		t.Fatalf("from file: %q", got)
	}
	if got := lookup("REDIS_URL"); got != "rediss://cache:6380/0" {
		t.Fatalf("plain variable: %q", got)
	}
	_ = lookup("JWT_SIGNING_KEY")
	_ = lookup("OTP_HMAC_KEY")
	_ = lookup("OTP_HMAC_KEY") // reported once
	problems := errs()
	if len(problems) != 2 {
		t.Fatalf("problems = %v", problems)
	}
	joined := errors.Join(problems...).Error()
	if !strings.Contains(joined, "JWT_SIGNING_KEY and JWT_SIGNING_KEY_FILE are both set") ||
		!strings.Contains(joined, "OTP_HMAC_KEY_FILE: cannot read /run/secrets/missing") || strings.Contains(joined, "inline") {
		t.Fatalf("problems = %s", joined)
	}
}

// railwayEnv is a valid production environment as deployed on Railway:
// Postgres and Redis on the private network, Cloudflare R2 for files.
// Placeholder values only.
func railwayEnv() map[string]string {
	m := prodEnv()
	delete(m, "S3_BUCKET")
	for k, v := range map[string]string{
		"PORT":                 "8080",
		"DATABASE_URL":         "postgresql://legaladvisory_api:placeholder@postgres.railway.internal:5432/railway?sslmode=require",
		"REDIS_URL":            "redis://default:placeholder@redis.railway.internal:6379",
		"CLIENT_IP_HEADER":     "X-Real-IP",
		"STORAGE_DRIVER":       "r2",
		"R2_ACCOUNT_ID":        "0123456789abcdef0123456789abcdef",
		"R2_ACCESS_KEY_ID":     "placeholder-access-key-id",
		"R2_SECRET_ACCESS_KEY": "placeholder-secret-access-key",
		"R2_BUCKET_NAME":       "legaladvisory-private",
	} {
		m[k] = v
	}
	return m
}

func TestRailwayConfig(t *testing.T) {
	cfg, err := LoadFrom(env(railwayEnv()))
	if err != nil {
		t.Fatalf("Railway production environment must be valid: %v", err)
	}
	if cfg.HTTP.Addr != ":8080" || cfg.HTTP.ClientIPHeader != "X-Real-IP" {
		t.Fatalf("http = %+v", cfg.HTTP)
	}
	s := cfg.Storage
	if s.Driver != StorageR2 || s.Region != "auto" || !s.UsePathStyle || s.Bucket != "legaladvisory-private" ||
		s.Endpoint != "https://0123456789abcdef0123456789abcdef.r2.cloudflarestorage.com" {
		t.Fatalf("storage = %+v", s)
	}
	if cfg.DB.StartupWait != time.Minute || cfg.DB.ConnectTimeout != 5*time.Second || cfg.Redis.StartupWait != time.Minute {
		t.Fatalf("connection defaults: %+v %+v", cfg.DB, cfg.Redis)
	}
}

func TestListenAddress(t *testing.T) {
	for _, tc := range []struct {
		env  map[string]string
		want string
	}{
		{map[string]string{}, ":8080"},
		{map[string]string{"PORT": "3456"}, ":3456"},                       // the platform's port wins
		{map[string]string{"PORT": "3456", "HTTP_ADDR": ":9000"}, ":3456"}, // over HTTP_ADDR's port
		{map[string]string{"PORT": "3456", "HTTP_ADDR": "0.0.0.0:9000"}, "0.0.0.0:3456"},
		{map[string]string{"HTTP_ADDR": "127.0.0.1:9000"}, "127.0.0.1:9000"},
	} {
		m := base()
		for k, v := range tc.env {
			m[k] = v
		}
		cfg, err := LoadFrom(env(m))
		if err != nil || cfg.HTTP.Addr != tc.want {
			t.Errorf("%v: addr %q, err %v; want %q", tc.env, cfg.HTTP.Addr, err, tc.want)
		}
	}
	for _, bad := range []string{"0", "65536", "http", "80a"} {
		if _, err := LoadFrom(env(withEnv(base(), "PORT", bad))); err == nil || !strings.Contains(err.Error(), "PORT") {
			t.Errorf("PORT=%q accepted: %v", bad, err)
		}
	}
}

func TestPrivateNetworkTLSRules(t *testing.T) {
	cases := []struct {
		name, key, value, wantErr string
	}{
		{"redis plain text on the public internet", "REDIS_URL", "redis://default:p@redis-proxy.example.net:6379", "REDIS_URL"},
		{"redis on a look-alike host", "REDIS_URL", "redis://default:p@redis.railway.internal.evil.example:6379", "REDIS_URL"},
		{"postgres without sslmode on a public host", "DATABASE_URL", "postgresql://u:p@db.example.net:5432/app", "DATABASE_URL"},
		{"postgres private network without TLS", "DATABASE_URL", "postgresql://u:p@postgres.railway.internal:5432/railway", ""},
		{"redis TLS anywhere", "REDIS_URL", "rediss://default:p@redis.example.net:6380", ""},
	}
	for _, tc := range cases {
		_, err := LoadFrom(env(withEnv(railwayEnv(), tc.key, tc.value)))
		switch {
		case tc.wantErr == "" && err != nil:
			t.Errorf("%s: %v", tc.name, err)
		case tc.wantErr != "" && (err == nil || !strings.Contains(err.Error(), tc.wantErr)):
			t.Errorf("%s: got %v", tc.name, err)
		}
		if err != nil && strings.Contains(err.Error(), ":p@") {
			t.Errorf("%s: the error repeats the URL", tc.name)
		}
	}
}

func TestR2Config(t *testing.T) {
	cases := []struct {
		name    string
		env     []string
		wantErr string
	}{
		{"missing bucket", []string{"R2_BUCKET_NAME", ""}, "R2_BUCKET_NAME"},
		{"invalid bucket", []string{"R2_BUCKET_NAME", "Legal_Docs"}, "R2_BUCKET_NAME"},
		{"missing secret", []string{"R2_SECRET_ACCESS_KEY", ""}, "R2_SECRET_ACCESS_KEY"},
		{"bad account", []string{"R2_ACCOUNT_ID", "my-account"}, "R2_ACCOUNT_ID"},
		{"no account or endpoint", []string{"R2_ACCOUNT_ID", ""}, "R2_ACCOUNT_ID or R2_ENDPOINT"},
		{"explicit endpoint", []string{"R2_ACCOUNT_ID", "", "R2_ENDPOINT", "https://0123456789abcdef0123456789abcdef.r2.cloudflarestorage.com"}, ""},
		{"EU jurisdiction endpoint", []string{"R2_ENDPOINT", "https://0123456789abcdef0123456789abcdef.eu.r2.cloudflarestorage.com"}, ""},
		{"endpoint of another account", []string{"R2_ENDPOINT", "https://ffffffffffffffffffffffffffffffff.r2.cloudflarestorage.com"}, "does not belong"},
		{"endpoint not R2", []string{"R2_ENDPOINT", "https://storage.example.com"}, "R2_ENDPOINT"},
		{"plain http endpoint", []string{"R2_ENDPOINT", "http://0123456789abcdef0123456789abcdef.r2.cloudflarestorage.com"}, "R2_ENDPOINT"},
		{"endpoint with bucket path", []string{"R2_ENDPOINT", "https://0123456789abcdef0123456789abcdef.r2.cloudflarestorage.com/bucket"}, "R2_ENDPOINT"},
		{"public base URL", []string{"R2_PUBLIC_BASE_URL", "https://assets.example.com"}, ""},
		{"public base URL over http", []string{"R2_PUBLIC_BASE_URL", "http://assets.example.com"}, "R2_PUBLIC_BASE_URL"},
		{"public base URL is the private API", []string{"R2_PUBLIC_BASE_URL", "https://0123456789abcdef0123456789abcdef.r2.cloudflarestorage.com"}, "not the private"},
	}
	for _, tc := range cases {
		cfg, err := LoadFrom(env(withEnv(railwayEnv(), tc.env...)))
		switch {
		case tc.wantErr == "" && err != nil:
			t.Errorf("%s: %v", tc.name, err)
		case tc.wantErr != "" && (err == nil || !strings.Contains(err.Error(), tc.wantErr)):
			t.Errorf("%s: got %v", tc.name, err)
		}
		if err == nil && tc.name == "public base URL" && cfg.Storage.PublicBaseURL != "https://assets.example.com" {
			t.Errorf("public base URL = %q", cfg.Storage.PublicBaseURL)
		}
		if err != nil && strings.Contains(err.Error(), "placeholder-secret-access-key") {
			t.Errorf("%s: the error repeats the secret", tc.name)
		}
	}
	// Development may point R2 mode at a local S3-compatible server.
	local := withEnv(base(), "STORAGE_DRIVER", "r2", "R2_ENDPOINT", "http://localhost:59000", "R2_BUCKET_NAME", "legaladvisory-dev",
		"R2_ACCESS_KEY_ID", "minio", "R2_SECRET_ACCESS_KEY", "minio-secret")
	if _, err := LoadFrom(env(local)); err != nil {
		t.Errorf("local R2 emulation: %v", err)
	}
}

func TestConnectionSettings(t *testing.T) {
	for _, kv := range [][]string{
		{"DATABASE_CONNECT_TIMEOUT", "0s"}, {"DATABASE_CONNECT_TIMEOUT", "2m"},
		{"DATABASE_HEALTH_CHECK_PERIOD", "0s"}, {"DATABASE_STARTUP_WAIT", "11m"},
		{"REDIS_CONNECT_TIMEOUT", "500ms"}, {"REDIS_STARTUP_WAIT", "-1s"},
		{"CLIENT_IP_HEADER", "X-Forwarded-For"},
	} {
		if _, err := LoadFrom(env(withEnv(base(), kv...))); err == nil || !strings.Contains(err.Error(), kv[0]) {
			t.Errorf("%s=%s accepted: %v", kv[0], kv[1], err)
		}
	}
	cfg, err := LoadFrom(env(withEnv(base(), "DATABASE_STARTUP_WAIT", "0s", "REDIS_STARTUP_WAIT", "90s")))
	if err != nil || cfg.DB.StartupWait != 0 || cfg.Redis.StartupWait != 90*time.Second {
		t.Fatalf("waits: %+v %+v %v", cfg.DB, cfg.Redis, err)
	}
}

func TestTestOnlyOverridesRefusedInProduction(t *testing.T) {
	if _, err := LoadFrom(env(withEnv(railwayEnv(), "FCM_BASE_URL", "http://127.0.0.1:9999"))); err == nil ||
		!strings.Contains(err.Error(), "FCM_BASE_URL") {
		t.Fatalf("FCM_BASE_URL accepted in production: %v", err)
	}
}

func TestRelease(t *testing.T) {
	cfg, err := LoadFrom(env(withEnv(base(), "RAILWAY_GIT_COMMIT_SHA", "0123456789abcdef0123456789abcdef01234567")))
	if err != nil || cfg.Release != "0123456789abcdef0123456789abcdef01234567" {
		t.Fatalf("release %q %v", cfg.Release, err)
	}
	if cfg, _ := LoadFrom(env(withEnv(base(), "APP_RELEASE", "v1.2.3"))); cfg.Release != "v1.2.3" {
		t.Fatalf("APP_RELEASE %q", cfg.Release)
	}
	if _, err := LoadFrom(env(withEnv(base(), "APP_RELEASE", "<script>"))); err == nil {
		t.Fatal("an unsafe release value was accepted")
	}
}
