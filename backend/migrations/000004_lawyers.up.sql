-- 000004_lawyers: lawyer profiles, verification, practice areas, languages, services.
-- Owning modules: lawyers (profiles, documents, verifications, practice areas, languages),
--                 services (lawyer_services).

BEGIN;

CREATE TABLE lawyer_profiles (
    id                       uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id                  uuid         NOT NULL REFERENCES users (id) ON DELETE RESTRICT,
    display_name             text         NOT NULL,
    slug                     citext       NOT NULL,
    headline                 text,
    bio                      text,
    gender                   text,
    avatar_object_key        text,
    bar_council_state        text,
    enrolment_number         text,
    enrolment_date           date,
    experience_years         smallint     NOT NULL DEFAULT 0,
    courts                   text[]       NOT NULL DEFAULT '{}',
    education                jsonb        NOT NULL DEFAULT '[]',
    office_address           jsonb,
    office_location          geography(Point, 4326),
    city                     text,
    state                    text,
    timezone                 text         NOT NULL DEFAULT 'Asia/Kolkata',
    onboarding_step          text         NOT NULL DEFAULT 'PERSONAL',
    verification_status      text         NOT NULL DEFAULT 'DRAFT',
    verified_at              timestamptz,
    is_accepting_bookings    boolean      NOT NULL DEFAULT true,
    min_notice_minutes       integer      NOT NULL DEFAULT 120,
    booking_horizon_days     integer      NOT NULL DEFAULT 30,
    buffer_minutes           integer      NOT NULL DEFAULT 0,
    rating_avg               numeric(3,2),
    rating_count             integer      NOT NULL DEFAULT 0,
    completed_bookings_count integer      NOT NULL DEFAULT 0,
    is_featured              boolean      NOT NULL DEFAULT false,
    created_at               timestamptz  NOT NULL DEFAULT now(),
    updated_at               timestamptz  NOT NULL DEFAULT now(),
    deleted_at               timestamptz,
    version                  integer      NOT NULL DEFAULT 1,

    CONSTRAINT ux_lawyer_profiles_user UNIQUE (user_id),
    CONSTRAINT ux_lawyer_profiles_slug UNIQUE (slug),
    CONSTRAINT ck_lawyer_profiles_slug CHECK (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$' AND length(slug) <= 80),
    CONSTRAINT ck_lawyer_profiles_display_name CHECK (length(btrim(display_name)) BETWEEN 1 AND 200),
    CONSTRAINT ck_lawyer_profiles_headline CHECK (headline IS NULL OR length(headline) <= 200),
    CONSTRAINT ck_lawyer_profiles_bio CHECK (bio IS NULL OR length(bio) <= 5000),
    CONSTRAINT ck_lawyer_profiles_gender CHECK (gender IS NULL OR gender IN ('FEMALE', 'MALE', 'NON_BINARY', 'UNDISCLOSED')),
    CONSTRAINT ck_lawyer_profiles_bar_council CHECK (bar_council_state IS NULL OR bar_council_state ~ '^[A-Z][A-Z_]{1,59}$'),
    CONSTRAINT ck_lawyer_profiles_enrolment_number CHECK (enrolment_number IS NULL OR length(btrim(enrolment_number)) BETWEEN 3 AND 50),
    CONSTRAINT ck_lawyer_profiles_enrolment_date CHECK (enrolment_date IS NULL OR enrolment_date > DATE '1950-01-01'),
    CONSTRAINT ck_lawyer_profiles_experience CHECK (experience_years BETWEEN 0 AND 80),
    CONSTRAINT ck_lawyer_profiles_courts CHECK (cardinality(courts) <= 20),
    CONSTRAINT ck_lawyer_profiles_education CHECK (jsonb_typeof(education) = 'array'),
    CONSTRAINT ck_lawyer_profiles_office_address CHECK (office_address IS NULL OR jsonb_typeof(office_address) = 'object'),
    CONSTRAINT ck_lawyer_profiles_timezone CHECK (timezone ~ '^[A-Za-z_]+(/[A-Za-z0-9_+-]+)*$'),
    CONSTRAINT ck_lawyer_profiles_onboarding_step CHECK (onboarding_step IN ('PERSONAL', 'PROFESSIONAL', 'DOCUMENTS', 'REVIEW', 'DONE')),
    CONSTRAINT ck_lawyer_profiles_verification_status CHECK (verification_status IN
        ('DRAFT', 'SUBMITTED', 'UNDER_REVIEW', 'CHANGES_REQUESTED', 'APPROVED', 'REJECTED', 'SUSPENDED')),
    CONSTRAINT ck_lawyer_profiles_verified_at CHECK (verification_status NOT IN ('APPROVED', 'SUSPENDED') OR verified_at IS NOT NULL),
    -- Submitting for verification requires the regulated fields.
    CONSTRAINT ck_lawyer_profiles_enrolment_required CHECK (
        verification_status = 'DRAFT'
        OR (bar_council_state IS NOT NULL AND enrolment_number IS NOT NULL AND enrolment_date IS NOT NULL)),
    CONSTRAINT ck_lawyer_profiles_min_notice CHECK (min_notice_minutes BETWEEN 0 AND 10080),
    CONSTRAINT ck_lawyer_profiles_horizon CHECK (booking_horizon_days BETWEEN 1 AND 365),
    CONSTRAINT ck_lawyer_profiles_buffer CHECK (buffer_minutes BETWEEN 0 AND 120),
    CONSTRAINT ck_lawyer_profiles_rating CHECK (rating_avg IS NULL OR rating_avg BETWEEN 1 AND 5),
    CONSTRAINT ck_lawyer_profiles_counts CHECK (rating_count >= 0 AND completed_bookings_count >= 0),
    CONSTRAINT ck_lawyer_profiles_version CHECK (version >= 1)
);

-- One active profile per Bar Council enrolment.
CREATE UNIQUE INDEX ux_lawyer_profiles_enrolment ON lawyer_profiles (bar_council_state, upper(enrolment_number))
    WHERE deleted_at IS NULL AND enrolment_number IS NOT NULL;
-- Discovery: approved, bookable lawyers by city / distance / name.
CREATE INDEX ix_lawyer_profiles_discoverable_city ON lawyer_profiles (city)
    WHERE verification_status = 'APPROVED' AND is_accepting_bookings AND deleted_at IS NULL;
CREATE INDEX ix_lawyer_profiles_discoverable_location ON lawyer_profiles USING gist (office_location)
    WHERE verification_status = 'APPROVED' AND deleted_at IS NULL;
CREATE INDEX ix_lawyer_profiles_display_name_trgm ON lawyer_profiles USING gin (display_name gin_trgm_ops);
CREATE INDEX ix_lawyer_profiles_rating ON lawyer_profiles (rating_avg DESC NULLS LAST)
    WHERE verification_status = 'APPROVED' AND deleted_at IS NULL;
-- Admin lawyer list by verification status.
CREATE INDEX ix_lawyer_profiles_status_created ON lawyer_profiles (verification_status, created_at DESC);

SELECT attach_updated_at_trigger('lawyer_profiles');
CREATE TRIGGER trg_lawyer_profiles_lawyer_only
    BEFORE INSERT OR UPDATE OF user_id ON lawyer_profiles
    FOR EACH ROW EXECUTE FUNCTION check_user_account_type('LAWYER', 'user_id');

-- One row per verification submission; history is preserved.
CREATE TABLE lawyer_verifications (
    id                 uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    lawyer_id          uuid        NOT NULL REFERENCES lawyer_profiles (id) ON DELETE RESTRICT,
    attempt_no         integer     NOT NULL,
    status             text        NOT NULL DEFAULT 'SUBMITTED',
    submitted_snapshot jsonb       NOT NULL,
    assigned_to        uuid        REFERENCES users (id) ON DELETE SET NULL,
    checklist          jsonb       NOT NULL DEFAULT '{}',
    decision_reason    text,
    internal_notes     text,
    submitted_at       timestamptz NOT NULL DEFAULT now(),
    review_started_at  timestamptz,
    decided_at         timestamptz,
    decided_by         uuid        REFERENCES users (id) ON DELETE SET NULL,
    created_at         timestamptz NOT NULL DEFAULT now(),
    updated_at         timestamptz NOT NULL DEFAULT now(),

    CONSTRAINT ux_lawyer_verifications_attempt UNIQUE (lawyer_id, attempt_no),
    CONSTRAINT ck_lawyer_verifications_attempt CHECK (attempt_no >= 1),
    CONSTRAINT ck_lawyer_verifications_status CHECK (status IN
        ('SUBMITTED', 'UNDER_REVIEW', 'CHANGES_REQUESTED', 'APPROVED', 'REJECTED')),
    CONSTRAINT ck_lawyer_verifications_snapshot CHECK (jsonb_typeof(submitted_snapshot) = 'object'),
    CONSTRAINT ck_lawyer_verifications_checklist CHECK (jsonb_typeof(checklist) = 'object'),
    CONSTRAINT ck_lawyer_verifications_review CHECK (status <> 'UNDER_REVIEW' OR (assigned_to IS NOT NULL AND review_started_at IS NOT NULL)),
    CONSTRAINT ck_lawyer_verifications_decided CHECK (
        (status IN ('CHANGES_REQUESTED', 'APPROVED', 'REJECTED')) = (decided_at IS NOT NULL)),
    CONSTRAINT ck_lawyer_verifications_reason CHECK (status NOT IN ('CHANGES_REQUESTED', 'REJECTED') OR decision_reason IS NOT NULL)
);
-- At most one open submission per lawyer.
CREATE UNIQUE INDEX ux_lawyer_verifications_open ON lawyer_verifications (lawyer_id)
    WHERE status IN ('SUBMITTED', 'UNDER_REVIEW');
-- Admin verification queue (FIFO) and "my assigned reviews".
CREATE INDEX ix_lawyer_verifications_queue ON lawyer_verifications (status, submitted_at)
    WHERE status IN ('SUBMITTED', 'UNDER_REVIEW');
CREATE INDEX ix_lawyer_verifications_assignee ON lawyer_verifications (assigned_to)
    WHERE status = 'UNDER_REVIEW';
SELECT attach_updated_at_trigger('lawyer_verifications');

-- Verification documents (private bucket); separate from consultation documents.
CREATE TABLE lawyer_documents (
    id              uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    lawyer_id       uuid        NOT NULL REFERENCES lawyer_profiles (id) ON DELETE RESTRICT,
    verification_id uuid        REFERENCES lawyer_verifications (id) ON DELETE SET NULL,
    doc_type        text        NOT NULL,
    object_key      text        NOT NULL,
    mime_type       text        NOT NULL,
    size_bytes      bigint      NOT NULL,
    sha256          bytea,
    status          text        NOT NULL DEFAULT 'PENDING_UPLOAD',
    created_at      timestamptz NOT NULL DEFAULT now(),
    updated_at      timestamptz NOT NULL DEFAULT now(),

    CONSTRAINT ux_lawyer_documents_object_key UNIQUE (object_key),
    CONSTRAINT ck_lawyer_documents_type CHECK (doc_type IN
        ('BAR_ENROLMENT_CERT', 'BAR_ID_CARD', 'GOVT_ID', 'CERT_OF_PRACTICE', 'PHOTO', 'OTHER')),
    CONSTRAINT ck_lawyer_documents_mime CHECK (mime_type IN ('application/pdf', 'image/jpeg', 'image/png')),
    CONSTRAINT ck_lawyer_documents_size CHECK (size_bytes BETWEEN 1 AND 20971520),
    CONSTRAINT ck_lawyer_documents_sha256 CHECK (sha256 IS NULL OR octet_length(sha256) = 32),
    CONSTRAINT ck_lawyer_documents_status CHECK (status IN
        ('PENDING_UPLOAD', 'UPLOADED', 'SCANNING', 'AVAILABLE', 'QUARANTINED', 'SUPERSEDED', 'DELETED')),
    CONSTRAINT ck_lawyer_documents_object_key CHECK (object_key ~ '^[a-z0-9][a-z0-9/_-]*[a-z0-9]$')
);
CREATE INDEX ix_lawyer_documents_lawyer_type ON lawyer_documents (lawyer_id, doc_type);
CREATE INDEX ix_lawyer_documents_verification ON lawyer_documents (verification_id) WHERE verification_id IS NOT NULL;
SELECT attach_updated_at_trigger('lawyer_documents');

CREATE TABLE lawyer_practice_areas (
    lawyer_id        uuid        NOT NULL REFERENCES lawyer_profiles (id) ON DELETE CASCADE,
    category_id      uuid        NOT NULL REFERENCES legal_categories (id) ON DELETE RESTRICT,
    is_primary       boolean     NOT NULL DEFAULT false,
    years_experience smallint,
    created_at       timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (lawyer_id, category_id),
    CONSTRAINT ck_lawyer_practice_areas_years CHECK (years_experience IS NULL OR years_experience BETWEEN 0 AND 80)
);
CREATE UNIQUE INDEX ux_lawyer_practice_areas_primary ON lawyer_practice_areas (lawyer_id) WHERE is_primary;
-- Discovery: lawyers practising in a category.
CREATE INDEX ix_lawyer_practice_areas_category ON lawyer_practice_areas (category_id, lawyer_id);

CREATE TABLE lawyer_languages (
    lawyer_id     uuid        NOT NULL REFERENCES lawyer_profiles (id) ON DELETE CASCADE,
    language_code text        NOT NULL,
    proficiency   text,
    created_at    timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (lawyer_id, language_code),
    -- ISO 639-1/639-3 code, e.g. en, hi, mr, kok.
    CONSTRAINT ck_lawyer_languages_code CHECK (language_code ~ '^[a-z]{2,3}$'),
    CONSTRAINT ck_lawyer_languages_proficiency CHECK (proficiency IS NULL OR proficiency IN ('NATIVE', 'FLUENT', 'CONVERSATIONAL'))
);
-- Discovery: lawyers speaking a language.
CREATE INDEX ix_lawyer_languages_language ON lawyer_languages (language_code, lawyer_id);

CREATE TABLE lawyer_services (
    id               uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    lawyer_id        uuid        NOT NULL REFERENCES lawyer_profiles (id) ON DELETE RESTRICT,
    legal_service_id uuid        NOT NULL REFERENCES legal_services (id) ON DELETE RESTRICT,
    title            text        NOT NULL,
    description      text,
    mode             text        NOT NULL,
    duration_minutes smallint    NOT NULL,
    price_amount     bigint      NOT NULL,
    currency         char(3)     NOT NULL DEFAULT 'INR',
    is_active        boolean     NOT NULL DEFAULT true,
    created_at       timestamptz NOT NULL DEFAULT now(),
    updated_at       timestamptz NOT NULL DEFAULT now(),
    deleted_at       timestamptz,
    version          integer     NOT NULL DEFAULT 1,

    CONSTRAINT ck_lawyer_services_title CHECK (length(btrim(title)) BETWEEN 1 AND 120),
    CONSTRAINT ck_lawyer_services_description CHECK (description IS NULL OR length(description) <= 2000),
    CONSTRAINT ck_lawyer_services_mode CHECK (mode IN ('VIDEO', 'AUDIO', 'CHAT', 'IN_PERSON')),
    CONSTRAINT ck_lawyer_services_duration CHECK (duration_minutes IN (15, 30, 45, 60, 90, 120)),
    CONSTRAINT ck_lawyer_services_price CHECK (price_amount > 0),
    CONSTRAINT ck_lawyer_services_currency CHECK (currency = 'INR'),
    CONSTRAINT ck_lawyer_services_deleted_inactive CHECK (deleted_at IS NULL OR NOT is_active),
    -- Composite key target for bookings(lawyer_service_id, lawyer_id).
    CONSTRAINT ux_lawyer_services_id_lawyer UNIQUE (id, lawyer_id)
);
-- No duplicate offerings of the same template/mode/duration.
CREATE UNIQUE INDEX ux_lawyer_services_offering ON lawyer_services (lawyer_id, legal_service_id, mode, duration_minutes)
    WHERE deleted_at IS NULL;
-- Public profile: a lawyer's active services. Search: price filters per template.
CREATE INDEX ix_lawyer_services_lawyer_active ON lawyer_services (lawyer_id) WHERE is_active AND deleted_at IS NULL;
CREATE INDEX ix_lawyer_services_template_price ON lawyer_services (legal_service_id, price_amount) WHERE is_active AND deleted_at IS NULL;
SELECT attach_updated_at_trigger('lawyer_services');

-- A lawyer's service must respect its template: allowed mode and duration,
-- and a price within the template's bounds. Enforced on write, so later
-- template changes do not invalidate existing services.
CREATE FUNCTION check_lawyer_service_against_template() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
    t legal_services%ROWTYPE;
BEGIN
    SELECT * INTO t FROM legal_services WHERE id = NEW.legal_service_id;
    IF NOT t.is_active OR t.deleted_at IS NOT NULL THEN
        RAISE EXCEPTION 'service template % is not active', t.slug USING ERRCODE = 'check_violation';
    END IF;
    IF NOT (NEW.mode = ANY (t.allowed_modes)) THEN
        RAISE EXCEPTION 'mode % is not allowed for service %', NEW.mode, t.slug USING ERRCODE = 'check_violation';
    END IF;
    IF NOT (NEW.duration_minutes = ANY (t.allowed_durations)) THEN
        RAISE EXCEPTION 'duration % is not allowed for service %', NEW.duration_minutes, t.slug USING ERRCODE = 'check_violation';
    END IF;
    IF NEW.price_amount < t.min_price_amount OR NEW.price_amount > t.max_price_amount THEN
        RAISE EXCEPTION 'price % is outside the allowed range [%, %] for service %',
            NEW.price_amount, t.min_price_amount, t.max_price_amount, t.slug USING ERRCODE = 'check_violation';
    END IF;
    IF NEW.currency <> t.currency THEN
        RAISE EXCEPTION 'currency mismatch for service %', t.slug USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_lawyer_services_template
    BEFORE INSERT OR UPDATE OF legal_service_id, mode, duration_minutes, price_amount, currency ON lawyer_services
    FOR EACH ROW EXECUTE FUNCTION check_lawyer_service_against_template();

COMMIT;
