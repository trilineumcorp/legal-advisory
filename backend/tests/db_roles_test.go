//go:build integration

package tests

import (
	"context"
	"errors"
	"testing"

	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/pkg/database"
)

// TestApplicationRoleIsLeastPrivilege checks migration 000030: the role the
// API uses can read and write rows but cannot change the schema, rewrite
// append-only history or disable the triggers that guard it.
func TestApplicationRoleIsLeastPrivilege(t *testing.T) {
	app := requireAppDB(t)
	owner := requireDB(t)
	ctx := context.Background()

	// The startup check accepts the application role and refuses the owner.
	if err := database.RequireLeastPrivilege(ctx, app); err != nil {
		t.Fatalf("application role refused: %v", err)
	}
	if err := database.RequireLeastPrivilege(ctx, owner); !errors.Is(err, database.ErrOverPrivileged) {
		t.Fatalf("owner role accepted: %v", err)
	}

	// Ordinary data changes work.
	id := uuid.New()
	if _, err := app.Exec(ctx, `INSERT INTO users (id, phone_e164, full_name, account_type) VALUES ($1, $2, 'Role Test', 'CLIENT')`, id, randomPhone()); err != nil {
		t.Fatalf("insert: %v", err)
	}
	if _, err := app.Exec(ctx, `UPDATE users SET full_name = 'Role Test 2' WHERE id = $1`, id); err != nil {
		t.Fatalf("update: %v", err)
	}

	// No DDL, no trigger tampering, no migration history.
	for what, sql := range map[string]string{
		"create table":     `CREATE TABLE role_probe (id int)`,
		"alter table":      `ALTER TABLE users ADD COLUMN role_probe int`,
		"disable trigger":  `ALTER TABLE audit_logs DISABLE TRIGGER USER`,
		"drop trigger fn":  `DROP FUNCTION forbid_mutation() CASCADE`,
		"truncate":         `TRUNCATE ledger_entries`,
		"migration record": `UPDATE schema_migrations SET dirty = true`,
		"replication role": `SET session_replication_role = replica`,
	} {
		if _, err := app.Exec(ctx, sql); err == nil {
			t.Errorf("%s: allowed", what)
		}
	}

	// Every table guarded by an append-only trigger (each audit_logs
	// partition included) refuses UPDATE, DELETE and TRUNCATE by privilege,
	// before the trigger is even reached.
	rows, err := owner.Query(ctx, `
		SELECT DISTINCT c.relname
		  FROM pg_trigger tg
		  JOIN pg_proc p ON p.oid = tg.tgfoid
		  JOIN pg_class c ON c.oid = tg.tgrelid
		 WHERE NOT tg.tgisinternal
		   AND p.proname IN ('forbid_mutation', 'forbid_status_history_edits',
		                     'forbid_access_log_edits', 'forbid_consultation_event_edits')`)
	if err != nil {
		t.Fatal(err)
	}
	var tables []string
	for rows.Next() {
		var name string
		if err := rows.Scan(&name); err != nil {
			t.Fatal(err)
		}
		tables = append(tables, name)
	}
	rows.Close()
	if len(tables) < 8 {
		t.Fatalf("expected the append-only tables, found %v", tables)
	}
	for _, table := range tables {
		for _, priv := range []string{"UPDATE", "DELETE", "TRUNCATE"} {
			var has bool
			if err := app.QueryRow(ctx, `SELECT has_table_privilege(current_user, $1, $2)`, table, priv).Scan(&has); err != nil {
				t.Fatal(err)
			}
			if has {
				t.Errorf("application role has %s on append-only table %s", priv, table)
			}
		}
		var canInsert bool
		_ = app.QueryRow(ctx, `SELECT has_table_privilege(current_user, $1, 'INSERT')`, table).Scan(&canInsert)
		if !canInsert {
			t.Errorf("application role cannot insert into %s", table)
		}
	}
	_, err = app.Exec(ctx, `DELETE FROM audit_logs`)
	expectSQLState(t, err, stateForbidden, "deleting the audit log")

	// The application cannot create partitions; a future one made by the
	// owner's maintenance job is append-only for it as well.
	_, err = app.Exec(ctx, `SELECT ensure_audit_log_partition('2031-01-01')`)
	expectSQLState(t, err, stateForbidden, "creating a partition as the application")
	mustExec(t, owner, `SELECT ensure_audit_log_partition('2031-01-01')`)
	var has bool
	if err := app.QueryRow(ctx, `SELECT has_table_privilege(current_user, 'audit_logs_2031_01', 'DELETE')`).Scan(&has); err != nil || has {
		t.Fatalf("new partition deletable by the application: %v %v", has, err)
	}
}
