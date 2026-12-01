package validator

import (
	"encoding/json"
	"strings"
	"testing"
)

func TestOptional(t *testing.T) {
	var in struct {
		A Optional[string]  `json:"a"`
		B Optional[string]  `json:"b"`
		C Optional[*string] `json:"c"`
	}
	if err := json.Unmarshal([]byte(`{"a":"x","b":null}`), &in); err != nil {
		t.Fatal(err)
	}
	if !in.A.Set || in.A.Null || in.A.Value != "x" {
		t.Fatalf("a = %+v", in.A)
	}
	if !in.B.Set || !in.B.Null {
		t.Fatalf("b = %+v", in.B)
	}
	if in.C.Set {
		t.Fatalf("c should be absent: %+v", in.C)
	}
	if err := json.Unmarshal([]byte(`{"a":5}`), &in); err == nil {
		t.Fatal("wrong type accepted")
	}
}

func TestSlugify(t *testing.T) {
	for in, want := range map[string]string{
		"Family Law":             "family-law",
		"Property & Real Estate": "property-and-real-estate",
		"  Cyber   Law!! ":       "cyber-law",
		"Café Société":           "cafe-societe",
		"हिंदी":                  "",
		"GST / Income-Tax":       "gst-income-tax",
	} {
		if got := Slugify(in); got != want {
			t.Errorf("Slugify(%q) = %q, want %q", in, got, want)
		}
		if got := Slugify(in); got != "" && !IsSlug(got) {
			t.Errorf("Slugify(%q) produced an invalid slug %q", in, got)
		}
	}
	long := Slugify(strings.Repeat("word ", 40))
	if len(long) > MaxSlugLength || !IsSlug(long) {
		t.Fatalf("invalid %q", long)
	}
	for _, bad := range []string{"", "Upper", "a--b", "-a", "a-", "a b", "a_b"} {
		if IsSlug(bad) {
			t.Errorf("IsSlug(%q) = true", bad)
		}
	}
}
