// Package payouts is the payouts module: the double-entry ledger, lawyer
// earnings, payouts and ledger reconciliation (docs/EARNINGS.md).
//
// Owned tables: ledger_entries, payouts, ledger_reconciliation_runs,
// lawyer_payout_accounts (unused until bank accounts are collected).
//
// Money is never kept as a balance that is updated. Every movement is a
// journal of append-only entries whose debits equal their credits (checked by
// the database at commit), and every balance is a sum of entries.
package payouts

import (
	"context"
	"log/slog"
	"net/http"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/internal/bookings"
	"github.com/trilineum/legaladvisory/backend/internal/module"
	"github.com/trilineum/legaladvisory/backend/internal/payments"
	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// Name is the module's stable identifier.
const Name = "payouts"

// Permissions.
const (
	PermissionRead   = "payout.read"
	PermissionManage = "payout.manage"
)

// Error codes owned by the module.
const (
	CodeNothingToPay   = "PAYOUT_NOTHING_AVAILABLE"
	CodeExceedsBalance = "PAYOUT_EXCEEDS_AVAILABLE"
	CodeSamePerson     = "PAYOUT_SAME_PERSON"
	CodeInvalidPayout  = "INVALID_PAYOUT_TRANSITION"
	// CodeIdempotencyUsed is shared with bookings (listed there).
	CodeIdempotencyUsed = "IDEMPOTENCY_KEY_REUSED"
)

// Codes lists the module's error codes.
var Codes = []string{CodeNothingToPay, CodeExceedsBalance, CodeSamePerson, CodeInvalidPayout}

// Bookings provides what the ledger needs about bookings.
type Bookings interface {
	ChargesFor(ctx context.Context, bookingID uuid.UUID) (*bookings.Charges, error)
	SettledAt(ctx context.Context, ids []uuid.UUID) (map[uuid.UUID]time.Time, error)
	FactsFor(ctx context.Context, ids []uuid.UUID) (map[uuid.UUID]*bookings.Facts, error)
}

// Lawyers identifies lawyers.
type Lawyers interface {
	ProfileIDForUser(ctx context.Context, userID uuid.UUID) (*uuid.UUID, error)
	UserIDsForProfiles(ctx context.Context, profileIDs []uuid.UUID) (map[uuid.UUID]uuid.UUID, error)
	DisplayNames(ctx context.Context, profileIDs []uuid.UUID) (map[uuid.UUID]string, error)
	Timezone(ctx context.Context, profileID uuid.UUID) (string, error)
}

// Payments lists money that moved at the provider, for reconciliation.
type Payments interface {
	CapturedPayments(ctx context.Context, after uuid.UUID, limit int) ([]payments.Settled, error)
	ProcessedRefunds(ctx context.Context, after uuid.UUID, limit int) ([]payments.Settled, error)
}

// Module is the payouts module.
type Module struct {
	deps     module.Deps
	v        *validator.Validator
	audit    auditlog.Recorder
	log      *slog.Logger
	bookings Bookings
	lawyers  Lawyers
	payments Payments
	holds    Holds
	now      func() time.Time
}

// Holds reports bookings whose earnings must not be released yet: those with
// an open dispute (support module).
type Holds interface {
	HeldBookings(ctx context.Context, bookingIDs []uuid.UUID) (map[uuid.UUID]bool, error)
}

// SetHolds attaches the support module's dispute holds.
func (m *Module) SetHolds(h Holds) { m.holds = h }

var (
	_ module.Module     = (*Module)(nil)
	_ module.Background = (*Module)(nil)
	_ payments.Ledger   = (*Module)(nil)
)

// New constructs the module. Collaborators are attached with SetCollaborators.
func New(deps module.Deps) *Module {
	rec := deps.Audit
	if rec == nil {
		rec = auditlog.Discard{}
	}
	log := deps.Logger
	if log == nil {
		log = slog.New(slog.DiscardHandler)
	}
	return &Module{deps: deps, v: deps.Validator, audit: rec, log: log, now: time.Now}
}

// SetCollaborators attaches the modules this one reads from.
func (m *Module) SetCollaborators(b Bookings, l Lawyers, p Payments) {
	m.bookings, m.lawyers, m.payments = b, l, p
}

// SetNow replaces the module's clock (tests only).
func (m *Module) SetNow(now func() time.Time) { m.now = now }

// Name implements module.Module.
func (m *Module) Name() string { return Name }

// RegisterRoutes implements module.Module.
func (m *Module) RegisterRoutes(r chi.Router) {
	if m.deps.Authenticate == nil || m.lawyers == nil {
		return
	}
	w := response.Wrap
	r.Group(func(r chi.Router) {
		r.Use(m.deps.Authenticate)
		r.Group(func(r chi.Router) {
			r.Use(authz.RequireRoles(authz.RoleLawyer))
			r.Get("/lawyer/earnings", w(m.lawyerEarnings))
			r.Get("/lawyer/transactions", w(m.lawyerTransactions))
			r.Get("/lawyer/payouts", w(m.lawyerPayouts))
		})
		r.Group(func(r chi.Router) {
			r.Use(authz.RequirePermission(PermissionRead))
			r.Get("/admin/payouts", w(m.adminListPayouts))
			r.Get("/admin/lawyers/{lawyerID}/earnings", w(m.adminLawyerEarnings))
			r.Get("/admin/ledger/reconciliation", w(m.adminReconciliationRuns))
		})
		r.Group(func(r chi.Router) {
			r.Use(authz.RequirePermission(PermissionManage))
			r.Post("/admin/payouts", w(m.adminCreatePayout))
			r.Post("/admin/payouts/{payoutID}/processing", w(m.adminPayoutProcessing))
			r.Post("/admin/payouts/{payoutID}/complete", w(m.adminPayoutComplete))
			r.Post("/admin/payouts/{payoutID}/fail", w(m.adminPayoutFail))
			r.Post("/admin/payouts/{payoutID}/reverse", w(m.adminPayoutReverse))
			r.Post("/admin/lawyers/{lawyerID}/adjustments", w(m.adminAdjust))
			r.Post("/admin/ledger/reconciliation", w(m.adminReconcile))
		})
	})
}

// Background intervals.
var (
	ReleaseInterval   = 15 * time.Minute
	ReconcileInterval = 6 * time.Hour
)

// RunBackground implements module.Background: releases earnings and
// reconciles the ledger.
func (m *Module) RunBackground(ctx context.Context) {
	if m.bookings == nil {
		return
	}
	release := time.NewTicker(ReleaseInterval)
	defer release.Stop()
	reconcile := time.NewTicker(ReconcileInterval)
	defer reconcile.Stop()
	for {
		select {
		case <-ctx.Done():
			return
		case <-release.C:
			if n, err := m.ReleaseEarnings(ctx); err != nil && ctx.Err() == nil {
				m.log.ErrorContext(ctx, "earnings release failed", "error", err)
			} else if n > 0 {
				m.log.InfoContext(ctx, "earnings released", "bookings", n)
			}
		case <-reconcile.C:
			run, err := m.Reconcile(ctx, nil)
			switch {
			case err != nil && ctx.Err() == nil:
				m.log.ErrorContext(ctx, "ledger reconciliation failed", "error", err)
			case err == nil && run.IssueCount > 0:
				// Counts only: issue details stay in the database.
				m.log.WarnContext(ctx, "ledger reconciliation found issues", "issues", run.IssueCount, "run_id", run.ID)
			}
		}
	}
}

func (m *Module) principal(r *http.Request) (*authz.Principal, error) {
	return authz.MustPrincipal(r.Context())
}
