-- 000012_audit_settings: append-only audit trail (partitioned) and platform settings.
-- Owning modules: audit (audit_logs), admin (platform_settings).

BEGIN;

CREATE TABLE audit_logs (
    id            uuid        NOT NULL DEFAULT gen_random_uuid(),
    occurred_at   timestamptz NOT NULL DEFAULT now(),
    actor_id      uuid,
    actor_roles   text[]      NOT NULL DEFAULT '{}',
    actor_ip      inet,
    action        text        NOT NULL,
    resource_type text,
    resource_id   uuid,
    outcome       text        NOT NULL,
    reason        text,
    -- Before/after diff with sensitive fields redacted by the application.
    changes       jsonb,
    request_id    text,

    -- Partitioned tables need the partition key in the primary key.
    PRIMARY KEY (id, occurred_at),
    CONSTRAINT ck_audit_logs_action CHECK (action ~ '^[a-z][a-z_]*(\.[a-z][a-z_]*)+$' AND length(action) <= 100),
    CONSTRAINT ck_audit_logs_outcome CHECK (outcome IN ('SUCCESS', 'DENIED', 'FAILURE')),
    CONSTRAINT ck_audit_logs_resource CHECK (resource_id IS NULL OR resource_type IS NOT NULL),
    CONSTRAINT ck_audit_logs_reason CHECK (reason IS NULL OR length(reason) <= 1000),
    CONSTRAINT ck_audit_logs_changes CHECK (changes IS NULL OR jsonb_typeof(changes) = 'object'),
    CONSTRAINT ck_audit_logs_request_id CHECK (request_id IS NULL OR length(request_id) <= 64)
) PARTITION BY RANGE (occurred_at);
-- actor_id deliberately has no foreign key: audit records must outlive any
-- user row and must never block or cascade from user changes.

-- Searches in the admin audit viewer; all filter by time range as well.
CREATE INDEX ix_audit_logs_occurred ON audit_logs (occurred_at DESC);
CREATE INDEX ix_audit_logs_actor ON audit_logs (actor_id, occurred_at DESC) WHERE actor_id IS NOT NULL;
CREATE INDEX ix_audit_logs_resource ON audit_logs (resource_type, resource_id, occurred_at DESC) WHERE resource_id IS NOT NULL;
CREATE INDEX ix_audit_logs_action ON audit_logs (action, occurred_at DESC);

-- Rows that fall outside any monthly partition land here (should stay empty).
CREATE TABLE audit_logs_default PARTITION OF audit_logs DEFAULT;

-- Creates the monthly partition containing `month` if it does not exist.
-- Called below for the next 12 months and by a monthly maintenance job.
CREATE FUNCTION ensure_audit_log_partition(month date) RETURNS text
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

SELECT ensure_audit_log_partition((date_trunc('month', now()) + make_interval(months => m))::date)
  FROM generate_series(0, 12) AS m;
-- Row triggers on a partitioned table are cloned to every current and future partition.
SELECT attach_append_only_trigger('audit_logs');
-- Old partitions are detached and archived (DETACH PARTITION), never edited row by row.

-- ---------------------------------------------------------------------------
-- platform_settings: runtime-configurable settings and kill switches.
-- ---------------------------------------------------------------------------
CREATE TABLE platform_settings (
    id           uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    key          text        NOT NULL,
    value        jsonb       NOT NULL,
    description  text,
    is_financial boolean     NOT NULL DEFAULT false,
    updated_by   uuid        REFERENCES users (id) ON DELETE SET NULL,
    created_at   timestamptz NOT NULL DEFAULT now(),
    updated_at   timestamptz NOT NULL DEFAULT now(),
    version      integer     NOT NULL DEFAULT 1,

    CONSTRAINT ux_platform_settings_key UNIQUE (key),
    CONSTRAINT ck_platform_settings_key CHECK (key ~ '^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)*$' AND length(key) <= 100),
    CONSTRAINT ck_platform_settings_version CHECK (version >= 1)
);
SELECT attach_updated_at_trigger('platform_settings');

COMMIT;
