BEGIN;

DROP INDEX ix_support_tickets_created;
DROP INDEX ix_refunds_created;
DROP INDEX ix_payments_created;
DROP INDEX ix_bookings_created;
DROP INDEX ix_lawyer_profiles_created;
DROP INDEX ix_users_created;
ALTER TABLE admin_users DROP COLUMN must_change_password;
ALTER TABLE admin_users DROP COLUMN mfa_last_step;

COMMIT;
