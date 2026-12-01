// Package services is the services module: service templates (what may be
// offered, in which modes and durations, and the allowed price range) and the
// services each lawyer offers. All client prices are calculated here on the
// server from the lawyer's consultation fee and the platform pricing policy.
//
// Owned tables: legal_services, lawyer_services.
//
// Public endpoints: GET /services, GET /services/{id}.
// Lawyer endpoints (onboarding steps 9 and 10): /lawyer/services, /lawyer/pricing.
// Admin endpoints (catalog.manage): /admin/services.
package services

import (
	"context"
	"strconv"
	"strings"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/internal/module"
	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/database"
	"github.com/trilineum/legaladvisory/backend/pkg/pricing"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// Name is the module's stable identifier.
const Name = "services"

// Onboarding sections this module serves.
const (
	SectionServices = "SERVICES"
	SectionPricing  = "PRICING"
)

const (
	maxActiveServices = 20
	// maxTemplatePrice caps template price ranges (₹10,00,000 in paise).
	maxTemplatePrice int64 = 100_000_000
	// minTemplatePrice is the smallest allowed fee (₹1 in paise).
	minTemplatePrice int64 = 100
	// permissionManage is required to change service templates.
	permissionManage = "catalog.manage"
)

// Modes and durations a template may allow.
var (
	AllModes     = []string{"VIDEO", "AUDIO", "CHAT", "IN_PERSON"}
	AllDurations = []int16{15, 30, 45, 60, 90, 120}
)

// LawyerDirectory is what this module needs from the lawyers module.
type LawyerDirectory interface {
	// EditableProfile returns the caller's lawyer profile ID and consultation
	// modes, or an error when the section may not be edited in the current
	// verification status ("" = read-only access).
	EditableProfile(ctx context.Context, userID uuid.UUID, section string) (uuid.UUID, []string, error)
	// OnboardingChanged recomputes the onboarding progress after a change.
	OnboardingChanged(ctx context.Context, profileID uuid.UUID) error
}

// CategoryCatalog is what this module needs from the categories module.
type CategoryCatalog interface {
	ActiveIDs(ctx context.Context, ids []uuid.UUID) (map[uuid.UUID]bool, error)
	ActiveSubtree(ctx context.Context, id uuid.UUID) ([]uuid.UUID, error)
	AllActiveIDs(ctx context.Context) ([]uuid.UUID, error)
	Exists(ctx context.Context, id uuid.UUID) (bool, error)
	IDBySlug(ctx context.Context, slug string) (*uuid.UUID, error)
}

// PricingPolicySource provides the platform pricing policy (admin module).
type PricingPolicySource interface {
	PricingPolicy(ctx context.Context) (pricing.Policy, error)
}

// Options wires dependencies.
type Options struct {
	Lawyers    LawyerDirectory
	Categories CategoryCatalog
	Pricing    PricingPolicySource
}

// Module is the services module.
type Module struct {
	deps       module.Deps
	lawyers    LawyerDirectory
	categories CategoryCatalog
	pricing    PricingPolicySource
	v          *validator.Validator
	audit      auditlog.Recorder
}

// New constructs the module.
func New(deps module.Deps, opts Options) *Module {
	rec := deps.Audit
	if rec == nil {
		rec = auditlog.Discard{}
	}
	return &Module{deps: deps, lawyers: opts.Lawyers, categories: opts.Categories, pricing: opts.Pricing,
		v: deps.Validator, audit: rec}
}

// Name implements module.Module.
func (m *Module) Name() string { return Name }

// RegisterRoutes implements module.Module.
func (m *Module) RegisterRoutes(r chi.Router) {
	w := response.Wrap
	r.Get("/services", w(m.listTemplates))
	r.Get("/services/{serviceID}", w(m.getTemplate))
	if m.deps.Authenticate == nil {
		return
	}
	if m.lawyers != nil {
		r.Group(func(r chi.Router) {
			r.Use(m.deps.Authenticate, authz.RequireRoles(authz.RoleLawyer))
			r.Get("/lawyer/services", w(m.listOwn))
			r.Post("/lawyer/services", w(m.create))
			r.Get("/lawyer/services/{serviceID}", w(m.getOwn))
			r.Patch("/lawyer/services/{serviceID}", w(m.update))
			r.Delete("/lawyer/services/{serviceID}", w(m.remove))
			r.Put("/lawyer/pricing", w(m.updatePricing))
			r.Post("/lawyer/pricing/preview", w(m.previewPrice))
		})
	}
	r.Group(func(r chi.Router) {
		r.Use(m.deps.Authenticate, authz.RequireStaff())
		r.Get("/admin/services", w(m.adminList))
		r.Get("/admin/services/{serviceID}", w(m.adminGet))
		r.Group(func(r chi.Router) {
			r.Use(authz.RequirePermission(permissionManage))
			r.Post("/admin/services", w(m.adminCreate))
			r.Patch("/admin/services/{serviceID}", w(m.adminUpdate))
			r.Post("/admin/services/{serviceID}/deactivate", w(m.adminDeactivate))
			r.Post("/admin/services/{serviceID}/activate", w(m.adminActivate))
		})
	})
}

func (m *Module) db(ctx context.Context) database.DBTX { return m.deps.Tx.Conn(ctx) }

// policy loads the pricing policy. Without one no price can be shown.
func (m *Module) policy(ctx context.Context) (pricing.Policy, error) {
	if m.pricing == nil {
		return pricing.Policy{}, response.Unavailable("Prices are not available right now.")
	}
	return m.pricing.PricingPolicy(ctx)
}

// Error codes owned by the services module.
const (
	CodeServiceExists     = "SERVICE_ALREADY_EXISTS"
	CodeServiceLimit      = "SERVICE_LIMIT_REACHED"
	CodeTemplateRetired   = "SERVICE_TEMPLATE_RETIRED"
	CodeTemplateInUse     = "SERVICE_TEMPLATE_IN_USE"
	CodeCategoryInactive  = "CATEGORY_INACTIVE"
	CodeTemplateSlugTaken = "SLUG_ALREADY_EXISTS"
)

// Codes lists the module's error codes.
var Codes = []string{CodeServiceExists, CodeServiceLimit, CodeTemplateRetired, CodeTemplateInUse, CodeCategoryInactive, CodeTemplateSlugTaken}

func fieldErr(field, code, msg string) *response.Error {
	return response.Validation([]response.FieldError{{Field: field, Code: code, Message: msg}})
}

func paise(p int64) string {
	digits := strconv.FormatInt(p/100, 10)
	var b strings.Builder
	for i, d := range digits {
		if i > 0 && (len(digits)-i)%3 == 0 {
			b.WriteByte(',')
		}
		b.WriteRune(d)
	}
	return "₹" + b.String()
}

func fieldIdx(list string, i int, field string) string {
	return list + "[" + strconv.Itoa(i) + "]." + field
}

func trimPtr(s *string) *string {
	if s == nil {
		return nil
	}
	t := strings.TrimSpace(*s)
	if t == "" {
		return nil
	}
	return &t
}

var _ module.Module = (*Module)(nil)
