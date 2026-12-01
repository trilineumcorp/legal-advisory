-- 000006_bookings: cancellation policies, bookings, status history, consultation sessions.
-- Owning modules: bookings (cancellation_policies, bookings, booking_status_history),
--                 consultations (consultation_sessions).

BEGIN;

CREATE TABLE cancellation_policies (
    id             uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    name           text        NOT NULL,
    -- Ordered tiers: [{"min_hours_before": 24, "refund_bps": 10000}, ...]
    rules          jsonb       NOT NULL,
    is_default     boolean     NOT NULL DEFAULT false,
    effective_from timestamptz NOT NULL DEFAULT now(),
    created_by     uuid        REFERENCES users (id) ON DELETE SET NULL,
    created_at     timestamptz NOT NULL DEFAULT now(),
    updated_at     timestamptz NOT NULL DEFAULT now(),

    CONSTRAINT ck_cancellation_policies_name CHECK (length(btrim(name)) BETWEEN 1 AND 100),
    CONSTRAINT ck_cancellation_policies_rules CHECK (jsonb_typeof(rules) = 'array' AND jsonb_array_length(rules) > 0)
);
CREATE UNIQUE INDEX ux_cancellation_policies_default ON cancellation_policies (is_default) WHERE is_default;
SELECT attach_updated_at_trigger('cancellation_policies');

-- Rules of a policy that bookings may reference are immutable; publish a new policy instead.
CREATE FUNCTION forbid_policy_rule_changes() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    IF NEW.rules IS DISTINCT FROM OLD.rules THEN
        RAISE EXCEPTION 'cancellation policy rules are immutable; create a new policy'
            USING ERRCODE = 'insufficient_privilege';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_cancellation_policies_immutable_rules
    BEFORE UPDATE ON cancellation_policies
    FOR EACH ROW EXECUTE FUNCTION forbid_policy_rule_changes();

-- ---------------------------------------------------------------------------
-- bookings
-- ---------------------------------------------------------------------------
CREATE TABLE bookings (
    id                           uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    reference                    text        NOT NULL,
    client_id                    uuid        NOT NULL REFERENCES users (id) ON DELETE RESTRICT,
    lawyer_id                    uuid        NOT NULL REFERENCES lawyer_profiles (id) ON DELETE RESTRICT,
    lawyer_service_id            uuid        NOT NULL,
    service_snapshot             jsonb       NOT NULL,
    mode                         text        NOT NULL,
    -- [start, end) of the consultation.
    scheduled_period             tstzrange   NOT NULL,
    -- scheduled_period extended by the lawyer's buffer; used for overlap checks.
    blocking_period              tstzrange   NOT NULL,
    status                       text        NOT NULL DEFAULT 'PENDING_PAYMENT',
    hold_expires_at              timestamptz,
    -- Money in paise, all computed by the server.
    price_amount                 bigint      NOT NULL,
    platform_fee_amount          bigint      NOT NULL DEFAULT 0,
    tax_amount                   bigint      NOT NULL DEFAULT 0,
    total_amount                 bigint      NOT NULL,
    currency                     char(3)     NOT NULL DEFAULT 'INR',
    commission_rate_bps          integer     NOT NULL,
    -- Matter description, envelope-encrypted by the application.
    client_notes_enc             bytea,
    cancellation_policy_id       uuid        REFERENCES cancellation_policies (id) ON DELETE RESTRICT,
    cancellation_policy_snapshot jsonb       NOT NULL,
    cancelled_by                 uuid        REFERENCES users (id) ON DELETE SET NULL,
    cancelled_at                 timestamptz,
    cancellation_reason          text,
    completed_at                 timestamptz,
    idempotency_key              text        NOT NULL,
    created_at                   timestamptz NOT NULL DEFAULT now(),
    updated_at                   timestamptz NOT NULL DEFAULT now(),
    version                      integer     NOT NULL DEFAULT 1,

    CONSTRAINT ux_bookings_reference UNIQUE (reference),
    CONSTRAINT ux_bookings_idempotency UNIQUE (client_id, idempotency_key),
    -- Composite key targets so payments/reviews can prove who the parties are.
    CONSTRAINT ux_bookings_id_client UNIQUE (id, client_id),
    CONSTRAINT ux_bookings_id_parties UNIQUE (id, client_id, lawyer_id),
    -- The service must belong to the booked lawyer.
    CONSTRAINT fk_bookings_lawyer_service FOREIGN KEY (lawyer_service_id, lawyer_id)
        REFERENCES lawyer_services (id, lawyer_id) ON DELETE RESTRICT,

    CONSTRAINT ck_bookings_reference CHECK (reference ~ '^LA-BK-[0-9A-Z]{6,12}$'),
    CONSTRAINT ck_bookings_mode CHECK (mode IN ('VIDEO', 'AUDIO', 'CHAT', 'IN_PERSON')),
    CONSTRAINT ck_bookings_status CHECK (status IN (
        'PENDING_PAYMENT', 'CONFIRMED', 'IN_PROGRESS', 'COMPLETED', 'EXPIRED',
        'CANCELLED_BY_CLIENT', 'CANCELLED_BY_LAWYER', 'CANCELLED_BY_ADMIN',
        'NO_SHOW_CLIENT', 'NO_SHOW_LAWYER', 'DISPUTED', 'REFUNDED')),
    CONSTRAINT ck_bookings_scheduled_period CHECK (
        NOT isempty(scheduled_period) AND lower_inc(scheduled_period) AND NOT upper_inc(scheduled_period)
        AND NOT lower_inf(scheduled_period) AND NOT upper_inf(scheduled_period)
        AND upper(scheduled_period) - lower(scheduled_period) BETWEEN interval '15 minutes' AND interval '4 hours'),
    CONSTRAINT ck_bookings_blocking_period CHECK (
        blocking_period @> scheduled_period AND NOT upper_inf(blocking_period) AND NOT lower_inf(blocking_period)),
    CONSTRAINT ck_bookings_hold CHECK (status <> 'PENDING_PAYMENT' OR hold_expires_at IS NOT NULL),
    CONSTRAINT ck_bookings_money_non_negative CHECK (
        price_amount > 0 AND platform_fee_amount >= 0 AND tax_amount >= 0),
    CONSTRAINT ck_bookings_total CHECK (total_amount = price_amount + platform_fee_amount + tax_amount),
    CONSTRAINT ck_bookings_currency CHECK (currency = 'INR'),
    CONSTRAINT ck_bookings_commission CHECK (commission_rate_bps BETWEEN 0 AND 10000),
    CONSTRAINT ck_bookings_snapshots CHECK (
        jsonb_typeof(service_snapshot) = 'object' AND jsonb_typeof(cancellation_policy_snapshot) = 'array'),
    CONSTRAINT ck_bookings_cancelled CHECK (
        status NOT IN ('CANCELLED_BY_CLIENT', 'CANCELLED_BY_LAWYER', 'CANCELLED_BY_ADMIN') OR cancelled_at IS NOT NULL),
    CONSTRAINT ck_bookings_cancellation_reason CHECK (cancellation_reason IS NULL OR length(cancellation_reason) <= 1000),
    CONSTRAINT ck_bookings_completed CHECK (status <> 'COMPLETED' OR completed_at IS NOT NULL),
    CONSTRAINT ck_bookings_idempotency_key CHECK (length(idempotency_key) BETWEEN 8 AND 128),
    CONSTRAINT ck_bookings_version CHECK (version >= 1),

    -- Double-booking prevention: no two active bookings of a lawyer overlap.
    -- Concurrent inserts are serialised by the index; the loser gets SQLSTATE 23P01.
    CONSTRAINT ex_bookings_no_overlap EXCLUDE USING gist (
        lawyer_id WITH =,
        blocking_period WITH &&
    ) WHERE (status IN ('PENDING_PAYMENT', 'CONFIRMED', 'IN_PROGRESS'))
);

-- Client booking history (newest first).
CREATE INDEX ix_bookings_client_start ON bookings (client_id, lower(scheduled_period) DESC);
-- Lawyer schedule / booking list.
CREATE INDEX ix_bookings_lawyer_start ON bookings (lawyer_id, lower(scheduled_period) DESC);
-- Hold-expiry job.
CREATE INDEX ix_bookings_hold_expiry ON bookings (hold_expires_at) WHERE status = 'PENDING_PAYMENT';
-- Reminder / auto-complete / no-show jobs over upcoming and running bookings.
CREATE INDEX ix_bookings_active_end ON bookings (upper(scheduled_period)) WHERE status IN ('CONFIRMED', 'IN_PROGRESS');
CREATE INDEX ix_bookings_active_start ON bookings (lower(scheduled_period)) WHERE status = 'CONFIRMED';
-- Admin booking list filtered by status.
CREATE INDEX ix_bookings_status_created ON bookings (status, created_at DESC);
CREATE INDEX ix_bookings_service ON bookings (lawyer_service_id);

SELECT attach_updated_at_trigger('bookings');
CREATE TRIGGER trg_bookings_client_only
    BEFORE INSERT OR UPDATE OF client_id ON bookings
    FOR EACH ROW EXECUTE FUNCTION check_user_account_type('CLIENT', 'client_id');

-- Booking state machine (docs/ARCHITECTURE.md §4.2). New bookings always
-- start in PENDING_PAYMENT; any other transition must be listed here.
CREATE FUNCTION booking_transition_allowed(from_status text, to_status text) RETURNS boolean
LANGUAGE sql IMMUTABLE AS $$
    SELECT (from_status, to_status) IN (
        ('PENDING_PAYMENT', 'CONFIRMED'),
        ('PENDING_PAYMENT', 'EXPIRED'),
        ('PENDING_PAYMENT', 'CANCELLED_BY_CLIENT'),
        ('PENDING_PAYMENT', 'CANCELLED_BY_ADMIN'),
        -- A late payment capture may revive an expired hold if the slot is still free.
        ('EXPIRED', 'CONFIRMED'),
        ('CONFIRMED', 'IN_PROGRESS'),
        ('CONFIRMED', 'COMPLETED'),
        ('CONFIRMED', 'CANCELLED_BY_CLIENT'),
        ('CONFIRMED', 'CANCELLED_BY_LAWYER'),
        ('CONFIRMED', 'CANCELLED_BY_ADMIN'),
        ('CONFIRMED', 'NO_SHOW_CLIENT'),
        ('CONFIRMED', 'NO_SHOW_LAWYER'),
        ('IN_PROGRESS', 'COMPLETED'),
        ('IN_PROGRESS', 'NO_SHOW_CLIENT'),
        ('IN_PROGRESS', 'NO_SHOW_LAWYER'),
        ('IN_PROGRESS', 'CANCELLED_BY_ADMIN'),
        ('COMPLETED', 'DISPUTED'),
        ('NO_SHOW_CLIENT', 'DISPUTED'),
        ('NO_SHOW_LAWYER', 'DISPUTED'),
        ('DISPUTED', 'COMPLETED'),
        ('DISPUTED', 'REFUNDED')
    );
$$;

CREATE FUNCTION enforce_booking_transition() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        IF NEW.status <> 'PENDING_PAYMENT' THEN
            RAISE EXCEPTION 'new bookings must start in PENDING_PAYMENT (got %)', NEW.status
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
CREATE TRIGGER trg_bookings_transition
    BEFORE INSERT OR UPDATE OF status ON bookings
    FOR EACH ROW EXECUTE FUNCTION enforce_booking_transition();

-- Money and schedule are fixed once the booking exists (a new booking is
-- needed to reschedule), so payments always match what the client agreed to.
CREATE FUNCTION forbid_booking_term_changes() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    IF (NEW.client_id, NEW.lawyer_id, NEW.lawyer_service_id, NEW.scheduled_period, NEW.blocking_period,
        NEW.price_amount, NEW.platform_fee_amount, NEW.tax_amount, NEW.total_amount, NEW.currency,
        NEW.commission_rate_bps, NEW.reference, NEW.idempotency_key)
       IS DISTINCT FROM
       (OLD.client_id, OLD.lawyer_id, OLD.lawyer_service_id, OLD.scheduled_period, OLD.blocking_period,
        OLD.price_amount, OLD.platform_fee_amount, OLD.tax_amount, OLD.total_amount, OLD.currency,
        OLD.commission_rate_bps, OLD.reference, OLD.idempotency_key) THEN
        RAISE EXCEPTION 'booking terms (parties, schedule, price) are immutable'
            USING ERRCODE = 'insufficient_privilege';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_bookings_immutable_terms
    BEFORE UPDATE ON bookings
    FOR EACH ROW EXECUTE FUNCTION forbid_booking_term_changes();

-- Append-only audit trail of status changes, written by the application in
-- the same transaction as the status update.
CREATE TABLE booking_status_history (
    id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    booking_id  uuid        NOT NULL REFERENCES bookings (id) ON DELETE RESTRICT,
    from_status text,
    to_status   text        NOT NULL,
    actor_type  text        NOT NULL,
    actor_id    uuid        REFERENCES users (id) ON DELETE SET NULL,
    reason      text,
    metadata    jsonb       NOT NULL DEFAULT '{}',
    created_at  timestamptz NOT NULL DEFAULT now(),

    CONSTRAINT ck_booking_status_history_actor_type CHECK (actor_type IN ('CLIENT', 'LAWYER', 'ADMIN', 'SYSTEM')),
    CONSTRAINT ck_booking_status_history_actor CHECK (actor_type = 'SYSTEM' OR actor_id IS NOT NULL),
    CONSTRAINT ck_booking_status_history_reason CHECK (reason IS NULL OR length(reason) <= 1000),
    CONSTRAINT ck_booking_status_history_metadata CHECK (jsonb_typeof(metadata) = 'object')
);
CREATE INDEX ix_booking_status_history_booking ON booking_status_history (booking_id, created_at);
-- Note: no append-only trigger on DELETE/UPDATE because SET NULL on actor_id
-- (user anonymisation) is an UPDATE; integrity is enforced by grants and by the
-- trigger below, which only allows that single change.
CREATE FUNCTION forbid_status_history_edits() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'booking_status_history is append-only' USING ERRCODE = 'insufficient_privilege';
    END IF;
    IF (NEW.id, NEW.booking_id, NEW.from_status, NEW.to_status, NEW.actor_type, NEW.reason, NEW.metadata, NEW.created_at)
       IS DISTINCT FROM
       (OLD.id, OLD.booking_id, OLD.from_status, OLD.to_status, OLD.actor_type, OLD.reason, OLD.metadata, OLD.created_at)
       OR NEW.actor_id IS NOT NULL AND NEW.actor_id IS DISTINCT FROM OLD.actor_id THEN
        RAISE EXCEPTION 'booking_status_history is append-only' USING ERRCODE = 'insufficient_privilege';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_booking_status_history_append_only
    BEFORE UPDATE OR DELETE ON booking_status_history
    FOR EACH ROW EXECUTE FUNCTION forbid_status_history_edits();

-- ---------------------------------------------------------------------------
-- consultation_sessions (LiveKit room per booking)
-- ---------------------------------------------------------------------------
CREATE TABLE consultation_sessions (
    id                   uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    booking_id           uuid        NOT NULL REFERENCES bookings (id) ON DELETE RESTRICT,
    provider             text        NOT NULL DEFAULT 'LIVEKIT',
    room_name            text        NOT NULL,
    client_joined_at     timestamptz,
    lawyer_joined_at     timestamptz,
    client_left_at       timestamptz,
    lawyer_left_at       timestamptz,
    total_client_seconds integer     NOT NULL DEFAULT 0,
    total_lawyer_seconds integer     NOT NULL DEFAULT 0,
    ended_at             timestamptz,
    created_at           timestamptz NOT NULL DEFAULT now(),
    updated_at           timestamptz NOT NULL DEFAULT now(),

    CONSTRAINT ux_consultation_sessions_booking UNIQUE (booking_id),
    CONSTRAINT ux_consultation_sessions_room UNIQUE (room_name),
    CONSTRAINT ck_consultation_sessions_provider CHECK (provider = 'LIVEKIT'),
    CONSTRAINT ck_consultation_sessions_room CHECK (room_name ~ '^bk_[0-9a-f-]{36}$'),
    CONSTRAINT ck_consultation_sessions_seconds CHECK (total_client_seconds >= 0 AND total_lawyer_seconds >= 0)
);
SELECT attach_updated_at_trigger('consultation_sessions');

COMMIT;
