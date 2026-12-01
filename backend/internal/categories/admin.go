package categories

import (
	"context"
	"errors"
	"net/http"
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

// AdminCategory is the staff view of a category, including inactive ones.
type AdminCategory struct {
	ID          uuid.UUID  `json:"id"`
	ParentID    *uuid.UUID `json:"parent_id"`
	Slug        string     `json:"slug"`
	Name        string     `json:"name"`
	Description *string    `json:"description"`
	SortOrder   int        `json:"sort_order"`
	IsActive    bool       `json:"is_active"`
	CreatedAt   time.Time  `json:"created_at"`
	UpdatedAt   time.Time  `json:"updated_at"`
}

const adminCols = `id, parent_id, slug::text, name, description, sort_order, is_active, created_at, updated_at`

func scanAdmin(row pgx.Row) (*AdminCategory, error) {
	var c AdminCategory
	err := row.Scan(&c.ID, &c.ParentID, &c.Slug, &c.Name, &c.Description, &c.SortOrder, &c.IsActive, &c.CreatedAt, &c.UpdatedAt)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, nil
	}
	return &c, err
}

func (m *Module) category(ctx context.Context, id uuid.UUID, lock bool) (*AdminCategory, error) {
	q := `SELECT ` + adminCols + ` FROM legal_categories WHERE id = $1 AND deleted_at IS NULL`
	if lock {
		q += ` FOR UPDATE`
	}
	return scanAdmin(m.db(ctx).QueryRow(ctx, q, id))
}

func (m *Module) adminList(w http.ResponseWriter, r *http.Request) error {
	status, err := validator.QueryEnum(r, "status", "active", "inactive", "all")
	if err != nil {
		return err
	}
	where := ""
	switch status {
	case "active":
		where = " AND is_active"
	case "inactive":
		where = " AND NOT is_active"
	}
	// Parents first, each followed by its children, in display order.
	rows, err := m.db(r.Context()).Query(r.Context(), `
		SELECT `+adminCols+` FROM legal_categories c
		 WHERE deleted_at IS NULL`+where+`
		 ORDER BY (SELECT p.sort_order FROM legal_categories p WHERE p.id = COALESCE(c.parent_id, c.id)),
		          COALESCE(c.parent_id, c.id), c.parent_id NULLS FIRST, c.sort_order, c.name`)
	if err != nil {
		return err
	}
	items, err := pgx.CollectRows(rows, func(row pgx.CollectableRow) (AdminCategory, error) {
		c, err := scanAdmin(row)
		return *c, err
	})
	if err != nil {
		return err
	}
	if items == nil {
		items = []AdminCategory{}
	}
	response.OK(w, map[string]any{"items": items}, "")
	return nil
}

func (m *Module) adminGet(w http.ResponseWriter, r *http.Request) error {
	id, err := validator.PathUUID(r, "categoryID")
	if err != nil {
		return err
	}
	c, err := m.category(r.Context(), id, false)
	if err != nil {
		return err
	}
	if c == nil {
		return response.NotFound()
	}
	response.OK(w, c, "")
	return nil
}

type createRequest struct {
	Name        string     `json:"name" validate:"required,max=100"`
	Slug        *string    `json:"slug" validate:"omitempty,max=80"`
	Description *string    `json:"description" validate:"omitempty,max=1000"`
	ParentID    *uuid.UUID `json:"parent_id"`
	SortOrder   int        `json:"sort_order" validate:"min=0,max=100000"`
}

// checkParent validates a parent: it must exist, be top-level and active.
func (m *Module) checkParent(ctx context.Context, parentID uuid.UUID, self *uuid.UUID) error {
	if self != nil && parentID == *self {
		return fieldErr("parent_id", "self", "cannot be the category itself")
	}
	p, err := m.category(ctx, parentID, false)
	if err != nil {
		return err
	}
	if p == nil {
		return fieldErr("parent_id", "not_found", "is not an existing category")
	}
	if p.ParentID != nil {
		return fieldErr("parent_id", "depth", "must be a top-level category (two levels at most)")
	}
	if !p.IsActive {
		return errParentInactive()
	}
	return nil
}

func cleanName(s string) string { return strings.Join(strings.Fields(s), " ") }

func cleanText(s *string) *string {
	if s == nil {
		return nil
	}
	t := strings.TrimSpace(*s)
	if t == "" {
		return nil
	}
	return &t
}

// resolveSlug validates an explicit slug or derives one from the name.
func resolveSlug(explicit *string, name string) (string, error) {
	if explicit != nil {
		s := strings.ToLower(strings.TrimSpace(*explicit))
		if !validator.IsSlug(s) {
			return "", fieldErr("slug", "slug", "must be lowercase letters and digits joined by hyphens")
		}
		return s, nil
	}
	s := validator.Slugify(name)
	if s == "" {
		return "", fieldErr("slug", "required", "is required when the name has no Latin letters or digits")
	}
	return s, nil
}

func (m *Module) adminCreate(w http.ResponseWriter, r *http.Request) error {
	var in createRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	name := cleanName(in.Name)
	if name == "" {
		return fieldErr("name", "required", "is required")
	}
	slug, err := resolveSlug(in.Slug, name)
	if err != nil {
		return err
	}
	var created *AdminCategory
	err = m.deps.Tx.WithTx(r.Context(), func(ctx context.Context) error {
		p, err := authz.MustPrincipal(ctx)
		if err != nil {
			return err
		}
		if in.ParentID != nil {
			if err := m.checkParent(ctx, *in.ParentID, nil); err != nil {
				return err
			}
		}
		id, err := uuid.NewV7()
		if err != nil {
			return err
		}
		_, err = m.db(ctx).Exec(ctx, `
			INSERT INTO legal_categories (id, parent_id, slug, name, description, sort_order)
			VALUES ($1, $2, $3, $4, $5, $6)`, id, in.ParentID, slug, name, cleanText(in.Description), in.SortOrder)
		if database.IsSQLState(err, database.SQLStateUniqueViolation) {
			return errSlugTaken()
		}
		if err != nil {
			return err
		}
		if created, err = m.category(ctx, id, false); err != nil {
			return err
		}
		return m.audit.Record(ctx, auditlog.Entry{Action: "catalog.category.created", ActorID: auditlog.ID(p.UserID),
			ActorRoles: p.RoleNames(), ResourceType: "legal_category", ResourceID: auditlog.ID(id),
			Changes: map[string]any{"slug": slug, "name": name, "parent_id": in.ParentID}})
	})
	if err != nil {
		return err
	}
	response.Created(w, created, "Category created.")
	return nil
}

type updateRequest struct {
	Name        validator.Optional[string]    `json:"name"`
	Slug        validator.Optional[string]    `json:"slug"`
	Description validator.Optional[string]    `json:"description"`
	ParentID    validator.Optional[uuid.UUID] `json:"parent_id"`
	SortOrder   validator.Optional[int]       `json:"sort_order"`
}

func (in updateRequest) empty() bool {
	return !in.Name.Set && !in.Slug.Set && !in.Description.Set && !in.ParentID.Set && !in.SortOrder.Set
}

// apply validates the patch and returns the new state and the changed fields.
func (in updateRequest) apply(cur AdminCategory) (AdminCategory, []string, error) {
	next, changed := cur, []string{}
	if in.Name.Set {
		name := cleanName(in.Name.Value)
		if in.Name.Null || name == "" || len(name) > 100 {
			return next, nil, fieldErr("name", "required", "must be 1 to 100 characters")
		}
		next.Name, changed = name, append(changed, "name")
	}
	if in.Slug.Set {
		if in.Slug.Null {
			return next, nil, fieldErr("slug", "required", "cannot be removed")
		}
		s, err := resolveSlug(&in.Slug.Value, "")
		if err != nil {
			return next, nil, err
		}
		next.Slug, changed = s, append(changed, "slug")
	}
	if in.Description.Set {
		if len(in.Description.Value) > 1000 {
			return next, nil, fieldErr("description", "max", "must be at most 1000")
		}
		next.Description, changed = cleanText(&in.Description.Value), append(changed, "description")
	}
	if in.ParentID.Set {
		next.ParentID = nil
		if !in.ParentID.Null {
			id := in.ParentID.Value
			next.ParentID = &id
		}
		changed = append(changed, "parent_id")
	}
	if in.SortOrder.Set {
		if in.SortOrder.Null || in.SortOrder.Value < 0 || in.SortOrder.Value > 100000 {
			return next, nil, fieldErr("sort_order", "range", "must be between 0 and 100000")
		}
		next.SortOrder, changed = in.SortOrder.Value, append(changed, "sort_order")
	}
	return next, changed, nil
}

func (m *Module) adminUpdate(w http.ResponseWriter, r *http.Request) error {
	id, err := validator.PathUUID(r, "categoryID")
	if err != nil {
		return err
	}
	var in updateRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	if in.empty() {
		return response.BadRequest(response.CodeBadRequest, "Send at least one field to change.")
	}
	var updated *AdminCategory
	err = m.deps.Tx.WithTx(r.Context(), func(ctx context.Context) error {
		p, err := authz.MustPrincipal(ctx)
		if err != nil {
			return err
		}
		cur, err := m.category(ctx, id, true)
		if err != nil {
			return err
		}
		if cur == nil {
			return response.NotFound()
		}
		next, changed, err := in.apply(*cur)
		if err != nil {
			return err
		}
		if next.ParentID != nil && (cur.ParentID == nil || *cur.ParentID != *next.ParentID) {
			if err := m.moveCheck(ctx, id, *next.ParentID); err != nil {
				return err
			}
		}
		_, err = m.db(ctx).Exec(ctx, `
			UPDATE legal_categories SET name = $2, slug = $3, description = $4, parent_id = $5, sort_order = $6
			 WHERE id = $1`, id, next.Name, next.Slug, next.Description, next.ParentID, next.SortOrder)
		if database.IsSQLState(err, database.SQLStateUniqueViolation) {
			return errSlugTaken()
		}
		if err != nil {
			return err
		}
		if updated, err = m.category(ctx, id, false); err != nil {
			return err
		}
		return m.audit.Record(ctx, auditlog.Entry{Action: "catalog.category.updated", ActorID: auditlog.ID(p.UserID),
			ActorRoles: p.RoleNames(), ResourceType: "legal_category", ResourceID: auditlog.ID(id),
			Changes: map[string]any{"fields": changed}})
	})
	if err != nil {
		return err
	}
	response.OK(w, updated, "Category updated.")
	return nil
}

// moveCheck validates moving a category under a new parent.
func (m *Module) moveCheck(ctx context.Context, id, parentID uuid.UUID) error {
	if err := m.checkParent(ctx, parentID, &id); err != nil {
		return err
	}
	var hasChildren bool
	if err := m.db(ctx).QueryRow(ctx, `SELECT EXISTS (SELECT 1 FROM legal_categories WHERE parent_id = $1 AND deleted_at IS NULL)`, id).Scan(&hasChildren); err != nil {
		return err
	}
	if hasChildren {
		return fieldErr("parent_id", "depth", "a category with subcategories cannot become a subcategory")
	}
	return nil
}

type statusRequest struct {
	Reason string `json:"reason" validate:"required,min=5,max=500"`
}

// StatusChange is the response of activate and deactivate.
type StatusChange struct {
	Category              *AdminCategory `json:"category"`
	SubcategoriesAffected int            `json:"subcategories_affected"`
	Changed               bool           `json:"changed"`
}

func (m *Module) adminDeactivate(w http.ResponseWriter, r *http.Request) error {
	return m.setActive(w, r, false)
}

func (m *Module) adminActivate(w http.ResponseWriter, r *http.Request) error {
	return m.setActive(w, r, true)
}

// setActive activates or deactivates a category. Deactivating a parent also
// deactivates its subcategories; activating never activates them, and a
// subcategory cannot be activated under an inactive parent. Repeating the
// current state is a no-op.
func (m *Module) setActive(w http.ResponseWriter, r *http.Request, active bool) error {
	id, err := validator.PathUUID(r, "categoryID")
	if err != nil {
		return err
	}
	var in statusRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	out := StatusChange{}
	err = m.deps.Tx.WithTx(r.Context(), func(ctx context.Context) error {
		p, err := authz.MustPrincipal(ctx)
		if err != nil {
			return err
		}
		cur, err := m.category(ctx, id, true)
		if err != nil {
			return err
		}
		if cur == nil {
			return response.NotFound()
		}
		out.Category = cur
		if cur.IsActive == active {
			return nil
		}
		if active && cur.ParentID != nil {
			parent, err := m.category(ctx, *cur.ParentID, false)
			if err != nil {
				return err
			}
			if parent == nil || !parent.IsActive {
				return errParentInactive()
			}
		}
		if _, err := m.db(ctx).Exec(ctx, `UPDATE legal_categories SET is_active = $2 WHERE id = $1`, id, active); err != nil {
			return err
		}
		if !active {
			tag, err := m.db(ctx).Exec(ctx, `UPDATE legal_categories SET is_active = false WHERE parent_id = $1 AND is_active`, id)
			if err != nil {
				return err
			}
			out.SubcategoriesAffected = int(tag.RowsAffected())
		}
		out.Changed = true
		if out.Category, err = m.category(ctx, id, false); err != nil {
			return err
		}
		action := "catalog.category.deactivated"
		if active {
			action = "catalog.category.activated"
		}
		return m.audit.Record(ctx, auditlog.Entry{Action: action, ActorID: auditlog.ID(p.UserID), ActorRoles: p.RoleNames(),
			ResourceType: "legal_category", ResourceID: auditlog.ID(id), Reason: strings.TrimSpace(in.Reason),
			Changes: map[string]any{"subcategories_deactivated": out.SubcategoriesAffected}})
	})
	if err != nil {
		return err
	}
	msg := "Category deactivated. It is hidden from clients and lawyers."
	switch {
	case !out.Changed:
		msg = "No change: the category is already in that state."
	case active:
		msg = "Category activated."
	}
	response.OK(w, out, msg)
	return nil
}
