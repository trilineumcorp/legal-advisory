// Package lawyers is the lawyers module: lawyer onboarding (13 steps),
// professional profiles, verification documents (metadata only), the
// verification workflow with admin review, suspension, and the public lawyer
// directory.
//
// Owned tables: lawyer_profiles, lawyer_practice_areas, lawyer_languages,
// lawyer_documents, lawyer_verifications.
//
// Visibility rule: a lawyer is publicly discoverable only when APPROVED (see
// publicPredicate in public.go). Every other status is invisible.
package lawyers

import (
	"context"
	"net/http"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"
	"github.com/redis/go-redis/v9"

	"github.com/trilineum/legaladvisory/backend/internal/availability"
	"github.com/trilineum/legaladvisory/backend/internal/categories"
	"github.com/trilineum/legaladvisory/backend/internal/module"
	"github.com/trilineum/legaladvisory/backend/internal/reviews"
	"github.com/trilineum/legaladvisory/backend/internal/services"
	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/middleware"
	"github.com/trilineum/legaladvisory/backend/pkg/pricing"
	"github.com/trilineum/legaladvisory/backend/pkg/ratelimit"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/storage"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// Name is the module's stable identifier.
const Name = "lawyers"

// Collaborators from other modules (consumer-defined interfaces).

// CategoryCatalog validates and describes categories (categories module).
type CategoryCatalog interface {
	ActiveIDs(ctx context.Context, ids []uuid.UUID) (map[uuid.UUID]bool, error)
	Refs(ctx context.Context, ids []uuid.UUID) (map[uuid.UUID]categories.Ref, error)
	IDBySlug(ctx context.Context, slug string) (*uuid.UUID, error)
	ActiveSubtree(ctx context.Context, id uuid.UUID) ([]uuid.UUID, error)
	SearchIDs(ctx context.Context, text string) ([]uuid.UUID, error)
}

// ServiceCatalog reports a lawyer's services and prices (services module).
type ServiceCatalog interface {
	Summary(ctx context.Context, lawyerProfileID uuid.UUID) (services.ActiveSummary, error)
	PublicServices(ctx context.Context, lawyerProfileID uuid.UUID) ([]services.PublicService, error)
	Snapshot(ctx context.Context, lawyerProfileID uuid.UUID) ([]services.LawyerService, error)
	TemplateIDBySlug(ctx context.Context, slug string) (*uuid.UUID, error)
	ClientPrices(ctx context.Context, fees []int64) ([]pricing.ClientPrice, error)
}

// AvailabilityCatalog reports a lawyer's schedule (availability module).
type AvailabilityCatalog interface {
	HasRules(ctx context.Context, lawyerProfileID uuid.UUID) (bool, error)
	Rules(ctx context.Context, lawyerProfileID uuid.UUID) ([]availability.Rule, error)
	Calendars(ctx context.Context, settings map[uuid.UUID]availability.BookingSettings, from, to time.Time) (map[uuid.UUID]availability.Calendar, error)
}

// ReviewCatalog provides public reviews (reviews module).
type ReviewCatalog interface {
	PublicReviews(ctx context.Context, lawyerID uuid.UUID, afterTime *time.Time, afterID uuid.UUID, limit int) ([]reviews.PublicReview, error)
	PublicSummary(ctx context.Context, lawyerID uuid.UUID) (reviews.Summary, error)
}

var (
	limitDocsPerUser   = ratelimit.Limit{Rate: 30, Burst: 30, Period: time.Hour}
	limitSubmitPerUser = ratelimit.Limit{Rate: 10, Burst: 10, Period: time.Hour}
	limitPublicPerIP   = ratelimit.Limit{Rate: 120, Burst: 120, Period: time.Minute}
)

// Module is the lawyers module.
type Module struct {
	deps         module.Deps
	store        *store
	v            *validator.Validator
	audit        auditlog.Recorder
	storage      storage.ObjectStorage
	rdb          redis.UniversalClient
	categories   CategoryCatalog
	services     ServiceCatalog
	availability AvailabilityCatalog
	reviews      ReviewCatalog
	people       People
	bookings     BookingCounter
	now          func() time.Time
}

// New constructs the module. Collaborators that depend on this module are
// attached afterwards with SetCollaborators (they need it to be built first).
func New(deps module.Deps) *Module {
	rec := deps.Audit
	if rec == nil {
		rec = auditlog.Discard{}
	}
	st := deps.Storage
	if st == nil {
		st = storage.Unconfigured{}
	}
	return &Module{
		deps: deps, store: &store{tx: deps.Tx}, v: deps.Validator, audit: rec, storage: st, rdb: deps.Redis,
		now: time.Now,
	}
}

// SetCollaborators attaches the modules this one reads through their APIs.
func (m *Module) SetCollaborators(c CategoryCatalog, s ServiceCatalog, a AvailabilityCatalog, rv ReviewCatalog) {
	m.categories, m.services, m.availability, m.reviews = c, s, a, rv
}

// Name implements module.Module.
func (m *Module) Name() string { return Name }

func (m *Module) userLimit(scope string, l ratelimit.Limit) func(http.Handler) http.Handler {
	if m.deps.Limiter == nil {
		return func(next http.Handler) http.Handler { return next }
	}
	return middleware.RateLimit(m.deps.Limiter, middleware.ByUser(scope, l), middleware.RateLimitOptions{FailOpen: false})
}

func (m *Module) ipLimit(scope string, l ratelimit.Limit) func(http.Handler) http.Handler {
	if m.deps.Limiter == nil {
		return func(next http.Handler) http.Handler { return next }
	}
	return middleware.RateLimit(m.deps.Limiter, middleware.ByClientIP(scope, l), middleware.RateLimitOptions{FailOpen: true})
}

// RegisterRoutes implements module.Module.
func (m *Module) RegisterRoutes(r chi.Router) {
	w := response.Wrap

	// Public directory: APPROVED lawyers only.
	r.Group(func(r chi.Router) {
		r.Use(m.ipLimit("lawyers-public", limitPublicPerIP))
		r.Get("/lawyers", w(m.publicList))
		r.Get("/lawyers/{idOrSlug}", w(m.publicProfile))
		r.Get("/lawyers/{idOrSlug}/services", w(m.publicServices))
		r.Get("/lawyers/{idOrSlug}/reviews", w(m.publicReviews))
		r.Get("/lawyers/{idOrSlug}/availability", w(m.publicAvailability))
	})

	if m.deps.Authenticate == nil {
		return
	}

	// Lawyer onboarding.
	r.Group(func(r chi.Router) {
		r.Use(m.deps.Authenticate, authz.RequireRoles(authz.RoleLawyer))
		r.Get("/lawyer/onboarding", w(m.getOnboarding))
		r.Get("/lawyer/profile", w(m.getProfile))
		r.Put("/lawyer/profile/personal", w(m.putPersonal))
		r.Put("/lawyer/profile/professional", w(m.putProfessional))
		r.Put("/lawyer/profile/bar-enrolment", w(m.putBarEnrolment))
		r.Put("/lawyer/profile/practice-areas", w(m.putPracticeAreas))
		r.Put("/lawyer/profile/languages", w(m.putLanguages))
		r.Put("/lawyer/profile/jurisdiction", w(m.putJurisdiction))
		r.Put("/lawyer/profile/office", w(m.putOffice))
		r.Put("/lawyer/profile/consultation-types", w(m.putConsultationTypes))

		r.Get("/lawyer/documents", w(m.listDocuments))
		r.With(m.userLimit("lawyers-docs", limitDocsPerUser)).Post("/lawyer/documents/upload-url", w(m.startDocumentUpload))
		r.With(m.userLimit("lawyers-docs", limitDocsPerUser)).Post("/lawyer/documents/complete", w(m.completeDocumentUpload))
		r.Get("/lawyer/documents/{documentID}/download-url", w(m.ownDocumentURL))
		r.Delete("/lawyer/documents/{documentID}", w(m.deleteDocument))

		r.Get("/lawyer/verification", w(m.getVerification))
		r.With(m.userLimit("lawyers-submit", limitSubmitPerUser)).Post("/lawyer/verification/submit", w(m.submit))
	})

	// Admin review (staff with lawyer.verify) and lawyer management (lawyer.manage).
	r.Group(func(r chi.Router) {
		r.Use(m.deps.Authenticate)
		r.Group(func(r chi.Router) {
			r.Use(authz.RequirePermission("lawyer.verify"))
			r.Get("/admin/verifications", w(m.adminQueue))
			r.Get("/admin/verifications/{verificationID}", w(m.adminVerification))
			r.Post("/admin/verifications/{verificationID}/start-review", w(m.adminStartReview))
			r.Post("/admin/verifications/{verificationID}/approve", w(m.adminApprove))
			r.Post("/admin/verifications/{verificationID}/request-information", w(m.adminRequestInformation))
			r.Post("/admin/verifications/{verificationID}/reject", w(m.adminReject))
			r.Post("/admin/lawyers/{lawyerID}/documents/{documentID}/view-url", w(m.adminDocumentURL))
		})
		r.Group(func(r chi.Router) {
			r.Use(authz.RequirePermission("lawyer.read"))
			r.Get("/admin/lawyers", w(m.adminListLawyers))
			r.Get("/admin/lawyers/{lawyerID}", w(m.adminGetLawyer))
		})
		r.Group(func(r chi.Router) {
			r.Use(authz.RequirePermission("lawyer.manage"))
			r.Post("/admin/lawyers/{lawyerID}/suspend", w(m.adminSuspend))
			r.Post("/admin/lawyers/{lawyerID}/reinstate", w(m.adminReinstate))
		})
	})
}

// own loads the caller's lawyer profile (or 404).
func (m *Module) own(ctx context.Context, lock bool) (*authz.Principal, *profileRecord, error) {
	p, err := authz.MustPrincipal(ctx)
	if err != nil {
		return nil, nil, err
	}
	prof, err := m.store.profileByUser(ctx, p.UserID, lock)
	if err != nil {
		return nil, nil, err
	}
	if prof == nil {
		return nil, nil, errNoProfile()
	}
	return p, prof, nil
}

var _ module.Module = (*Module)(nil)
