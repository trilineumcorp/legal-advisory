-- 000008_reviews: reviews and review reports. Owning module: reviews.

BEGIN;

CREATE TABLE reviews (
    id                  uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    booking_id          uuid        NOT NULL,
    client_id           uuid        NOT NULL,
    lawyer_id           uuid        NOT NULL REFERENCES lawyer_profiles (id) ON DELETE RESTRICT,
    rating              smallint    NOT NULL,
    comment             text,
    status              text        NOT NULL DEFAULT 'VISIBLE',
    lawyer_response     text,
    lawyer_responded_at timestamptz,
    moderated_by        uuid        REFERENCES users (id) ON DELETE SET NULL,
    moderated_at        timestamptz,
    moderation_reason   text,
    editable_until      timestamptz NOT NULL,
    created_at          timestamptz NOT NULL DEFAULT now(),
    updated_at          timestamptz NOT NULL DEFAULT now(),
    deleted_at          timestamptz,

    -- One review per booking.
    CONSTRAINT ux_reviews_booking UNIQUE (booking_id),
    -- Reviewer and subject must be the booking's client and lawyer.
    CONSTRAINT fk_reviews_booking_parties FOREIGN KEY (booking_id, client_id, lawyer_id)
        REFERENCES bookings (id, client_id, lawyer_id) ON DELETE RESTRICT,
    CONSTRAINT ck_reviews_rating CHECK (rating BETWEEN 1 AND 5),
    CONSTRAINT ck_reviews_comment CHECK (comment IS NULL OR length(comment) <= 2000),
    CONSTRAINT ck_reviews_status CHECK (status IN ('VISIBLE', 'HIDDEN_PENDING_REVIEW', 'HIDDEN', 'DELETED')),
    CONSTRAINT ck_reviews_deleted CHECK ((status = 'DELETED') = (deleted_at IS NOT NULL)),
    CONSTRAINT ck_reviews_response CHECK (lawyer_response IS NULL OR length(lawyer_response) <= 2000),
    CONSTRAINT ck_reviews_responded CHECK ((lawyer_response IS NULL) = (lawyer_responded_at IS NULL)),
    CONSTRAINT ck_reviews_moderation CHECK (status <> 'HIDDEN' OR (moderated_by IS NOT NULL AND moderation_reason IS NOT NULL))
);
-- Public lawyer profile: visible reviews, newest first.
CREATE INDEX ix_reviews_lawyer_visible ON reviews (lawyer_id, created_at DESC) WHERE status = 'VISIBLE';
-- Moderation queue.
CREATE INDEX ix_reviews_pending_moderation ON reviews (created_at) WHERE status = 'HIDDEN_PENDING_REVIEW';
CREATE INDEX ix_reviews_client ON reviews (client_id, created_at DESC);
SELECT attach_updated_at_trigger('reviews');

-- Only a completed booking can be reviewed.
CREATE FUNCTION check_review_booking_completed() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
    v_status text;
BEGIN
    SELECT status INTO v_status FROM bookings WHERE id = NEW.booking_id FOR SHARE;
    IF v_status IS DISTINCT FROM 'COMPLETED' THEN
        RAISE EXCEPTION 'only completed bookings can be reviewed (booking status %)', coalesce(v_status, 'missing')
            USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_reviews_booking_completed
    BEFORE INSERT ON reviews
    FOR EACH ROW EXECUTE FUNCTION check_review_booking_completed();

CREATE TABLE review_reports (
    id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    review_id   uuid        NOT NULL REFERENCES reviews (id) ON DELETE CASCADE,
    reporter_id uuid        NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    reason_code text        NOT NULL,
    details     text,
    status      text        NOT NULL DEFAULT 'OPEN',
    resolved_by uuid        REFERENCES users (id) ON DELETE SET NULL,
    resolved_at timestamptz,
    created_at  timestamptz NOT NULL DEFAULT now(),
    updated_at  timestamptz NOT NULL DEFAULT now(),

    CONSTRAINT ux_review_reports_reporter UNIQUE (review_id, reporter_id),
    CONSTRAINT ck_review_reports_reason CHECK (reason_code IN ('SPAM', 'ABUSIVE', 'FALSE_INFO', 'PRIVACY', 'OTHER')),
    CONSTRAINT ck_review_reports_details CHECK (details IS NULL OR length(details) <= 1000),
    CONSTRAINT ck_review_reports_status CHECK (status IN ('OPEN', 'ACTIONED', 'DISMISSED')),
    CONSTRAINT ck_review_reports_resolved CHECK ((status = 'OPEN') = (resolved_at IS NULL))
);
-- Moderation queue of open reports; auto-hide threshold counts open reports per review.
CREATE INDEX ix_review_reports_open ON review_reports (review_id) WHERE status = 'OPEN';
CREATE INDEX ix_review_reports_status_created ON review_reports (status, created_at);
CREATE INDEX ix_review_reports_reporter ON review_reports (reporter_id);
SELECT attach_updated_at_trigger('review_reports');

COMMIT;
