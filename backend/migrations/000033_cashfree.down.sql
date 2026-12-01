BEGIN;

-- Payment records are never deleted to make a rollback possible: Cashfree
-- rows stay, and the restored constraints are NOT VALID (they apply to new
-- rows only).
ALTER TABLE payments DROP CONSTRAINT ck_payments_failed_attempt_ids;
ALTER TABLE payments DROP COLUMN failed_attempt_ids;
ALTER TABLE payments DROP CONSTRAINT ck_payments_session;
ALTER TABLE payments DROP COLUMN provider_session_id;

ALTER TABLE payment_events ALTER COLUMN provider SET DEFAULT 'RAZORPAY';
ALTER TABLE payment_events DROP CONSTRAINT ck_payment_events_provider;
ALTER TABLE payment_events ADD CONSTRAINT ck_payment_events_provider CHECK (provider = 'RAZORPAY') NOT VALID;

ALTER TABLE payments ALTER COLUMN provider SET DEFAULT 'RAZORPAY';
ALTER TABLE payments DROP CONSTRAINT ck_payments_provider;
ALTER TABLE payments ADD CONSTRAINT ck_payments_provider CHECK (provider = 'RAZORPAY') NOT VALID;

COMMENT ON COLUMN payments.provider_order_id IS NULL;
COMMENT ON COLUMN payments.provider_payment_id IS NULL;

COMMIT;
