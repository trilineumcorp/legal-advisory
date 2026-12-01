-- 000021_payments: payment statuses and refunds for the Razorpay integration
-- (docs/PAYMENTS.md).
--
-- Payment statuses (one row per Razorpay order):
--   CREATED        order created; the client may pay (failed attempts keep it open)
--   AUTHORIZED     payment authorised, to be captured by the server
--   CAPTURED       money received
--   FAILED         no successful payment and the order was abandoned
--   REFUND_PENDING a refund is in flight
--   REFUNDED       refunded (refunded_amount says how much)

BEGIN;

ALTER TABLE payments
    DROP CONSTRAINT ck_payments_status,
    DROP CONSTRAINT ck_payments_captured;
DROP INDEX ux_payments_booking_live;

ALTER TABLE payments
    ADD COLUMN refunded_amount bigint NOT NULL DEFAULT 0,
    ADD COLUMN failed_attempts integer NOT NULL DEFAULT 0;

ALTER TABLE payments DISABLE TRIGGER trg_payments_transition;
UPDATE payments SET status = 'REFUNDED', refunded_amount = amount WHERE status IN ('REFUNDED_PARTIAL', 'REFUNDED_FULL');
ALTER TABLE payments ENABLE TRIGGER trg_payments_transition;

ALTER TABLE payments
    ADD CONSTRAINT ck_payments_status CHECK (status IN
        ('CREATED', 'AUTHORIZED', 'CAPTURED', 'FAILED', 'REFUND_PENDING', 'REFUNDED')),
    ADD CONSTRAINT ck_payments_captured CHECK (
        status NOT IN ('CAPTURED', 'REFUND_PENDING', 'REFUNDED')
        OR (captured_at IS NOT NULL AND provider_payment_id IS NOT NULL)),
    ADD CONSTRAINT ck_payments_refunded CHECK (
        refunded_amount BETWEEN 0 AND amount AND (status <> 'REFUNDED' OR refunded_amount > 0)),
    ADD CONSTRAINT ck_payments_failed_attempts CHECK (failed_attempts >= 0);

-- At most one open order per booking (duplicate "pay" requests reuse it).
-- Several captured payments for one booking are possible (a customer paying
-- twice); the extra ones are refunded automatically.
CREATE UNIQUE INDEX ux_payments_booking_open ON payments (booking_id) WHERE status IN ('CREATED', 'AUTHORIZED');

-- Status never moves backwards, except to record money that arrived late:
-- a capture reported after the order was given up (FAILED -> AUTHORIZED or
-- CAPTURED), and a failed refund (REFUND_PENDING -> CAPTURED).
CREATE OR REPLACE FUNCTION payment_transition_allowed(from_status text, to_status text) RETURNS boolean
LANGUAGE sql IMMUTABLE AS $$
    SELECT (from_status, to_status) IN (
        ('CREATED', 'AUTHORIZED'),
        ('CREATED', 'CAPTURED'),
        ('CREATED', 'FAILED'),
        ('AUTHORIZED', 'CAPTURED'),
        ('AUTHORIZED', 'FAILED'),
        ('FAILED', 'AUTHORIZED'),
        ('FAILED', 'CAPTURED'),
        ('CAPTURED', 'REFUND_PENDING'),
        ('REFUND_PENDING', 'REFUNDED'),
        ('REFUND_PENDING', 'CAPTURED'),
        ('REFUNDED', 'REFUND_PENDING')
    );
$$;

-- Refunds: why they happen and the payment states they may start from.
ALTER TABLE refunds DROP CONSTRAINT ck_refunds_reason_code;
ALTER TABLE refunds ADD CONSTRAINT ck_refunds_reason_code CHECK (reason_code IN
    ('CLIENT_CANCEL', 'LAWYER_CANCEL', 'LAWYER_NO_SHOW', 'ADMIN', 'LATE_CAPTURE_CONFLICT', 'AMOUNT_MISMATCH', 'DISPUTE',
     'TECHNICAL_FAILURE', 'BOOKING_REFUND', 'DUPLICATE_PAYMENT'));

CREATE OR REPLACE FUNCTION check_refund_total() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
    v_payment_amount bigint;
    v_payment_status text;
    v_already        bigint;
BEGIN
    SELECT amount, status INTO v_payment_amount, v_payment_status
      FROM payments WHERE id = NEW.payment_id FOR UPDATE;

    IF TG_OP = 'INSERT' AND v_payment_status NOT IN ('CAPTURED', 'REFUND_PENDING', 'REFUNDED') THEN
        RAISE EXCEPTION 'cannot refund a payment in status %', v_payment_status USING ERRCODE = 'check_violation';
    END IF;

    IF NEW.status <> 'FAILED' THEN
        SELECT coalesce(sum(amount), 0) INTO v_already
          FROM refunds
         WHERE payment_id = NEW.payment_id AND status <> 'FAILED' AND id <> NEW.id;
        IF v_already + NEW.amount > v_payment_amount THEN
            RAISE EXCEPTION 'refunds (% + %) would exceed the captured amount %', v_already, NEW.amount, v_payment_amount
                USING ERRCODE = 'check_violation';
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

-- Webhook events: which payment/order/refund they were about, for support.
ALTER TABLE payment_events
    ADD COLUMN provider_payment_id text,
    ADD COLUMN provider_order_id   text,
    ADD COLUMN provider_refund_id  text;
CREATE INDEX ix_payment_events_provider_payment ON payment_events (provider_payment_id) WHERE provider_payment_id IS NOT NULL;

-- Reconciliation: open orders and refunds in flight.
CREATE INDEX ix_payments_refund_pending ON payments (updated_at) WHERE status = 'REFUND_PENDING';

COMMIT;
