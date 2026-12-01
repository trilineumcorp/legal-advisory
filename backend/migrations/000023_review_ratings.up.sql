-- 000023_review_ratings: aspect ratings and stronger guarantees against fake
-- reviews. Owning module: reviews. docs/REVIEWS.md.
--
-- The app has not been able to create reviews until now, so no real reviews
-- exist; rows from development databases take their overall rating as aspects.

BEGIN;

ALTER TABLE reviews
    ADD COLUMN professionalism_rating smallint,
    ADD COLUMN communication_rating   smallint,
    ADD COLUMN timeliness_rating      smallint,
    ADD COLUMN edited_at              timestamptz;

UPDATE reviews SET professionalism_rating = rating, communication_rating = rating, timeliness_rating = rating;

ALTER TABLE reviews
    ALTER COLUMN professionalism_rating SET NOT NULL,
    ALTER COLUMN communication_rating SET NOT NULL,
    ALTER COLUMN timeliness_rating SET NOT NULL,
    ADD CONSTRAINT ck_reviews_professionalism CHECK (professionalism_rating BETWEEN 1 AND 5),
    ADD CONSTRAINT ck_reviews_communication CHECK (communication_rating BETWEEN 1 AND 5),
    ADD CONSTRAINT ck_reviews_timeliness CHECK (timeliness_rating BETWEEN 1 AND 5);

-- Admin moderation list, newest first.
CREATE INDEX ix_reviews_created ON reviews (created_at DESC, id DESC);

-- A review needs a real, paid, completed consultation, and a lawyer cannot
-- review themselves through a client account.
CREATE OR REPLACE FUNCTION check_review_booking_completed() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
    v_status text;
    v_paid   timestamptz;
BEGIN
    SELECT status, paid_at INTO v_status, v_paid FROM bookings WHERE id = NEW.booking_id FOR SHARE;
    IF v_status IS DISTINCT FROM 'COMPLETED' THEN
        RAISE EXCEPTION 'only completed bookings can be reviewed (booking status %)', coalesce(v_status, 'missing')
            USING ERRCODE = 'check_violation';
    END IF;
    IF v_paid IS NULL THEN
        RAISE EXCEPTION 'only paid bookings can be reviewed' USING ERRCODE = 'check_violation';
    END IF;
    IF EXISTS (SELECT 1 FROM lawyer_profiles WHERE id = NEW.lawyer_id AND user_id = NEW.client_id) THEN
        RAISE EXCEPTION 'a lawyer cannot review themselves' USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$$;

-- What a review is about never changes, and its ratings and text cannot change
-- after the edit window, whichever code path tries. Clearing the text stays
-- possible (anonymising a deleted account).
CREATE FUNCTION protect_review_content() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    IF (NEW.booking_id, NEW.client_id, NEW.lawyer_id, NEW.created_at, NEW.editable_until)
       IS DISTINCT FROM (OLD.booking_id, OLD.client_id, OLD.lawyer_id, OLD.created_at, OLD.editable_until) THEN
        RAISE EXCEPTION 'a review cannot be moved to another booking, author or lawyer'
            USING ERRCODE = 'insufficient_privilege';
    END IF;
    IF now() >= OLD.editable_until
       AND ((NEW.rating, NEW.professionalism_rating, NEW.communication_rating, NEW.timeliness_rating)
            IS DISTINCT FROM (OLD.rating, OLD.professionalism_rating, OLD.communication_rating, OLD.timeliness_rating)
            OR (NEW.comment IS NOT NULL AND NEW.comment IS DISTINCT FROM OLD.comment)) THEN
        RAISE EXCEPTION 'a review cannot be changed after its edit window'
            USING ERRCODE = 'insufficient_privilege';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_reviews_protect_content
    BEFORE UPDATE ON reviews
    FOR EACH ROW EXECUTE FUNCTION protect_review_content();

COMMIT;
