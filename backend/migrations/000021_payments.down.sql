BEGIN;

DROP INDEX ix_payments_refund_pending;
DROP INDEX ix_payment_events_provider_payment;
ALTER TABLE payment_events
    DROP COLUMN provider_payment_id,
    DROP COLUMN provider_order_id,
    DROP COLUMN provider_refund_id;

UPDATE refunds SET reason_code = 'TECHNICAL_FAILURE' WHERE reason_code IN ('BOOKING_REFUND', 'DUPLICATE_PAYMENT');
ALTER TABLE refunds DROP CONSTRAINT ck_refunds_reason_code;
ALTER TABLE refunds ADD CONSTRAINT ck_refunds_reason_code CHECK (reason_code IN
    ('CLIENT_CANCEL', 'LAWYER_CANCEL', 'LAWYER_NO_SHOW', 'ADMIN', 'LATE_CAPTURE_CONFLICT', 'AMOUNT_MISMATCH', 'DISPUTE', 'TECHNICAL_FAILURE'));

CREATE OR REPLACE FUNCTION check_refund_total() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
    v_payment_amount bigint;
    v_payment_status text;
    v_already        bigint;
BEGIN
    SELECT amount, status INTO v_payment_amount, v_payment_status FROM payments WHERE id = NEW.payment_id FOR UPDATE;
    IF TG_OP = 'INSERT' AND v_payment_status NOT IN ('CAPTURED', 'REFUNDED_PARTIAL') THEN
        RAISE EXCEPTION 'cannot refund a payment in status %', v_payment_status USING ERRCODE = 'check_violation';
    END IF;
    IF NEW.status <> 'FAILED' THEN
        SELECT coalesce(sum(amount), 0) INTO v_already FROM refunds
         WHERE payment_id = NEW.payment_id AND status <> 'FAILED' AND id <> NEW.id;
        IF v_already + NEW.amount > v_payment_amount THEN
            RAISE EXCEPTION 'refunds (% + %) would exceed the captured amount %', v_already, NEW.amount, v_payment_amount
                USING ERRCODE = 'check_violation';
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION payment_transition_allowed(from_status text, to_status text) RETURNS boolean
LANGUAGE sql IMMUTABLE AS $$
    SELECT (from_status, to_status) IN (
        ('CREATED', 'AUTHORIZED'), ('CREATED', 'CAPTURED'), ('CREATED', 'FAILED'),
        ('AUTHORIZED', 'CAPTURED'), ('AUTHORIZED', 'FAILED'),
        ('CAPTURED', 'REFUNDED_PARTIAL'), ('CAPTURED', 'REFUNDED_FULL'), ('REFUNDED_PARTIAL', 'REFUNDED_FULL'));
$$;

DROP INDEX ux_payments_booking_open;
ALTER TABLE payments
    DROP CONSTRAINT ck_payments_status,
    DROP CONSTRAINT ck_payments_captured,
    DROP CONSTRAINT ck_payments_refunded,
    DROP CONSTRAINT ck_payments_failed_attempts;
ALTER TABLE payments DISABLE TRIGGER trg_payments_transition;
UPDATE payments SET status = CASE WHEN refunded_amount >= amount THEN 'REFUNDED_FULL' ELSE 'REFUNDED_PARTIAL' END
 WHERE status = 'REFUNDED';
UPDATE payments SET status = 'CAPTURED' WHERE status = 'REFUND_PENDING';
-- The old model allows one non-FAILED payment per booking. Keep the payment
-- that confirmed the booking (else the newest); the others (refunded
-- duplicates, mismatches) are marked FAILED so the old index can be built.
UPDATE payments p SET status = 'FAILED', failure_code = coalesce(p.failure_code, 'DOWNGRADED_EXTRA_PAYMENT')
  FROM (SELECT py.id, row_number() OVER (PARTITION BY py.booking_id
               ORDER BY (py.provider_payment_id IS NOT DISTINCT FROM b.payment_reference) DESC, py.created_at DESC, py.id DESC) AS rn
          FROM payments py JOIN bookings b ON b.id = py.booking_id
         WHERE py.status <> 'FAILED') ranked
 WHERE p.id = ranked.id AND ranked.rn > 1;
ALTER TABLE payments ENABLE TRIGGER trg_payments_transition;
ALTER TABLE payments DROP COLUMN refunded_amount, DROP COLUMN failed_attempts;
ALTER TABLE payments
    ADD CONSTRAINT ck_payments_status CHECK (status IN
        ('CREATED', 'AUTHORIZED', 'CAPTURED', 'FAILED', 'REFUNDED_PARTIAL', 'REFUNDED_FULL')),
    ADD CONSTRAINT ck_payments_captured CHECK (
        status NOT IN ('CAPTURED', 'REFUNDED_PARTIAL', 'REFUNDED_FULL')
        OR (captured_at IS NOT NULL AND provider_payment_id IS NOT NULL));
CREATE UNIQUE INDEX ux_payments_booking_live ON payments (booking_id) WHERE status <> 'FAILED';

COMMIT;
