package dbmigrate

import (
	"context"
	"errors"
	"fmt"
	"regexp"

	"github.com/jackc/pgx/v5"
)

// RoleResult says what EnsureAPIRole did.
type RoleResult struct {
	Role    string
	Skipped bool // the API connects as the migrating role (local development)
	Created bool // the role was created; otherwise its password was set again
}

var roleName = regexp.MustCompile(`^[a-z_][a-z0-9_]{0,62}$`)

// MinAPIPasswordLength is the shortest API database password accepted.
const MinAPIPasswordLength = 24

// EnsureAPIRole makes the API's login role match apiURL: on a platform
// where the managed database comes with a single owner account (Railway),
// the owner runs migrations and this creates the least-privilege login the
// API connects with, so the API never holds the owner's password.
//
// ownerURL connects as the schema owner. apiURL is the API's DATABASE_URL;
// its user and password define the role. The role is a member of app_rw only
// (row access, no DDL, no rewriting append-only history; migration 000030),
// may connect to this database, and must not be a superuser or able to create
// roles or bypass row security. Running it again resets the password to the
// one in apiURL, which is how the password is rotated.
//
// Run it after the migrations, which create app_rw. Neither URL nor the
// password ever appears in returned errors.
func EnsureAPIRole(ctx context.Context, ownerURL, apiURL string) (RoleResult, error) {
	apiCfg, err := pgx.ParseConfig(apiURL)
	if err != nil {
		return RoleResult{}, errors.New("dbmigrate: DATABASE_URL is not a valid PostgreSQL URL")
	}
	ownerCfg, err := pgx.ParseConfig(ownerURL)
	if err != nil {
		return RoleResult{}, errors.New("dbmigrate: MIGRATE_DATABASE_URL is not a valid PostgreSQL URL")
	}
	res := RoleResult{Role: apiCfg.User}
	if apiCfg.User == ownerCfg.User {
		res.Skipped = true
		return res, nil
	}
	if !roleName.MatchString(apiCfg.User) {
		return res, errors.New("dbmigrate: the DATABASE_URL user must be a lowercase PostgreSQL identifier (letters, digits, _)")
	}
	if len(apiCfg.Password) < MinAPIPasswordLength {
		return res, fmt.Errorf("dbmigrate: the DATABASE_URL password must be at least %d characters", MinAPIPasswordLength)
	}

	conn, err := pgx.ConnectConfig(ctx, ownerCfg)
	if err != nil {
		return res, errors.New("dbmigrate: could not connect with MIGRATE_DATABASE_URL")
	}
	defer func() { _ = conn.Close(context.WithoutCancel(ctx)) }()

	err = pgx.BeginFunc(ctx, conn, func(tx pgx.Tx) error {
		var hasGroup bool
		if err := tx.QueryRow(ctx, `SELECT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'app_rw')`).Scan(&hasGroup); err != nil {
			return err
		}
		if !hasGroup {
			return errors.New("role app_rw does not exist: run the migrations first")
		}
		var exists, super, createRole, bypassRLS bool
		err := tx.QueryRow(ctx, `SELECT true, rolsuper, rolcreaterole, rolbypassrls FROM pg_roles WHERE rolname = $1`, apiCfg.User).
			Scan(&exists, &super, &createRole, &bypassRLS)
		if err != nil && !errors.Is(err, pgx.ErrNoRows) {
			return err
		}
		if exists && (super || createRole || bypassRLS) {
			return fmt.Errorf("role %s is a superuser or can create roles or bypass row security; the API must not use it", apiCfg.User)
		}
		// format() quotes the name (%I) and the password (%L) on the server,
		// so neither can change the statement.
		stmt := `SELECT format('CREATE ROLE %I LOGIN PASSWORD %L IN ROLE app_rw', $1::text, $2::text)`
		if exists {
			stmt = `SELECT format('ALTER ROLE %I WITH LOGIN PASSWORD %L', $1::text, $2::text)`
		}
		var ddl string
		if err := tx.QueryRow(ctx, stmt, apiCfg.User, apiCfg.Password).Scan(&ddl); err != nil {
			return err
		}
		if _, err := tx.Exec(ctx, ddl); err != nil {
			return errors.New("could not create or update the API role")
		}
		for _, q := range []string{
			`SELECT format('GRANT app_rw TO %I', $1::text)`,
			`SELECT format('GRANT CONNECT ON DATABASE %I TO %I', current_database(), $1::text)`,
		} {
			if err := tx.QueryRow(ctx, q, apiCfg.User).Scan(&ddl); err != nil {
				return err
			}
			if _, err := tx.Exec(ctx, ddl); err != nil {
				return err
			}
		}
		res.Created = !exists
		return nil
	})
	if err != nil {
		return res, fmt.Errorf("dbmigrate: API role %s: %w", apiCfg.User, err)
	}
	return res, nil
}
