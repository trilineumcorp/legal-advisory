//go:build integration

package tests

import (
	"context"
	"net/url"
	"strings"
	"testing"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/internal/dbmigrate"
	"github.com/trilineum/legaladvisory/backend/pkg/database"
)

// migrate deploy (the Railway pre-deploy command) creates the API's
// least-privilege login from DATABASE_URL, so the API never needs the
// managed database's owner password.
func TestEnsureAPIRoleCreatesLeastPrivilegeLogin(t *testing.T) {
	owner := requireDB(t)
	ctx := context.Background()
	role := "la_api_" + strings.ReplaceAll(uuid.NewString()[:8], "-", "")
	t.Cleanup(func() {
		var db string
		_ = owner.QueryRow(ctx, `SELECT current_database()`).Scan(&db)
		_, _ = owner.Exec(ctx, "REVOKE CONNECT ON DATABASE "+pgx.Identifier{db}.Sanitize()+" FROM "+pgx.Identifier{role}.Sanitize())
		_, _ = owner.Exec(ctx, "DROP ROLE IF EXISTS "+pgx.Identifier{role}.Sanitize())
	})
	apiURL := func(password string) string {
		u, _ := url.Parse(testDBURL)
		u.User = url.UserPassword(role, password)
		return u.String()
	}
	// Quotes and semicolons must not be able to change the statement.
	first := "pw'; DROP TABLE users; --" + uuid.NewString()

	res, err := dbmigrate.EnsureAPIRole(ctx, testDBURL, apiURL(first))
	if err != nil || !res.Created || res.Role != role {
		t.Fatalf("create: %+v %v", res, err)
	}
	conn, err := pgx.Connect(ctx, apiURL(first))
	if err != nil {
		t.Fatalf("the API cannot log in: %v", err)
	}
	report, err := database.InspectPrivileges(ctx, conn)
	if err != nil {
		t.Fatal(err)
	}
	if p := report.Problems(); len(p) != 0 {
		t.Fatalf("API role is over-privileged: %v", p)
	}
	var n int
	if err := conn.QueryRow(ctx, `SELECT count(*) FROM users`).Scan(&n); err != nil {
		t.Fatalf("API role cannot read rows: %v", err)
	}
	if _, err := conn.Exec(ctx, `CREATE TABLE should_fail (id int)`); err == nil {
		t.Fatal("API role can create tables")
	}
	_ = conn.Close(ctx)

	// Running it again rotates the password to the one in DATABASE_URL.
	second := uuid.NewString() + uuid.NewString()
	res, err = dbmigrate.EnsureAPIRole(ctx, testDBURL, apiURL(second))
	if err != nil || res.Created {
		t.Fatalf("update: %+v %v", res, err)
	}
	if c, err := pgx.Connect(ctx, apiURL(first)); err == nil {
		_ = c.Close(ctx)
		t.Fatal("the old password still works")
	}
	c, err := pgx.Connect(ctx, apiURL(second))
	if err != nil {
		t.Fatalf("the new password does not work: %v", err)
	}
	_ = c.Close(ctx)

	// Refusals, and errors never echo the password.
	if _, err := dbmigrate.EnsureAPIRole(ctx, testDBURL, apiURL("short")); err == nil {
		t.Fatal("a short password was accepted")
	}
	mustExec(t, owner, "ALTER ROLE "+pgx.Identifier{role}.Sanitize()+" CREATEROLE")
	_, err = dbmigrate.EnsureAPIRole(ctx, testDBURL, apiURL(second))
	if err == nil || strings.Contains(err.Error(), second) {
		t.Fatalf("an over-privileged role was accepted (or the password leaked): %v", err)
	}
	mustExec(t, owner, "ALTER ROLE "+pgx.Identifier{role}.Sanitize()+" NOCREATEROLE")

	// Locally the API may use the owner's URL: nothing to do.
	if res, err := dbmigrate.EnsureAPIRole(ctx, testDBURL, testDBURL); err != nil || !res.Skipped {
		t.Fatalf("same user: %+v %v", res, err)
	}
	u, _ := url.Parse(testDBURL)
	u.User = url.UserPassword("Bad-Name", uuid.NewString())
	if _, err := dbmigrate.EnsureAPIRole(ctx, testDBURL, u.String()); err == nil {
		t.Fatal("an invalid role name was accepted")
	}
}

// migrate deploy keeps the audit log partitioned ahead of time, as the
// owner, and every new partition stays append-only for the API.
func TestEnsureAuditPartitions(t *testing.T) {
	requireDB(t)
	app := requireAppDB(t)
	ctx := context.Background()
	n, err := dbmigrate.EnsureAuditPartitions(ctx, testDBURL, time.Date(2040, time.March, 17, 0, 0, 0, 0, time.UTC), 2)
	if err != nil || n != 3 {
		t.Fatalf("ensured %d: %v", n, err)
	}
	for _, p := range []string{"audit_logs_2040_03", "audit_logs_2040_04", "audit_logs_2040_05"} {
		var deletable bool
		if err := app.QueryRow(ctx, `SELECT has_table_privilege(current_user, $1, 'DELETE')`, p).Scan(&deletable); err != nil || deletable {
			t.Fatalf("%s: deletable=%v err=%v", p, deletable, err)
		}
	}
	// Idempotent.
	if _, err := dbmigrate.EnsureAuditPartitions(ctx, testDBURL, time.Date(2040, time.March, 1, 0, 0, 0, 0, time.UTC), 2); err != nil {
		t.Fatal(err)
	}
}
