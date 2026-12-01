package app

import (
	"testing"

	"github.com/trilineum/legaladvisory/backend/internal/auth"
	"github.com/trilineum/legaladvisory/backend/internal/module"
)

func TestModulesAreUniqueAndComplete(t *testing.T) {
	mods := Modules(module.Deps{}, auth.Options{})
	want := []string{
		"auth", "users", "lawyers", "categories", "services", "availability",
		"bookings", "payments", "refunds", "reviews", "consultations", "chat",
		"documents", "notifications", "payouts", "support", "admin", "analytics", "audit",
	}
	if len(mods) != len(want) {
		t.Fatalf("got %d modules, want %d", len(mods), len(want))
	}
	seen := map[string]bool{}
	for i, m := range mods {
		if seen[m.Name()] {
			t.Fatalf("duplicate module name %q", m.Name())
		}
		seen[m.Name()] = true
		if m.Name() != want[i] {
			t.Errorf("module %d = %q, want %q", i, m.Name(), want[i])
		}
	}
}
