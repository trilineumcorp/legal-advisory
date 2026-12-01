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
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// ---------------------------------------------------------------------------
// Template records
// ---------------------------------------------------------------------------

// Template is a service template as clients and lawyers see it.
type Template struct {
	ID               uuid.UUID `json:"id"`
	CategoryID       uuid.UUID `json:"category_id"`
	Slug             string    `json:"slug"`
	Name             string    `json:"name"`
	Description      *string   `json:"description"`
	AllowedModes     []string  `json:"allowed_modes"`
	AllowedDurations []int16   `json:"allowed_durations"`
	MinPrice         Money     `json:"min_price"`
	MaxPrice         Money     `json:"max_price"`
}

// Money is an amount in the smallest currency unit (paise).
type Money struct {
	Amount   int64  `json:"amount"`
	Currency string `json:"currency"`
}

// AdminTemplate is the staff view of a template.
type AdminTemplate struct {
	Template
	SortOrder            int       `json:"sort_order"`
	IsActive             bool      `json:"is_active"`
	ActiveLawyerServices int       `json:"active_lawyer_services"`
	CreatedAt            time.Time `json:"created_at"`
	UpdatedAt            time.Time `json:"updated_at"`
}

const templateCols = `t.id, t.category_id, t.slug::text, t.name, t.description, t.allowed_modes, t.allowed_durations,
	t.min_price_amount, t.max_price_amount, t.currency, t.sort_order, t.is_active, t.created_at, t.updated_at,
	(SELECT count(*) FROM lawyer_services s WHERE s.legal_service_id = t.id AND s.is_active AND s.deleted_at IS NULL)`

func scanTemplate(row pgx.Row) (*AdminTemplate, error) {
	var t AdminTemplate
	err := row.Scan(&t.ID, &t.CategoryID, &t.Slug, &t.Name, &t.Description, &t.AllowedModes, &t.AllowedDurations,
		&t.MinPrice.Amount, &t.MaxPrice.Amount, &t.MinPrice.Currency, &t.SortOrder, &t.IsActive, &t.CreatedAt, &t.UpdatedAt,
		&t.ActiveLawyerServices)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, nil
	}
	t.MaxPrice.Currency = t.MinPrice.Currency
	return &t, err
}

// template loads a non-deleted template. lock is "", "FOR SHARE" or "FOR UPDATE".
func (m *Module) template(ctx context.Context, id uuid.UUID, lock string) (*AdminTemplate, error) {
	q := `SELECT ` + templateCols + ` FROM legal_services t WHERE t.id = $1 AND t.deleted_at IS NULL`
	if lock != "" {
		q += ` ` + lock + ` OF t`
	}
	return scanTemplate(m.db(ctx).QueryRow(ctx, q, id))
}

// available reports whether new lawyer services may use a template: the
// template and its category (and parent category) must be active.
func (m *Module) available(ctx context.Context, t *AdminTemplate) (bool, error) {
	if t == nil || !t.IsActive {
		return false, nil
	}
	if m.categories == nil {
		return true, nil
	}
	ok, err := m.categories.ActiveIDs(ctx, []uuid.UUID{t.CategoryID})
	return ok[t.CategoryID], err
}

// ---------------------------------------------------------------------------
// Public catalogue
// ---------------------------------------------------------------------------

// listTemplates is GET /services: active templates of active categories.
// ?category_id= or ?category= (slug) narrows to a category and its subcategories.
func (m *Module) listTemplates(w http.ResponseWriter, r *http.Request) error {
	cats, err := m.publicCategories(r)
	if err != nil {
		return err
	}
	list := []Template{}
	if len(cats) > 0 {
		rows, err := m.db(r.Context()).Query(r.Context(), `
			SELECT `+templateCols+` FROM legal_services t
			 WHERE t.is_active AND t.deleted_at IS NULL AND t.category_id = ANY($1)
			 ORDER BY t.sort_order, t.name`, cats)
		if err != nil {
			return err
		}
		all, err := pgx.CollectRows(rows, func(row pgx.CollectableRow) (Template, error) {
			t, err := scanTemplate(row)
			return t.Template, err
		})
		if err != nil {
			return err
		}
		list = append(list, all...)
	}
	w.Header().Set("Cache-Control", "public, max-age=300")
	response.OK(w, map[string]any{"items": list}, "")
	return nil
}

// publicCategories resolves the category filter to active category IDs.
func (m *Module) publicCategories(r *http.Request) ([]uuid.UUID, error) {
	q := r.URL.Query()
	if m.categories == nil {
		return nil, nil
	}
	var id *uuid.UUID
	switch {
	case q.Get("category_id") != "" && q.Get("category") != "":
		return nil, fieldErr("category", "exclusive", "use either category or category_id")
	case q.Get("category_id") != "":
		parsed, err := uuid.Parse(q.Get("category_id"))
		if err != nil {
			return nil, fieldErr("category_id", "uuid", "must be a valid ID")
		}
		id = &parsed
	case q.Get("category") != "":
		slug := q.Get("category")
		if !validator.IsSlug(slug) {
			return nil, fieldErr("category", "slug", "must be a category slug")
		}
		found, err := m.categories.IDBySlug(r.Context(), slug)
		if err != nil || found == nil {
			return nil, err
		}
		id = found
	default:
		return m.categories.AllActiveIDs(r.Context())
	}
	return m.categories.ActiveSubtree(r.Context(), *id)
}

// getTemplate is GET /services/{id}. Inactive templates are not found.
func (m *Module) getTemplate(w http.ResponseWriter, r *http.Request) error {
	id, err := validator.PathUUID(r, "serviceID")
	if err != nil {
		return err
	}
	t, err := m.template(r.Context(), id, "")
	if err != nil {
		return err
	}
	ok, err := m.available(r.Context(), t)
	if err != nil {
		return err
	}
	if !ok {
		return response.NotFound()
	}
	w.Header().Set("Cache-Control", "public, max-age=300")
	response.OK(w, t.Template, "")
	return nil
}

// ---------------------------------------------------------------------------
// Admin
// ---------------------------------------------------------------------------

func (m *Module) adminList(w http.ResponseWriter, r *http.Request) error {
	status, err := validator.QueryEnum(r, "status", "active", "inactive", "all")
	if err != nil {
		return err
	}
	where, args := []string{"t.deleted_at IS NULL"}, []any{}
	switch status {
	case "active":
		where = append(where, "t.is_active")
	case "inactive":
		where = append(where, "NOT t.is_active")
	}
	if c := r.URL.Query().Get("category_id"); c != "" {
		id, err := uuid.Parse(c)
		if err != nil {
			return fieldErr("category_id", "uuid", "must be a valid ID")
		}
		args = append(args, id)
		where = append(where, "t.category_id = $1")
	}
	rows, err := m.db(r.Context()).Query(r.Context(), `SELECT `+templateCols+` FROM legal_services t
		 WHERE `+strings.Join(where, " AND ")+` ORDER BY t.sort_order, t.name`, args...)
	if err != nil {
		return err
	}
	items, err := pgx.CollectRows(rows, func(row pgx.CollectableRow) (AdminTemplate, error) {
		t, err := scanTemplate(row)
		return *t, err
	})
	if err != nil {
		return err
	}
	if items == nil {
		items = []AdminTemplate{}
	}
	response.OK(w, map[string]any{"items": items}, "")
	return nil
}

func (m *Module) adminGet(w http.ResponseWriter, r *http.Request) error {
	id, err := validator.PathUUID(r, "serviceID")
	if err != nil {
		return err
	}
	t, err := m.template(r.Context(), id, "")
	if err != nil {
		return err
	}
	if t == nil {
		return response.NotFound()
	}
	response.OK(w, t, "")
	return nil
}

type templateCreate struct {
	CategoryID       uuid.UUID `json:"category_id" validate:"required"`
	Name             string    `json:"name" validate:"required,max=120"`
	Slug             *string   `json:"slug" validate:"omitempty,max=80"`
	Description      *string   `json:"description" validate:"omitempty,max=2000"`
	AllowedModes     []string  `json:"allowed_modes" validate:"required,min=1,max=4,unique,dive,oneof=VIDEO AUDIO CHAT IN_PERSON"`
	AllowedDurations []int16   `json:"allowed_durations" validate:"required,min=1,max=6,unique,dive,oneof=15 30 45 60 90 120"`
	MinPriceAmount   int64     `json:"min_price_amount" validate:"required"`
	MaxPriceAmount   int64     `json:"max_price_amount" validate:"required"`
	SortOrder        int       `json:"sort_order" validate:"min=0,max=100000"`
}

// templateState is the full editable state of a template.
type templateState struct {
	CategoryID  uuid.UUID
	Name, Slug  string
	Description *string
	Modes       []string
	Durations   []int16
	Min, Max    int64
	SortOrder   int
}

// validate checks the cross-field rules and normalises lists.
func (s *templateState) validate() error {
	var fields []response.FieldError
	s.Name = strings.Join(strings.Fields(s.Name), " ")
	if s.Name == "" || len(s.Name) > 120 {
		fields = append(fields, response.FieldError{Field: "name", Code: "required", Message: "must be 1 to 120 characters"})
	}
	if !validator.IsSlug(s.Slug) {
		fields = append(fields, response.FieldError{Field: "slug", Code: "slug", Message: "must be lowercase letters and digits joined by hyphens"})
	}
	if s.Min < minTemplatePrice {
		fields = append(fields, response.FieldError{Field: "min_price_amount", Code: "min", Message: "must be at least " + paise(minTemplatePrice)})
	}
	if s.Max > maxTemplatePrice {
		fields = append(fields, response.FieldError{Field: "max_price_amount", Code: "max", Message: "must be at most " + paise(maxTemplatePrice)})
	}
	if s.Max < s.Min {
		fields = append(fields, response.FieldError{Field: "max_price_amount", Code: "range", Message: "must not be below min_price_amount"})
	}
	if len(fields) > 0 {
		return response.Validation(fields)
	}
	// Canonical order keeps the stored arrays stable.
	modes := make([]string, 0, len(s.Modes))
	for _, md := range AllModes {
		if slices.Contains(s.Modes, md) {
			modes = append(modes, md)
		}
	}
	s.Modes = modes
	slices.Sort(s.Durations)
	return nil
}

func (m *Module) checkCategory(ctx context.Context, id uuid.UUID) error {
	if m.categories == nil {
		return nil
	}
	ok, err := m.categories.Exists(ctx, id)
	if err != nil {
		return err
	}
	if !ok {
		return fieldErr("category_id", "not_found", "is not an existing category")
	}
	return nil
}

func (m *Module) adminCreate(w http.ResponseWriter, r *http.Request) error {
	var in templateCreate
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	st := templateState{CategoryID: in.CategoryID, Name: in.Name, Description: trimPtr(in.Description),
		Modes: in.AllowedModes, Durations: in.AllowedDurations, Min: in.MinPriceAmount, Max: in.MaxPriceAmount, SortOrder: in.SortOrder}
	if in.Slug != nil {
		st.Slug = strings.ToLower(strings.TrimSpace(*in.Slug))
	} else if st.Slug = validator.Slugify(in.Name); st.Slug == "" {
		return fieldErr("slug", "required", "is required when the name has no Latin letters or digits")
	}
	if err := st.validate(); err != nil {
		return err
	}
	var created *AdminTemplate
	err := m.deps.Tx.WithTx(r.Context(), func(ctx context.Context) error {
		p, err := authz.MustPrincipal(ctx)
		if err != nil {
			return err
		}
		if err := m.checkCategory(ctx, st.CategoryID); err != nil {
			return err
		}
		id, err := uuid.NewV7()
		if err != nil {
			return err
		}
		_, err = m.db(ctx).Exec(ctx, `
			INSERT INTO legal_services (id, category_id, slug, name, description, allowed_modes, allowed_durations,
			                            min_price_amount, max_price_amount, sort_order)
			VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)`,
			id, st.CategoryID, st.Slug, st.Name, st.Description, st.Modes, st.Durations, st.Min, st.Max, st.SortOrder)
		if database.IsSQLState(err, database.SQLStateUniqueViolation) {
			return response.Conflict(CodeTemplateSlugTaken, "Another service already uses this slug.")
		}
		if err != nil {
			return err
		}
		if created, err = m.template(ctx, id, ""); err != nil {
			return err
		}
		return m.audit.Record(ctx, auditlog.Entry{Action: "catalog.service.created", ActorID: auditlog.ID(p.UserID),
			ActorRoles: p.RoleNames(), ResourceType: "legal_service", ResourceID: auditlog.ID(id),
			Changes: map[string]any{"slug": st.Slug, "category_id": st.CategoryID, "allowed_modes": st.Modes,
				"allowed_durations": st.Durations, "min_price_amount": st.Min, "max_price_amount": st.Max}})
	})
	if err != nil {
		return err
	}
	response.Created(w, created, "Service created.")
	return nil
}

type templateUpdate struct {
	CategoryID       validator.Optional[uuid.UUID] `json:"category_id"`
	Name             validator.Optional[string]    `json:"name"`
	Slug             validator.Optional[string]    `json:"slug"`
	Description      validator.Optional[string]    `json:"description"`
	AllowedModes     validator.Optional[[]string]  `json:"allowed_modes"`
	AllowedDurations validator.Optional[[]int16]   `json:"allowed_durations"`
	MinPriceAmount   validator.Optional[int64]     `json:"min_price_amount"`
	MaxPriceAmount   validator.Optional[int64]     `json:"max_price_amount"`
	SortOrder        validator.Optional[int]       `json:"sort_order"`
}

// apply merges the patch into the current state and lists changed fields.
func (in templateUpdate) apply(st *templateState) ([]string, error) {
	var changed []string
	nulls := map[string]bool{"category_id": in.CategoryID.Null, "name": in.Name.Null, "slug": in.Slug.Null,
		"allowed_modes": in.AllowedModes.Null, "allowed_durations": in.AllowedDurations.Null,
		"min_price_amount": in.MinPriceAmount.Null, "max_price_amount": in.MaxPriceAmount.Null, "sort_order": in.SortOrder.Null}
	for f, null := range nulls {
		if null {
			return nil, fieldErr(f, "required", "cannot be null")
		}
	}
	set := func(ok bool, field string, fn func()) {
		if ok {
			fn()
			changed = append(changed, field)
		}
	}
	set(in.CategoryID.Set, "category_id", func() { st.CategoryID = in.CategoryID.Value })
	set(in.Name.Set, "name", func() { st.Name = in.Name.Value })
	set(in.Slug.Set, "slug", func() { st.Slug = strings.ToLower(strings.TrimSpace(in.Slug.Value)) })
	set(in.Description.Set, "description", func() { st.Description = trimPtr(&in.Description.Value) })
	set(in.AllowedModes.Set, "allowed_modes", func() { st.Modes = in.AllowedModes.Value })
	set(in.AllowedDurations.Set, "allowed_durations", func() { st.Durations = in.AllowedDurations.Value })
	set(in.MinPriceAmount.Set, "min_price_amount", func() { st.Min = in.MinPriceAmount.Value })
	set(in.MaxPriceAmount.Set, "max_price_amount", func() { st.Max = in.MaxPriceAmount.Value })
	set(in.SortOrder.Set, "sort_order", func() { st.SortOrder = in.SortOrder.Value })
	if len(changed) == 0 {
		return nil, response.BadRequest(response.CodeBadRequest, "Send at least one field to change.")
	}
	if err := validateLists(st.Modes, st.Durations); err != nil {
		return nil, err
	}
	if in.Description.Set && len(in.Description.Value) > 2000 {
		return nil, fieldErr("description", "max", "must be at most 2000")
	}
	if st.SortOrder < 0 || st.SortOrder > 100000 {
		return nil, fieldErr("sort_order", "range", "must be between 0 and 100000")
	}
	return changed, st.validate()
}

// validateLists checks modes and durations sent in a PATCH (the create
// request is checked by struct tags).
func validateLists(modes []string, durations []int16) error {
	if len(modes) == 0 || len(modes) > len(AllModes) {
		return fieldErr("allowed_modes", "required", "must list 1 to 4 consultation types")
	}
	seen := map[string]bool{}
	for _, md := range modes {
		if !slices.Contains(AllModes, md) || seen[md] {
			return fieldErr("allowed_modes", "oneof", "must contain distinct values from VIDEO, AUDIO, CHAT, IN_PERSON")
		}
		seen[md] = true
	}
	if len(durations) == 0 || len(durations) > len(AllDurations) {
		return fieldErr("allowed_durations", "required", "must list 1 to 6 durations")
	}
	seenD := map[int16]bool{}
	for _, d := range durations {
		if !slices.Contains(AllDurations, d) || seenD[d] {
			return fieldErr("allowed_durations", "oneof", "must contain distinct values from 15, 30, 45, 60, 90, 120")
		}
		seenD[d] = true
	}
	return nil
}

func (m *Module) adminUpdate(w http.ResponseWriter, r *http.Request) error {
	id, err := validator.PathUUID(r, "serviceID")
	if err != nil {
		return err
	}
	var in templateUpdate
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	var updated *AdminTemplate
	err = m.deps.Tx.WithTx(r.Context(), func(ctx context.Context) error {
		p, err := authz.MustPrincipal(ctx)
		if err != nil {
			return err
		}
		cur, err := m.template(ctx, id, "FOR UPDATE")
		if err != nil {
			return err
		}
		if cur == nil {
			return response.NotFound()
		}
		st := templateState{CategoryID: cur.CategoryID, Name: cur.Name, Slug: cur.Slug, Description: cur.Description,
			Modes: cur.AllowedModes, Durations: cur.AllowedDurations, Min: cur.MinPrice.Amount, Max: cur.MaxPrice.Amount, SortOrder: cur.SortOrder}
		changed, err := in.apply(&st)
		if err != nil {
			return err
		}
		if in.CategoryID.Set {
			if err := m.checkCategory(ctx, st.CategoryID); err != nil {
				return err
			}
		}
		if err := m.checkLawyerServicesFit(ctx, id, st); err != nil {
			return err
		}
		_, err = m.db(ctx).Exec(ctx, `
			UPDATE legal_services SET category_id = $2, slug = $3, name = $4, description = $5, allowed_modes = $6,
			       allowed_durations = $7, min_price_amount = $8, max_price_amount = $9, sort_order = $10
			 WHERE id = $1`, id, st.CategoryID, st.Slug, st.Name, st.Description, st.Modes, st.Durations, st.Min, st.Max, st.SortOrder)
		if database.IsSQLState(err, database.SQLStateUniqueViolation) {
			return response.Conflict(CodeTemplateSlugTaken, "Another service already uses this slug.")
		}
		if err != nil {
			return err
		}
		if updated, err = m.template(ctx, id, ""); err != nil {
			return err
		}
		return m.audit.Record(ctx, auditlog.Entry{Action: "catalog.service.updated", ActorID: auditlog.ID(p.UserID),
			ActorRoles: p.RoleNames(), ResourceType: "legal_service", ResourceID: auditlog.ID(id),
			Changes: map[string]any{"fields": changed, "min_price_amount": st.Min, "max_price_amount": st.Max}})
	})
	if err != nil {
		return err
	}
	response.OK(w, updated, "Service updated.")
	return nil
}

// checkLawyerServicesFit refuses template changes that would leave active
// lawyer services outside the template's modes, durations or price range.
// The template row is locked, and lawyer writes lock it FOR SHARE, so no
// service can slip in between the check and the update.
func (m *Module) checkLawyerServicesFit(ctx context.Context, id uuid.UUID, st templateState) error {
	var n int
	err := m.db(ctx).QueryRow(ctx, `
		SELECT count(*) FROM lawyer_services
		 WHERE legal_service_id = $1 AND is_active AND deleted_at IS NULL
		   AND (NOT (mode = ANY ($2)) OR NOT (duration_minutes = ANY ($3)) OR price_amount < $4 OR price_amount > $5)`,
		id, st.Modes, st.Durations, st.Min, st.Max).Scan(&n)
	if err != nil {
		return err
	}
	if n > 0 {
		e := response.Conflict(CodeTemplateInUse,
			"Active lawyer services would fall outside the new rules. Ask those lawyers to adjust, or deactivate the service with retire_lawyer_services.")
		e.Details = map[string]any{"lawyer_services": n}
		return e
	}
	return nil
}

type deactivateRequest struct {
	Reason string `json:"reason" validate:"required,min=5,max=500"`
	// RetireLawyerServices also deactivates every lawyer service built on
	// this template. Otherwise existing services continue unchanged and only
	// new ones are prevented.
	RetireLawyerServices bool `json:"retire_lawyer_services"`
}

type activateRequest struct {
	Reason string `json:"reason" validate:"required,min=5,max=500"`
}

// TemplateStatusChange is the response of activate and deactivate.
type TemplateStatusChange struct {
	Service                  *AdminTemplate `json:"service"`
	Changed                  bool           `json:"changed"`
	LawyerServicesRetired    int            `json:"lawyer_services_retired"`
	LawyersAffected          int            `json:"lawyers_affected"`
	ActiveLawyerServicesLeft int            `json:"active_lawyer_services_left"`
}

func (m *Module) adminDeactivate(w http.ResponseWriter, r *http.Request) error {
	id, err := validator.PathUUID(r, "serviceID")
	if err != nil {
		return err
	}
	var in deactivateRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	out := TemplateStatusChange{}
	err = m.deps.Tx.WithTx(r.Context(), func(ctx context.Context) error {
		p, err := authz.MustPrincipal(ctx)
		if err != nil {
			return err
		}
		cur, err := m.template(ctx, id, "FOR UPDATE")
		if err != nil {
			return err
		}
		if cur == nil {
			return response.NotFound()
		}
		if cur.IsActive {
			if _, err := m.db(ctx).Exec(ctx, `UPDATE legal_services SET is_active = false WHERE id = $1`, id); err != nil {
				return err
			}
			out.Changed = true
		}
		if in.RetireLawyerServices {
			if err := m.retireLawyerServices(ctx, id, &out); err != nil {
				return err
			}
		}
		if out.Service, err = m.template(ctx, id, ""); err != nil {
			return err
		}
		out.ActiveLawyerServicesLeft = out.Service.ActiveLawyerServices
		if !out.Changed && out.LawyerServicesRetired == 0 {
			return nil
		}
		return m.audit.Record(ctx, auditlog.Entry{Action: "catalog.service.deactivated", ActorID: auditlog.ID(p.UserID),
			ActorRoles: p.RoleNames(), ResourceType: "legal_service", ResourceID: auditlog.ID(id), Reason: strings.TrimSpace(in.Reason),
			Changes: map[string]any{"lawyer_services_retired": out.LawyerServicesRetired, "lawyers_affected": out.LawyersAffected}})
	})
	if err != nil {
		return err
	}
	response.OK(w, out, "Service deactivated. Lawyers can no longer add it.")
	return nil
}

// retireLawyerServices deactivates every active lawyer service of a template
// and refreshes the affected lawyers' onboarding progress.
func (m *Module) retireLawyerServices(ctx context.Context, templateID uuid.UUID, out *TemplateStatusChange) error {
	rows, err := m.db(ctx).Query(ctx, `
		UPDATE lawyer_services SET is_active = false, version = version + 1
		 WHERE legal_service_id = $1 AND is_active AND deleted_at IS NULL
		RETURNING lawyer_id`, templateID)
	if err != nil {
		return err
	}
	lawyers, err := pgx.CollectRows(rows, pgx.RowTo[uuid.UUID])
	if err != nil {
		return err
	}
	out.LawyerServicesRetired = len(lawyers)
	seen := map[uuid.UUID]bool{}
	for _, l := range lawyers {
		if seen[l] {
			continue
		}
		seen[l] = true
		if m.lawyers != nil {
			if err := m.lawyers.OnboardingChanged(ctx, l); err != nil {
				return err
			}
		}
	}
	out.LawyersAffected = len(seen)
	return nil
}

func (m *Module) adminActivate(w http.ResponseWriter, r *http.Request) error {
	id, err := validator.PathUUID(r, "serviceID")
	if err != nil {
		return err
	}
	var in activateRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	out := TemplateStatusChange{}
	err = m.deps.Tx.WithTx(r.Context(), func(ctx context.Context) error {
		p, err := authz.MustPrincipal(ctx)
		if err != nil {
			return err
		}
		cur, err := m.template(ctx, id, "FOR UPDATE")
		if err != nil {
			return err
		}
		if cur == nil {
			return response.NotFound()
		}
		out.Service = cur
		if cur.IsActive {
			return nil
		}
		if m.categories != nil {
			active, err := m.categories.ActiveIDs(ctx, []uuid.UUID{cur.CategoryID})
			if err != nil {
				return err
			}
			if !active[cur.CategoryID] {
				return response.Conflict(CodeCategoryInactive, "The service's category is inactive. Activate the category first.")
			}
		}
		if _, err := m.db(ctx).Exec(ctx, `UPDATE legal_services SET is_active = true WHERE id = $1`, id); err != nil {
			return err
		}
		out.Changed = true
		if out.Service, err = m.template(ctx, id, ""); err != nil {
			return err
		}
		return m.audit.Record(ctx, auditlog.Entry{Action: "catalog.service.activated", ActorID: auditlog.ID(p.UserID),
			ActorRoles: p.RoleNames(), ResourceType: "legal_service", ResourceID: auditlog.ID(id), Reason: strings.TrimSpace(in.Reason)})
	})
	if err != nil {
		return err
	}
	msg := "Service activated."
	if !out.Changed {
		msg = "No change: the service is already active."
	}
	response.OK(w, out, msg)
	return nil
}
