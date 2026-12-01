// Package config loads typed configuration from environment variables.
//
// Secrets are only ever provided via the environment (from AWS Secrets
// Manager in deployed environments, from an untracked .env file locally).
// Nothing in this package has a secret default.
package config

import (
	"crypto/ed25519"
	"crypto/rand"
	"encoding/base64"
	"errors"
	"fmt"
	"net"
	"net/url"
	"os"
	"regexp"
	"strconv"
	"strings"
	"time"

	"github.com/trilineum/legaladvisory/backend/pkg/fcm"
)

// Environment names.
const (
	EnvDevelopment = "development"
	EnvTest        = "test"
	EnvStaging     = "staging"
	EnvProduction  = "production"
)

// Config is the complete runtime configuration of the API process.
type Config struct {
	AppEnv  string
	AppName string

	HTTP      HTTPConfig
	Log       LogConfig
	DB        DBConfig
	Redis     RedisConfig
	RateLimit RateLimitConfig
	Auth      AuthConfig
	Storage   StorageConfig
	Payments  PaymentsConfig
	Chat      ChatConfig
	Antivirus AntivirusConfig
	Consult   ConsultationConfig
	Push      PushConfig
	// APIDocsEnabled serves the OpenAPI document at GET /openapi.yaml.
	// Defaults to true except in production.
	APIDocsEnabled bool
	// Release identifies the running code: Railway's RAILWAY_GIT_COMMIT_SHA,
	// or APP_RELEASE. Reported by GET /health so a deployment can be verified
	// to serve the expected commit. Empty when unknown.
	Release string
}

// HTTPConfig configures the HTTP server.
type HTTPConfig struct {
	// Addr is the listen address. PORT (set by Railway and most PaaS) wins
	// over the port in HTTP_ADDR; the default host is empty, which listens
	// on every interface (0.0.0.0 and ::).
	Addr               string
	ReadHeaderTimeout  time.Duration
	ReadTimeout        time.Duration
	WriteTimeout       time.Duration
	IdleTimeout        time.Duration
	ShutdownTimeout    time.Duration
	MaxBodyBytes       int64
	CORSAllowedOrigins []string
	TrustedProxyHops   int
	// ClientIPHeader names a header set by the platform's edge proxy that
	// carries the client IP (Railway: X-Real-IP). Empty: X-Forwarded-For
	// with TrustedProxyHops, or the connection's address.
	ClientIPHeader string
	EnableHSTS     bool
	// RequestTimeout is the deadline for each API request's context.
	RequestTimeout time.Duration
	// ReadinessTimeout bounds the dependency checks in GET /ready.
	ReadinessTimeout time.Duration
}

// LogConfig configures logging.
type LogConfig struct {
	Level  string
	Format string
}

// DBConfig configures PostgreSQL.
type DBConfig struct {
	URL             string
	MaxConns        int32
	MinConns        int32
	MaxConnLifetime time.Duration
	MaxConnIdleTime time.Duration
	// ConnectTimeout bounds each connection attempt.
	ConnectTimeout time.Duration
	// HealthCheckPeriod is how often idle pooled connections are checked.
	HealthCheckPeriod time.Duration
	// StartupWait is how long start-up keeps retrying an unreachable
	// database (a database still starting after a platform restart).
	StartupWait time.Duration
}

// RedisConfig configures Redis.
type RedisConfig struct {
	URL            string
	ConnectTimeout time.Duration
	StartupWait    time.Duration
}

// RateLimitConfig configures the default per-client-IP API rate limit.
// Endpoint-specific limits (OTP, login, bookings) are added by their modules.
type RateLimitConfig struct {
	Enabled   bool
	PerMinute int
	Burst     int
}

// AuthConfig configures authentication.
type AuthConfig struct {
	// JWTSigningKey signs access tokens (Ed25519). From JWT_SIGNING_KEY: the
	// base64-encoded 32-byte seed. Generated per process in development/test
	// when unset (tokens then do not survive a restart).
	JWTSigningKey ed25519.PrivateKey
	JWTKeyID      string
	JWTIssuer     string
	JWTAudience   string
	// OTPKey is the HMAC key used to store OTP codes (OTP_HMAC_KEY, base64, at least 32 bytes).
	OTPKey []byte
	// MFAKey seals staff TOTP secrets with AES-256-GCM (MFA_ENCRYPTION_KEY,
	// base64, 32 bytes). Generated per process in development/test when unset;
	// staff must then enrol again after a restart.
	MFAKey []byte
	// EphemeralKeys is true when keys were generated because none were configured.
	EphemeralKeys bool

	AccessTokenTTL     time.Duration
	RefreshTokenTTL    time.Duration
	SessionMaxLifetime time.Duration
	OTPTTL             time.Duration
	// OTPDevLog prints OTP codes to the log instead of sending SMS.
	// Allowed only in development/test.
	OTPDevLog bool
}

// ChatConfig configures booking chat.
type ChatConfig struct {
	// EncryptionKey seals message bodies with AES-256-GCM
	// (MESSAGE_ENCRYPTION_KEY: base64, 32 bytes; MESSAGE_ENCRYPTION_KEY_ID
	// names it). Generated per process in development/test when unset;
	// messages sealed with a generated key cannot be read after a restart.
	EncryptionKeyID string
	EncryptionKey   []byte
	// PreviousKeys still open older messages after a key rotation
	// (MESSAGE_ENCRYPTION_PREVIOUS_KEYS: "id:base64,id:base64").
	PreviousKeys []EncryptionKey
	// EphemeralKey is true when the key was generated because none was configured.
	EphemeralKey bool
	// Window is how long after a consultation is completed the chat stays
	// writable (CHAT_WINDOW, default 7 days).
	Window time.Duration
}

// PushConfig configures push notifications.
type PushConfig struct {
	// FCMServiceAccountJSON is a Firebase service account key. Empty disables
	// push (development only); the in-app inbox works regardless.
	FCMServiceAccountJSON string
	// FCMBaseURL overrides the FCM API (tests).
	FCMBaseURL string
}

// Configured reports whether push is available.
func (c PushConfig) Configured() bool { return c.FCMServiceAccountJSON != "" }

func (c PushConfig) validate() []error {
	if !c.Configured() {
		return nil
	}
	if _, err := fcm.ParseServiceAccount(c.FCMServiceAccountJSON); err != nil {
		return []error{fmt.Errorf("FCM_SERVICE_ACCOUNT_JSON is invalid: %w", err)}
	}
	return nil
}

// ConsultationConfig configures consultations and LiveKit.
type ConsultationConfig struct {
	// LiveKitURL is the LiveKit server as apps reach it (ws:// or wss://).
	// Video and audio consultations return 503 while it is empty.
	LiveKitURL       string
	LiveKitAPIKey    string
	LiveKitAPISecret string
	// JoinEarly is how long before the start the room opens (at most 10
	// minutes: a lawyer can start a booking from then on).
	JoinEarly time.Duration
	// JoinGrace is how long after the scheduled end a started consultation
	// can still be joined; the room closes then.
	JoinGrace time.Duration
	// AutoCompleteAfter is when, after the scheduled end, a consultation
	// both parties attended is completed automatically, and any other is
	// flagged for no-show handling.
	AutoCompleteAfter time.Duration
}

// LiveKitConfigured reports whether video and audio are available.
func (c ConsultationConfig) LiveKitConfigured() bool { return c.LiveKitURL != "" }

func (c ConsultationConfig) validate() []error {
	var errs []error
	if c.LiveKitConfigured() {
		errs = check(errs, !strings.HasPrefix(c.LiveKitURL, "ws://") && !strings.HasPrefix(c.LiveKitURL, "wss://"), "LIVEKIT_URL must start with ws:// or wss://")
		errs = check(errs, c.LiveKitAPIKey == "" || c.LiveKitAPISecret == "", "LIVEKIT_API_KEY and LIVEKIT_API_SECRET are required with LIVEKIT_URL")
	}
	errs = check(errs, c.JoinEarly < 0 || c.JoinEarly > 10*time.Minute, "CONSULTATION_JOIN_EARLY must be between 0 and 10m")
	errs = check(errs, c.JoinGrace < 0 || c.JoinGrace > time.Hour, "CONSULTATION_JOIN_GRACE must be between 0 and 1h")
	return check(errs, c.AutoCompleteAfter < c.JoinGrace || c.AutoCompleteAfter > 7*24*time.Hour, "CONSULTATION_AUTO_COMPLETE_AFTER must be at least the join grace and at most 168h")
}

// Antivirus providers.
const (
	AntivirusNone   = "none"
	AntivirusClamAV = "clamav"
)

// AntivirusConfig configures malware scanning of uploaded documents.
type AntivirusConfig struct {
	// Provider is "clamav" or "none" (development only).
	Provider string
	// ClamAVAddress is clamd's TCP address (host:port).
	ClamAVAddress string
	// Timeout bounds one scan.
	Timeout time.Duration
}

func (a AntivirusConfig) validate() []error {
	var errs []error
	switch a.Provider {
	case AntivirusNone:
	case AntivirusClamAV:
		errs = check(errs, a.ClamAVAddress == "", "CLAMAV_ADDRESS is required when ANTIVIRUS_PROVIDER=clamav")
	default:
		errs = append(errs, errors.New("ANTIVIRUS_PROVIDER must be none or clamav"))
	}
	return check(errs, a.Timeout < time.Second || a.Timeout > 5*time.Minute, "ANTIVIRUS_TIMEOUT must be between 1s and 5m")
}

// EncryptionKey is a named data encryption key.
type EncryptionKey struct {
	ID     string
	Secret []byte
}

// Storage drivers.
const (
	StorageNone = "none"
	StorageS3   = "s3"
	StorageR2   = "r2"
)

// StorageConfig configures private object storage.
type StorageConfig struct {
	// Driver is "r2" (Cloudflare R2, production on Railway), "s3" (an
	// S3-compatible service with ambient credentials, or MinIO locally) or
	// "none" (uploads disabled).
	Driver         string
	Bucket         string
	Region         string
	Endpoint       string
	PublicEndpoint string
	UsePathStyle   bool
	// Static credentials: R2 API token keys (r2), or MinIO in development (s3).
	AccessKeyID     string
	SecretAccessKey string
	// AccountID is the Cloudflare account that owns the R2 bucket (r2).
	AccountID string
	// PublicBaseURL is the base URL of explicitly public assets only (a
	// separate public bucket or custom domain). Legal documents never use
	// it: they stay in the private bucket behind short-lived presigned URLs.
	PublicBaseURL string
}

// r2EndpointHost matches the S3 API host of an R2 account, including the
// jurisdiction-specific forms (<account>.eu.r2.cloudflarestorage.com).
var (
	r2EndpointHost = regexp.MustCompile(`^[0-9a-f]{32}(\.(eu|fedramp))?\.r2\.cloudflarestorage\.com$`)
	r2AccountID    = regexp.MustCompile(`^[0-9a-f]{32}$`)
	r2BucketName   = regexp.MustCompile(`^[a-z0-9][a-z0-9-]{1,61}[a-z0-9]$`)
	releasePattern = regexp.MustCompile(`^[A-Za-z0-9._-]{1,64}$`)
)

// Payment providers.
const (
	PaymentsNone     = "none"
	PaymentsCashfree = "cashfree"
)

// Cashfree environments.
const (
	CashfreeSandbox    = "sandbox"
	CashfreeProduction = "production"
)

// PaymentsConfig configures the payment gateway (Cashfree Payments). The
// secrets come only from the environment or secret files and must never be
// logged or sent to the app or the admin console.
type PaymentsConfig struct {
	// Provider is "cashfree" or "none" (payments disabled: 503).
	Provider string
	// AppID is the Cashfree app ID (x-client-id). Not secret, but stays on
	// the server: the app only receives a payment_session_id.
	AppID string
	// SecretKey is the Cashfree secret key (x-client-secret). Secret.
	SecretKey string
	// Environment is "sandbox" or "production" (the API base URL and the
	// SDK environment sent to the app).
	Environment string
	// APIVersion is the x-api-version header, e.g. 2026-01-01.
	APIVersion string
	// WebhookSecret verifies webhook signatures. Cashfree signs webhooks with
	// the client secret key, so this defaults to SecretKey; set it to the
	// previous secret key while rotating keys (both are accepted).
	WebhookSecret string
	// BaseURL overrides the API URL (tests use a fake server; refused in production).
	BaseURL string
	// NotifyURL, when set, is sent as each order's notify_url (webhooks are
	// otherwise configured in the Cashfree dashboard).
	NotifyURL string
	// Timeout bounds each Cashfree API call.
	Timeout time.Duration
}

// WebhookKeys are the keys a webhook signature may be made with.
func (p PaymentsConfig) WebhookKeys() []string {
	if p.WebhookSecret == "" || p.WebhookSecret == p.SecretKey {
		return []string{p.SecretKey}
	}
	return []string{p.WebhookSecret, p.SecretKey}
}

// IsProduction reports whether the app runs in production.
func (c Config) IsProduction() bool { return c.AppEnv == EnvProduction }

// IsLocal reports whether the app runs on a developer machine or in tests.
func (c Config) IsLocal() bool { return c.AppEnv == EnvDevelopment || c.AppEnv == EnvTest }

// Load reads configuration from the process environment.
func Load() (Config, error) {
	getenv, fileErrs := WithSecretFiles(os.Getenv, os.ReadFile)
	cfg, err := LoadFrom(getenv)
	if errs := fileErrs(); len(errs) > 0 {
		return Config{}, errors.Join(append(errs, err)...)
	}
	return cfg, err
}

// WithSecretFiles lets any variable be given as a file instead, the Docker
// and Kubernetes secrets convention: NAME_FILE=/run/secrets/name reads the
// value from that file (one trailing newline is dropped). Secrets then never
// appear in the environment of the container definition or in `docker
// inspect`. Setting both NAME and NAME_FILE is an error, as is an unreadable
// file; errs reports them after the lookups (the path is named, never the
// contents).
func WithSecretFiles(getenv func(string) string, readFile func(string) ([]byte, error)) (lookup func(string) string, errs func() []error) {
	var problems []error
	seen := map[string]bool{}
	lookup = func(key string) string {
		v := getenv(key)
		path := getenv(key + "_FILE")
		if path == "" {
			return v
		}
		if v != "" {
			if !seen[key] {
				problems = append(problems, fmt.Errorf("%s and %s_FILE are both set; use one", key, key))
			}
			seen[key] = true
			return v
		}
		b, err := readFile(path)
		if err != nil {
			if !seen[key] {
				problems = append(problems, fmt.Errorf("%s_FILE: cannot read %s", key, path))
			}
			seen[key] = true
			return ""
		}
		return strings.TrimSuffix(strings.TrimSuffix(string(b), "\n"), "\r")
	}
	return lookup, func() []error { return problems }
}

// Getenv reads one variable the way Load does (NAME, or the file in
// NAME_FILE). For commands that need a single value, such as cmd/migrate.
func Getenv(key string) (string, error) {
	lookup, errs := WithSecretFiles(os.Getenv, os.ReadFile)
	v := lookup(key)
	return v, errors.Join(errs()...)
}

// LoadFrom reads configuration using getenv (injectable for tests).
func LoadFrom(getenv func(string) string) (Config, error) {
	r := reader{getenv: getenv}
	cfg := Config{
		AppEnv:  r.str("APP_ENV", EnvDevelopment),
		AppName: r.str("APP_NAME", "legaladvisory-api"),
		HTTP: HTTPConfig{
			Addr:               r.listenAddr(),
			ReadHeaderTimeout:  r.dur("HTTP_READ_HEADER_TIMEOUT", 5*time.Second),
			ReadTimeout:        r.dur("HTTP_READ_TIMEOUT", 15*time.Second),
			WriteTimeout:       r.dur("HTTP_WRITE_TIMEOUT", 30*time.Second),
			IdleTimeout:        r.dur("HTTP_IDLE_TIMEOUT", 120*time.Second),
			ShutdownTimeout:    r.dur("HTTP_SHUTDOWN_TIMEOUT", 20*time.Second),
			MaxBodyBytes:       r.int64("HTTP_MAX_BODY_BYTES", 1<<20),
			CORSAllowedOrigins: r.list("CORS_ALLOWED_ORIGINS"),
			TrustedProxyHops:   r.int("TRUSTED_PROXY_HOPS", 0),
			ClientIPHeader:     r.str("CLIENT_IP_HEADER", ""),
			EnableHSTS:         r.bool("HTTP_ENABLE_HSTS", false),
			RequestTimeout:     r.dur("HTTP_REQUEST_TIMEOUT", 15*time.Second),
			ReadinessTimeout:   r.dur("READINESS_TIMEOUT", 2*time.Second),
		},
		Log: LogConfig{
			Level:  r.str("LOG_LEVEL", "info"),
			Format: r.str("LOG_FORMAT", "json"),
		},
		DB: DBConfig{
			URL:               r.str("DATABASE_URL", ""),
			MaxConns:          r.int32("DATABASE_MAX_CONNS", 20),
			MinConns:          r.int32("DATABASE_MIN_CONNS", 2),
			MaxConnLifetime:   r.dur("DATABASE_MAX_CONN_LIFETIME", time.Hour),
			MaxConnIdleTime:   r.dur("DATABASE_MAX_CONN_IDLE_TIME", 15*time.Minute),
			ConnectTimeout:    r.dur("DATABASE_CONNECT_TIMEOUT", 5*time.Second),
			HealthCheckPeriod: r.dur("DATABASE_HEALTH_CHECK_PERIOD", 30*time.Second),
			StartupWait:       r.dur("DATABASE_STARTUP_WAIT", time.Minute),
		},
		Redis: RedisConfig{
			URL:            r.str("REDIS_URL", ""),
			ConnectTimeout: r.dur("REDIS_CONNECT_TIMEOUT", 5*time.Second),
			StartupWait:    r.dur("REDIS_STARTUP_WAIT", time.Minute),
		},
		RateLimit: RateLimitConfig{
			Enabled:   r.bool("RATE_LIMIT_ENABLED", true),
			PerMinute: r.int("RATE_LIMIT_PER_MINUTE", 120),
			Burst:     r.int("RATE_LIMIT_BURST", 0),
		},
	}
	if cfg.RateLimit.Burst == 0 {
		cfg.RateLimit.Burst = cfg.RateLimit.PerMinute
	}
	cfg.APIDocsEnabled = r.bool("API_DOCS_ENABLED", cfg.AppEnv != EnvProduction)
	cfg.Release = r.str("RAILWAY_GIT_COMMIT_SHA", r.str("APP_RELEASE", ""))
	if cfg.Release != "" && !releasePattern.MatchString(cfg.Release) {
		r.errs = append(r.errs, errors.New("RAILWAY_GIT_COMMIT_SHA/APP_RELEASE must be 1-64 letters, digits, '.', '_' or '-'"))
	}

	local := cfg.AppEnv == EnvDevelopment || cfg.AppEnv == EnvTest
	cfg.Auth = AuthConfig{
		JWTKeyID:           r.str("JWT_KEY_ID", "k1"),
		JWTIssuer:          r.str("JWT_ISSUER", "legaladvisory-api"),
		JWTAudience:        r.str("JWT_AUDIENCE", "legaladvisory"),
		AccessTokenTTL:     r.dur("ACCESS_TOKEN_TTL", 15*time.Minute),
		RefreshTokenTTL:    r.dur("REFRESH_TOKEN_TTL", 30*24*time.Hour),
		SessionMaxLifetime: r.dur("SESSION_MAX_LIFETIME", 90*24*time.Hour),
		OTPTTL:             r.dur("OTP_TTL", 5*time.Minute),
		OTPDevLog:          r.bool("OTP_DEV_LOG", local),
	}
	cfg.Storage = StorageConfig{
		Driver:          r.str("STORAGE_DRIVER", StorageNone),
		Bucket:          r.str("S3_BUCKET", ""),
		Region:          r.str("AWS_REGION", "ap-south-1"),
		Endpoint:        r.str("S3_ENDPOINT", ""),
		PublicEndpoint:  r.str("S3_PUBLIC_ENDPOINT", ""),
		UsePathStyle:    r.bool("S3_USE_PATH_STYLE", false),
		AccessKeyID:     r.str("S3_ACCESS_KEY_ID", ""),
		SecretAccessKey: r.str("S3_SECRET_ACCESS_KEY", ""),
	}
	if cfg.Storage.Driver == StorageR2 {
		// Cloudflare R2: S3-compatible API, region "auto", path-style
		// addressing, static keys from an R2 API token scoped to the bucket.
		account := r.str("R2_ACCOUNT_ID", "")
		endpoint := strings.TrimRight(r.str("R2_ENDPOINT", ""), "/")
		if endpoint == "" && account != "" {
			endpoint = "https://" + account + ".r2.cloudflarestorage.com"
		}
		cfg.Storage = StorageConfig{
			Driver: StorageR2, Bucket: r.str("R2_BUCKET_NAME", ""), Region: "auto", Endpoint: endpoint,
			UsePathStyle: true, AccountID: account,
			AccessKeyID: r.str("R2_ACCESS_KEY_ID", ""), SecretAccessKey: r.str("R2_SECRET_ACCESS_KEY", ""),
		}
	}
	cfg.Storage.PublicBaseURL = strings.TrimRight(r.str("R2_PUBLIC_BASE_URL", ""), "/")
	cfg.Payments = PaymentsConfig{
		Provider:      r.str("PAYMENTS_PROVIDER", PaymentsNone),
		AppID:         r.str("CASHFREE_APP_ID", ""),
		SecretKey:     r.str("CASHFREE_SECRET_KEY", ""),
		Environment:   r.str("CASHFREE_ENVIRONMENT", CashfreeSandbox),
		APIVersion:    r.str("CASHFREE_API_VERSION", "2026-01-01"),
		WebhookSecret: r.str("CASHFREE_WEBHOOK_SECRET", ""),
		BaseURL:       r.str("CASHFREE_BASE_URL", ""),
		NotifyURL:     r.str("CASHFREE_NOTIFY_URL", ""),
		Timeout:       r.dur("CASHFREE_TIMEOUT", 10*time.Second),
	}
	cfg.Push = PushConfig{
		FCMServiceAccountJSON: r.str("FCM_SERVICE_ACCOUNT_JSON", ""),
		FCMBaseURL:            r.str("FCM_BASE_URL", ""),
	}
	cfg.Consult = ConsultationConfig{
		LiveKitURL:        r.str("LIVEKIT_URL", ""),
		LiveKitAPIKey:     r.str("LIVEKIT_API_KEY", ""),
		LiveKitAPISecret:  r.str("LIVEKIT_API_SECRET", ""),
		JoinEarly:         r.dur("CONSULTATION_JOIN_EARLY", 10*time.Minute),
		JoinGrace:         r.dur("CONSULTATION_JOIN_GRACE", 15*time.Minute),
		AutoCompleteAfter: r.dur("CONSULTATION_AUTO_COMPLETE_AFTER", 2*time.Hour),
	}
	cfg.Antivirus = AntivirusConfig{
		Provider:      r.str("ANTIVIRUS_PROVIDER", AntivirusNone),
		ClamAVAddress: r.str("CLAMAV_ADDRESS", ""),
		Timeout:       r.dur("ANTIVIRUS_TIMEOUT", 30*time.Second),
	}
	cfg.Chat = ChatConfig{
		EncryptionKeyID: r.str("MESSAGE_ENCRYPTION_KEY_ID", "m1"),
		EncryptionKey:   r.secretBytes("MESSAGE_ENCRYPTION_KEY", 32),
		PreviousKeys:    r.keyList("MESSAGE_ENCRYPTION_PREVIOUS_KEYS"),
		Window:          r.dur("CHAT_WINDOW", 7*24*time.Hour),
	}
	if local && cfg.Chat.EncryptionKey == nil {
		cfg.Chat.EphemeralKey = true
		cfg.Chat.EncryptionKey = make([]byte, 32)
		_, _ = rand.Read(cfg.Chat.EncryptionKey)
	}
	cfg.Auth.JWTSigningKey = r.ed25519Key("JWT_SIGNING_KEY")
	cfg.Auth.OTPKey = r.secretBytes("OTP_HMAC_KEY", 32)
	cfg.Auth.MFAKey = r.secretBytes("MFA_ENCRYPTION_KEY", 32)
	if local && (cfg.Auth.JWTSigningKey == nil || cfg.Auth.OTPKey == nil || cfg.Auth.MFAKey == nil) {
		cfg.Auth.EphemeralKeys = true
		if cfg.Auth.JWTSigningKey == nil {
			_, cfg.Auth.JWTSigningKey, _ = ed25519.GenerateKey(rand.Reader)
		}
		if cfg.Auth.OTPKey == nil {
			cfg.Auth.OTPKey = make([]byte, 32)
			_, _ = rand.Read(cfg.Auth.OTPKey)
		}
		if cfg.Auth.MFAKey == nil {
			cfg.Auth.MFAKey = make([]byte, 32)
			_, _ = rand.Read(cfg.Auth.MFAKey)
		}
	}
	if len(r.errs) > 0 {
		return Config{}, errors.Join(r.errs...)
	}
	return cfg, cfg.Validate()
}

// Validate checks required values and production safety rules.
func (c Config) Validate() error {
	errs := c.validateCommon()
	if !c.IsLocal() {
		errs = append(errs, c.validateDeployed()...)
	}
	return errors.Join(errs...)
}

// check appends err to errs when bad is true.
func check(errs []error, bad bool, msg string) []error {
	if bad {
		return append(errs, errors.New(msg))
	}
	return errs
}

func (c Config) validateCommon() []error {
	var errs []error
	switch c.AppEnv {
	case EnvDevelopment, EnvTest, EnvStaging, EnvProduction:
	default:
		errs = append(errs, errors.New("APP_ENV must be one of development, test, staging, production"))
	}
	errs = check(errs, c.DB.URL == "", "DATABASE_URL is required")
	errs = check(errs, c.Redis.URL == "", "REDIS_URL is required")
	errs = check(errs, c.DB.MaxConns < 1 || c.DB.MinConns < 0 || c.DB.MinConns > c.DB.MaxConns,
		"DATABASE_MIN_CONNS/DATABASE_MAX_CONNS are inconsistent")
	errs = check(errs, c.DB.ConnectTimeout < time.Second || c.DB.ConnectTimeout > time.Minute,
		"DATABASE_CONNECT_TIMEOUT must be between 1s and 1m")
	errs = check(errs, c.DB.HealthCheckPeriod < time.Second || c.DB.HealthCheckPeriod > 10*time.Minute,
		"DATABASE_HEALTH_CHECK_PERIOD must be between 1s and 10m")
	errs = check(errs, c.DB.StartupWait < 0 || c.DB.StartupWait > 10*time.Minute,
		"DATABASE_STARTUP_WAIT must be between 0 and 10m")
	errs = check(errs, c.Redis.ConnectTimeout < time.Second || c.Redis.ConnectTimeout > time.Minute,
		"REDIS_CONNECT_TIMEOUT must be between 1s and 1m")
	errs = check(errs, c.Redis.StartupWait < 0 || c.Redis.StartupWait > 10*time.Minute,
		"REDIS_STARTUP_WAIT must be between 0 and 10m")
	errs = check(errs, c.HTTP.ClientIPHeader != "" && !strings.EqualFold(c.HTTP.ClientIPHeader, "X-Real-IP"),
		"CLIENT_IP_HEADER may only be X-Real-IP (set by Railway's edge proxy) or empty")
	errs = check(errs, c.HTTP.MaxBodyBytes <= 0, "HTTP_MAX_BODY_BYTES must be positive")
	errs = check(errs, c.HTTP.TrustedProxyHops < 0, "TRUSTED_PROXY_HOPS must be >= 0")
	errs = check(errs, c.HTTP.RequestTimeout <= 0 || c.HTTP.RequestTimeout >= c.HTTP.WriteTimeout,
		"HTTP_REQUEST_TIMEOUT must be positive and shorter than HTTP_WRITE_TIMEOUT")
	errs = check(errs, c.HTTP.ReadinessTimeout <= 0 || c.HTTP.ReadinessTimeout > 30*time.Second,
		"READINESS_TIMEOUT must be between 0 and 30s")
	errs = check(errs, c.RateLimit.PerMinute < 1 || c.RateLimit.Burst < 1,
		"RATE_LIMIT_PER_MINUTE and RATE_LIMIT_BURST must be positive")
	for _, o := range c.HTTP.CORSAllowedOrigins {
		errs = check(errs, o == "*", "CORS_ALLOWED_ORIGINS must not contain *")
	}
	errs = append(errs, c.Auth.validate()...)
	errs = append(errs, c.Payments.validate(c.IsProduction())...)
	errs = append(errs, c.Chat.validate()...)
	errs = append(errs, c.Antivirus.validate()...)
	errs = append(errs, c.Consult.validate()...)
	errs = append(errs, c.Push.validate()...)
	return append(errs, c.Storage.validate(c.IsLocal())...)
}

var apiVersionPattern = regexp.MustCompile(`^\d{4}-\d{2}-\d{2}$`)

func (p PaymentsConfig) validate(production bool) []error {
	var errs []error
	switch p.Provider {
	case PaymentsNone:
	case PaymentsCashfree:
		errs = check(errs, p.AppID == "" || p.SecretKey == "",
			"CASHFREE_APP_ID and CASHFREE_SECRET_KEY are required when PAYMENTS_PROVIDER=cashfree")
		errs = check(errs, p.Environment != CashfreeSandbox && p.Environment != CashfreeProduction,
			"CASHFREE_ENVIRONMENT must be sandbox or production")
		// Production keys only in production, sandbox everywhere else: a
		// misconfigured staging server can never charge real money.
		errs = check(errs, production && p.Environment != CashfreeProduction, "CASHFREE_ENVIRONMENT must be production in production")
		errs = check(errs, !production && p.Environment == CashfreeProduction, "CASHFREE_ENVIRONMENT must be sandbox outside production")
		errs = check(errs, !apiVersionPattern.MatchString(p.APIVersion), "CASHFREE_API_VERSION must be a date such as 2026-01-01")
		errs = check(errs, p.WebhookSecret != "" && len(p.WebhookSecret) < 16, "CASHFREE_WEBHOOK_SECRET must be at least 16 characters")
		errs = check(errs, p.BaseURL != "" && !strings.HasPrefix(p.BaseURL, "https://") && !strings.HasPrefix(p.BaseURL, "http://127.0.0.1") &&
			!strings.HasPrefix(p.BaseURL, "http://localhost"), "CASHFREE_BASE_URL must use https")
		errs = check(errs, production && p.BaseURL != "", "CASHFREE_BASE_URL cannot be overridden in production")
		errs = check(errs, p.NotifyURL != "" && !strings.HasPrefix(p.NotifyURL, "https://"), "CASHFREE_NOTIFY_URL must use https")
		errs = check(errs, p.Timeout < time.Second || p.Timeout > time.Minute, "CASHFREE_TIMEOUT must be between 1s and 1m")
	default:
		errs = append(errs, errors.New("PAYMENTS_PROVIDER must be cashfree or none"))
	}
	return errs
}

func (s StorageConfig) validate(local bool) []error {
	var errs []error
	switch s.Driver {
	case StorageNone:
	case StorageS3:
		errs = check(errs, s.Bucket == "", "S3_BUCKET is required when STORAGE_DRIVER=s3")
		errs = check(errs, s.Region == "", "AWS_REGION is required when STORAGE_DRIVER=s3")
		errs = check(errs, (s.AccessKeyID == "") != (s.SecretAccessKey == ""),
			"S3_ACCESS_KEY_ID and S3_SECRET_ACCESS_KEY must be set together")
	case StorageR2:
		errs = append(errs, s.validateR2(local)...)
	default:
		errs = append(errs, errors.New("STORAGE_DRIVER must be r2, s3 or none"))
	}
	if s.PublicBaseURL != "" {
		u, err := url.Parse(s.PublicBaseURL)
		errs = check(errs, err != nil || u.Scheme != "https" || u.Host == "" || u.User != nil || u.RawQuery != "" || u.Fragment != "",
			"R2_PUBLIC_BASE_URL must be an https URL without credentials, query or fragment")
		errs = check(errs, err == nil && strings.HasSuffix(u.Hostname(), ".r2.cloudflarestorage.com"),
			"R2_PUBLIC_BASE_URL must be a public bucket domain, not the private S3 API endpoint")
	}
	return errs
}

func (s StorageConfig) validateR2(local bool) []error {
	var errs []error
	errs = check(errs, !r2BucketName.MatchString(s.Bucket), "R2_BUCKET_NAME is required (3-63 lowercase letters, digits and hyphens)")
	errs = check(errs, s.AccessKeyID == "" || s.SecretAccessKey == "",
		"R2_ACCESS_KEY_ID and R2_SECRET_ACCESS_KEY are required when STORAGE_DRIVER=r2")
	errs = check(errs, s.AccountID != "" && !r2AccountID.MatchString(s.AccountID), "R2_ACCOUNT_ID must be the 32-character Cloudflare account ID")
	if s.Endpoint == "" {
		return append(errs, errors.New("R2_ACCOUNT_ID or R2_ENDPOINT is required when STORAGE_DRIVER=r2"))
	}
	u, err := url.Parse(s.Endpoint)
	switch {
	case err != nil || u.Host == "" || u.User != nil || (u.Path != "" && u.Path != "/") || u.RawQuery != "":
		errs = append(errs, errors.New("R2_ENDPOINT must be a bare URL such as https://<account id>.r2.cloudflarestorage.com"))
	case local && u.Scheme == "http" && (u.Hostname() == "localhost" || u.Hostname() == "127.0.0.1"):
		// A local S3-compatible server standing in for R2 in development.
	case u.Scheme != "https" || !r2EndpointHost.MatchString(u.Hostname()):
		errs = append(errs, errors.New("R2_ENDPOINT must be https://<account id>.r2.cloudflarestorage.com"))
	case s.AccountID != "" && !strings.HasPrefix(u.Hostname(), s.AccountID+"."):
		errs = append(errs, errors.New("R2_ENDPOINT does not belong to R2_ACCOUNT_ID"))
	}
	return errs
}

func (a AuthConfig) validate() []error {
	var errs []error
	errs = check(errs, a.JWTSigningKey == nil, "JWT_SIGNING_KEY is required (base64 32-byte Ed25519 seed)")
	errs = check(errs, a.OTPKey == nil, "OTP_HMAC_KEY is required (base64, at least 32 bytes)")
	errs = check(errs, a.JWTKeyID == "" || a.JWTIssuer == "" || a.JWTAudience == "",
		"JWT_KEY_ID, JWT_ISSUER and JWT_AUDIENCE must not be empty")
	errs = check(errs, a.AccessTokenTTL < time.Minute || a.AccessTokenTTL > time.Hour,
		"ACCESS_TOKEN_TTL must be between 1m and 1h")
	errs = check(errs, a.RefreshTokenTTL <= a.AccessTokenTTL || a.RefreshTokenTTL > a.SessionMaxLifetime,
		"REFRESH_TOKEN_TTL must be longer than ACCESS_TOKEN_TTL and at most SESSION_MAX_LIFETIME")
	errs = check(errs, a.OTPTTL < time.Minute || a.OTPTTL > 15*time.Minute, "OTP_TTL must be between 1m and 15m")
	return errs
}

// validateDeployed applies the rules for staging and production.
func (c Config) validateDeployed() []error {
	var errs []error
	errs = check(errs, !strings.EqualFold(c.Log.Format, "json"), "LOG_FORMAT must be json outside development")
	errs = check(errs, strings.EqualFold(c.Log.Level, "debug"), "LOG_LEVEL=debug is not allowed outside development")
	// An absent sslmode means "prefer", which falls back to plain text. The
	// only exception is Railway's private network (*.railway.internal),
	// where traffic between services is already encrypted (WireGuard).
	errs = check(errs, !dbRequiresTLS(c.DB.URL) && !onRailwayPrivateNetwork(c.DB.URL),
		"DATABASE_URL must set sslmode=require, verify-ca or verify-full outside development (or use Railway's private network)")
	errs = check(errs, strings.HasPrefix(c.Redis.URL, "redis://") && !onRailwayPrivateNetwork(c.Redis.URL),
		"REDIS_URL must use rediss:// (TLS) outside development (or Railway's private network, *.railway.internal)")
	errs = check(errs, !c.RateLimit.Enabled, "RATE_LIMIT_ENABLED cannot be false outside development")
	errs = check(errs, c.Auth.OTPDevLog, "OTP_DEV_LOG is not allowed outside development")
	errs = check(errs, c.Auth.EphemeralKeys, "JWT_SIGNING_KEY, OTP_HMAC_KEY and MFA_ENCRYPTION_KEY must be configured outside development")
	errs = check(errs, c.Auth.MFAKey == nil, "MFA_ENCRYPTION_KEY must be configured outside development")
	errs = check(errs, c.Chat.EphemeralKey || c.Chat.EncryptionKey == nil, "MESSAGE_ENCRYPTION_KEY must be configured outside development")
	errs = check(errs, !c.Consult.LiveKitConfigured(), "LIVEKIT_URL must be configured outside development")
	errs = check(errs, !c.Push.Configured(), "FCM_SERVICE_ACCOUNT_JSON must be configured outside development")
	errs = check(errs, c.Push.FCMBaseURL != "", "FCM_BASE_URL is for tests only and cannot be set outside development")
	errs = check(errs, strings.HasPrefix(c.Consult.LiveKitURL, "ws://"), "LIVEKIT_URL must use wss:// outside development")
	errs = check(errs, c.Antivirus.Provider != AntivirusClamAV, "ANTIVIRUS_PROVIDER must be clamav outside development (uploaded documents must be scanned)")
	errs = check(errs, c.Storage.Driver != StorageR2 && c.Storage.Driver != StorageS3,
		"STORAGE_DRIVER must be r2 (or s3) outside development")
	errs = check(errs, c.Payments.Provider != PaymentsCashfree, "PAYMENTS_PROVIDER must be cashfree outside development")
	errs = check(errs, c.Storage.Driver == StorageS3 && c.Storage.AccessKeyID != "",
		"S3_ACCESS_KEY_ID must not be set outside development with STORAGE_DRIVER=s3 (use ambient credentials, or STORAGE_DRIVER=r2)")
	errs = check(errs, c.Storage.Endpoint != "" && !strings.HasPrefix(c.Storage.Endpoint, "https://"),
		"S3_ENDPOINT must use https outside development")
	return errs
}

type reader struct {
	getenv func(string) string
	errs   []error
}

// listenAddr combines HTTP_ADDR (default ":8080") with PORT, which the
// platform sets (Railway injects PORT). The port is never fixed in code.
func (r *reader) listenAddr() string {
	addr := r.str("HTTP_ADDR", ":8080")
	port := r.str("PORT", "")
	if port == "" {
		return addr
	}
	if n, err := strconv.Atoi(port); err != nil || n < 1 || n > 65535 {
		r.errs = append(r.errs, errors.New("PORT must be a port number (1-65535)"))
		return addr
	}
	host, _, err := net.SplitHostPort(addr)
	if err != nil {
		r.errs = append(r.errs, errors.New("HTTP_ADDR must be host:port or :port"))
		return addr
	}
	return net.JoinHostPort(host, port)
}

func (r *reader) str(key, def string) string {
	if v := strings.TrimSpace(r.getenv(key)); v != "" {
		return v
	}
	return def
}

func (r *reader) int(key string, def int) int {
	v := strings.TrimSpace(r.getenv(key))
	if v == "" {
		return def
	}
	n, err := strconv.Atoi(v)
	if err != nil {
		r.errs = append(r.errs, fmt.Errorf("%s must be an integer", key))
		return def
	}
	return n
}

func (r *reader) int32(key string, def int32) int32 {
	v := strings.TrimSpace(r.getenv(key))
	if v == "" {
		return def
	}
	n, err := strconv.ParseInt(v, 10, 32)
	if err != nil {
		r.errs = append(r.errs, fmt.Errorf("%s must be a 32-bit integer", key))
		return def
	}
	return int32(n)
}

func (r *reader) int64(key string, def int64) int64 {
	v := strings.TrimSpace(r.getenv(key))
	if v == "" {
		return def
	}
	n, err := strconv.ParseInt(v, 10, 64)
	if err != nil {
		r.errs = append(r.errs, fmt.Errorf("%s must be an integer", key))
		return def
	}
	return n
}

func (r *reader) bool(key string, def bool) bool {
	v := strings.TrimSpace(r.getenv(key))
	if v == "" {
		return def
	}
	b, err := strconv.ParseBool(v)
	if err != nil {
		r.errs = append(r.errs, fmt.Errorf("%s must be a boolean", key))
		return def
	}
	return b
}

func (r *reader) dur(key string, def time.Duration) time.Duration {
	v := strings.TrimSpace(r.getenv(key))
	if v == "" {
		return def
	}
	d, err := time.ParseDuration(v)
	if err != nil {
		r.errs = append(r.errs, fmt.Errorf("%s must be a duration such as 15s", key))
		return def
	}
	return d
}

// ed25519Key decodes a base64 32-byte seed. Errors never include the value.
func (r *reader) ed25519Key(key string) ed25519.PrivateKey {
	raw := r.secretBytes(key, ed25519.SeedSize)
	if raw == nil {
		return nil
	}
	if len(raw) != ed25519.SeedSize {
		r.errs = append(r.errs, fmt.Errorf("%s must decode to exactly %d bytes", key, ed25519.SeedSize))
		return nil
	}
	return ed25519.NewKeyFromSeed(raw)
}

// secretBytes decodes a base64 (standard or URL) secret of at least minLen bytes.
func (r *reader) secretBytes(key string, minLen int) []byte {
	v := strings.TrimSpace(r.getenv(key))
	if v == "" {
		return nil
	}
	var b []byte
	var err error
	for _, enc := range []*base64.Encoding{base64.StdEncoding, base64.RawStdEncoding, base64.URLEncoding, base64.RawURLEncoding} {
		if b, err = enc.DecodeString(v); err == nil {
			break
		}
	}
	if err != nil || len(b) < minLen {
		r.errs = append(r.errs, fmt.Errorf("%s must be base64 and decode to at least %d bytes", key, minLen))
		return nil
	}
	return b
}

// keyList reads "id:base64,id:base64" (each key exactly 32 bytes).
func (r *reader) keyList(key string) []EncryptionKey {
	var out []EncryptionKey
	for _, item := range r.list(key) {
		id, secret, ok := strings.Cut(item, ":")
		id = strings.TrimSpace(id)
		sub := &reader{getenv: func(string) string { return secret }}
		b := sub.secretBytes(key, 32)
		if !ok || id == "" || b == nil {
			r.errs = append(r.errs, fmt.Errorf("%s must be a comma-separated list of id:base64 keys", key))
			return nil
		}
		out = append(out, EncryptionKey{ID: id, Secret: b})
	}
	return out
}

func (r *reader) list(key string) []string {
	v := strings.TrimSpace(r.getenv(key))
	if v == "" {
		return nil
	}
	var out []string
	for _, p := range strings.Split(v, ",") {
		if p = strings.TrimSpace(p); p != "" {
			out = append(out, p)
		}
	}
	return out
}

func (c ChatConfig) validate() []error {
	var errs []error
	errs = check(errs, c.EncryptionKey != nil && len(c.EncryptionKey) != 32, "MESSAGE_ENCRYPTION_KEY must decode to exactly 32 bytes")
	errs = check(errs, c.EncryptionKeyID == "" || len(c.EncryptionKeyID) > 32, "MESSAGE_ENCRYPTION_KEY_ID must be 1-32 characters")
	for _, k := range c.PreviousKeys {
		errs = check(errs, len(k.Secret) != 32, "MESSAGE_ENCRYPTION_PREVIOUS_KEYS keys must decode to exactly 32 bytes")
		errs = check(errs, k.ID == c.EncryptionKeyID, "MESSAGE_ENCRYPTION_PREVIOUS_KEYS must not repeat the active key ID")
	}
	errs = check(errs, c.Window < time.Hour || c.Window > 90*24*time.Hour, "CHAT_WINDOW must be between 1h and 2160h")
	return errs
}

// onRailwayPrivateNetwork reports whether a connection URL points at a
// service on Railway's private network, whose traffic Railway encrypts with
// WireGuard between hosts.
func onRailwayPrivateNetwork(raw string) bool {
	u, err := url.Parse(raw)
	if err != nil {
		return false
	}
	return strings.HasSuffix(strings.ToLower(u.Hostname()), ".railway.internal")
}

// dbRequiresTLS reports whether a Postgres URL insists on TLS.
func dbRequiresTLS(url string) bool {
	for _, mode := range []string{"sslmode=require", "sslmode=verify-ca", "sslmode=verify-full"} {
		if strings.Contains(url, mode) {
			return true
		}
	}
	return false
}
