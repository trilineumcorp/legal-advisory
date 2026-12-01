// Command migrate manages the database schema using the migrations embedded
// in the binary.
//
//	go run ./cmd/migrate deploy        wait for the database, apply all pending
//	                                   migrations, then create or update the API's
//	                                   least-privilege login role (the Railway
//	                                   pre-deploy command)
//	go run ./cmd/migrate up            apply all pending migrations
//	go run ./cmd/migrate up 1          apply the next migration
//	go run ./cmd/migrate down 1        roll back the last migration
//	go run ./cmd/migrate down all      roll back everything (local only)
//	go run ./cmd/migrate goto 5        migrate up or down to version 5
//	go run ./cmd/migrate status        show current and latest version
//	go run ./cmd/migrate force 5       mark version 5 as applied (dirty-state recovery)
//	go run ./cmd/migrate create name   create NNNNNN_name.{up,down}.sql in ./migrations
//
// The database URL comes from MIGRATE_DATABASE_URL, falling back to
// DATABASE_URL. Locally both are read from backend/.env when present.
// For deploy, MIGRATE_DATABASE_URL is the schema owner and DATABASE_URL is
// the API's own login, whose user and password define the API role.
package main

import (
	"context"
	"errors"
	"fmt"
	"io/fs"
	"os"
	"os/signal"
	"path/filepath"
	"regexp"
	"strconv"
	"syscall"
	"time"

	"github.com/joho/godotenv"

	"github.com/trilineum/legaladvisory/backend/internal/config"
	"github.com/trilineum/legaladvisory/backend/internal/dbmigrate"
	"github.com/trilineum/legaladvisory/backend/pkg/backoff"
)

const usage = `usage: migrate <command> [args]

commands:
  deploy          wait for the database (MIGRATE_STARTUP_WAIT, default 2m), apply
                  all pending migrations, then create/update the API login role
                  from DATABASE_URL when it differs from MIGRATE_DATABASE_URL
  up [n]          apply all pending migrations, or the next n
  down <n|all>    roll back n migrations, or all (refused outside development/test)
  goto <version>  migrate to a specific version
  status          show the current and latest version
  force <version> set the version without running SQL (dirty-state recovery)
  create <name>   create a new pair of migration files in ./migrations
`

func main() {
	if err := run(os.Args[1:]); err != nil {
		fmt.Fprintln(os.Stderr, "migrate:", err)
		os.Exit(1)
	}
}

func run(args []string) error {
	if len(args) == 0 {
		fmt.Fprint(os.Stderr, usage)
		return errors.New("missing command")
	}
	if args[0] == "create" {
		if len(args) != 2 {
			return errors.New("usage: migrate create <snake_case_name>")
		}
		return create("migrations", args[1])
	}

	appEnv := os.Getenv("APP_ENV")
	if appEnv != config.EnvProduction {
		if err := godotenv.Load(); err != nil && !errors.Is(err, fs.ErrNotExist) {
			return fmt.Errorf("load .env: %w", err)
		}
		appEnv = os.Getenv("APP_ENV")
	}
	local := appEnv == "" || appEnv == config.EnvDevelopment || appEnv == config.EnvTest

	// Either variable may be given as a file (MIGRATE_DATABASE_URL_FILE).
	dbURL, err := config.Getenv("MIGRATE_DATABASE_URL")
	if err != nil {
		return err
	}
	if dbURL == "" {
		if dbURL, err = config.Getenv("DATABASE_URL"); err != nil {
			return err
		}
	}
	if args[0] == "deploy" {
		return deploy(dbURL)
	}
	m, err := dbmigrate.New(dbURL)
	if err != nil {
		return err
	}
	defer func() { _ = m.Close() }()

	switch args[0] {
	case "up":
		n, err := optionalInt(args, 0)
		if err != nil {
			return err
		}
		return report(m, m.Up(n))
	case "down":
		if len(args) != 2 {
			return errors.New("usage: migrate down <n|all>")
		}
		if args[1] == "all" {
			if !local {
				return errors.New("down all is refused outside development/test")
			}
			return report(m, m.Down(0, true))
		}
		n, err := strconv.Atoi(args[1])
		if err != nil || n <= 0 {
			return errors.New("down needs a positive number of steps")
		}
		if !local && os.Getenv("MIGRATE_CONFIRM_DOWN") != "yes" {
			return errors.New("rolling back outside development/test requires MIGRATE_CONFIRM_DOWN=yes")
		}
		return report(m, m.Down(n, false))
	case "goto":
		if len(args) != 2 {
			return errors.New("usage: migrate goto <version>")
		}
		v, err := strconv.ParseUint(args[1], 10, 32)
		if err != nil {
			return errors.New("version must be a non-negative integer")
		}
		return report(m, m.Goto(uint(v)))
	case "force":
		if len(args) != 2 {
			return errors.New("usage: migrate force <version>")
		}
		v, err := strconv.Atoi(args[1])
		if err != nil {
			return errors.New("version must be an integer (-1 for none)")
		}
		return report(m, m.Force(v))
	case "status", "version":
		return report(m, nil)
	default:
		fmt.Fprint(os.Stderr, usage)
		return fmt.Errorf("unknown command %q", args[0])
	}
}

// deploy is the release step run before a new version starts (Railway's
// pre-deploy command): the database may still be starting, so connecting is
// retried; migrations take an advisory lock, so concurrent runs are safe.
// It prints only versions and the role name, never URLs or passwords.
func deploy(ownerURL string) error {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	wait := 2 * time.Minute
	if v := os.Getenv("MIGRATE_STARTUP_WAIT"); v != "" {
		d, err := time.ParseDuration(v)
		if err != nil || d < 0 || d > 30*time.Minute {
			return errors.New("MIGRATE_STARTUP_WAIT must be a duration between 0 and 30m")
		}
		wait = d
	}
	var m *dbmigrate.Migrator
	err := backoff.Retry(ctx, backoff.Policy{MaxWait: wait}, func(context.Context) error {
		var err error
		m, err = dbmigrate.New(ownerURL)
		return err
	}, func(attempt int, err error, d time.Duration) {
		fmt.Fprintf(os.Stderr, "database not reachable yet (attempt %d): %v; retrying in %s\n", attempt, err, d.Round(time.Millisecond))
	})
	if err != nil {
		return err
	}
	defer func() { _ = m.Close() }()
	if err := report(m, m.Up(0)); err != nil {
		return err
	}
	// Owner-only maintenance that must happen ahead of time: audit_logs
	// partitions for the coming months (the API cannot create tables).
	n, err := dbmigrate.EnsureAuditPartitions(ctx, ownerURL, time.Now(), dbmigrate.AuditPartitionMonths)
	if err != nil {
		return err
	}
	fmt.Printf("audit partitions: %d months ensured\n", n)

	apiURL, err := config.Getenv("DATABASE_URL")
	if err != nil {
		return err
	}
	if apiURL == "" || apiURL == ownerURL {
		fmt.Println("api role: skipped (the API uses the migration URL)")
		return nil
	}
	res, err := dbmigrate.EnsureAPIRole(ctx, ownerURL, apiURL)
	switch {
	case err != nil:
		return err
	case res.Skipped:
		fmt.Println("api role: skipped (same user as the migration URL)")
	case res.Created:
		fmt.Printf("api role: created %s (member of app_rw)\n", res.Role)
	default:
		fmt.Printf("api role: %s up to date (password set from DATABASE_URL)\n", res.Role)
	}
	return nil
}

func optionalInt(args []string, def int) (int, error) {
	if len(args) < 2 {
		return def, nil
	}
	n, err := strconv.Atoi(args[1])
	if err != nil || n <= 0 {
		return 0, errors.New("step count must be a positive integer")
	}
	return n, nil
}

func report(m *dbmigrate.Migrator, opErr error) error {
	if opErr != nil && !errors.Is(opErr, dbmigrate.ErrNoChange) {
		return opErr
	}
	if errors.Is(opErr, dbmigrate.ErrNoChange) {
		fmt.Println("no change")
	}
	st, err := m.Status()
	if err != nil {
		return err
	}
	switch {
	case st.None:
		fmt.Printf("version: none (latest available: %d)\n", st.Latest)
	case st.Dirty:
		fmt.Printf("version: %d DIRTY (latest available: %d) — fix the failed migration, then run `migrate force <version>`\n", st.Version, st.Latest)
	default:
		fmt.Printf("version: %d (latest available: %d)\n", st.Version, st.Latest)
	}
	return nil
}

var migrationName = regexp.MustCompile(`^[a-z][a-z0-9_]{2,60}$`)

func create(dir, name string) error {
	if !migrationName.MatchString(name) {
		return errors.New("name must be snake_case, e.g. add_booking_notes")
	}
	latest, err := dbmigrate.LatestVersion()
	if err != nil {
		return err
	}
	next := fmt.Sprintf("%06d_%s", latest+1, name)
	up := fmt.Sprintf("-- %s\n\nBEGIN;\n\n-- TODO\n\nCOMMIT;\n", next)
	down := "BEGIN;\n\n-- TODO: reverse the up migration\n\nCOMMIT;\n"
	for file, body := range map[string]string{next + ".up.sql": up, next + ".down.sql": down} {
		path := filepath.Join(dir, file)
		if _, err := os.Stat(path); err == nil {
			return fmt.Errorf("%s already exists", path)
		}
		if err := os.WriteFile(path, []byte(body), 0o644); err != nil { //nolint:gosec // migration files are not secrets
			return err
		}
		fmt.Println("created", path)
	}
	return nil
}
