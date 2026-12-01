// Package module defines the contract every business module implements and
// the shared dependencies it receives.
//
// Boundary rules (docs/ARCHITECTURE.md §3.4):
//   - A module owns its tables; no other module reads or writes them.
//   - Other modules may import only a module's root package (its public API
//     and event types), never its internal sub-packages.
//   - Cross-module side effects travel as domain events (background jobs).
package module

import (
	"context"
	"log/slog"
	"net/http"

	"github.com/go-chi/chi/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/redis/go-redis/v9"

	"github.com/trilineum/legaladvisory/backend/internal/config"
	"github.com/trilineum/legaladvisory/backend/pkg/antivirus"
	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
	"github.com/trilineum/legaladvisory/backend/pkg/database"
	"github.com/trilineum/legaladvisory/backend/pkg/notify"
	"github.com/trilineum/legaladvisory/backend/pkg/ratelimit"
	"github.com/trilineum/legaladvisory/backend/pkg/storage"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// Module is implemented by every business module.
type Module interface {
	// Name is a unique, stable identifier (also used in logs and metrics).
	Name() string
	// RegisterRoutes mounts the module's handlers on the /v1 router.
	RegisterRoutes(r chi.Router)
}

// Background is implemented by modules with periodic work (for example
// expiring booking holds). The API process runs it until ctx is cancelled.
// Work must be safe to run on several instances at once.
type Background interface {
	RunBackground(ctx context.Context)
}

// Deps are the platform services shared by modules. Modules take what they
// need from it in their constructor and must not keep references to other
// modules' internals.
type Deps struct {
	Config config.Config
	Logger *slog.Logger
	DB     *pgxpool.Pool
	Tx     *database.TxManager
	Redis  redis.UniversalClient
	// Limiter is shared by modules for endpoint-specific limits (OTP, login, bookings).
	Limiter ratelimit.Limiter
	Storage storage.ObjectStorage
	// Scanner checks uploaded files for malware; nil when scanning is
	// disabled (development only, enforced by configuration).
	Scanner   antivirus.Scanner
	Validator *validator.Validator
	// Audit appends to the audit trail (joins the transaction in ctx).
	Audit auditlog.Recorder
	// Notify records notifications (joins the transaction in ctx). Set by
	// app.Modules before the other modules are built.
	Notify notify.Notifier
	// Authenticate is the authentication middleware provided by the auth
	// module. Mount it (plus authz.Require* guards) on protected routes.
	Authenticate func(http.Handler) http.Handler
}
