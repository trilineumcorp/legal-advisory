package dbmigrate

import (
	"io/fs"
	"strings"
	"testing"

	"github.com/trilineum/legaladvisory/backend/migrations"
)

func TestEmbeddedMigrationsArePairedAndSequential(t *testing.T) {
	versions, err := Versions()
	if err != nil {
		t.Fatal(err)
	}
	if len(versions) == 0 {
		t.Fatal("no migrations embedded")
	}
	for i, v := range versions {
		if v != uint(i+1) {
			t.Fatalf("migration versions must be contiguous from 1; got %v", versions)
		}
	}
}

func TestMigrationsAreTransactional(t *testing.T) {
	entries, _ := fs.ReadDir(migrations.FS, ".")
	for _, e := range entries {
		if !strings.HasSuffix(e.Name(), ".sql") {
			continue
		}
		b, _ := fs.ReadFile(migrations.FS, e.Name())
		body := string(b)
		if !strings.Contains(body, "BEGIN;") || !strings.Contains(body, "COMMIT;") {
			t.Errorf("%s must be wrapped in BEGIN/COMMIT", e.Name())
		}
	}
}

func TestToPgx5URL(t *testing.T) {
	got, err := toPgx5URL("postgres://u:p@localhost:5432/db?sslmode=disable")
	if err != nil || !strings.HasPrefix(got, "pgx5://") {
		t.Fatalf("got %q err %v", got, err)
	}
	if _, err := toPgx5URL("mysql://x"); err == nil {
		t.Fatal("expected unsupported scheme error")
	}
	if _, err := toPgx5URL(""); err == nil {
		t.Fatal("expected error for empty URL")
	}
}
