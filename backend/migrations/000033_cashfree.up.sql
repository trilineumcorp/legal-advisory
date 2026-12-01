BEGIN;

-- 000033_cashfree: the payment gateway changes from Razorpay to Cashfree
-- Payments. Owning module: payments.
--
-- Historical Razorpay rows are kept as they are (provider = 'RAZORPAY'), with
-- their relationships to bookings, refunds, the ledger and payment events.
-- New rows are Cashfree's. Nothing is deleted.

-- Which gateway a payment, or a webhook event, belongs to.
ALTER TABLE payments DROP CONSTRAINT ck_payments_provider;
ALTER TABLE payments ADD CONSTRAINT ck_payments_provider CHECK (provider IN ('RAZORPAY', 'CASHFREE'));
ALTER TABLE payments ALTER COLUMN provider SET DEFAULT 'CASHFREE';

ALTER TABLE payment_events DROP CONSTRAINT ck_payment_events_provider;
ALTER TABLE payment_events ADD CONSTRAINT ck_payment_events_provider CHECK (provider IN ('RAZORPAY', 'CASHFREE'));
ALTER TABLE payment_events ALTER COLUMN provider SET DEFAULT 'CASHFREE';

-- Cashfree checkout opens with the order's payment_session_id. It is kept
-- so a repeated "pay" request returns the same order and session.
ALTER TABLE payments ADD COLUMN provider_session_id text;
ALTER TABLE payments ADD CONSTRAINT ck_payments_session CHECK
    (provider_session_id IS NULL OR length(provider_session_id) BETWEEN 1 AND 512);
COMMENT ON COLUMN payments.provider_order_id IS
    'Gateway order ID. Cashfree: our order_id (la_ + the payment ID, so a retried create is idempotent).';
COMMENT ON COLUMN payments.provider_payment_id IS
    'Gateway payment ID of the successful attempt (Cashfree cf_payment_id).';
COMMENT ON COLUMN payments.provider_session_id IS
    'Cashfree payment_session_id: what the app opens checkout with. Not a credential for anything else.';

-- Each failed attempt is counted once, however often it is reported (a
-- webhook, the app's verify call and reconciliation can all see it).
ALTER TABLE payments ADD COLUMN failed_attempt_ids text[] NOT NULL DEFAULT '{}';
ALTER TABLE payments ADD CONSTRAINT ck_payments_failed_attempt_ids CHECK (cardinality(failed_attempt_ids) <= 100);

-- Razorpay orders still open can never be paid now: close them as failed.
-- Their bookings return to PENDING through the normal hold expiry.
UPDATE payments SET status = 'FAILED', failure_code = 'PROVIDER_CHANGED',
       failure_reason = 'payment gateway changed from Razorpay to Cashfree before this order was paid'
 WHERE provider = 'RAZORPAY' AND status IN ('CREATED', 'AUTHORIZED');

COMMIT;
