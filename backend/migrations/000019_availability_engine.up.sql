-- 000019_availability_engine: date-specific schedules, public holidays, slot
-- interval and the default cancellation policy needed to create bookings.
-- Owning modules: availability (lawyer_date_overrides, public_holidays),
-- lawyers (lawyer_profiles columns), bookings (cancellation_policies seed).

BEGIN;

-- A date in the lawyer's own time zone either has custom hours (replacing the
-- weekly hours for that date) or is blocked entirely (leave, court day).
CREATE TABLE lawyer_date_overrides (
    id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    lawyer_id  uuid        NOT NULL REFERENCES lawyer_profiles (id) ON DELETE CASCADE,
    date       date        NOT NULL,
    kind       text        NOT NULL,
    -- CUSTOM: [[start_minute, end_minute], ...] sorted, non-overlapping, end exclusive.
    hours      jsonb       NOT NULL DEFAULT '[]',
    reason     text,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),

    CONSTRAINT ux_lawyer_date_overrides UNIQUE (lawyer_id, date),
    CONSTRAINT ck_lawyer_date_overrides_kind CHECK (kind IN ('CUSTOM', 'BLOCKED')),
    CONSTRAINT ck_lawyer_date_overrides_hours CHECK (
        jsonb_typeof(hours) = 'array'
        AND (kind = 'BLOCKED') = (jsonb_array_length(hours) = 0)
        AND jsonb_array_length(hours) <= 12),
    CONSTRAINT ck_lawyer_date_overrides_reason CHECK (reason IS NULL OR length(reason) <= 200)
);
SELECT attach_updated_at_trigger('lawyer_date_overrides');

-- Public holidays maintained by admins. state_code NULL = national; otherwise
-- an ISO 3166-2:IN code matched against a lawyer's states of practice.
CREATE TABLE public_holidays (
    id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    date       date        NOT NULL,
    name       text        NOT NULL,
    state_code text,
    created_by uuid        REFERENCES users (id) ON DELETE SET NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),

    CONSTRAINT ck_public_holidays_name CHECK (length(btrim(name)) BETWEEN 1 AND 100),
    CONSTRAINT ck_public_holidays_state CHECK (state_code IS NULL OR state_code ~ '^IN-[A-Z]{2}$')
);
CREATE UNIQUE INDEX ux_public_holidays_date_state ON public_holidays (date, coalesce(state_code, ''));
SELECT attach_updated_at_trigger('public_holidays');

-- Fixed-date national holidays (gazetted). Other holidays are added by admins.
INSERT INTO public_holidays (date, name) VALUES
    ('2026-01-26', 'Republic Day'), ('2026-08-15', 'Independence Day'), ('2026-10-02', 'Gandhi Jayanti'),
    ('2027-01-26', 'Republic Day'), ('2027-08-15', 'Independence Day'), ('2027-10-02', 'Gandhi Jayanti')
ON CONFLICT DO NOTHING;

ALTER TABLE lawyer_profiles
    -- Spacing of slot start times on the lawyer's local clock.
    ADD COLUMN slot_interval_minutes smallint NOT NULL DEFAULT 15,
    -- Opt in to public holidays (national + states of practice).
    ADD COLUMN observe_public_holidays boolean NOT NULL DEFAULT false,
    ADD CONSTRAINT ck_lawyer_profiles_slot_interval CHECK (slot_interval_minutes IN (15, 30, 60));

-- Default cancellation policy snapshotted into every booking. PLACEHOLDER
-- tiers pending decision D-04: full refund 24 h before, half 2 h before.
INSERT INTO cancellation_policies (name, rules, is_default)
SELECT 'Standard',
       '[{"min_hours_before": 24, "refund_bps": 10000}, {"min_hours_before": 2, "refund_bps": 5000}, {"min_hours_before": 0, "refund_bps": 0}]',
       true
 WHERE NOT EXISTS (SELECT 1 FROM cancellation_policies WHERE is_default);

-- Whole-day blocks never overlap bookings; enforced in the application under
-- the per-lawyer calendar lock. Booking overlap itself is enforced by
-- ex_bookings_no_overlap (000006).

COMMIT;
