// Package app is the composition root: it loads configuration, connects to
// infrastructure, constructs every module and runs the HTTP server.
package app

import (
	"context"
	"errors"
	"fmt"
	"log/slog"
	"net/http"
	"time"

	"github.com/trilineum/legaladvisory/backend/internal/admin"
	"github.com/trilineum/legaladvisory/backend/internal/analytics"
	"github.com/trilineum/legaladvisory/backend/internal/audit"
	"github.com/trilineum/legaladvisory/backend/internal/auth"
	"github.com/trilineum/legaladvisory/backend/internal/availability"
	"github.com/trilineum/legaladvisory/backend/internal/bookings"
	"github.com/trilineum/legaladvisory/backend/internal/categories"
	"github.com/trilineum/legaladvisory/backend/internal/chat"
	"github.com/trilineum/legaladvisory/backend/internal/config"
	"github.com/trilineum/legaladvisory/backend/internal/consultations"
	"github.com/trilineum/legaladvisory/backend/internal/documents"
	"github.com/trilineum/legaladvisory/backend/internal/lawyers"
	"github.com/trilineum/legaladvisory/backend/internal/module"
	"github.com/trilineum/legaladvisory/backend/internal/notifications"
	"github.com/trilineum/legaladvisory/backend/internal/payments"
	"github.com/trilineum/legaladvisory/backend/internal/payouts"
	"github.com/trilineum/legaladvisory/backend/internal/refunds"
	"github.com/trilineum/legaladvisory/backend/internal/reviews"
	"github.com/trilineum/legaladvisory/backend/internal/server"
	"github.com/trilineum/legaladvisory/backend/internal/services"
	"github.com/trilineum/legaladvisory/backend/internal/support"
	"github.com/trilineum/legaladvisory/backend/internal/users"
	"github.com/trilineum/legaladvisory/backend/pkg/antivirus"
	"github.com/trilineum/legaladvisory/backend/pkg/cache"
	"github.com/trilineum/legaladvisory/backend/pkg/cashfree"
	"github.com/trilineum/legaladvisory/backend/pkg/database"
	"github.com/trilineum/legaladvisory/backend/pkg/fcm"
	"github.com/trilineum/legaladvisory/backend/pkg/logger"
	"github.com/trilineum/legaladvisory/backend/pkg/ratelimit"
	"github.com/trilineum/legaladvisory/backend/pkg/storage"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// Modules constructs every business module in registration order. The auth
// module is built first so its authentication middleware can be handed to
// the others through module.Deps.
func Modules(d module.Deps, authOpts auth.Options) []module.Module {
	authMod := auth.New(d, authOpts)
	d.Authenticate = authMod.Authenticate
	notificationsMod := notifications.New(d, pushSender(d))
	d.Notify = notificationsMod
	authMod.SetSessionListener(notificationsMod)
	lawyersMod := lawyers.New(d)
	categoriesMod := categories.New(d)
	adminMod := admin.New(d)
	servicesMod := services.New(d, services.Options{Lawyers: lawyersMod, Categories: categoriesMod, Pricing: adminMod})
	availabilityMod := availability.New(d, availability.Options{Lawyers: lawyersMod})
	// lawyers reads from the catalogue modules through interfaces it owns;
	// wiring them after construction avoids an import cycle.
	bookingsMod := bookings.New(d)
	reviewsMod := reviews.New(d)
	availabilityMod.SetBookings(bookingsMod)
	bookingsMod.SetCollaborators(availabilityMod, servicesMod, lawyersMod)
	lawyersMod.SetCollaborators(categoriesMod, servicesMod, availabilityMod, reviewsMod)
	payoutsMod := payouts.New(d)
	usersMod := users.New(d, users.Options{
		Auth: authMod, Lawyers: lawyersMod, Bookings: bookingsMod, Balances: payoutsMod,
	})
	bookingsMod.SetPeople(usersMod)
	notificationsMod.SetPeople(usersMod)
	lawyersMod.SetPeople(usersMod, bookingsMod)
	// Cashfree is used only when configured; otherwise payment endpoints return 503.
	var gateway cashfree.Gateway
	if pc := d.Config.Payments; pc.Provider == config.PaymentsCashfree {
		gateway = cashfree.New(cashfree.Config{AppID: pc.AppID, SecretKey: pc.SecretKey, Environment: pc.Environment,
			APIVersion: pc.APIVersion, BaseURL: pc.BaseURL, Timeout: pc.Timeout})
	}
	paymentsMod := payments.New(d, payments.Options{Bookings: bookingsMod, Gateway: gateway, Ledger: payoutsMod, Customers: usersMod})
	payoutsMod.SetCollaborators(bookingsMod, lawyersMod, paymentsMod)
	consultationsMod := consultations.New(d, consultations.Options{Bookings: bookingsMod, Lawyers: lawyersMod, People: usersMod})
	reviewsMod.SetCollaborators(bookingsMod, lawyersMod, usersMod, consultationsMod)
	documentsMod := documents.New(d, documents.Options{Bookings: bookingsMod, Lawyers: lawyersMod, People: usersMod})
	chatMod := chat.New(d, chat.Options{
		Bookings: bookingsMod, Lawyers: lawyersMod, People: usersMod, Files: documentsMod, Auth: authMod,
	})
	supportMod := support.New(d, support.Options{
		People: usersMod, Bookings: bookingsMod, Lawyers: lawyersMod, Files: documentsMod, Agents: authMod,
	})
	payoutsMod.SetHolds(supportMod)
	adminMod.SetSources(admin.Sources{Users: usersMod, Lawyers: lawyersMod, Bookings: bookingsMod, Refunds: paymentsMod,
		Ledger: payoutsMod, Support: supportMod})
	return []module.Module{
		authMod,
		usersMod,
		lawyersMod,
		categoriesMod,
		servicesMod,
		availabilityMod,
		bookingsMod,
		paymentsMod,
		refunds.New(d),
		reviewsMod,
		consultationsMod,
		chatMod,
		documentsMod,
		notificationsMod,
		payoutsMod,
		supportMod,
		adminMod,
		analytics.New(d),
		audit.New(d),
	}
}

// pushSender returns the FCM client, or nil when push is not configured.
// Configuration validates the key, so an error here means a test built a bad one.
func pushSender(d module.Deps) fcm.Sender {
	if !d.Config.Push.Configured() {
		return nil
	}
	c, err := fcm.New(d.Config.Push.FCMServiceAccountJSON, d.Config.Push.FCMBaseURL)
	if err != nil {
		slog.Error("push disabled", "error", err)
		return nil
	}
	return c
}

// startupRetryLogger logs a dependency that is not reachable yet. Errors
// from the drivers never include connection URLs or passwords.
func startupRetryLogger(log *slog.Logger, dependency string) func(int, error, time.Duration) {
	return func(attempt int, err error, wait time.Duration) {
		log.Warn("dependency not reachable yet; retrying", "dependency", dependency, "attempt", attempt,
			"retry_in_ms", wait.Milliseconds(), "error", err)
	}
}

// Run starts the API and blocks until ctx is cancelled, then shuts down
// gracefully.
func Run(ctx context.Context, cfg config.Config) error {
	log := logger.New(logger.Options{
		Level:  cfg.Log.Level,
		Format: cfg.Log.Format,
		Attrs:  []slog.Attr{slog.String("service", cfg.AppName), slog.String("env", cfg.AppEnv)},
	})
	slog.SetDefault(log)

	pool, err := database.Connect(ctx, database.Config{
		URL:               cfg.DB.URL,
		MaxConns:          cfg.DB.MaxConns,
		MinConns:          cfg.DB.MinConns,
		MaxConnLifetime:   cfg.DB.MaxConnLifetime,
		MaxConnIdleTime:   cfg.DB.MaxConnIdleTime,
		ConnectTimeout:    cfg.DB.ConnectTimeout,
		HealthCheckPeriod: cfg.DB.HealthCheckPeriod,
		StartupWait:       cfg.DB.StartupWait,
		OnRetry:           startupRetryLogger(log, "postgres"),
	})
	if err != nil {
		return err
	}
	defer pool.Close()
	// Locally the API may share the owner's login; deployed, it must not be
	// able to change the schema or rewrite append-only history.
	if !cfg.IsLocal() {
		if err := database.RequireLeastPrivilege(ctx, pool); err != nil {
			return err
		}
	}

	rdb, err := cache.Connect(ctx, cache.Config{URL: cfg.Redis.URL, DialTimeout: cfg.Redis.ConnectTimeout,
		StartupWait: cfg.Redis.StartupWait, OnRetry: startupRetryLogger(log, "redis")})
	if err != nil {
		return err
	}
	defer func() { _ = rdb.Close() }()

	limiter := ratelimit.NewRedisLimiter(rdb, "rl")

	var objectStorage storage.ObjectStorage = storage.Unconfigured{}
	if cfg.Storage.Driver == config.StorageS3 || cfg.Storage.Driver == config.StorageR2 {
		s3, err := storage.NewS3(ctx, storage.S3Config{
			Bucket: cfg.Storage.Bucket, Region: cfg.Storage.Region, Endpoint: cfg.Storage.Endpoint,
			PublicEndpoint: cfg.Storage.PublicEndpoint, UsePathStyle: cfg.Storage.UsePathStyle,
			AccessKeyID: cfg.Storage.AccessKeyID, SecretAccessKey: cfg.Storage.SecretAccessKey,
		})
		if err != nil {
			return err
		}
		objectStorage = s3
	} else {
		log.Warn("object storage is disabled (STORAGE_DRIVER=none); uploads will return 503")
	}
	var scanner antivirus.Scanner
	if cfg.Antivirus.Provider == config.AntivirusClamAV {
		scanner = antivirus.NewClamAV(cfg.Antivirus.ClamAVAddress, cfg.Antivirus.Timeout)
	} else {
		log.Warn("antivirus scanning is disabled (ANTIVIRUS_PROVIDER=none); uploads are not scanned (development only)")
	}
	tx := database.NewTxManager(pool)
	if cfg.Auth.EphemeralKeys {
		log.Warn("auth keys are not configured; using per-process development keys (tokens will not survive a restart)")
	}
	if cfg.Chat.EphemeralKey {
		log.Warn("MESSAGE_ENCRYPTION_KEY is not configured; using a per-process development key (chat messages will not be readable after a restart)")
	}
	if !cfg.Consult.LiveKitConfigured() {
		log.Warn("LiveKit is not configured (LIVEKIT_URL); video and audio consultations return 503")
	}
	if cfg.Auth.OTPDevLog {
		log.Warn("OTP_DEV_LOG is on: verification codes are written to the log (development only)")
	}

	deps := module.Deps{
		Config:    cfg,
		Logger:    log,
		DB:        pool,
		Tx:        tx,
		Audit:     audit.NewRecorder(tx),
		Redis:     rdb,
		Limiter:   limiter,
		Storage:   objectStorage,
		Scanner:   scanner,
		Validator: validator.New(),
	}

	modules := Modules(deps, auth.Options{})
	// Periodic work (booking expiry, ...) runs for as long as the server does.
	for _, m := range modules {
		if b, ok := m.(module.Background); ok {
			go b.RunBackground(ctx)
		}
	}

	opts := server.Options{
		Logger:             log,
		MaxBodyBytes:       cfg.HTTP.MaxBodyBytes,
		CORSAllowedOrigins: cfg.HTTP.CORSAllowedOrigins,
		TrustedProxyHops:   cfg.HTTP.TrustedProxyHops,
		ClientIPHeader:     cfg.HTTP.ClientIPHeader,
		EnableHSTS:         cfg.HTTP.EnableHSTS,
		RequestTimeout:     cfg.HTTP.RequestTimeout,
		ReadinessTimeout:   cfg.HTTP.ReadinessTimeout,
		Checkers: []server.Checker{
			{Name: "postgres", Check: pool.Ping},
			{Name: "redis", Check: func(ctx context.Context) error { return rdb.Ping(ctx).Err() }},
		},
		APIDocs: cfg.APIDocsEnabled,
		Release: cfg.Release,
		Modules: modules,
	}
	if cfg.RateLimit.Enabled {
		opts.Limiter = limiter
		opts.RateLimit = ratelimit.Limit{Rate: cfg.RateLimit.PerMinute, Burst: cfg.RateLimit.Burst, Period: time.Minute}
	} else {
		log.Warn("rate limiting is disabled (development only)")
	}
	handler := server.NewRouter(opts)

	srv := &http.Server{
		Addr:              cfg.HTTP.Addr,
		Handler:           handler,
		ReadHeaderTimeout: cfg.HTTP.ReadHeaderTimeout,
		ReadTimeout:       cfg.HTTP.ReadTimeout,
		WriteTimeout:      cfg.HTTP.WriteTimeout,
		IdleTimeout:       cfg.HTTP.IdleTimeout,
		ErrorLog:          slog.NewLogLogger(log.Handler(), slog.LevelWarn),
	}

	errCh := make(chan error, 1)
	go func() {
		log.Info("http server listening", "addr", cfg.HTTP.Addr, "api_docs", cfg.APIDocsEnabled, "rate_limit", cfg.RateLimit.Enabled)
		if err := srv.ListenAndServe(); err != nil && !errors.Is(err, http.ErrServerClosed) {
			errCh <- err
		}
		close(errCh)
	}()

	select {
	case err := <-errCh:
		return fmt.Errorf("http server: %w", err)
	case <-ctx.Done():
	}

	log.Info("shutting down")
	started := time.Now()
	shutdownCtx, cancel := context.WithTimeout(context.WithoutCancel(ctx), cfg.HTTP.ShutdownTimeout)
	defer cancel()
	if err := srv.Shutdown(shutdownCtx); err != nil {
		return fmt.Errorf("http shutdown: %w", err)
	}
	log.Info("shutdown complete", "duration_ms", time.Since(started).Milliseconds())
	return nil
}
