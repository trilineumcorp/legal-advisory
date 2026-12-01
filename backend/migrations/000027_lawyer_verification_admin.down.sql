BEGIN;

-- Applicants suspended under 000027 cannot be represented before it: they
-- return to REJECTED (their open review was closed as REJECTED when suspended).
ALTER TABLE lawyer_profiles DISABLE TRIGGER trg_lawyer_profiles_verification_transition;
UPDATE lawyer_profiles SET verification_status = suspended_from
 WHERE verification_status = 'SUSPENDED' AND suspended_from <> 'APPROVED';
ALTER TABLE lawyer_profiles ENABLE TRIGGER trg_lawyer_profiles_verification_transition;

CREATE OR REPLACE FUNCTION lawyer_verification_transition_allowed(from_status text, to_status text) RETURNS boolean
LANGUAGE sql IMMUTABLE AS $$
    SELECT (from_status, to_status) IN (
        ('DRAFT', 'SUBMITTED'),
        ('MORE_INFORMATION_REQUIRED', 'SUBMITTED'),
        ('REJECTED', 'SUBMITTED'),
        ('SUBMITTED', 'UNDER_REVIEW'),
        ('UNDER_REVIEW', 'APPROVED'),
        ('UNDER_REVIEW', 'REJECTED'),
        ('UNDER_REVIEW', 'MORE_INFORMATION_REQUIRED'),
        ('APPROVED', 'SUSPENDED'),
        ('SUSPENDED', 'APPROVED')
    );
$$;

ALTER TABLE lawyer_profiles
    DROP CONSTRAINT ck_lawyer_profiles_verified_at,
    ADD CONSTRAINT ck_lawyer_profiles_verified_at CHECK (verification_status NOT IN ('APPROVED', 'SUSPENDED') OR verified_at IS NOT NULL),
    DROP CONSTRAINT ck_lawyer_profiles_suspended_from,
    DROP COLUMN suspended_from;

DROP TABLE lawyer_status_events;

COMMIT;
