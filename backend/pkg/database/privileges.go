package database

import (
	"context"
	"errors"
	"fmt"
)

// PrivilegeReport describes what the connected role is allowed to do beyond
// reading and writing rows.
type PrivilegeReport struct {
	Superuser   bool // rolsuper, or rds_superuser membership
	SchemaOwner bool // owns (or is a member of the owner of) the users table
	CanCreate   bool // may create objects in the public schema
	BypassRLS   bool
	CreateRole  bool
}

// Problems lists, in words, why the role is too powerful for the API.
func (r PrivilegeReport) Problems() []string {
	var out []string
	if r.Superuser {
		out = append(out, "is a superuser")
	}
	if r.SchemaOwner {
		out = append(out, "owns the schema")
	}
	if r.CanCreate {
		out = append(out, "can create objects in schema public")
	}
	if r.BypassRLS {
		out = append(out, "bypasses row-level security")
	}
	if r.CreateRole {
		out = append(out, "can create roles")
	}
	return out
}

// InspectPrivileges reports the privileges of the role db is connected as.
func InspectPrivileges(ctx context.Context, db DBTX) (PrivilegeReport, error) {
	var r PrivilegeReport
	err := db.QueryRow(ctx, `
		SELECT r.rolsuper
		       OR EXISTS (SELECT 1 FROM pg_roles s WHERE s.rolname = 'rds_superuser'
		                     AND pg_has_role(current_user, s.oid, 'MEMBER')),
		       COALESCE((SELECT pg_has_role(current_user, c.relowner, 'MEMBER')
		                   FROM pg_class c WHERE c.oid = to_regclass('public.users')), false),
		       has_schema_privilege(current_user, 'public', 'CREATE'),
		       r.rolbypassrls,
		       r.rolcreaterole
		  FROM pg_roles r WHERE r.rolname = current_user`).
		Scan(&r.Superuser, &r.SchemaOwner, &r.CanCreate, &r.BypassRLS, &r.CreateRole)
	if err != nil {
		return r, fmt.Errorf("database: inspect privileges: %w", err)
	}
	return r, nil
}

// ErrOverPrivileged is returned by RequireLeastPrivilege.
var ErrOverPrivileged = errors.New("database: the API must connect as a member of app_rw, not as the schema owner or a superuser")

// RequireLeastPrivilege fails when the connected role could change the
// schema, disable the append-only triggers or bypass the grants of
// migration 000030. Deployed environments call it at startup.
func RequireLeastPrivilege(ctx context.Context, db DBTX) error {
	r, err := InspectPrivileges(ctx, db)
	if err != nil {
		return err
	}
	if p := r.Problems(); len(p) > 0 {
		return fmt.Errorf("%w (the role %v)", ErrOverPrivileged, p)
	}
	return nil
}
