package validator

import (
	"context"
	"errors"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/pkg/response"
)

func withParam(name, value string) *http.Request {
	rctx := chi.NewRouteContext()
	rctx.URLParams.Add(name, value)
	r := httptest.NewRequest(http.MethodGet, "/", nil)
	return r.WithContext(context.WithValue(r.Context(), chi.RouteCtxKey, rctx))
}

func TestPathUUID(t *testing.T) {
	id := uuid.New()
	got, err := PathUUID(withParam("id", id.String()), "id")
	if err != nil || got != id {
		t.Fatalf("got %v err %v", got, err)
	}
	_, err = PathUUID(withParam("id", "1 OR 1=1"), "id")
	var e *response.Error
	if !errors.As(err, &e) || e.Status != http.StatusNotFound {
		t.Fatalf("malformed id must be 404, got %v", err)
	}
}

func TestParsePage(t *testing.T) {
	p, err := ParsePage(httptest.NewRequest(http.MethodGet, "/?", nil))
	if err != nil || p.Limit != DefaultPageLimit || p.Cursor != "" {
		t.Fatalf("defaults: %+v %v", p, err)
	}
	p, err = ParsePage(httptest.NewRequest(http.MethodGet, "/?limit=50&cursor=eyJpZCI6MX0", nil))
	if err != nil || p.Limit != 50 || p.Cursor != "eyJpZCI6MX0" {
		t.Fatalf("explicit: %+v %v", p, err)
	}
	for _, q := range []string{"limit=0", "limit=101", "limit=abc", "cursor=" + strings.Repeat("a", 600), "cursor=%27%3B--"} {
		if _, err := ParsePage(httptest.NewRequest(http.MethodGet, "/?"+q, nil)); err == nil {
			t.Errorf("%s should be rejected", q)
		}
	}
}

func TestQueryEnum(t *testing.T) {
	r := httptest.NewRequest(http.MethodGet, "/?sort=rating_desc", nil)
	if v, err := QueryEnum(r, "sort", "rating_desc", "price_asc"); err != nil || v != "rating_desc" {
		t.Fatalf("got %q %v", v, err)
	}
	r = httptest.NewRequest(http.MethodGet, "/?sort=created_at_desc", nil)
	if _, err := QueryEnum(r, "sort", "rating_desc"); err == nil {
		t.Fatal("unknown value must be rejected")
	}
	if v, err := QueryEnum(httptest.NewRequest(http.MethodGet, "/", nil), "sort", "a"); err != nil || v != "" {
		t.Fatal("absent value should be empty")
	}
}
