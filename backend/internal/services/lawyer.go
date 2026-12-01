package services

import (
	"context"
	"errors"
	"net/http"
	"slices"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/database"
	"github.com/trilineum/legaladvisory/backend/pkg/pricing"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// LawyerService is a service as its owner sees it, with the server-calculated
// price breakdown (what the client pays and what the lawyer earns).
type LawyerService struct {
	ID              uuid.UUID            `json:"id"`
	LegalServiceID  uuid.UUID            `json:"legal_service_id"`
	TemplateName    string               `json:"template_name"`
	Title           string               `json:"title"`
	Description     *string              `json:"description"`
	Mode            string               `json:"mode"`
	DurationMinutes int16                `json:"duration_minutes"`
	Price           Money                `json:"price"`
	IsActive        bool                 `json:"is_active"`
	Pricing         *pricing.LawyerPrice `json:"pricing"`
	CreatedAt       time.Time            `json:"created_at"`
	UpdatedAt       time.Time            `json:"updated_at"`
}

const lawyerServiceCols = `s.id, s.legal_service_id, t.name, s.title, s.description, s.mode, s.duration_minutes,
	s.price_amount, s.currency, s.is_active, s.created_at, s.updated_at`

func scanLawyerService(row pgx.Row) (LawyerService, error) {
	var s LawyerService
	err := row.Scan(&s.ID, &s.LegalServiceID, &s.TemplateName, &s.Title, &s.Description, &s.Mode, &s.DurationMinutes,
		&s.Price.Amount, &s.Price.Currency, &s.IsActive, &s.CreatedAt, &s.UpdatedAt)
	return s, err
}

func (m *Module) ownServices(ctx context.Context, profileID uuid.UUID) ([]LawyerService, error) {
	rows, err := m.db(ctx).Query(ctx, `SELECT `+lawyerServiceCols+`
		  FROM lawyer_services s JOIN legal_services t ON t.id = s.legal_service_id
		 WHERE s.lawyer_id = $1 AND s.deleted_at IS NULL ORDER BY s.created_at`, profileID)
	if err != nil {
		return nil, err
	}
	return pgx.CollectRows(rows, func(r pgx.CollectableRow) (LawyerService, error) { return scanLawyerService(r) })
}

// ownService loads one of the caller's services. Services of other lawyers
// are reported as not found (IDOR protection).
func (m *Module) ownService(ctx context.Context, profileID, serviceID uuid.UUID, lock bool) (*LawyerService, error) {
	q := `SELECT ` + lawyerServiceCols + `
		  FROM lawyer_services s JOIN legal_services t ON t.id = s.legal_service_id
		 WHERE s.id = $1 AND s.lawyer_id = $2 AND s.deleted_at IS NULL`
	if lock {
		q += ` FOR UPDATE OF s`
	}
	s, err := scanLawyerService(m.db(ctx).QueryRow(ctx, q, serviceID, profileID))
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, response.NotFound()
	}
	return &s, err
}

// priced fills in the price breakdown of each service.
func (m *Module) priced(ctx context.Context, list []LawyerService) error {
	if len(list) == 0 {
		return nil
	}
	policy, err := m.policy(ctx)
	if err != nil {
		return err
	}
	for i := range list {
		p, err := pricing.Calculate(list[i].Price.Amount, policy)
		if err != nil {
			return err
		}
		list[i].Pricing = &p
	}
	return nil
}

func (m *Module) profile(r *http.Request, section string) (*authz.Principal, uuid.UUID, []string, error) {
	p, err := authz.MustPrincipal(r.Context())
	if err != nil {
		return nil, uuid.Nil, nil, err
	}
	id, modes, err := m.lawyers.EditableProfile(r.Context(), p.UserID, section)
	return p, id, modes, err
}

func (m *Module) listOwn(w http.ResponseWriter, r *http.Request) error {
	// Reading is always allowed; editability is checked on writes.
	_, id, _, err := m.profile(r, "")
	if err != nil {
		return err
	}
	list, err := m.ownServices(r.Context(), id)
	if err != nil {
		return err
	}
	if list == nil {
		list = []LawyerService{}
	}
	if err := m.priced(r.Context(), list); err != nil {
		return err
	}
	response.OK(w, map[string]any{"items": list}, "")
	return nil
}

func (m *Module) getOwn(w http.ResponseWriter, r *http.Request) error {
	_, id, _, err := m.profile(r, "")
	if err != nil {
		return err
	}
	serviceID, err := validator.PathUUID(r, "serviceID")
	if err != nil {
		return err
	}
	s, err := m.ownService(r.Context(), id, serviceID, false)
	if err != nil {
		return err
	}
	list := []LawyerService{*s}
	if err := m.priced(r.Context(), list); err != nil {
		return err
	}
	response.OK(w, list[0], "")
	return nil
}

type createRequest struct {
	LegalServiceID  string  `json:"legal_service_id" validate:"required,uuid"`
	Title           *string `json:"title" validate:"omitempty,min=1,max=120"`
	Description     *string `json:"description" validate:"omitempty,max=2000"`
	Mode            string  `json:"mode" validate:"required,oneof=VIDEO AUDIO CHAT IN_PERSON"`
	DurationMinutes int16   `json:"duration_minutes" validate:"required,oneof=15 30 45 60 90 120"`
	PriceAmount     int64   `json:"price_amount" validate:"required,min=1"`
	IsActive        *bool   `json:"is_active"`
}

func (m *Module) create(w http.ResponseWriter, r *http.Request) error {
	p, profileID, modes, err := m.profile(r, SectionServices)
	if err != nil {
		return err
	}
	var in createRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	tid, _ := uuid.Parse(in.LegalServiceID)
	active := in.IsActive == nil || *in.IsActive

	var created LawyerService
	err = m.deps.Tx.WithTx(r.Context(), func(ctx context.Context) error {
		// FOR SHARE: an admin cannot change the template's rules until this commits.
		t, err := m.template(ctx, tid, "FOR SHARE")
		if err != nil {
			return err
		}
		ok, err := m.available(ctx, t)
		if err != nil {
			return err
		}
		if !ok {
			return fieldErr("legal_service_id", "not_found", "is not an available service")
		}
		lawyerModes := modes
		if !active {
			lawyerModes = AllModes // a draft service may use a mode that is not enabled yet
		}
		if fields := checkAgainstTemplate(t, lawyerModes, in.Mode, in.DurationMinutes, in.PriceAmount); len(fields) > 0 {
			return response.Validation(fields)
		}
		if active {
			if err := m.checkActiveLimit(ctx, profileID); err != nil {
				return err
			}
		}
		title := t.Name
		if in.Title != nil && strings.TrimSpace(*in.Title) != "" {
			title = strings.TrimSpace(*in.Title)
		}
		id, err := uuid.NewV7()
		if err != nil {
			return err
		}
		_, err = m.db(ctx).Exec(ctx, `
			INSERT INTO lawyer_services (id, lawyer_id, legal_service_id, title, description, mode, duration_minutes, price_amount, is_active)
			VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)`, id, profileID, t.ID, title, trimPtr(in.Description), in.Mode, in.DurationMinutes, in.PriceAmount, active)
		if database.IsSQLState(err, database.SQLStateUniqueViolation) {
			return response.Conflict(CodeServiceExists, "You already offer this service with the same consultation type and duration.")
		}
		if err != nil {
			return err
		}
		s, err := m.ownService(ctx, profileID, id, false)
		if err != nil {
			return err
		}
		created = *s
		if err := m.audit.Record(ctx, auditlog.Entry{Action: "lawyer.service.created", ActorID: auditlog.ID(p.UserID),
			ActorRoles: p.RoleNames(), ResourceType: "lawyer_service", ResourceID: auditlog.ID(id),
			Changes: map[string]any{"mode": in.Mode, "duration_minutes": in.DurationMinutes, "price_amount": in.PriceAmount, "is_active": active}}); err != nil {
			return err
		}
		return m.lawyers.OnboardingChanged(ctx, profileID)
	})
	if err != nil {
		return err
	}
	list := []LawyerService{created}
	if err := m.priced(r.Context(), list); err != nil {
		return err
	}
	response.Created(w, list[0], "Service added.")
	return nil
}

func (m *Module) checkActiveLimit(ctx context.Context, profileID uuid.UUID) error {
	var active int
	if err := m.db(ctx).QueryRow(ctx, `SELECT count(*) FROM lawyer_services WHERE lawyer_id = $1 AND is_active AND deleted_at IS NULL`, profileID).Scan(&active); err != nil {
		return err
	}
	if active >= maxActiveServices {
		return response.Conflict(CodeServiceLimit, "You can offer at most 20 active services.")
	}
	return nil
}

type updateRequest struct {
	Title           *string                    `json:"title" validate:"omitempty,min=1,max=120"`
	Description     validator.Optional[string] `json:"description"`
	Mode            *string                    `json:"mode" validate:"omitempty,oneof=VIDEO AUDIO CHAT IN_PERSON"`
	DurationMinutes *int16                     `json:"duration_minutes" validate:"omitempty,oneof=15 30 45 60 90 120"`
	PriceAmount     *int64                     `json:"price_amount" validate:"omitempty,min=1"`
	IsActive        *bool                      `json:"is_active"`
}

// serviceChange is the computed effect of an update.
type serviceChange struct {
	sets []string
	args []any
	log  map[string]any
}

func (c *serviceChange) set(col string, v any) {
	c.args = append(c.args, v)
	c.sets = append(c.sets, col+" = $"+itoa(len(c.args)+1))
	c.log[col] = v
}

// plan validates an update against the current service and its template and
// returns only the columns that change. Unchanged mode, duration and price
// are not rewritten, so a service on a retired template can still be renamed
// or deactivated.
func (m *Module) plan(ctx context.Context, in updateRequest, cur *LawyerService, t *AdminTemplate, lawyerModes []string, profileID uuid.UUID) (*serviceChange, error) {
	next := *cur
	if in.Mode != nil {
		next.Mode = *in.Mode
	}
	if in.DurationMinutes != nil {
		next.DurationMinutes = *in.DurationMinutes
	}
	if in.PriceAmount != nil {
		next.Price.Amount = *in.PriceAmount
	}
	if in.IsActive != nil {
		next.IsActive = *in.IsActive
	}
	termsChanged := next.Mode != cur.Mode || next.DurationMinutes != cur.DurationMinutes || next.Price.Amount != cur.Price.Amount
	reactivating := next.IsActive && !cur.IsActive
	if termsChanged || reactivating {
		ok, err := m.available(ctx, t)
		if err != nil {
			return nil, err
		}
		if !ok {
			return nil, response.Conflict(CodeTemplateRetired, "This service is no longer offered; create a service from a current one.")
		}
		modes := lawyerModes
		if !next.IsActive {
			modes = AllModes
		}
		if fields := checkAgainstTemplate(t, modes, next.Mode, next.DurationMinutes, next.Price.Amount); len(fields) > 0 {
			return nil, response.Validation(fields)
		}
	}
	if reactivating {
		if err := m.checkActiveLimit(ctx, profileID); err != nil {
			return nil, err
		}
	}
	c := &serviceChange{log: map[string]any{}}
	if in.Title != nil && strings.TrimSpace(*in.Title) != cur.Title {
		c.set("title", strings.TrimSpace(*in.Title))
	}
	if in.Description.Set {
		var desc *string
		if !in.Description.Null {
			if len(in.Description.Value) > 2000 {
				return nil, fieldErr("description", "max", "must be at most 2000")
			}
			desc = trimPtr(&in.Description.Value)
		}
		c.set("description", desc)
	}
	if next.Mode != cur.Mode {
		c.set("mode", next.Mode)
	}
	if next.DurationMinutes != cur.DurationMinutes {
		c.set("duration_minutes", next.DurationMinutes)
	}
	if next.Price.Amount != cur.Price.Amount {
		c.set("price_amount", next.Price.Amount)
	}
	if next.IsActive != cur.IsActive {
		c.set("is_active", next.IsActive)
	}
	return c, nil
}

func (m *Module) update(w http.ResponseWriter, r *http.Request) error {
	p, profileID, modes, err := m.profile(r, SectionServices)
	if err != nil {
		return err
	}
	serviceID, err := validator.PathUUID(r, "serviceID")
	if err != nil {
		return err
	}
	var in updateRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	var updated LawyerService
	err = m.deps.Tx.WithTx(r.Context(), func(ctx context.Context) error {
		cur, err := m.ownService(ctx, profileID, serviceID, true)
		if err != nil {
			return err
		}
		t, err := m.template(ctx, cur.LegalServiceID, "FOR SHARE")
		if err != nil {
			return err
		}
		change, err := m.plan(ctx, in, cur, t, modes, profileID)
		if err != nil {
			return err
		}
		if len(change.sets) > 0 {
			args := append([]any{serviceID}, change.args...)
			_, err := m.db(ctx).Exec(ctx, `UPDATE lawyer_services SET `+strings.Join(change.sets, ", ")+`, version = version + 1 WHERE id = $1`, args...)
			if database.IsSQLState(err, database.SQLStateUniqueViolation) {
				return response.Conflict(CodeServiceExists, "You already offer this service with the same consultation type and duration.")
			}
			if err != nil {
				return err
			}
			if err := m.audit.Record(ctx, auditlog.Entry{Action: "lawyer.service.updated", ActorID: auditlog.ID(p.UserID),
				ActorRoles: p.RoleNames(), ResourceType: "lawyer_service", ResourceID: auditlog.ID(serviceID), Changes: change.log}); err != nil {
				return err
			}
			if err := m.lawyers.OnboardingChanged(ctx, profileID); err != nil {
				return err
			}
		}
		s, err := m.ownService(ctx, profileID, serviceID, false)
		if err != nil {
			return err
		}
		updated = *s
		return nil
	})
	if err != nil {
		return err
	}
	list := []LawyerService{updated}
	if err := m.priced(r.Context(), list); err != nil {
		return err
	}
	response.OK(w, list[0], "Service updated.")
	return nil
}

func (m *Module) remove(w http.ResponseWriter, r *http.Request) error {
	p, profileID, _, err := m.profile(r, SectionServices)
	if err != nil {
		return err
	}
	serviceID, err := validator.PathUUID(r, "serviceID")
	if err != nil {
		return err
	}
	err = m.deps.Tx.WithTx(r.Context(), func(ctx context.Context) error {
		if _, err := m.ownService(ctx, profileID, serviceID, true); err != nil {
			return err
		}
		// Soft delete: bookings keep referring to the service.
		if _, err := m.db(ctx).Exec(ctx, `UPDATE lawyer_services SET is_active = false, deleted_at = now() WHERE id = $1`, serviceID); err != nil {
			return err
		}
		if err := m.audit.Record(ctx, auditlog.Entry{Action: "lawyer.service.deleted", ActorID: auditlog.ID(p.UserID),
			ActorRoles: p.RoleNames(), ResourceType: "lawyer_service", ResourceID: auditlog.ID(serviceID)}); err != nil {
			return err
		}
		return m.lawyers.OnboardingChanged(ctx, profileID)
	})
	if err != nil {
		return err
	}
	response.OK(w, nil, "Service removed.")
	return nil
}

type pricingRequest struct {
	Items []pricingItem `json:"items" validate:"required,min=1,max=20,dive"`
}

type pricingItem struct {
	ServiceID   string `json:"service_id" validate:"required,uuid"`
	PriceAmount int64  `json:"price_amount" validate:"required,min=1"`
}

// updatePricing sets the consultation fees of several services atomically.
func (m *Module) updatePricing(w http.ResponseWriter, r *http.Request) error {
	p, profileID, modes, err := m.profile(r, SectionPricing)
	if err != nil {
		return err
	}
	var in pricingRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	var list []LawyerService
	err = m.deps.Tx.WithTx(r.Context(), func(ctx context.Context) error {
		ids, fields, err := m.validatePricing(ctx, profileID, modes, in.Items)
		if err != nil {
			return err
		}
		if len(fields) > 0 {
			return response.Validation(fields)
		}
		// Every item is valid: write them all.
		for i, id := range ids {
			if _, err := m.db(ctx).Exec(ctx, `UPDATE lawyer_services SET price_amount = $2, version = version + 1 WHERE id = $1 AND price_amount <> $2`,
				id, in.Items[i].PriceAmount); err != nil {
				return err
			}
		}
		if err := m.audit.Record(ctx, auditlog.Entry{Action: "lawyer.pricing.updated", ActorID: auditlog.ID(p.UserID),
			ActorRoles: p.RoleNames(), ResourceType: "lawyer_profile", ResourceID: auditlog.ID(profileID),
			Changes: map[string]any{"services": len(in.Items)}}); err != nil {
			return err
		}
		if list, err = m.ownServices(ctx, profileID); err != nil {
			return err
		}
		return m.lawyers.OnboardingChanged(ctx, profileID)
	})
	if err != nil {
		return err
	}
	if err := m.priced(r.Context(), list); err != nil {
		return err
	}
	response.OK(w, map[string]any{"items": list}, "Prices updated.")
	return nil
}

// validatePricing checks every item before anything is written: each service
// must belong to the caller (otherwise 404) and each price must fit its template.
func (m *Module) validatePricing(ctx context.Context, profileID uuid.UUID, modes []string, items []pricingItem) ([]uuid.UUID, []response.FieldError, error) {
	var fields []response.FieldError
	ids := make([]uuid.UUID, len(items))
	seen := map[uuid.UUID]bool{}
	for i, item := range items {
		id, _ := uuid.Parse(item.ServiceID)
		ids[i] = id
		if seen[id] {
			fields = append(fields, response.FieldError{Field: fieldIdx("items", i, "service_id"), Code: "duplicate", Message: "is listed twice"})
			continue
		}
		seen[id] = true
		cur, err := m.ownService(ctx, profileID, id, true)
		if err != nil {
			return nil, nil, err
		}
		if cur.Price.Amount == item.PriceAmount {
			continue
		}
		t, err := m.template(ctx, cur.LegalServiceID, "FOR SHARE")
		if err != nil {
			return nil, nil, err
		}
		ok, err := m.available(ctx, t)
		if err != nil {
			return nil, nil, err
		}
		if !ok {
			fields = append(fields, response.FieldError{Field: fieldIdx("items", i, "service_id"), Code: "retired",
				Message: "is based on a service that is no longer offered"})
			continue
		}
		lawyerModes := modes
		if !cur.IsActive {
			lawyerModes = AllModes
		}
		for _, f := range checkAgainstTemplate(t, lawyerModes, cur.Mode, cur.DurationMinutes, item.PriceAmount) {
			f.Field = fieldIdx("items", i, f.Field)
			fields = append(fields, f)
		}
	}
	return ids, fields, nil
}

type previewRequest struct {
	PriceAmount    int64      `json:"price_amount" validate:"required,min=1"`
	LegalServiceID *uuid.UUID `json:"legal_service_id"`
}

// previewPrice shows what a client would pay and what the lawyer would earn
// for a fee, so the app never has to know the commission or tax rules.
func (m *Module) previewPrice(w http.ResponseWriter, r *http.Request) error {
	if _, _, _, err := m.profile(r, ""); err != nil {
		return err
	}
	var in previewRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	if in.PriceAmount > maxTemplatePrice {
		return fieldErr("price_amount", "max", "must be at most "+paise(maxTemplatePrice))
	}
	if in.LegalServiceID != nil {
		t, err := m.template(r.Context(), *in.LegalServiceID, "")
		if err != nil {
			return err
		}
		ok, err := m.available(r.Context(), t)
		if err != nil {
			return err
		}
		if !ok {
			return fieldErr("legal_service_id", "not_found", "is not an available service")
		}
		if in.PriceAmount < t.MinPrice.Amount || in.PriceAmount > t.MaxPrice.Amount {
			return fieldErr("price_amount", "range", "must be between "+paise(t.MinPrice.Amount)+" and "+paise(t.MaxPrice.Amount))
		}
	}
	policy, err := m.policy(r.Context())
	if err != nil {
		return err
	}
	out, err := pricing.Calculate(in.PriceAmount, policy)
	if err != nil {
		return err
	}
	response.OK(w, out, "")
	return nil
}

// checkAgainstTemplate validates a service against its template and the
// lawyer's consultation modes, returning user-facing field errors.
func checkAgainstTemplate(t *AdminTemplate, lawyerModes []string, mode string, duration int16, price int64) []response.FieldError {
	var out []response.FieldError
	if !slices.Contains(t.AllowedModes, mode) {
		out = append(out, response.FieldError{Field: "mode", Code: "not_allowed", Message: "is not offered for this service"})
	} else if !slices.Contains(lawyerModes, mode) {
		out = append(out, response.FieldError{Field: "mode", Code: "not_enabled",
			Message: "is not one of your consultation types; enable it first"})
	}
	if !slices.Contains(t.AllowedDurations, duration) {
		out = append(out, response.FieldError{Field: "duration_minutes", Code: "not_allowed", Message: "is not allowed for this service"})
	}
	if price < t.MinPrice.Amount || price > t.MaxPrice.Amount {
		out = append(out, response.FieldError{Field: "price_amount", Code: "range",
			Message: "must be between " + paise(t.MinPrice.Amount) + " and " + paise(t.MaxPrice.Amount)})
	}
	return out
}
