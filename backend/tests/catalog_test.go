//go:build integration

package tests

import (
	"context"
	"net/http"
	"strings"
	"testing"

	"github.com/google/uuid"
)

// ---------------------------------------------------------------------------
// helpers
// ---------------------------------------------------------------------------

type adminCategory struct {
	ID       uuid.UUID  `json:"id"`
	ParentID *uuid.UUID `json:"parent_id"`
	Slug     string     `json:"slug"`
	Name     string     `json:"name"`
	IsActive bool       `json:"is_active"`
}

type adminTemplate struct {
	ID                   uuid.UUID `json:"id"`
	CategoryID           uuid.UUID `json:"category_id"`
	Slug                 string    `json:"slug"`
	AllowedModes         []string  `json:"allowed_modes"`
	AllowedDurations     []int     `json:"allowed_durations"`
	IsActive             bool      `json:"is_active"`
	ActiveLawyerServices int       `json:"active_lawyer_services"`
}

type priceBreakdown struct {
	ConsultationFee   int64  `json:"consultation_fee"`
	PlatformFee       int64  `json:"platform_fee"`
	Tax               int64  `json:"tax"`
	Total             int64  `json:"total"`
	Currency          string `json:"currency"`
	CommissionRateBPS int    `json:"commission_rate_bps"`
	Commission        int64  `json:"commission"`
	LawyerEarnings    int64  `json:"lawyer_earnings"`
}

type lawyerServiceDoc struct {
	ID              uuid.UUID       `json:"id"`
	Mode            string          `json:"mode"`
	DurationMinutes int             `json:"duration_minutes"`
	Title           string          `json:"title"`
	Description     *string         `json:"description"`
	IsActive        bool            `json:"is_active"`
	Pricing         *priceBreakdown `json:"pricing"`
}

func (e *authEnv) createCategory(admin string, body map[string]any) adminCategory {
	e.t.Helper()
	r := e.call(http.MethodPost, "/api/v1/admin/categories", admin, body)
	expectStatus(e.t, r, http.StatusCreated, "")
	var c adminCategory
	r.decode(e.t, &c)
	return c
}

func (e *authEnv) createTemplate(admin string, body map[string]any) adminTemplate {
	e.t.Helper()
	r := e.call(http.MethodPost, "/api/v1/admin/services", admin, body)
	expectStatus(e.t, r, http.StatusCreated, "")
	var s adminTemplate
	r.decode(e.t, &s)
	return s
}

// lawyerWithModes registers a lawyer (DRAFT, so every section is editable)
// with the given consultation types enabled.
func (e *authEnv) lawyerWithModes(modes ...string) string {
	e.t.Helper()
	tk := e.register("lawyer", newPhone(), newEmail()).AccessToken
	expectStatus(e.t, e.call(http.MethodPut, "/api/v1/lawyer/profile/consultation-types", tk, map[string]any{"modes": modes}), http.StatusOK, "")
	return tk
}

func templateBody(categoryID uuid.UUID, name string) map[string]any {
	return map[string]any{
		"category_id": categoryID, "name": name, "description": "Created by an integration test.",
		"allowed_modes": []string{"CHAT", "VIDEO"}, "allowed_durations": []int{60, 30},
		"min_price_amount": 50000, "max_price_amount": 200000, "sort_order": 5,
	}
}

func listed(r apiResponse, id uuid.UUID) bool { return strings.Contains(r.Raw, id.String()) }

// setPricing changes a pricing setting for one test and restores it afterwards.
func setPricing(t *testing.T, key, value string) {
	t.Helper()
	db := requireDB(t)
	var old string
	if err := db.QueryRow(context.Background(), `SELECT value::text FROM platform_settings WHERE key = $1`, key).Scan(&old); err != nil {
		t.Fatal(err)
	}
	mustExec(t, db, `UPDATE platform_settings SET value = $2::jsonb WHERE key = $1`, key, value)
	t.Cleanup(func() { mustExec(t, db, `UPDATE platform_settings SET value = $2::jsonb WHERE key = $1`, key, old) })
}

// ---------------------------------------------------------------------------
// Public catalogue
// ---------------------------------------------------------------------------

func TestPublicCatalogue(t *testing.T) {
	e := newAuthEnv(t, nil)

	r := e.call(http.MethodGet, "/api/v1/categories", "", nil)
	expectStatus(t, r, http.StatusOK, "")
	for _, name := range []string{"Family Law", "Criminal Law", "Property Law", "Corporate Law", "Civil Law", "Consumer Law",
		"Cyber Law", "Tax Law", "Employment Law", "Documentation", "Immigration", "Other"} {
		if !strings.Contains(r.Raw, `"name":"`+name+`"`) {
			t.Errorf("category %q missing from GET /categories", name)
		}
	}

	r = e.call(http.MethodGet, "/api/v1/services", "", nil)
	expectStatus(t, r, http.StatusOK, "")
	for _, slug := range []string{"family-law-consultation", "immigration-consultation", "document-drafting-consultation", "general-legal-consultation"} {
		if !strings.Contains(r.Raw, `"slug":"`+slug+`"`) {
			t.Errorf("service %s missing", slug)
		}
	}
	if strings.Contains(r.Raw, "is_active") || strings.Contains(r.Raw, "active_lawyer_services") {
		t.Fatal("public services expose admin fields")
	}

	// A top-level category includes its subcategories' services.
	r = e.call(http.MethodGet, "/api/v1/services?category=family-law", "", nil)
	expectStatus(t, r, http.StatusOK, "")
	if !strings.Contains(r.Raw, "divorce-consultation") || !strings.Contains(r.Raw, "family-law-consultation") || strings.Contains(r.Raw, "bail-consultation") {
		t.Fatalf("family-law services = %s", r.Raw)
	}
	var svc struct {
		Items []struct {
			ID uuid.UUID `json:"id"`
		} `json:"items"`
	}
	r.decode(t, &svc)
	expectStatus(t, e.call(http.MethodGet, "/api/v1/services/"+svc.Items[0].ID.String(), "", nil), http.StatusOK, "")
	expectStatus(t, e.call(http.MethodGet, "/api/v1/services/"+uuid.NewString(), "", nil), http.StatusNotFound, "NOT_FOUND")

	r = e.call(http.MethodGet, "/api/v1/services?category=no-such-category", "", nil)
	expectStatus(t, r, http.StatusOK, "")
	if !strings.Contains(r.Raw, `"items":[]`) {
		t.Fatalf("unknown category returned services: %s", r.Raw)
	}
	expectStatus(t, e.call(http.MethodGet, "/api/v1/services?category_id=nope", "", nil), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	expectStatus(t, e.call(http.MethodGet, "/api/v1/services?category=family-law&category_id="+uuid.NewString(), "", nil),
		http.StatusUnprocessableEntity, "VALIDATION_FAILED")
}

// ---------------------------------------------------------------------------
// Admin: categories
// ---------------------------------------------------------------------------

func TestAdminCategoryLifecycle(t *testing.T) {
	e := newAuthEnv(t, nil)
	admin, _ := e.staffToken("ADMIN")
	code := strings.ToLower(randomCode(6))

	parent := e.createCategory(admin, map[string]any{"name": "Maritime  Law " + code, "description": "Shipping and admiralty.", "sort_order": 15})
	if parent.Slug != "maritime-law-"+code || parent.Name != "Maritime Law "+code || !parent.IsActive || parent.ParentID != nil {
		t.Fatalf("created = %+v", parent)
	}
	if n := auditCount(t, "catalog.category.created", parent.ID); n != 1 {
		t.Fatalf("create audit rows = %d", n)
	}
	r := e.call(http.MethodPost, "/api/v1/admin/categories", admin, map[string]any{"name": "Something else", "slug": parent.Slug})
	expectStatus(t, r, http.StatusConflict, "SLUG_ALREADY_EXISTS")
	for _, bad := range []map[string]any{
		{"name": ""}, {"name": "x", "slug": "Bad Slug"}, {"name": "हिंदी"}, {"name": "x", "parent_id": uuid.NewString()},
		{"name": "x", "is_active": false}, {"name": "x", "sort_order": -1},
	} {
		if r := e.call(http.MethodPost, "/api/v1/admin/categories", admin, bad); r.Status != http.StatusUnprocessableEntity {
			t.Fatalf("create %v = %d: %s", bad, r.Status, r.Raw)
		}
	}

	child := e.createCategory(admin, map[string]any{"name": "Ship Arrest " + code, "parent_id": parent.ID})
	if child.ParentID == nil || *child.ParentID != parent.ID {
		t.Fatalf("child = %+v", child)
	}
	// Two levels at most.
	r = e.call(http.MethodPost, "/api/v1/admin/categories", admin, map[string]any{"name": "Too deep " + code, "parent_id": child.ID})
	expectStatus(t, r, http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	r = e.call(http.MethodPatch, "/api/v1/admin/categories/"+parent.ID.String(), admin, map[string]any{"parent_id": child.ID})
	expectStatus(t, r, http.StatusUnprocessableEntity, "VALIDATION_FAILED")

	// The public tree shows the new branch.
	r = e.call(http.MethodGet, "/api/v1/categories", "", nil)
	if !listed(r, parent.ID) || !listed(r, child.ID) {
		t.Fatal("new categories missing from the public tree")
	}

	// Partial update: rename, clear the description, move the child to the top level.
	r = e.call(http.MethodPatch, "/api/v1/admin/categories/"+parent.ID.String(), admin, map[string]any{"name": "Admiralty Law " + code, "description": nil})
	expectStatus(t, r, http.StatusOK, "")
	if !strings.Contains(r.Raw, `"description":null`) || !strings.Contains(r.Raw, "Admiralty Law") || !strings.Contains(r.Raw, `"slug":"maritime-law-`) {
		t.Fatalf("patched = %s", r.Raw)
	}
	expectStatus(t, e.call(http.MethodPatch, "/api/v1/admin/categories/"+parent.ID.String(), admin, map[string]any{}), http.StatusBadRequest, "BAD_REQUEST")
	expectStatus(t, e.call(http.MethodPatch, "/api/v1/admin/categories/"+uuid.NewString(), admin, map[string]any{"name": "Ghost"}), http.StatusNotFound, "NOT_FOUND")
	if n := auditCount(t, "catalog.category.updated", parent.ID); n != 1 {
		t.Fatalf("update audit rows = %d", n)
	}

	// Deactivation needs a reason, cascades to subcategories and hides them.
	path := "/api/v1/admin/categories/" + parent.ID.String()
	expectStatus(t, e.call(http.MethodPost, path+"/deactivate", admin, map[string]any{}), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	r = e.call(http.MethodPost, path+"/deactivate", admin, map[string]any{"reason": "Merged into Civil Law."})
	expectStatus(t, r, http.StatusOK, "")
	if !strings.Contains(r.Raw, `"subcategories_affected":1`) || !strings.Contains(r.Raw, `"changed":true`) {
		t.Fatalf("deactivate = %s", r.Raw)
	}
	r = e.call(http.MethodPost, path+"/deactivate", admin, map[string]any{"reason": "Merged into Civil Law."})
	if !strings.Contains(r.Raw, `"changed":false`) {
		t.Fatalf("second deactivate should be a no-op: %s", r.Raw)
	}
	if n := auditCount(t, "catalog.category.deactivated", parent.ID); n != 1 {
		t.Fatalf("deactivate audit rows = %d", n)
	}
	r = e.call(http.MethodGet, "/api/v1/categories", "", nil)
	if listed(r, parent.ID) || listed(r, child.ID) {
		t.Fatal("inactive categories are still public")
	}
	r = e.call(http.MethodGet, "/api/v1/admin/categories?status=inactive", admin, nil)
	if !listed(r, parent.ID) || !listed(r, child.ID) {
		t.Fatal("inactive categories missing from the admin list")
	}

	// A subcategory cannot be activated under an inactive parent.
	r = e.call(http.MethodPost, "/api/v1/admin/categories/"+child.ID.String()+"/activate", admin, map[string]any{"reason": "Bring it back."})
	expectStatus(t, r, http.StatusConflict, "PARENT_CATEGORY_INACTIVE")
	expectStatus(t, e.call(http.MethodPost, path+"/activate", admin, map[string]any{"reason": "Demand returned."}), http.StatusOK, "")
	if n := auditCount(t, "catalog.category.activated", parent.ID); n != 1 {
		t.Fatalf("activate audit rows = %d", n)
	}
	r = e.call(http.MethodGet, "/api/v1/categories", "", nil)
	if !listed(r, parent.ID) || listed(r, child.ID) {
		t.Fatal("activating a parent must not activate its subcategories")
	}

	// Moving the subcategory to the top level.
	r = e.call(http.MethodPatch, "/api/v1/admin/categories/"+child.ID.String(), admin, map[string]any{"parent_id": nil})
	expectStatus(t, r, http.StatusOK, "")
	if !strings.Contains(r.Raw, `"parent_id":null`) {
		t.Fatalf("move = %s", r.Raw)
	}
}

// ---------------------------------------------------------------------------
// Admin: services, and how changes affect lawyers' services
// ---------------------------------------------------------------------------

func TestAdminServiceLifecycle(t *testing.T) {
	e := newAuthEnv(t, nil)
	admin, _ := e.staffToken("ADMIN")
	code := strings.ToLower(randomCode(6))
	cat := e.createCategory(admin, map[string]any{"name": "Aviation Law " + code})

	// Validation.
	for field, value := range map[string]any{
		"min_price_amount": 300000, "max_price_amount": 1_000_000_000, "allowed_durations": []int{25},
		"allowed_modes": []string{"FAX"}, "category_id": uuid.NewString(),
	} {
		b := templateBody(cat.ID, "Invalid "+code)
		b[field] = value
		if r := e.call(http.MethodPost, "/api/v1/admin/services", admin, b); r.Status != http.StatusUnprocessableEntity {
			t.Fatalf("create with %s=%v = %d: %s", field, value, r.Status, r.Raw)
		}
	}

	tmpl := e.createTemplate(admin, templateBody(cat.ID, "Drone Permit Consultation "+code))
	if tmpl.Slug != "drone-permit-consultation-"+code || strings.Join(tmpl.AllowedModes, ",") != "VIDEO,CHAT" || tmpl.AllowedDurations[0] != 30 {
		t.Fatalf("created = %+v (modes and durations are stored in canonical order)", tmpl)
	}
	if n := auditCount(t, "catalog.service.created", tmpl.ID); n != 1 {
		t.Fatalf("create audit rows = %d", n)
	}
	expectStatus(t, e.call(http.MethodPost, "/api/v1/admin/services", admin, templateBody(cat.ID, "Drone Permit Consultation "+code)),
		http.StatusConflict, "SLUG_ALREADY_EXISTS")
	if r := e.call(http.MethodGet, "/api/v1/services?category_id="+cat.ID.String(), "", nil); !listed(r, tmpl.ID) {
		t.Fatalf("new service not public: %s", r.Raw)
	}

	// A lawyer offers it; the price breakdown comes from the server.
	lawyer := e.lawyerWithModes("VIDEO", "CHAT")
	r := e.call(http.MethodPost, "/api/v1/lawyer/services", lawyer, map[string]any{
		"legal_service_id": tmpl.ID, "mode": "VIDEO", "duration_minutes": 60, "price_amount": 100000})
	expectStatus(t, r, http.StatusCreated, "")
	var ls lawyerServiceDoc
	r.decode(t, &ls)
	if ls.Pricing == nil || ls.Pricing.Total != 100000 || ls.Pricing.Commission != 15000 || ls.Pricing.LawyerEarnings != 85000 {
		t.Fatalf("pricing = %+v", ls.Pricing)
	}

	// Template changes that would strand active lawyer services are refused.
	tp := "/api/v1/admin/services/" + tmpl.ID.String()
	for _, patch := range []map[string]any{
		{"max_price_amount": 90000}, {"min_price_amount": 150000}, {"allowed_modes": []string{"CHAT"}}, {"allowed_durations": []int{30}},
	} {
		r = e.call(http.MethodPatch, tp, admin, patch)
		expectStatus(t, r, http.StatusConflict, "SERVICE_TEMPLATE_IN_USE")
		if r.Error.Details["lawyer_services"] != float64(1) {
			t.Fatalf("details = %v", r.Error.Details)
		}
	}
	r = e.call(http.MethodPatch, tp, admin, map[string]any{"max_price_amount": 300000, "allowed_durations": []int{30, 60, 90}, "description": nil})
	expectStatus(t, r, http.StatusOK, "")
	if !strings.Contains(r.Raw, `"active_lawyer_services":1`) || !strings.Contains(r.Raw, `"description":null`) {
		t.Fatalf("patched = %s", r.Raw)
	}
	for _, bad := range []map[string]any{{"allowed_modes": []string{}}, {"allowed_modes": nil}, {"min_price_amount": 400000}, {"slug": "Not A Slug"}} {
		if r := e.call(http.MethodPatch, tp, admin, bad); r.Status != http.StatusUnprocessableEntity {
			t.Fatalf("patch %v = %d: %s", bad, r.Status, r.Raw)
		}
	}

	// Deactivating stops new services; existing ones continue unless retired.
	r = e.call(http.MethodPost, tp+"/deactivate", admin, map[string]any{"reason": "Regulation changed."})
	expectStatus(t, r, http.StatusOK, "")
	if !strings.Contains(r.Raw, `"active_lawyer_services_left":1`) {
		t.Fatalf("deactivate = %s", r.Raw)
	}
	if r := e.call(http.MethodGet, "/api/v1/services?category_id="+cat.ID.String(), "", nil); listed(r, tmpl.ID) {
		t.Fatal("inactive service is still public")
	}
	expectStatus(t, e.call(http.MethodGet, "/api/v1/services/"+tmpl.ID.String(), "", nil), http.StatusNotFound, "NOT_FOUND")
	other := e.lawyerWithModes("CHAT")
	expectStatus(t, e.call(http.MethodPost, "/api/v1/lawyer/services", other, map[string]any{
		"legal_service_id": tmpl.ID, "mode": "CHAT", "duration_minutes": 30, "price_amount": 100000}), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	// The existing service can still be renamed, but not repriced.
	sp := "/api/v1/lawyer/services/" + ls.ID.String()
	expectStatus(t, e.call(http.MethodPatch, sp, lawyer, map[string]any{"title": "Drone permits explained"}), http.StatusOK, "")
	expectStatus(t, e.call(http.MethodPatch, sp, lawyer, map[string]any{"price_amount": 120000}), http.StatusConflict, "SERVICE_TEMPLATE_RETIRED")

	r = e.call(http.MethodPost, tp+"/deactivate", admin, map[string]any{"reason": "Retire everything.", "retire_lawyer_services": true})
	expectStatus(t, r, http.StatusOK, "")
	if !strings.Contains(r.Raw, `"lawyer_services_retired":1`) || !strings.Contains(r.Raw, `"lawyers_affected":1`) {
		t.Fatalf("retire = %s", r.Raw)
	}
	r = e.call(http.MethodGet, sp, lawyer, nil)
	expectStatus(t, r, http.StatusOK, "")
	r.decode(t, &ls)
	if ls.IsActive {
		t.Fatal("lawyer service was not retired")
	}
	if n := auditCount(t, "catalog.service.deactivated", tmpl.ID); n != 2 {
		t.Fatalf("deactivate audit rows = %d", n)
	}
	// Reactivating a lawyer service on a retired template is refused.
	expectStatus(t, e.call(http.MethodPatch, sp, lawyer, map[string]any{"is_active": true}), http.StatusConflict, "SERVICE_TEMPLATE_RETIRED")

	// Activation requires an active category.
	expectStatus(t, e.call(http.MethodPost, "/api/v1/admin/categories/"+cat.ID.String()+"/deactivate", admin, map[string]any{"reason": "Pause aviation."}), http.StatusOK, "")
	expectStatus(t, e.call(http.MethodPost, tp+"/activate", admin, map[string]any{"reason": "Bring it back."}), http.StatusConflict, "CATEGORY_INACTIVE")
	expectStatus(t, e.call(http.MethodPost, "/api/v1/admin/categories/"+cat.ID.String()+"/activate", admin, map[string]any{"reason": "Resume aviation."}), http.StatusOK, "")
	expectStatus(t, e.call(http.MethodPost, tp+"/activate", admin, map[string]any{"reason": "Bring it back."}), http.StatusOK, "")
	if n := auditCount(t, "catalog.service.activated", tmpl.ID); n != 1 {
		t.Fatalf("activate audit rows = %d", n)
	}
	expectStatus(t, e.call(http.MethodPatch, sp, lawyer, map[string]any{"is_active": true}), http.StatusOK, "")

	// A service in an inactive category is hidden and cannot be added.
	expectStatus(t, e.call(http.MethodPost, "/api/v1/admin/categories/"+cat.ID.String()+"/deactivate", admin, map[string]any{"reason": "Pause again."}), http.StatusOK, "")
	if r := e.call(http.MethodGet, "/api/v1/services", "", nil); listed(r, tmpl.ID) {
		t.Fatal("service of an inactive category is public")
	}
	expectStatus(t, e.call(http.MethodPost, "/api/v1/lawyer/services", other, map[string]any{
		"legal_service_id": tmpl.ID, "mode": "CHAT", "duration_minutes": 30, "price_amount": 100000}), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	r = e.call(http.MethodGet, "/api/v1/admin/services?category_id="+cat.ID.String(), admin, nil)
	if !listed(r, tmpl.ID) {
		t.Fatal("admin list should still show the service")
	}
}

// ---------------------------------------------------------------------------
// Authorization
// ---------------------------------------------------------------------------

func TestCatalogueAdminAuthorization(t *testing.T) {
	e := newAuthEnv(t, nil)
	client := e.register("client", newPhone(), "").AccessToken
	lawyer := e.register("lawyer", newPhone(), newEmail()).AccessToken
	support, _ := e.staffToken("SUPPORT")
	admin, _ := e.staffToken("ADMIN")
	id := uuid.NewString()

	reads := []string{"/api/v1/admin/categories", "/api/v1/admin/categories/" + id, "/api/v1/admin/services", "/api/v1/admin/services/" + id}
	for _, p := range reads {
		expectStatus(t, e.call(http.MethodGet, p, "", nil), http.StatusUnauthorized, "UNAUTHENTICATED")
		expectStatus(t, e.call(http.MethodGet, p, client, nil), http.StatusForbidden, "FORBIDDEN")
		expectStatus(t, e.call(http.MethodGet, p, lawyer, nil), http.StatusForbidden, "FORBIDDEN")
	}
	expectStatus(t, e.call(http.MethodGet, "/api/v1/admin/categories", support, nil), http.StatusOK, "")
	expectStatus(t, e.call(http.MethodGet, "/api/v1/admin/services", support, nil), http.StatusOK, "")

	writes := []struct{ method, path string }{
		{http.MethodPost, "/api/v1/admin/categories"},
		{http.MethodPatch, "/api/v1/admin/categories/" + id},
		{http.MethodPost, "/api/v1/admin/categories/" + id + "/deactivate"},
		{http.MethodPost, "/api/v1/admin/categories/" + id + "/activate"},
		{http.MethodPost, "/api/v1/admin/services"},
		{http.MethodPatch, "/api/v1/admin/services/" + id},
		{http.MethodPost, "/api/v1/admin/services/" + id + "/deactivate"},
		{http.MethodPost, "/api/v1/admin/services/" + id + "/activate"},
	}
	for _, w := range writes {
		for name, tok := range map[string]string{"client": client, "lawyer": lawyer, "support": support} {
			if r := e.call(w.method, w.path, tok, map[string]any{"name": "x", "reason": "testing access"}); r.Status != http.StatusForbidden {
				t.Fatalf("%s %s as %s = %d, want 403", w.method, w.path, name, r.Status)
			}
		}
	}
	expectStatus(t, e.call(http.MethodPatch, "/api/v1/admin/categories/"+id, admin, map[string]any{"name": "x"}), http.StatusNotFound, "NOT_FOUND")
	expectStatus(t, e.call(http.MethodPost, "/api/v1/admin/services/"+id+"/deactivate", admin, map[string]any{"reason": "testing access"}), http.StatusNotFound, "NOT_FOUND")
}

// ---------------------------------------------------------------------------
// Lawyer service configuration and server-side pricing
// ---------------------------------------------------------------------------

func TestLawyerServiceConfiguration(t *testing.T) {
	e := newAuthEnv(t, nil)
	_, templateID := e.catalogue() // family-law-consultation: all modes, 15–60 min, ₹299–₹25,000
	tk := e.lawyerWithModes("VIDEO", "CHAT")
	intruder := e.lawyerWithModes("VIDEO")

	// Clients of the API cannot send price components: only the fee is accepted.
	for _, field := range []string{"total", "platform_fee", "commission", "lawyer_earnings", "currency"} {
		body := map[string]any{"legal_service_id": templateID, "mode": "VIDEO", "duration_minutes": 30, "price_amount": 100000, field: 1}
		r := e.call(http.MethodPost, "/api/v1/lawyer/services", tk, body)
		expectStatus(t, r, http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	}

	// A draft (inactive) service may use a mode not enabled yet.
	r := e.call(http.MethodPost, "/api/v1/lawyer/services", tk, map[string]any{
		"legal_service_id": templateID, "title": "Family law first call", "description": "A short first call.",
		"mode": "AUDIO", "duration_minutes": 30, "price_amount": 99900, "is_active": false})
	expectStatus(t, r, http.StatusCreated, "")
	var s lawyerServiceDoc
	r.decode(t, &s)
	if s.IsActive || s.Mode != "AUDIO" || s.Pricing == nil || s.Pricing.Commission != 14985 || s.Pricing.LawyerEarnings != 84915 {
		t.Fatalf("draft = %+v pricing %+v", s, s.Pricing)
	}
	path := "/api/v1/lawyer/services/" + s.ID.String()
	// Activating it needs the mode to be enabled.
	r = e.call(http.MethodPatch, path, tk, map[string]any{"is_active": true})
	expectStatus(t, r, http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	// Change the consultation type, duration, description and status at once.
	r = e.call(http.MethodPatch, path, tk, map[string]any{"mode": "CHAT", "duration_minutes": 45, "description": nil, "is_active": true})
	expectStatus(t, r, http.StatusOK, "")
	r.decode(t, &s)
	if s.Mode != "CHAT" || s.DurationMinutes != 45 || s.Description != nil || !s.IsActive {
		t.Fatalf("updated = %+v", s)
	}
	for _, bad := range []map[string]any{
		{"mode": "IN_PERSON"},       // not enabled for the lawyer
		{"duration_minutes": 90},    // not allowed by the template
		{"price_amount": 100},       // below the template range
		{"price_amount": 9_999_999}, // above the template range
		{"mode": "TELEPATHY"},
	} {
		if r := e.call(http.MethodPatch, path, tk, bad); r.Status != http.StatusUnprocessableEntity {
			t.Fatalf("patch %v = %d: %s", bad, r.Status, r.Raw)
		}
	}

	// Another lawyer cannot see or change it.
	expectStatus(t, e.call(http.MethodGet, path, intruder, nil), http.StatusNotFound, "NOT_FOUND")
	expectStatus(t, e.call(http.MethodPatch, path, intruder, map[string]any{"is_active": false}), http.StatusNotFound, "NOT_FOUND")

	// Price preview: the app never applies commission or tax rules itself.
	r = e.call(http.MethodPost, "/api/v1/lawyer/pricing/preview", tk, map[string]any{"price_amount": 200000})
	expectStatus(t, r, http.StatusOK, "")
	var p priceBreakdown
	r.decode(t, &p)
	if p.Total != 200000 || p.PlatformFee != 0 || p.Commission != 30000 || p.LawyerEarnings != 170000 || p.Currency != "INR" {
		t.Fatalf("preview = %+v", p)
	}
	expectStatus(t, e.call(http.MethodPost, "/api/v1/lawyer/pricing/preview", tk, map[string]any{"price_amount": 100, "legal_service_id": templateID}),
		http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	expectStatus(t, e.call(http.MethodPost, "/api/v1/lawyer/pricing/preview", tk, map[string]any{"price_amount": 100000, "legal_service_id": uuid.NewString()}),
		http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	client := e.register("client", newPhone(), "").AccessToken
	expectStatus(t, e.call(http.MethodPost, "/api/v1/lawyer/pricing/preview", client, map[string]any{"price_amount": 100000}), http.StatusForbidden, "FORBIDDEN")

	// The policy comes from platform settings: a convenience fee adds GST on top.
	setPricing(t, "pricing.client_fee_rate_bps", "500")
	r = e.call(http.MethodPost, "/api/v1/lawyer/pricing/preview", tk, map[string]any{"price_amount": 99900})
	r.decode(t, &p)
	if p.PlatformFee != 4995 || p.Tax != 899 || p.Total != 99900+4995+899 || p.LawyerEarnings != 84915 {
		t.Fatalf("with convenience fee = %+v", p)
	}
	r = e.call(http.MethodGet, path, tk, nil)
	r.decode(t, &s)
	if s.Pricing.PlatformFee == 0 || s.Pricing.Total != s.Pricing.ConsultationFee+s.Pricing.PlatformFee+s.Pricing.Tax {
		t.Fatalf("service pricing ignores the policy: %+v", s.Pricing)
	}

	// An invalid policy fails closed rather than showing a wrong price.
	setPricing(t, "pricing.commission_rate_bps", "20000")
	expectStatus(t, e.call(http.MethodPost, "/api/v1/lawyer/pricing/preview", tk, map[string]any{"price_amount": 100000}), http.StatusInternalServerError, "INTERNAL_ERROR")
}
