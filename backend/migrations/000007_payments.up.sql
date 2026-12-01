-- 000007_payments: payments, verified provider events, refunds.
-- Owning modules: payments (payments, payment_events), refunds (refunds).

BEGIN;

CREATE TABLE payments (
    id                  uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    booking_id          uuid        NOT NULL,
    payer_id            uuid        NOT NULL,
    provider            text        NOT NULL DEFAULT 'RAZORPAY',
    provider_order_id   text        NOT NULL,
    provider_payment_id text,
    amount              bigint      NOT NULL,
    currency            char(3)     NOT NULL DEFAULT 'INR',
    status              text        NOT NULL DEFAULT 'CREATED',
    method              text,
    gateway_fee_amount  bigint,
    gateway_tax_amount  bigint,
    failure_code        text,
    failure_reason      text,
    captured_at         timestamptz,
    last_reconciled_at  timestamptz,
    created_at          timestamptz NOT NULL DEFAULT now(),
    updated_at          timestamptz NOT NULL DEFAULT now(),
    version             integer     NOT NULL DEFAULT 1,

    -- The payer must be the booking's client.
    CONSTRAINT fk_payments_booking_payer FOREIGN KEY (booking_id, payer_id)
        REFERENCES bookings (id, client_id) ON DELETE RESTRICT,
    CONSTRAINT ux_payments_provider_order UNIQUE (provider, provider_order_id),
    CONSTRAINT ux_payments_provider_payment UNIQUE (provider, provider_payment_id),
    -- Composite key target for refunds(payment_id, booking_id).
    CONSTRAINT ux_payments_id_booking UNIQUE (id, booking_id),

    CONSTRAINT ck_payments_provider CHECK (provider = 'RAZORPAY'),
    CONSTRAINT ck_payments_amount CHECK (amount > 0),
    CONSTRAINT ck_payments_currency CHECK (currency = 'INR'),
    CONSTRAINT ck_payments_status CHECK (status IN
        ('CREATED', 'AUTHORIZED', 'CAPTURED', 'FAILED', 'REFUNDED_PARTIAL', 'REFUNDED_FULL')),
    CONSTRAINT ck_payments_method CHECK (method IS NULL OR method IN ('UPI', 'CARD', 'NETBANKING', 'WALLET', 'EMI', 'OTHER')),
    CONSTRAINT ck_payments_fees CHECK (
        (gateway_fee_amount IS NULL OR gateway_fee_amount >= 0) AND (gateway_tax_amount IS NULL OR gateway_tax_amount >= 0)),
    CONSTRAINT ck_payments_captured CHECK (
        status NOT IN ('CAPTURED', 'REFUNDED_PARTIAL', 'REFUNDED_FULL')
        OR (captured_at IS NOT NULL AND provider_payment_id IS NOT NULL)),
    CONSTRAINT ck_payments_failed CHECK (status <> 'FAILED' OR failure_reason IS NOT NULL OR failure_code IS NOT NULL),
    CONSTRAINT ck_payments_version CHECK (version >= 1)
);
-- At most one live (non-failed) payment per booking.
CREATE UNIQUE INDEX ux_payments_booking_live ON payments (booking_id) WHERE status <> 'FAILED';
CREATE INDEX ix_payments_booking ON payments (booking_id);
-- Reconciliation job: payments not yet settled.
CREATE INDEX ix_payments_unsettled ON payments (created_at) WHERE status IN ('CREATED', 'AUTHORIZED');
-- Admin payment list.
CREATE INDEX ix_payments_status_created ON payments (status, created_at DESC);
SELECT attach_updated_at_trigger('payments');

-- The amount charged is always the booking total computed by the server.
CREATE FUNCTION check_payment_matches_booking() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
    v_total    bigint;
    v_currency char(3);
BEGIN
    SELECT total_amount, currency INTO v_total, v_currency FROM bookings WHERE id = NEW.booking_id;
    IF NEW.amount <> v_total OR NEW.currency <> v_currency THEN
        RAISE EXCEPTION 'payment amount % % does not match booking total % %', NEW.amount, NEW.currency, v_total, v_currency
            USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_payments_match_booking
    BEFORE INSERT OR UPDATE OF amount, currency, booking_id ON payments
    FOR EACH ROW EXECUTE FUNCTION check_payment_matches_booking();

-- Payment state machine: status never moves backwards (out-of-order webhooks are no-ops).
CREATE FUNCTION payment_transition_allowed(from_status text, to_status text) RETURNS boolean
LANGUAGE sql IMMUTABLE AS $$
    SELECT (from_status, to_status) IN (
        ('CREATED', 'AUTHORIZED'),
        ('CREATED', 'CAPTURED'),
        ('CREATED', 'FAILED'),
        ('AUTHORIZED', 'CAPTURED'),
        ('AUTHORIZED', 'FAILED'),
        ('CAPTURED', 'REFUNDED_PARTIAL'),
        ('CAPTURED', 'REFUNDED_FULL'),
        ('REFUNDED_PARTIAL', 'REFUNDED_FULL')
    );
$$;
CREATE FUNCTION enforce_payment_transition() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        IF NEW.status <> 'CREATED' THEN
            RAISE EXCEPTION 'new payments must start in CREATED' USING ERRCODE = 'check_violation';
        END IF;
    ELSIF NEW.status IS DISTINCT FROM OLD.status AND NOT payment_transition_allowed(OLD.status, NEW.status) THEN
        RAISE EXCEPTION 'invalid payment status transition % -> %', OLD.status, NEW.status
            USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_payments_transition
    BEFORE INSERT OR UPDATE OF status ON payments
    FOR EACH ROW EXECUTE FUNCTION enforce_payment_transition();

-- ---------------------------------------------------------------------------
-- payment_events: signature-verified provider webhooks, deduplicated by event id.
-- ---------------------------------------------------------------------------
CREATE TABLE payment_events (
    id                uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    provider          text        NOT NULL DEFAULT 'RAZORPAY',
    provider_event_id text        NOT NULL,
    event_type        text        NOT NULL,
    payment_id        uuid        REFERENCES payments (id) ON DELETE RESTRICT,
    -- Sanitised payload; nulled by the retention job after 2 years.
    payload           jsonb,
    received_at       timestamptz NOT NULL DEFAULT now(),
    processed_at      timestamptz,
    processing_error  text,
    attempts          integer     NOT NULL DEFAULT 0,

    CONSTRAINT ux_payment_events_provider_event UNIQUE (provider, provider_event_id),
    CONSTRAINT ck_payment_events_provider CHECK (provider = 'RAZORPAY'),
    CONSTRAINT ck_payment_events_type CHECK (event_type ~ '^[a-z_]+(\.[a-z_]+)+$'),
    CONSTRAINT ck_payment_events_payload CHECK (payload IS NULL OR jsonb_typeof(payload) = 'object'),
    CONSTRAINT ck_payment_events_attempts CHECK (attempts >= 0)
);
-- Worker: events awaiting processing.
CREATE INDEX ix_payment_events_unprocessed ON payment_events (received_at) WHERE processed_at IS NULL;
CREATE INDEX ix_payment_events_payment ON payment_events (payment_id, received_at) WHERE payment_id IS NOT NULL;

-- Events are evidence: identity and content cannot change, rows cannot be
-- deleted. Processing bookkeeping may be updated and the payload may be nulled.
CREATE FUNCTION guard_payment_events() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'payment_events rows cannot be deleted' USING ERRCODE = 'insufficient_privilege';
    END IF;
    IF (NEW.id, NEW.provider, NEW.provider_event_id, NEW.event_type, NEW.received_at)
       IS DISTINCT FROM (OLD.id, OLD.provider, OLD.provider_event_id, OLD.event_type, OLD.received_at)
       OR (NEW.payment_id IS DISTINCT FROM OLD.payment_id AND OLD.payment_id IS NOT NULL)
       OR (NEW.payload IS NOT NULL AND NEW.payload IS DISTINCT FROM OLD.payload) THEN
        RAISE EXCEPTION 'payment_events are immutable evidence' USING ERRCODE = 'insufficient_privilege';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_payment_events_guard
    BEFORE UPDATE OR DELETE ON payment_events
    FOR EACH ROW EXECUTE FUNCTION guard_payment_events();

-- ---------------------------------------------------------------------------
-- refunds
-- ---------------------------------------------------------------------------
CREATE TABLE refunds (
    id                 uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    payment_id         uuid        NOT NULL,
    booking_id         uuid        NOT NULL,
    provider_refund_id text,
    amount             bigint      NOT NULL,
    currency           char(3)     NOT NULL DEFAULT 'INR',
    reason_code        text        NOT NULL,
    reason_note        text,
    status             text        NOT NULL DEFAULT 'REQUESTED',
    requested_by       uuid        REFERENCES users (id) ON DELETE SET NULL,
    idempotency_key    text        NOT NULL,
    processed_at       timestamptz,
    failed_at          timestamptz,
    failure_reason     text,
    created_at         timestamptz NOT NULL DEFAULT now(),
    updated_at         timestamptz NOT NULL DEFAULT now(),

    -- The refund's booking must be the payment's booking.
    CONSTRAINT fk_refunds_payment_booking FOREIGN KEY (payment_id, booking_id)
        REFERENCES payments (id, booking_id) ON DELETE RESTRICT,
    CONSTRAINT ux_refunds_provider_refund UNIQUE (provider_refund_id),
    CONSTRAINT ux_refunds_idempotency UNIQUE (idempotency_key),
    CONSTRAINT ck_refunds_amount CHECK (amount > 0),
    CONSTRAINT ck_refunds_currency CHECK (currency = 'INR'),
    CONSTRAINT ck_refunds_reason_code CHECK (reason_code IN
        ('CLIENT_CANCEL', 'LAWYER_CANCEL', 'LAWYER_NO_SHOW', 'ADMIN', 'LATE_CAPTURE_CONFLICT', 'AMOUNT_MISMATCH', 'DISPUTE', 'TECHNICAL_FAILURE')),
    CONSTRAINT ck_refunds_reason_note CHECK (reason_note IS NULL OR length(reason_note) <= 1000),
    CONSTRAINT ck_refunds_status CHECK (status IN ('REQUESTED', 'INITIATED', 'PROCESSED', 'FAILED')),
    CONSTRAINT ck_refunds_processed CHECK (status <> 'PROCESSED' OR processed_at IS NOT NULL),
    CONSTRAINT ck_refunds_failed CHECK (status <> 'FAILED' OR (failed_at IS NOT NULL AND failure_reason IS NOT NULL)),
    CONSTRAINT ck_refunds_admin_requester CHECK (reason_code <> 'ADMIN' OR requested_by IS NOT NULL),
    CONSTRAINT ck_refunds_idempotency_key CHECK (length(idempotency_key) BETWEEN 8 AND 128)
);
CREATE INDEX ix_refunds_payment ON refunds (payment_id);
CREATE INDEX ix_refunds_booking ON refunds (booking_id);
-- Worker / admin: refunds in flight.
CREATE INDEX ix_refunds_in_flight ON refunds (status, created_at) WHERE status IN ('REQUESTED', 'INITIATED');
SELECT attach_updated_at_trigger('refunds');

-- Total refunded can never exceed the captured amount. The payment row is
-- locked so concurrent refunds for the same payment are serialised.
CREATE FUNCTION check_refund_total() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
    v_payment_amount bigint;
    v_payment_status text;
    v_already        bigint;
BEGIN
    SELECT amount, status INTO v_payment_amount, v_payment_status
      FROM payments WHERE id = NEW.payment_id FOR UPDATE;

    IF TG_OP = 'INSERT' AND v_payment_status NOT IN ('CAPTURED', 'REFUNDED_PARTIAL') THEN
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
CREATE TRIGGER trg_refunds_total
    BEFORE INSERT OR UPDATE OF amount, status, payment_id ON refunds
    FOR EACH ROW EXECUTE FUNCTION check_refund_total();

COMMIT;
