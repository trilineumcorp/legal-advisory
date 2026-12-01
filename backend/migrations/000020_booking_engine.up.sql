-- 000020_booking_engine: the booking state machine used by the booking
-- engine (docs/BOOKINGS.md), with lawyer acceptance, rescheduling and refunds.
--
-- Statuses:
--   PENDING              slot held, waiting for payment to start
--   PAYMENT_PENDING      payment started with the provider
--   CONFIRMED            paid; waiting for the lawyer to accept
--   ACCEPTED             lawyer accepted
--   REJECTED             lawyer rejected (refund follows if paid)
--   RESCHEDULE_REQUESTED a party proposed a new time; the other must answer
--   IN_PROGRESS          consultation started
--   COMPLETED            consultation finished
--   CANCELLED            cancelled by a party, an admin or the system (hold expiry)
--   NO_SHOW              a party did not attend
--   REFUND_PENDING       money is owed back to the client
--   REFUNDED             refund completed

BEGIN;

ALTER TABLE bookings
    DROP CONSTRAINT ex_bookings_no_overlap,
    DROP CONSTRAINT ck_bookings_status,
    DROP CONSTRAINT ck_bookings_hold,
    DROP CONSTRAINT ck_bookings_cancelled;
DROP INDEX ix_bookings_hold_expiry;
DROP INDEX ix_bookings_active_end;
DROP INDEX ix_bookings_active_start;

ALTER TABLE bookings
    ADD COLUMN cancelled_by_role        text,
    ADD COLUMN refund_amount            bigint NOT NULL DEFAULT 0,
    ADD COLUMN refunded_at              timestamptz,
    ADD COLUMN paid_at                  timestamptz,
    ADD COLUMN payment_reference        text,
    ADD COLUMN accept_by                timestamptz,
    ADD COLUMN accepted_at              timestamptz,
    ADD COLUMN rejected_at              timestamptz,
    ADD COLUMN rejection_reason         text,
    ADD COLUMN started_at               timestamptz,
    ADD COLUMN reschedule_count         smallint NOT NULL DEFAULT 0,
    ADD COLUMN reschedule_period        tstzrange,
    ADD COLUMN reschedule_requested_by  text,
    ADD COLUMN reschedule_requested_at  timestamptz,
    ADD COLUMN reschedule_reason        text,
    ADD COLUMN status_before_reschedule text;

-- Existing rows (development data only) move to the new statuses. The
-- transition trigger is bypassed for this one-off mapping.
ALTER TABLE bookings DISABLE TRIGGER trg_bookings_transition;
UPDATE bookings SET
    cancelled_by_role = CASE status WHEN 'CANCELLED_BY_CLIENT' THEN 'CLIENT' WHEN 'CANCELLED_BY_LAWYER' THEN 'LAWYER'
                                    WHEN 'CANCELLED_BY_ADMIN' THEN 'ADMIN' WHEN 'EXPIRED' THEN 'SYSTEM'
                                    -- e.g. a refunded booking that was cancelled earlier: who is unknown
                                    ELSE CASE WHEN cancelled_at IS NOT NULL THEN 'SYSTEM' END END,
    cancelled_at = CASE WHEN status IN ('EXPIRED', 'CANCELLED_BY_CLIENT', 'CANCELLED_BY_LAWYER', 'CANCELLED_BY_ADMIN')
                        THEN coalesce(cancelled_at, updated_at) ELSE cancelled_at END,
    -- Statuses past payment imply the booking was paid.
    paid_at = CASE WHEN status IN ('CONFIRMED', 'IN_PROGRESS', 'COMPLETED', 'NO_SHOW_CLIENT', 'NO_SHOW_LAWYER', 'DISPUTED', 'REFUNDED')
                   THEN created_at END,
    refund_amount = CASE WHEN status = 'REFUNDED' THEN total_amount ELSE 0 END,
    refunded_at = CASE WHEN status = 'REFUNDED' THEN updated_at END,
    status = CASE status
        WHEN 'PENDING_PAYMENT' THEN 'PENDING'
        WHEN 'EXPIRED' THEN 'CANCELLED'
        WHEN 'CANCELLED_BY_CLIENT' THEN 'CANCELLED'
        WHEN 'CANCELLED_BY_LAWYER' THEN 'CANCELLED'
        WHEN 'CANCELLED_BY_ADMIN' THEN 'CANCELLED'
        WHEN 'NO_SHOW_CLIENT' THEN 'NO_SHOW'
        WHEN 'NO_SHOW_LAWYER' THEN 'NO_SHOW'
        WHEN 'DISPUTED' THEN 'COMPLETED'
        ELSE status END;
ALTER TABLE bookings ENABLE TRIGGER trg_bookings_transition;

ALTER TABLE bookings ALTER COLUMN status SET DEFAULT 'PENDING';

ALTER TABLE bookings
    ADD CONSTRAINT ck_bookings_status CHECK (status IN (
        'PENDING', 'PAYMENT_PENDING', 'CONFIRMED', 'ACCEPTED', 'REJECTED', 'RESCHEDULE_REQUESTED',
        'IN_PROGRESS', 'COMPLETED', 'CANCELLED', 'NO_SHOW', 'REFUND_PENDING', 'REFUNDED')),
    ADD CONSTRAINT ck_bookings_hold CHECK (status NOT IN ('PENDING', 'PAYMENT_PENDING') OR hold_expires_at IS NOT NULL),
    ADD CONSTRAINT ck_bookings_cancelled CHECK (
        (status <> 'CANCELLED' OR cancelled_at IS NOT NULL)
        AND (cancelled_at IS NULL) = (cancelled_by_role IS NULL)),
    ADD CONSTRAINT ck_bookings_cancelled_by CHECK (cancelled_by_role IS NULL OR cancelled_by_role IN ('CLIENT', 'LAWYER', 'ADMIN', 'SYSTEM')),
    ADD CONSTRAINT ck_bookings_paid CHECK (
        status NOT IN ('CONFIRMED', 'ACCEPTED', 'RESCHEDULE_REQUESTED', 'IN_PROGRESS') OR paid_at IS NOT NULL),
    ADD CONSTRAINT ck_bookings_refund CHECK (
        refund_amount BETWEEN 0 AND total_amount
        AND (status NOT IN ('REFUND_PENDING', 'REFUNDED') OR refund_amount > 0)
        AND (status <> 'REFUNDED' OR refunded_at IS NOT NULL)),
    ADD CONSTRAINT ck_bookings_rejected CHECK (status <> 'REJECTED' OR rejected_at IS NOT NULL),
    ADD CONSTRAINT ck_bookings_rejection_reason CHECK (rejection_reason IS NULL OR length(rejection_reason) <= 1000),
    ADD CONSTRAINT ck_bookings_payment_reference CHECK (payment_reference IS NULL OR length(payment_reference) <= 100),
    ADD CONSTRAINT ck_bookings_reschedule CHECK (
        (status = 'RESCHEDULE_REQUESTED') = (reschedule_period IS NOT NULL)
        AND (reschedule_period IS NULL) = (reschedule_requested_by IS NULL)
        AND (reschedule_requested_by IS NULL OR reschedule_requested_by IN ('CLIENT', 'LAWYER'))
        AND (status <> 'RESCHEDULE_REQUESTED' OR status_before_reschedule IN ('CONFIRMED', 'ACCEPTED'))
        AND reschedule_count BETWEEN 0 AND 3),
    ADD CONSTRAINT ck_bookings_reschedule_reason CHECK (reschedule_reason IS NULL OR length(reschedule_reason) <= 500),
    -- Double-booking prevention: no two bookings that hold time overlap.
    -- Concurrent writers are serialised by the index; the loser gets 23P01.
    ADD CONSTRAINT ex_bookings_no_overlap EXCLUDE USING gist (
        lawyer_id WITH =,
        blocking_period WITH &&
    ) WHERE (status IN ('PENDING', 'PAYMENT_PENDING', 'CONFIRMED', 'ACCEPTED', 'RESCHEDULE_REQUESTED', 'IN_PROGRESS'));

-- Expiry job: unpaid holds and unanswered paid bookings.
CREATE INDEX ix_bookings_hold_expiry ON bookings (hold_expires_at) WHERE status IN ('PENDING', 'PAYMENT_PENDING');
CREATE INDEX ix_bookings_accept_by ON bookings (accept_by) WHERE status = 'CONFIRMED';
-- Reminder / auto-complete / no-show jobs over upcoming and running bookings.
CREATE INDEX ix_bookings_active_end ON bookings (upper(scheduled_period))
    WHERE status IN ('CONFIRMED', 'ACCEPTED', 'RESCHEDULE_REQUESTED', 'IN_PROGRESS');
CREATE INDEX ix_bookings_active_start ON bookings (lower(scheduled_period)) WHERE status IN ('CONFIRMED', 'ACCEPTED');
-- Refund worker.
CREATE INDEX ix_bookings_refund_pending ON bookings (updated_at) WHERE status = 'REFUND_PENDING';

-- The state machine. Every change of status must be listed here; the
-- application mirrors it (bookings.Transitions) and a test checks they agree.
CREATE OR REPLACE FUNCTION booking_transition_allowed(from_status text, to_status text) RETURNS boolean
LANGUAGE sql IMMUTABLE AS $$
    SELECT (from_status, to_status) IN (
        ('PENDING', 'PAYMENT_PENDING'),
        ('PENDING', 'CONFIRMED'),
        ('PENDING', 'CANCELLED'),
        ('PENDING', 'REJECTED'),
        ('PAYMENT_PENDING', 'CONFIRMED'),
        ('PAYMENT_PENDING', 'PENDING'),
        ('PAYMENT_PENDING', 'CANCELLED'),
        ('PAYMENT_PENDING', 'REJECTED'),
        ('CONFIRMED', 'ACCEPTED'),
        ('CONFIRMED', 'REJECTED'),
        ('CONFIRMED', 'CANCELLED'),
        ('CONFIRMED', 'RESCHEDULE_REQUESTED'),
        ('ACCEPTED', 'IN_PROGRESS'),
        ('ACCEPTED', 'CANCELLED'),
        ('ACCEPTED', 'RESCHEDULE_REQUESTED'),
        ('ACCEPTED', 'NO_SHOW'),
        ('RESCHEDULE_REQUESTED', 'CONFIRMED'),
        ('RESCHEDULE_REQUESTED', 'ACCEPTED'),
        ('RESCHEDULE_REQUESTED', 'CANCELLED'),
        ('IN_PROGRESS', 'COMPLETED'),
        ('IN_PROGRESS', 'NO_SHOW'),
        ('REJECTED', 'REFUND_PENDING'),
        ('CANCELLED', 'REFUND_PENDING'),
        ('NO_SHOW', 'REFUND_PENDING'),
        ('REFUND_PENDING', 'REFUNDED')
    );
$$;

CREATE OR REPLACE FUNCTION enforce_booking_transition() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        IF NEW.status <> 'PENDING' THEN
            RAISE EXCEPTION 'new bookings must start in PENDING (got %)', NEW.status
                USING ERRCODE = 'check_violation';
        END IF;
    ELSIF NEW.status IS DISTINCT FROM OLD.status
          AND NOT booking_transition_allowed(OLD.status, NEW.status) THEN
        RAISE EXCEPTION 'invalid booking status transition % -> %', OLD.status, NEW.status
            USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$$;

-- Money and parties never change. The schedule changes only when a
-- reschedule request is accepted (RESCHEDULE_REQUESTED -> CONFIRMED/ACCEPTED).
CREATE OR REPLACE FUNCTION forbid_booking_term_changes() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    IF (NEW.client_id, NEW.lawyer_id, NEW.lawyer_service_id,
        NEW.price_amount, NEW.platform_fee_amount, NEW.tax_amount, NEW.total_amount, NEW.currency,
        NEW.commission_rate_bps, NEW.reference, NEW.idempotency_key)
       IS DISTINCT FROM
       (OLD.client_id, OLD.lawyer_id, OLD.lawyer_service_id,
        OLD.price_amount, OLD.platform_fee_amount, OLD.tax_amount, OLD.total_amount, OLD.currency,
        OLD.commission_rate_bps, OLD.reference, OLD.idempotency_key) THEN
        RAISE EXCEPTION 'booking parties and price are immutable'
            USING ERRCODE = 'insufficient_privilege';
    END IF;
    IF (NEW.scheduled_period, NEW.blocking_period) IS DISTINCT FROM (OLD.scheduled_period, OLD.blocking_period)
       AND NOT (OLD.status = 'RESCHEDULE_REQUESTED' AND NEW.status IN ('CONFIRMED', 'ACCEPTED')) THEN
        RAISE EXCEPTION 'a booking''s time changes only by an accepted reschedule'
            USING ERRCODE = 'insufficient_privilege';
    END IF;
    IF NEW.scheduled_period IS DISTINCT FROM OLD.scheduled_period
       AND upper(NEW.scheduled_period) - lower(NEW.scheduled_period)
           <> upper(OLD.scheduled_period) - lower(OLD.scheduled_period) THEN
        RAISE EXCEPTION 'rescheduling cannot change the consultation length'
            USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$$;

COMMIT;
