BEGIN;

-- Least-privilege database roles (security audit).
--
-- The schema is owned by the role that runs migrations (app_migrate in
-- deployed environments). The API and worker log in with a role that is a
-- member of app_rw: data changes only, no DDL, and no UPDATE, DELETE or
-- TRUNCATE on the append-only tables, so even a compromised API cannot
-- rewrite history or drop the triggers that protect it. app_ro is for
-- reporting.
--
-- Both are NOLOGIN group roles. Login roles and their passwords are created
-- by infrastructure (AWS Secrets Manager), never in source:
--     CREATE ROLE legaladvisory_api LOGIN PASSWORD '...' IN ROLE app_rw;
--
-- Roles are cluster-wide, so they are only created when missing. The
-- migrating role needs CREATEROLE the first time, or infrastructure can
-- create the two roles in advance.

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'app_rw') THEN
        CREATE ROLE app_rw NOLOGIN;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'app_ro') THEN
        CREATE ROLE app_ro NOLOGIN;
    END IF;
END
$$;

GRANT USAGE ON SCHEMA public TO app_rw, app_ro;
REVOKE CREATE ON SCHEMA public FROM PUBLIC;

GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO app_rw;
GRANT USAGE, SELECT, UPDATE ON ALL SEQUENCES IN SCHEMA public TO app_rw;
GRANT SELECT ON ALL TABLES IN SCHEMA public TO app_ro;

-- Tables created by later migrations get the same grants.
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO app_rw;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT USAGE, SELECT, UPDATE ON SEQUENCES TO app_rw;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT SELECT ON TABLES TO app_ro;

-- The migration history is not the application's to change.
REVOKE INSERT, UPDATE, DELETE ON schema_migrations FROM app_rw;

-- Append-only tables (each also has a trigger that refuses changes). Every
-- table carrying a forbid_* trigger, including each audit_logs partition, is
-- covered; tests/db_roles_test.go fails if a new one is missed.
-- Foreign-key ON DELETE SET NULL actions run as the table owner, so the
-- anonymisation the triggers allow still works.
DO $$
DECLARE
    t regclass;
BEGIN
    FOR t IN
        SELECT DISTINCT tg.tgrelid::regclass
          FROM pg_trigger tg
          JOIN pg_proc p ON p.oid = tg.tgfoid
         WHERE NOT tg.tgisinternal
           AND p.proname IN ('forbid_mutation', 'forbid_status_history_edits',
                             'forbid_access_log_edits', 'forbid_consultation_event_edits')
    LOOP
        EXECUTE format('REVOKE UPDATE, DELETE, TRUNCATE ON %s FROM app_rw', t);
    END LOOP;
END
$$;

-- Monthly audit partitions are created later by a maintenance job running as
-- the schema owner (app_rw cannot create tables); they get the same revoke.
CREATE OR REPLACE FUNCTION ensure_audit_log_partition(month date) RETURNS text
LANGUAGE plpgsql AS $$
DECLARE
    v_start date := date_trunc('month', month)::date;
    v_end   date := (date_trunc('month', month) + interval '1 month')::date;
    v_name  text := format('audit_logs_%s', to_char(v_start, 'YYYY_MM'));
BEGIN
    IF to_regclass(v_name) IS NULL THEN
        EXECUTE format('CREATE TABLE %I PARTITION OF audit_logs FOR VALUES FROM (%L) TO (%L)', v_name, v_start, v_end);
        EXECUTE format('REVOKE UPDATE, DELETE, TRUNCATE ON %I FROM app_rw', v_name);
    END IF;
    RETURN v_name;
END;
$$;

COMMIT;
