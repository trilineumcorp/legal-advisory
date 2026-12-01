// Package categories is the categories module: the legal category catalogue.
//
// Owned tables: legal_categories.
//
// Public endpoints: GET /categories (active two-level tree).
// Admin endpoints (catalog.manage): create, update, deactivate and activate
// categories under /admin/categories; staff can list them.
//
// A category is "active" for clients and lawyers only when it and its parent
// (if any) are active and not deleted. Deactivating a parent also
// deactivates its subcategories.
package categories

import (
	"context"
	"errors"
	"net/http"
	"strings"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/internal/module"
	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/database"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// Name is the module's stable identifier.
const Name = "categories"

// effectiveActive is the single definition of an available category (alias c).
const effectiveActive = `c.is_active AND c.deleted_at IS NULL AND (c.parent_id IS NULL OR EXISTS (
	SELECT 1 FROM legal_categories p WHERE p.id = c.parent_id AND p.is_active AND p.deleted_at IS NULL))`

// Module is the categories module.
type Module struct {
	deps  module.Deps
	v     *validator.Validator
	audit auditlog.Recorder
}

// New constructs the module.
func New(deps module.Deps) *Module {
	rec := deps.Audit
	if rec == nil {
		rec = auditlog.Discard{}
	}
	return &Module{deps: deps, v: deps.Validator, audit: rec}
}

// Name implements module.Module.
func (m *Module) Name() string { return Name }

// RegisterRoutes implements module.Module.
func (m *Module) RegisterRoutes(r chi.Router) {
	w := response.Wrap
	r.Get("/categories", w(m.list))
	if m.deps.Authenticate == nil {
		return
	}
	r.Group(func(r chi.Router) {
		r.Use(m.deps.Authenticate, authz.RequireStaff())
		r.Get("/admin/categories", w(m.adminList))
		r.Get("/admin/categories/{categoryID}", w(m.adminGet))
		r.Group(func(r chi.Router) {
			r.Use(authz.RequirePermission(PermissionManage))
			r.Post("/admin/categories", w(m.adminCreate))
			r.Patch("/admin/categories/{categoryID}", w(m.adminUpdate))
			r.Post("/admin/categories/{categoryID}/deactivate", w(m.adminDeactivate))
			r.Post("/admin/categories/{categoryID}/activate", w(m.adminActivate))
		})
	})
}

// PermissionManage is required to change the catalogue.
const PermissionManage = "catalog.manage"

func (m *Module) db(ctx context.Context) database.DBTX { return m.deps.Tx.Conn(ctx) }

// Category is a node of the public category tree.
type Category struct {
	ID          uuid.UUID  `json:"id"`
	Slug        string     `json:"slug"`
	Name        string     `json:"name"`
	Description *string    `json:"description"`
	Children    []Category `json:"children,omitempty"`
}

func (m *Module) list(w http.ResponseWriter, r *http.Request) error {
	rows, err := m.db(r.Context()).Query(r.Context(), `
		SELECT id, parent_id, slug::text, name, description FROM legal_categories
		 WHERE is_active AND deleted_at IS NULL
		 ORDER BY parent_id NULLS FIRST, sort_order, name`)
	if err != nil {
		return err
	}
	type row struct {
		Category
		Parent *uuid.UUID
	}
	all, err := pgx.CollectRows(rows, func(rw pgx.CollectableRow) (row, error) {
		var x row
		err := rw.Scan(&x.ID, &x.Parent, &x.Slug, &x.Name, &x.Description)
		return x, err
	})
	if err != nil {
		return err
	}
	index := map[uuid.UUID]int{}
	tree := []Category{}
	for _, c := range all {
		if c.Parent == nil {
			index[c.ID] = len(tree)
			tree = append(tree, c.Category)
		}
	}
	for _, c := range all {
		if c.Parent != nil {
			if i, ok := index[*c.Parent]; ok { // children of inactive parents are hidden
				tree[i].Children = append(tree[i].Children, c.Category)
			}
		}
	}
	w.Header().Set("Cache-Control", "public, max-age=300")
	response.OK(w, map[string]any{"items": tree}, "")
	return nil
}

// ---------------------------------------------------------------------------
// API for other modules
// ---------------------------------------------------------------------------

// ActiveIDs returns which of ids are active categories. Used by other modules
// to validate references without reading this module's table.
func (m *Module) ActiveIDs(ctx context.Context, ids []uuid.UUID) (map[uuid.UUID]bool, error) {
	out := make(map[uuid.UUID]bool, len(ids))
	if len(ids) == 0 {
		return out, nil
	}
	rows, err := m.db(ctx).Query(ctx, `SELECT c.id FROM legal_categories c WHERE c.id = ANY($1) AND `+effectiveActive, ids)
	if err != nil {
		return nil, err
	}
	found, err := pgx.CollectRows(rows, pgx.RowTo[uuid.UUID])
	for _, id := range found {
		out[id] = true
	}
	return out, err
}

// ActiveSubtree returns id and its active subcategories, or nothing when id
// is not an active category. Used to list services of a category.
func (m *Module) ActiveSubtree(ctx context.Context, id uuid.UUID) ([]uuid.UUID, error) {
	rows, err := m.db(ctx).Query(ctx, `
		SELECT c.id FROM legal_categories c
		 WHERE (c.id = $1 OR c.parent_id = $1) AND `+effectiveActive, id)
	if err != nil {
		return nil, err
	}
	return pgx.CollectRows(rows, pgx.RowTo[uuid.UUID])
}

// AllActiveIDs returns every active category.
func (m *Module) AllActiveIDs(ctx context.Context) ([]uuid.UUID, error) {
	rows, err := m.db(ctx).Query(ctx, `SELECT c.id FROM legal_categories c WHERE `+effectiveActive)
	if err != nil {
		return nil, err
	}
	return pgx.CollectRows(rows, pgx.RowTo[uuid.UUID])
}

// Exists reports whether a (possibly inactive) non-deleted category exists.
func (m *Module) Exists(ctx context.Context, id uuid.UUID) (bool, error) {
	var ok bool
	err := m.db(ctx).QueryRow(ctx, `SELECT EXISTS (SELECT 1 FROM legal_categories WHERE id = $1 AND deleted_at IS NULL)`, id).Scan(&ok)
	return ok, err
}

// Ref is a category reference for display by other modules.
type Ref struct {
	ID   uuid.UUID `json:"id"`
	Slug string    `json:"slug"`
	Name string    `json:"name"`
}

// Refs returns display references for ids (inactive categories included, so
// historical data still renders).
func (m *Module) Refs(ctx context.Context, ids []uuid.UUID) (map[uuid.UUID]Ref, error) {
	out := make(map[uuid.UUID]Ref, len(ids))
	if len(ids) == 0 {
		return out, nil
	}
	rows, err := m.db(ctx).Query(ctx, `SELECT id, slug::text, name FROM legal_categories WHERE id = ANY($1)`, ids)
	if err != nil {
		return nil, err
	}
	refs, err := pgx.CollectRows(rows, func(r pgx.CollectableRow) (Ref, error) {
		var x Ref
		err := r.Scan(&x.ID, &x.Slug, &x.Name)
		return x, err
	})
	for _, r := range refs {
		out[r.ID] = r
	}
	return out, err
}

// IDBySlug resolves an active category slug (for public filters).
func (m *Module) IDBySlug(ctx context.Context, slug string) (*uuid.UUID, error) {
	var id uuid.UUID
	err := m.db(ctx).QueryRow(ctx,
		`SELECT c.id FROM legal_categories c WHERE c.slug = $1 AND `+effectiveActive, slug).Scan(&id)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, nil
	}
	return &id, err
}

// ---------------------------------------------------------------------------
// Errors
// ---------------------------------------------------------------------------

// Error codes owned by the categories module.
const (
	CodeSlugTaken      = "SLUG_ALREADY_EXISTS"
	CodeParentInactive = "PARENT_CATEGORY_INACTIVE"
)

// Codes lists the module's error codes.
var Codes = []string{CodeSlugTaken, CodeParentInactive}

func errSlugTaken() *response.Error {
	return response.Conflict(CodeSlugTaken, "Another category already uses this slug.")
}

func errParentInactive() *response.Error {
	return response.Conflict(CodeParentInactive, "The parent category is inactive. Activate it first.")
}

func fieldErr(field, code, msg string) *response.Error {
	return response.Validation([]response.FieldError{{Field: field, Code: code, Message: msg}})
}

var _ module.Module = (*Module)(nil)

// SearchIDs returns active categories whose name contains text
// (case-insensitive), with their active subcategories. Used by lawyer search
// so "divorce" also finds lawyers practising in the Divorce category.
func (m *Module) SearchIDs(ctx context.Context, text string) ([]uuid.UUID, error) {
	pattern := "%" + likeEscaper.Replace(text) + "%"
	rows, err := m.db(ctx).Query(ctx, `
		SELECT c.id FROM legal_categories c
		 WHERE `+effectiveActive+`
		   AND (c.name ILIKE $1 OR EXISTS (
		        SELECT 1 FROM legal_categories p WHERE p.id = c.parent_id AND p.name ILIKE $1))`, pattern)
	if err != nil {
		return nil, err
	}
	return pgx.CollectRows(rows, pgx.RowTo[uuid.UUID])
}

// likeEscaper escapes LIKE wildcards in user input (default escape is '\').
var likeEscaper = strings.NewReplacer(`\`, `\`, `%`, `\%`, `_`, `\_`)
