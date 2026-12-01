-- 000005_availability: weekly availability rules and date-specific overrides.
-- Owning module: availability. Bookable slots are computed, not stored:
--   slots = weekly rules + EXTRA overrides - BLOCKED overrides - active bookings.

BEGIN;

CREATE TABLE lawyer_availability (
    id             uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    lawyer_id      uuid        NOT NULL REFERENCES lawyer_profiles (id) ON DELETE CASCADE,
    -- ISO weekday: 1 = Monday ... 7 = Sunday (matches EXTRACT(isodow)).
    weekday        smallint    NOT NULL,
    -- Minutes since local midnight in `timezone`; end is exclusive.
    start_minute   smallint    NOT NULL,
    end_minute     smallint    NOT NULL,
    timezone       text        NOT NULL,
    effective_from date,
    effective_to   date,
    created_at     timestamptz NOT NULL DEFAULT now(),
    updated_at     timestamptz NOT NULL DEFAULT now(),

    CONSTRAINT ck_lawyer_availability_weekday CHECK (weekday BETWEEN 1 AND 7),
    CONSTRAINT ck_lawyer_availability_minutes CHECK (start_minute >= 0 AND end_minute <= 1440 AND start_minute < end_minute),
    CONSTRAINT ck_lawyer_availability_timezone CHECK (timezone ~ '^[A-Za-z_]+(/[A-Za-z0-9_+-]+)*$'),
    CONSTRAINT ck_lawyer_availability_effective CHECK (effective_from IS NULL OR effective_to IS NULL OR effective_from <= effective_to),
    -- No overlapping rules for the same lawyer, weekday and effective period.
    CONSTRAINT ex_lawyer_availability_no_overlap EXCLUDE USING gist (
        lawyer_id WITH =,
        weekday WITH =,
        int4range(start_minute, end_minute) WITH &&,
        daterange(effective_from, effective_to, '[]') WITH &&
    )
);
SELECT attach_updated_at_trigger('lawyer_availability');

-- Absolute (UTC) overrides: BLOCKED removes availability, EXTRA adds it.
CREATE TABLE lawyer_time_slots (
    id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    lawyer_id  uuid        NOT NULL REFERENCES lawyer_profiles (id) ON DELETE CASCADE,
    kind       text        NOT NULL,
    period     tstzrange   NOT NULL,
    reason     text,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),

    CONSTRAINT ck_lawyer_time_slots_kind CHECK (kind IN ('BLOCKED', 'EXTRA')),
    CONSTRAINT ck_lawyer_time_slots_period CHECK (
        NOT isempty(period) AND lower_inc(period) AND NOT upper_inc(period)
        AND NOT lower_inf(period) AND NOT upper_inf(period)
        AND upper(period) - lower(period) <= interval '31 days'),
    CONSTRAINT ck_lawyer_time_slots_reason CHECK (reason IS NULL OR length(reason) <= 500),
    -- Overrides of the same kind must not overlap; slot computation queries
    -- by (lawyer_id, period) and this GiST index serves those lookups.
    CONSTRAINT ex_lawyer_time_slots_no_overlap EXCLUDE USING gist (lawyer_id WITH =, kind WITH =, period WITH &&)
);
SELECT attach_updated_at_trigger('lawyer_time_slots');

COMMIT;
