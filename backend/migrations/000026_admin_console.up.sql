-- Admin console: staff sign-in with TOTP, staff management (docs/ADMIN_CONSOLE.md).
BEGIN;

-- The last accepted TOTP time step: a code is never accepted twice.
ALTER TABLE admin_users ADD COLUMN mfa_last_step bigint NOT NULL DEFAULT 0;
-- Set for an account created with a temporary password.
ALTER TABLE admin_users ADD COLUMN must_change_password boolean NOT NULL DEFAULT false;

-- Searching people and lawyers in the console.
CREATE INDEX ix_users_created ON users (created_at DESC, id DESC) WHERE deleted_at IS NULL;
CREATE INDEX ix_lawyer_profiles_created ON lawyer_profiles (created_at DESC, id DESC);
CREATE INDEX ix_bookings_created ON bookings (created_at DESC, id DESC);
CREATE INDEX ix_payments_created ON payments (created_at DESC, id DESC);
CREATE INDEX ix_refunds_created ON refunds (created_at DESC, id DESC);
CREATE INDEX ix_support_tickets_created ON support_tickets (created_at DESC, id DESC);

COMMIT;
