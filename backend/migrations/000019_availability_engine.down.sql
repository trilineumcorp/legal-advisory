BEGIN;

DELETE FROM cancellation_policies c
 WHERE c.name = 'Standard' AND c.is_default
   AND NOT EXISTS (SELECT 1 FROM bookings b WHERE b.cancellation_policy_id = c.id);

ALTER TABLE lawyer_profiles
    DROP CONSTRAINT ck_lawyer_profiles_slot_interval,
    DROP COLUMN observe_public_holidays,
    DROP COLUMN slot_interval_minutes;

DROP TABLE public_holidays;
DROP TABLE lawyer_date_overrides;

COMMIT;
