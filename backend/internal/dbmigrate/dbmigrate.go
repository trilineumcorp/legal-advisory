// Package dbmigrate applies the embedded SQL migrations with golang-migrate.
package dbmigrate

import (
	"errors"
	"fmt"
	"io/fs"
	"net/url"
	"regexp"
	"sort"
	"strconv"
	"strings"

	"github.com/golang-migrate/migrate/v4"
	_ "github.com/golang-migrate/migrate/v4/database/pgx/v5" // registers the pgx5:// driver
	"github.com/golang-migrate/migrate/v4/source/iofs"

	"github.com/trilineum/legaladvisory/backend/migrations"
)

// ErrNoChange is returned when there is nothing to migrate.
var ErrNoChange = migrate.ErrNoChange

// Status describes the database's migration state.
type Status struct {
	Version uint
	Dirty   bool
	// Latest is the highest migration version available in the binary.
	Latest uint
	// None is true when no migration has ever been applied.
	None bool
}

// Migrator wraps golang-migrate with the embedded migrations.
type Migrator struct {
	m *migrate.Migrate
}

// New connects to databaseURL (postgres://, postgresql:// or pgx5://).
func New(databaseURL string) (*Migrator, error) {
	dsn, err := toPgx5URL(databaseURL)
	if err != nil {
		return nil, err
	}
	src, err := iofs.New(migrations.FS, ".")
	if err != nil {
		return nil, fmt.Errorf("dbmigrate: load embedded migrations: %w", err)
	}
	m, err := migrate.NewWithSourceInstance("iofs", src, dsn)
	if err != nil {
		// golang-migrate errors may include the DSN; do not wrap them.
		return nil, errors.New("dbmigrate: could not connect to the database (check the URL and that the server is running)")
	}
	return &Migrator{m: m}, nil
}

// Close releases the source and database connections.
func (mg *Migrator) Close() error {
	srcErr, dbErr := mg.m.Close()
	return errors.Join(srcErr, dbErr)
}

// Up applies all pending migrations, or the next n when n > 0.
func (mg *Migrator) Up(n int) error {
	if n > 0 {
		return mg.m.Steps(n)
	}
	return mg.m.Up()
}

// Down rolls back n migrations, or all of them when all is true.
func (mg *Migrator) Down(n int, all bool) error {
	if all {
		return mg.m.Down()
	}
	if n <= 0 {
		return errors.New("dbmigrate: down needs a positive step count or all")
	}
	return mg.m.Steps(-n)
}

// Goto migrates up or down to version v.
func (mg *Migrator) Goto(v uint) error { return mg.m.Migrate(v) }

// Force sets the version without running migrations (to recover a dirty state).
func (mg *Migrator) Force(v int) error { return mg.m.Force(v) }

// Status reports the current and latest versions.
func (mg *Migrator) Status() (Status, error) {
	latest, err := LatestVersion()
	if err != nil {
		return Status{}, err
	}
	v, dirty, err := mg.m.Version()
	if errors.Is(err, migrate.ErrNilVersion) {
		return Status{None: true, Latest: latest}, nil
	}
	if err != nil {
		return Status{}, err
	}
	return Status{Version: v, Dirty: dirty, Latest: latest}, nil
}

var fileName = regexp.MustCompile(`^(\d{6})_[a-z0-9_]+\.(up|down)\.sql$`)

// LatestVersion returns the highest embedded migration version.
func LatestVersion() (uint, error) {
	versions, err := Versions()
	if err != nil || len(versions) == 0 {
		return 0, err
	}
	return versions[len(versions)-1], nil
}

// Versions lists embedded migration versions in ascending order and checks
// that every version has both an up and a down file.
func Versions() ([]uint, error) {
	entries, err := fs.ReadDir(migrations.FS, ".")
	if err != nil {
		return nil, err
	}
	pairs := map[uint]map[string]bool{}
	for _, e := range entries {
		if !strings.HasSuffix(e.Name(), ".sql") {
			continue
		}
		match := fileName.FindStringSubmatch(e.Name())
		if match == nil {
			return nil, fmt.Errorf("dbmigrate: invalid migration file name %q", e.Name())
		}
		n, _ := strconv.ParseUint(match[1], 10, 32)
		if pairs[uint(n)] == nil {
			pairs[uint(n)] = map[string]bool{}
		}
		pairs[uint(n)][match[2]] = true
	}
	versions := make([]uint, 0, len(pairs))
	for v, kinds := range pairs {
		if !kinds["up"] || !kinds["down"] {
			return nil, fmt.Errorf("dbmigrate: migration %06d needs both up and down files", v)
		}
		versions = append(versions, v)
	}
	sort.Slice(versions, func(i, j int) bool { return versions[i] < versions[j] })
	return versions, nil
}

func toPgx5URL(raw string) (string, error) {
	if raw == "" {
		return "", errors.New("dbmigrate: database URL is required")
	}
	u, err := url.Parse(raw)
	if err != nil {
		return "", errors.New("dbmigrate: invalid database URL")
	}
	switch u.Scheme {
	case "postgres", "postgresql", "pgx5":
		u.Scheme = "pgx5"
	default:
		return "", fmt.Errorf("dbmigrate: unsupported URL scheme %q", u.Scheme)
	}
	return u.String(), nil
}
