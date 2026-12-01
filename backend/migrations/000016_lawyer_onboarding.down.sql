BEGIN;

DROP TRIGGER IF EXISTS trg_lawyer_profiles_verification_transition ON lawyer_profiles;
DROP FUNCTION IF EXISTS enforce_lawyer_verification_transition();
DROP FUNCTION IF EXISTS lawyer_verification_transition_allowed(text, text);

DROP INDEX IF EXISTS ux_lawyer_documents_current;
ALTER TABLE lawyer_documents
    DROP CONSTRAINT IF EXISTS ck_lawyer_documents_filename,
    DROP COLUMN IF EXISTS original_filename;

ALTER TABLE lawyer_profiles
    DROP CONSTRAINT ck_lawyer_profiles_in_person_office,
    DROP CONSTRAINT ck_lawyer_profiles_practice_states,
    DROP CONSTRAINT ck_lawyer_profiles_consultation_modes,
    DROP COLUMN practice_states,
    DROP COLUMN consultation_modes,
    DROP CONSTRAINT ck_lawyer_profiles_onboarding_step;
UPDATE lawyer_profiles SET onboarding_step = CASE
    WHEN onboarding_step IN ('PERSONAL', 'PROFESSIONAL', 'DOCUMENTS') THEN onboarding_step
    WHEN onboarding_step = 'COMPLETE' THEN 'DONE'
    WHEN onboarding_step = 'SUBMISSION' THEN 'REVIEW'
    ELSE 'PROFESSIONAL' END;
ALTER TABLE lawyer_profiles ADD CONSTRAINT ck_lawyer_profiles_onboarding_step
    CHECK (onboarding_step IN ('PERSONAL', 'PROFESSIONAL', 'DOCUMENTS', 'REVIEW', 'DONE'));

ALTER TABLE lawyer_verifications
    DROP CONSTRAINT ck_lawyer_verifications_decision_reason_len,
    DROP CONSTRAINT ck_lawyer_verifications_reason,
    DROP CONSTRAINT ck_lawyer_verifications_decided,
    DROP CONSTRAINT ck_lawyer_verifications_status;
UPDATE lawyer_verifications SET status = 'CHANGES_REQUESTED' WHERE status = 'MORE_INFORMATION_REQUIRED';
ALTER TABLE lawyer_verifications
    ADD CONSTRAINT ck_lawyer_verifications_status CHECK (status IN
        ('SUBMITTED', 'UNDER_REVIEW', 'CHANGES_REQUESTED', 'APPROVED', 'REJECTED')),
    ADD CONSTRAINT ck_lawyer_verifications_decided CHECK (
        (status IN ('CHANGES_REQUESTED', 'APPROVED', 'REJECTED')) = (decided_at IS NOT NULL)),
    ADD CONSTRAINT ck_lawyer_verifications_reason CHECK (status NOT IN ('CHANGES_REQUESTED', 'REJECTED') OR decision_reason IS NOT NULL);

ALTER TABLE lawyer_profiles DROP CONSTRAINT ck_lawyer_profiles_verification_status;
UPDATE lawyer_profiles SET verification_status = 'CHANGES_REQUESTED' WHERE verification_status = 'MORE_INFORMATION_REQUIRED';
ALTER TABLE lawyer_profiles ADD CONSTRAINT ck_lawyer_profiles_verification_status CHECK (verification_status IN
    ('DRAFT', 'SUBMITTED', 'UNDER_REVIEW', 'CHANGES_REQUESTED', 'APPROVED', 'REJECTED', 'SUSPENDED'));

COMMIT;
