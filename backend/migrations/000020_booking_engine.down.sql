BEGIN;

ALTER TABLE bookings
    DROP CONSTRAINT ex_bookings_no_overlap,
    DROP CONSTRAINT ck_bookings_status,
    DROP CONSTRAINT ck_bookings_hold,
    DROP CONSTRAINT ck_bookings_cancelled,
    DROP CONSTRAINT ck_bookings_cancelled_by,
    DROP CONSTRAINT ck_bookings_paid,
    DROP CONSTRAINT ck_bookings_refund,
    DROP CONSTRAINT ck_bookings_rejected,
    DROP CONSTRAINT ck_bookings_rejection_reason,
    DROP CONSTRAINT ck_bookings_payment_reference,
    DROP CONSTRAINT ck_bookings_reschedule,
    DROP CONSTRAINT ck_bookings_reschedule_reason;
DROP INDEX ix_bookings_hold_expiry;
DROP INDEX ix_bookings_accept_by;
DROP INDEX ix_bookings_active_end;
DROP INDEX ix_bookings_active_start;
DROP INDEX ix_bookings_refund_pending;

ALTER TABLE bookings DISABLE TRIGGER trg_bookings_transition;
UPDATE bookings SET status = CASE status
    WHEN 'PENDING' THEN 'PENDING_PAYMENT'
    WHEN 'PAYMENT_PENDING' THEN 'PENDING_PAYMENT'
    WHEN 'ACCEPTED' THEN 'CONFIRMED'
    WHEN 'RESCHEDULE_REQUESTED' THEN 'CONFIRMED'
    WHEN 'REJECTED' THEN 'CANCELLED_BY_LAWYER'
    WHEN 'CANCELLED' THEN CASE cancelled_by_role WHEN 'LAWYER' THEN 'CANCELLED_BY_LAWYER' WHEN 'ADMIN' THEN 'CANCELLED_BY_ADMIN'
                                                 WHEN 'SYSTEM' THEN 'EXPIRED' ELSE 'CANCELLED_BY_CLIENT' END
    WHEN 'NO_SHOW' THEN 'NO_SHOW_CLIENT'
    WHEN 'REFUND_PENDING' THEN 'CANCELLED_BY_CLIENT'
    ELSE status END,
    cancelled_at = CASE WHEN status IN ('REJECTED', 'REFUND_PENDING') THEN coalesce(cancelled_at, updated_at) ELSE cancelled_at END;
ALTER TABLE bookings ENABLE TRIGGER trg_bookings_transition;
ALTER TABLE bookings ALTER COLUMN status SET DEFAULT 'PENDING_PAYMENT';

ALTER TABLE bookings
    DROP COLUMN cancelled_by_role, DROP COLUMN refund_amount, DROP COLUMN refunded_at, DROP COLUMN paid_at,
    DROP COLUMN payment_reference, DROP COLUMN accept_by, DROP COLUMN accepted_at, DROP COLUMN rejected_at,
    DROP COLUMN rejection_reason, DROP COLUMN started_at, DROP COLUMN reschedule_count, DROP COLUMN reschedule_period,
    DROP COLUMN reschedule_requested_by, DROP COLUMN reschedule_requested_at, DROP COLUMN reschedule_reason,
    DROP COLUMN status_before_reschedule;

ALTER TABLE bookings
    ADD CONSTRAINT ck_bookings_status CHECK (status IN (
        'PENDING_PAYMENT', 'CONFIRMED', 'IN_PROGRESS', 'COMPLETED', 'EXPIRED',
        'CANCELLED_BY_CLIENT', 'CANCELLED_BY_LAWYER', 'CANCELLED_BY_ADMIN',
        'NO_SHOW_CLIENT', 'NO_SHOW_LAWYER', 'DISPUTED', 'REFUNDED')),
    ADD CONSTRAINT ck_bookings_hold CHECK (status <> 'PENDING_PAYMENT' OR hold_expires_at IS NOT NULL),
    ADD CONSTRAINT ck_bookings_cancelled CHECK (
        status NOT IN ('CANCELLED_BY_CLIENT', 'CANCELLED_BY_LAWYER', 'CANCELLED_BY_ADMIN') OR cancelled_at IS NOT NULL),
    ADD CONSTRAINT ex_bookings_no_overlap EXCLUDE USING gist (lawyer_id WITH =, blocking_period WITH &&)
        WHERE (status IN ('PENDING_PAYMENT', 'CONFIRMED', 'IN_PROGRESS'));

CREATE INDEX ix_bookings_hold_expiry ON bookings (hold_expires_at) WHERE status = 'PENDING_PAYMENT';
CREATE INDEX ix_bookings_active_end ON bookings (upper(scheduled_period)) WHERE status IN ('CONFIRMED', 'IN_PROGRESS');
CREATE INDEX ix_bookings_active_start ON bookings (lower(scheduled_period)) WHERE status = 'CONFIRMED';

CREATE OR REPLACE FUNCTION booking_transition_allowed(from_status text, to_status text) RETURNS boolean
LANGUAGE sql IMMUTABLE AS $$
    SELECT (from_status, to_status) IN (
        ('PENDING_PAYMENT', 'CONFIRMED'), ('PENDING_PAYMENT', 'EXPIRED'), ('PENDING_PAYMENT', 'CANCELLED_BY_CLIENT'),
        ('PENDING_PAYMENT', 'CANCELLED_BY_ADMIN'), ('EXPIRED', 'CONFIRMED'), ('CONFIRMED', 'IN_PROGRESS'),
        ('CONFIRMED', 'COMPLETED'), ('CONFIRMED', 'CANCELLED_BY_CLIENT'), ('CONFIRMED', 'CANCELLED_BY_LAWYER'),
        ('CONFIRMED', 'CANCELLED_BY_ADMIN'), ('CONFIRMED', 'NO_SHOW_CLIENT'), ('CONFIRMED', 'NO_SHOW_LAWYER'),
        ('IN_PROGRESS', 'COMPLETED'), ('IN_PROGRESS', 'NO_SHOW_CLIENT'), ('IN_PROGRESS', 'NO_SHOW_LAWYER'),
        ('IN_PROGRESS', 'CANCELLED_BY_ADMIN'), ('COMPLETED', 'DISPUTED'), ('NO_SHOW_CLIENT', 'DISPUTED'),
        ('NO_SHOW_LAWYER', 'DISPUTED'), ('DISPUTED', 'COMPLETED'), ('DISPUTED', 'REFUNDED'));
$$;

CREATE OR REPLACE FUNCTION enforce_booking_transition() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        IF NEW.status <> 'PENDING_PAYMENT' THEN
            RAISE EXCEPTION 'new bookings must start in PENDING_PAYMENT (got %)', NEW.status USING ERRCODE = 'check_violation';
        END IF;
    ELSIF NEW.status IS DISTINCT FROM OLD.status AND NOT booking_transition_allowed(OLD.status, NEW.status) THEN
        RAISE EXCEPTION 'invalid booking status transition % -> %', OLD.status, NEW.status USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION forbid_booking_term_changes() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    IF (NEW.client_id, NEW.lawyer_id, NEW.lawyer_service_id, NEW.scheduled_period, NEW.blocking_period,
        NEW.price_amount, NEW.platform_fee_amount, NEW.tax_amount, NEW.total_amount, NEW.currency,
        NEW.commission_rate_bps, NEW.reference, NEW.idempotency_key)
       IS DISTINCT FROM
       (OLD.client_id, OLD.lawyer_id, OLD.lawyer_service_id, OLD.scheduled_period, OLD.blocking_period,
        OLD.price_amount, OLD.platform_fee_amount, OLD.tax_amount, OLD.total_amount, OLD.currency,
        OLD.commission_rate_bps, OLD.reference, OLD.idempotency_key) THEN
        RAISE EXCEPTION 'booking terms (parties, schedule, price) are immutable' USING ERRCODE = 'insufficient_privilege';
    END IF;
    RETURN NEW;
END;
$$;

COMMIT;
