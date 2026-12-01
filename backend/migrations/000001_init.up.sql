-- 000001_init: database extensions and shared helpers.
-- No business tables are created here.

BEGIN;

CREATE EXTENSION IF NOT EXISTS pgcrypto;   -- gen_random_bytes, digest
CREATE EXTENSION IF NOT EXISTS citext;     -- case-insensitive emails and slugs
CREATE EXTENSION IF NOT EXISTS btree_gist; -- exclusion constraints (double-booking prevention)
CREATE EXTENSION IF NOT EXISTS pg_trgm;    -- fuzzy lawyer search
CREATE EXTENSION IF NOT EXISTS postgis;    -- lawyer office location and distance filters

-- Maintains updated_at on any table that attaches this trigger:
--   CREATE TRIGGER trg_<table>_updated_at BEFORE UPDATE ON <table>
--     FOR EACH ROW EXECUTE FUNCTION set_updated_at();
CREATE OR REPLACE FUNCTION set_updated_at() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    NEW.updated_at := now();
    RETURN NEW;
END;
$$;

-- Blocks UPDATE and DELETE on append-only tables (audit logs, ledger entries,
-- payment events, status history, access logs):
--   CREATE TRIGGER trg_<table>_append_only BEFORE UPDATE OR DELETE ON <table>
--     FOR EACH ROW EXECUTE FUNCTION forbid_mutation();
CREATE OR REPLACE FUNCTION forbid_mutation() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    RAISE EXCEPTION 'table % is append-only', TG_TABLE_NAME
        USING ERRCODE = 'insufficient_privilege';
END;
$$;

COMMIT;
