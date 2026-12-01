-- 000016_lawyer_onboarding: onboarding sections, the MORE_INFORMATION_REQUIRED
-- verification status, document metadata, and a database-enforced
-- verification state machine. Owning module: lawyers.

BEGIN;

-- ---------------------------------------------------------------------------
-- Verification status: CHANGES_REQUESTED becomes MORE_INFORMATION_REQUIRED.
-- ---------------------------------------------------------------------------
ALTER TABLE lawyer_profiles DROP CONSTRAINT ck_lawyer_profiles_verification_status;
UPDATE lawyer_profiles SET verification_status = 'MORE_INFORMATION_REQUIRED' WHERE verification_status = 'CHANGES_REQUESTED';
ALTER TABLE lawyer_profiles ADD CONSTRAINT ck_lawyer_profiles_verification_status CHECK (verification_status IN
    ('DRAFT', 'SUBMITTED', 'UNDER_REVIEW', 'MORE_INFORMATION_REQUIRED', 'APPROVED', 'REJECTED', 'SUSPENDED'));

ALTER TABLE lawyer_verifications
    DROP CONSTRAINT ck_lawyer_verifications_status,
    DROP CONSTRAINT ck_lawyer_verifications_decided,
    DROP CONSTRAINT ck_lawyer_verifications_reason;
UPDATE lawyer_verifications SET status = 'MORE_INFORMATION_REQUIRED' WHERE status = 'CHANGES_REQUESTED';
ALTER TABLE lawyer_verifications
    ADD CONSTRAINT ck_lawyer_verifications_status CHECK (status IN
        ('SUBMITTED', 'UNDER_REVIEW', 'MORE_INFORMATION_REQUIRED', 'APPROVED', 'REJECTED')),
    ADD CONSTRAINT ck_lawyer_verifications_decided CHECK (
        (status IN ('MORE_INFORMATION_REQUIRED', 'APPROVED', 'REJECTED')) = (decided_at IS NOT NULL AND decided_by IS NOT NULL)),
    ADD CONSTRAINT ck_lawyer_verifications_reason CHECK (
        status NOT IN ('MORE_INFORMATION_REQUIRED', 'REJECTED') OR (decision_reason IS NOT NULL AND length(btrim(decision_reason)) >= 10)),
    ADD CONSTRAINT ck_lawyer_verifications_decision_reason_len CHECK (decision_reason IS NULL OR length(decision_reason) <= 2000);

-- ---------------------------------------------------------------------------
-- Onboarding sections.
-- ---------------------------------------------------------------------------
ALTER TABLE lawyer_profiles DROP CONSTRAINT ck_lawyer_profiles_onboarding_step;
UPDATE lawyer_profiles SET onboarding_step = CASE onboarding_step
    WHEN 'REVIEW' THEN 'SUBMISSION' WHEN 'DONE' THEN 'COMPLETE' ELSE onboarding_step END;
ALTER TABLE lawyer_profiles
    -- The first incomplete step, recomputed by the application after each change.
    ADD CONSTRAINT ck_lawyer_profiles_onboarding_step CHECK (onboarding_step IN (
        'PERSONAL', 'PROFESSIONAL', 'BAR_ENROLMENT', 'PRACTICE_AREAS', 'LANGUAGES', 'JURISDICTION', 'OFFICE',
        'CONSULTATION_TYPES', 'SERVICES', 'PRICING', 'AVAILABILITY', 'DOCUMENTS', 'SUBMISSION', 'COMPLETE')),
    ADD COLUMN consultation_modes text[] NOT NULL DEFAULT '{}',
    -- ISO 3166-2:IN codes of states/UTs where the lawyer practises, e.g. IN-KA.
    ADD COLUMN practice_states   text[] NOT NULL DEFAULT '{}',
    ADD CONSTRAINT ck_lawyer_profiles_consultation_modes CHECK (
        consultation_modes <@ ARRAY['VIDEO', 'AUDIO', 'CHAT', 'IN_PERSON']::text[]),
    ADD CONSTRAINT ck_lawyer_profiles_practice_states CHECK (cardinality(practice_states) <= 36),
    -- In-person consultations need an office.
    ADD CONSTRAINT ck_lawyer_profiles_in_person_office CHECK (
        NOT ('IN_PERSON' = ANY (consultation_modes)) OR office_address IS NOT NULL);

-- ---------------------------------------------------------------------------
-- Document metadata. File contents live only in object storage.
-- ---------------------------------------------------------------------------
ALTER TABLE lawyer_documents
    ADD COLUMN original_filename text,
    ADD CONSTRAINT ck_lawyer_documents_filename CHECK (
        original_filename IS NULL OR (length(original_filename) BETWEEN 1 AND 255 AND original_filename !~ '[/\\]'));
-- At most one current document of each required type per lawyer.
CREATE UNIQUE INDEX ux_lawyer_documents_current ON lawyer_documents (lawyer_id, doc_type)
    WHERE status IN ('UPLOADED', 'SCANNING', 'AVAILABLE') AND doc_type <> 'OTHER';

-- ---------------------------------------------------------------------------
-- Verification state machine (also enforced in the application).
-- ---------------------------------------------------------------------------
CREATE FUNCTION lawyer_verification_transition_allowed(from_status text, to_status text) RETURNS boolean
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

CREATE FUNCTION enforce_lawyer_verification_transition() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        IF NEW.verification_status <> 'DRAFT' THEN
            RAISE EXCEPTION 'new lawyer profiles must start in DRAFT' USING ERRCODE = 'check_violation';
        END IF;
    ELSIF NEW.verification_status IS DISTINCT FROM OLD.verification_status
          AND NOT lawyer_verification_transition_allowed(OLD.verification_status, NEW.verification_status) THEN
        RAISE EXCEPTION 'invalid lawyer verification transition % -> %', OLD.verification_status, NEW.verification_status
            USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_lawyer_profiles_verification_transition
    BEFORE INSERT OR UPDATE OF verification_status ON lawyer_profiles
    FOR EACH ROW EXECUTE FUNCTION enforce_lawyer_verification_transition();

COMMIT;
