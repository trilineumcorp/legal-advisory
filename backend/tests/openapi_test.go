package tests

import (
	"net/http"
	"slices"
	"strings"
	"testing"

	"github.com/go-chi/chi/v5"
	"gopkg.in/yaml.v3"

	"github.com/trilineum/legaladvisory/backend/api"
	"github.com/trilineum/legaladvisory/backend/internal/app"
	"github.com/trilineum/legaladvisory/backend/internal/auth"
	"github.com/trilineum/legaladvisory/backend/internal/availability"
	"github.com/trilineum/legaladvisory/backend/internal/bookings"
	"github.com/trilineum/legaladvisory/backend/internal/categories"
	"github.com/trilineum/legaladvisory/backend/internal/chat"
	"github.com/trilineum/legaladvisory/backend/internal/consultations"
	"github.com/trilineum/legaladvisory/backend/internal/documents"
	"github.com/trilineum/legaladvisory/backend/internal/lawyers"
	"github.com/trilineum/legaladvisory/backend/internal/module"
	"github.com/trilineum/legaladvisory/backend/internal/payments"
	"github.com/trilineum/legaladvisory/backend/internal/payouts"
	"github.com/trilineum/legaladvisory/backend/internal/reviews"
	"github.com/trilineum/legaladvisory/backend/internal/server"
	"github.com/trilineum/legaladvisory/backend/internal/services"
	"github.com/trilineum/legaladvisory/backend/internal/support"
	"github.com/trilineum/legaladvisory/backend/internal/users"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
)

type openAPIDoc struct {
	OpenAPI string                               `yaml:"openapi"`
	Paths   map[string]map[string]map[string]any `yaml:"paths"`
	Comps   struct {
		Schemas map[string]struct {
			Enum []string `yaml:"enum"`
		} `yaml:"schemas"`
	} `yaml:"components"`
}

func loadSpec(t *testing.T) openAPIDoc {
	t.Helper()
	var doc openAPIDoc
	if err := yaml.Unmarshal(api.OpenAPI, &doc); err != nil {
		t.Fatalf("openapi.yaml is not valid YAML: %v", err)
	}
	if !strings.HasPrefix(doc.OpenAPI, "3.1") {
		t.Fatalf("openapi version = %q", doc.OpenAPI)
	}
	return doc
}

// Every route the real application registers must be documented, and every
// documented operation must exist. Test-only probe routes are excluded.
func TestOpenAPIMatchesRouter(t *testing.T) {
	doc := loadSpec(t)
	router := server.NewRouter(server.Options{MaxBodyBytes: 1024, APIDocs: true, Modules: app.Modules(module.Deps{}, auth.Options{})})

	registered := map[string]bool{}
	err := chi.Walk(router.(chi.Routes), func(method, route string, _ http.Handler, _ ...func(http.Handler) http.Handler) error {
		route = strings.TrimSuffix(route, "/")
		if route == "" {
			route = "/"
		}
		registered[strings.ToLower(method)+" "+route] = true
		return nil
	})
	if err != nil {
		t.Fatal(err)
	}

	documented := map[string]bool{}
	for path, ops := range doc.Paths {
		for method, op := range ops {
			if !slices.Contains([]string{"get", "post", "put", "patch", "delete"}, method) {
				continue
			}
			documented[method+" "+path] = true
			if id, _ := op["operationId"].(string); id == "" {
				t.Errorf("%s %s has no operationId", method, path)
			}
			if _, ok := op["responses"]; !ok {
				t.Errorf("%s %s has no responses", method, path)
			}
		}
	}

	for r := range registered {
		if !documented[r] {
			t.Errorf("route %q is not documented in api/openapi.yaml", r)
		}
	}
	for d := range documented {
		if !registered[d] {
			t.Errorf("documented operation %q is not served by the router", d)
		}
	}
}

func TestOpenAPIDocumentsEveryErrorCode(t *testing.T) {
	doc := loadSpec(t)
	enum := doc.Comps.Schemas["ErrorCode"].Enum
	for _, code := range slices.Concat(response.Codes, auth.Codes, users.Codes, lawyers.Codes, services.Codes, categories.Codes, availability.Codes, bookings.Codes, payments.Codes, chat.Codes, documents.Codes, consultations.Codes, reviews.Codes, payouts.Codes, support.Codes) {
		if !slices.Contains(enum, code) {
			t.Errorf("error code %s is missing from components.schemas.ErrorCode", code)
		}
	}
	for _, name := range []string{"SuccessEnvelope", "ErrorEnvelope", "Error", "FieldError"} {
		if _, ok := doc.Comps.Schemas[name]; !ok {
			t.Errorf("schema %s missing", name)
		}
	}
}
