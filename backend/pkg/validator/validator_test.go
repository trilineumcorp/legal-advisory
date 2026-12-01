package validator

import (
	"errors"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"github.com/trilineum/legaladvisory/backend/pkg/response"
)

type sample struct {
	Phone string `json:"phone" validate:"required,e164"`
	Name  string `json:"name" validate:"required,max=10"`
}

func asProblem(t *testing.T, err error) *response.Error {
	t.Helper()
	var e *response.Error
	if !errors.As(err, &e) {
		t.Fatalf("expected *response.Error, got %T %v", err, err)
	}
	return e
}

func request(body string) (*httptest.ResponseRecorder, *http.Request) {
	r := httptest.NewRequest(http.MethodPost, "/", strings.NewReader(body))
	r.Header.Set("Content-Type", "application/json")
	return httptest.NewRecorder(), r
}

func TestDecodeAndValidateOK(t *testing.T) {
	w, r := request(`{"phone":"+919876543210","name":"Asha"}`)
	var s sample
	if err := New().DecodeAndValidate(w, r, &s); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if s.Name != "Asha" {
		t.Fatalf("decoded %+v", s)
	}
}

func TestValidationErrorsUseJSONNames(t *testing.T) {
	w, r := request(`{"phone":"55555","name":"a very long name"}`)
	var s sample
	e := asProblem(t, New().DecodeAndValidate(w, r, &s))
	fields, _ := e.Details["fields"].([]response.FieldError)
	if e.Status != http.StatusUnprocessableEntity || len(fields) != 2 {
		t.Fatalf("unexpected: %+v", e)
	}
	got := map[string]string{}
	for _, f := range fields {
		got[f.Field] = f.Code
		if f.Message == "" {
			t.Errorf("field %s has no message", f.Field)
		}
		if strings.Contains(f.Message, "55555") {
			t.Errorf("message must not echo input: %q", f.Message)
		}
	}
	if got["phone"] != "e164" || got["name"] != "max" {
		t.Fatalf("fields = %v", got)
	}
}

func TestDecodeRejections(t *testing.T) {
	cases := []struct {
		name   string
		body   string
		status int
	}{
		{"unknown field", `{"phone":"+919876543210","name":"A","amount":1}`, http.StatusUnprocessableEntity},
		{"malformed", `{"phone":`, http.StatusBadRequest},
		{"empty", ``, http.StatusBadRequest},
		{"trailing data", `{"name":"A"}{"name":"B"}`, http.StatusBadRequest},
		{"wrong type", `{"name":5}`, http.StatusUnprocessableEntity},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			w, r := request(tc.body)
			var s sample
			if e := asProblem(t, DecodeJSON(w, r, &s, 0)); e.Status != tc.status {
				t.Fatalf("status = %d want %d", e.Status, tc.status)
			}
		})
	}
}

func TestBodyTooLarge(t *testing.T) {
	w, r := request(`{"name":"` + strings.Repeat("x", 100) + `"}`)
	var s sample
	if e := asProblem(t, DecodeJSON(w, r, &s, 16)); e.Status != http.StatusRequestEntityTooLarge {
		t.Fatalf("status = %d", e.Status)
	}
}

func TestRejectsNonJSONContentType(t *testing.T) {
	w, r := request(`{}`)
	r.Header.Set("Content-Type", "text/plain")
	var s sample
	if e := asProblem(t, DecodeJSON(w, r, &s, 0)); e.Status != http.StatusUnsupportedMediaType {
		t.Fatalf("status = %d", e.Status)
	}
}
