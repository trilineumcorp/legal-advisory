package storage

import (
	"strings"
	"testing"
	"time"
)

func TestValidateKey(t *testing.T) {
	good := []string{"docs/2026/10/0192f0c4-7a3b-7c1d-9e2f-0123456789ab", "avatars/a1"}
	bad := []string{"", "../etc/passwd", "docs/../x", "docs//x", "/docs/x", "docs/x/", "Docs/X", "docs/my file.pdf"}
	for _, k := range good {
		if err := ValidateKey(k); err != nil {
			t.Errorf("ValidateKey(%q) = %v", k, err)
		}
	}
	for _, k := range bad {
		if ValidateKey(k) == nil {
			t.Errorf("ValidateKey(%q) should fail", k)
		}
	}
}

func TestNewObjectKey(t *testing.T) {
	key, err := NewObjectKey("docs", time.Date(2026, 3, 9, 0, 0, 0, 0, time.UTC))
	if err != nil {
		t.Fatal(err)
	}
	if !strings.HasPrefix(key, "docs/2026/03/") {
		t.Fatalf("key = %q", key)
	}
}

func TestUploadInputValidate(t *testing.T) {
	base := UploadInput{Key: "docs/2026/03/abc", ContentType: "application/pdf", SizeBytes: 1024, TTL: DefaultPresignTTL}
	if err := base.Validate(); err != nil {
		t.Fatalf("valid input rejected: %v", err)
	}
	cases := map[string]func(*UploadInput){
		"exe":       func(u *UploadInput) { u.ContentType = "application/x-msdownload" },
		"too big":   func(u *UploadInput) { u.SizeBytes = MaxUploadBytes + 1 },
		"zero size": func(u *UploadInput) { u.SizeBytes = 0 },
		"long ttl":  func(u *UploadInput) { u.TTL = time.Hour },
	}
	for name, mutate := range cases {
		in := base
		mutate(&in)
		if in.Validate() == nil {
			t.Errorf("%s: expected validation error", name)
		}
	}
}
