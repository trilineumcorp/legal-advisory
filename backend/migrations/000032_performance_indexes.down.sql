BEGIN;

DROP INDEX IF EXISTS ix_audit_logs_action;
CREATE INDEX ix_audit_logs_action ON audit_logs (action, occurred_at DESC);
DROP INDEX IF EXISTS ix_users_phone_trgm;
DROP INDEX IF EXISTS ix_users_email_trgm;
DROP INDEX IF EXISTS ix_bookings_reference_trgm;

COMMIT;
