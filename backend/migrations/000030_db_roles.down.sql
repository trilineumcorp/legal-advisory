BEGIN;

-- The roles themselves are cluster-wide and may be used by other databases
-- (or have login roles granted into them), so they are left in place; only
-- this database's grants are removed.
ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE ALL ON TABLES FROM app_rw, app_ro;
ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE ALL ON SEQUENCES FROM app_rw;
REVOKE ALL ON ALL TABLES IN SCHEMA public FROM app_rw, app_ro;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM app_rw;
REVOKE USAGE ON SCHEMA public FROM app_rw, app_ro;
GRANT CREATE ON SCHEMA public TO PUBLIC;

CREATE OR REPLACE FUNCTION ensure_audit_log_partition(month date) RETURNS text
LANGUAGE plpgsql AS $$
DECLARE
    v_start date := date_trunc('month', month)::date;
    v_end   date := (date_trunc('month', month) + interval '1 month')::date;
    v_name  text := format('audit_logs_%s', to_char(v_start, 'YYYY_MM'));
BEGIN
    IF to_regclass(v_name) IS NULL THEN
        EXECUTE format('CREATE TABLE %I PARTITION OF audit_logs FOR VALUES FROM (%L) TO (%L)', v_name, v_start, v_end);
    END IF;
    RETURN v_name;
END;
$$;

COMMIT;
