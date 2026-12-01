BEGIN;

DROP TRIGGER trg_reviews_protect_content ON reviews;
DROP FUNCTION protect_review_content();

CREATE OR REPLACE FUNCTION check_review_booking_completed() RETURNS trigger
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

DROP INDEX ix_reviews_created;
ALTER TABLE reviews
    DROP CONSTRAINT ck_reviews_timeliness,
    DROP CONSTRAINT ck_reviews_communication,
    DROP CONSTRAINT ck_reviews_professionalism,
    DROP COLUMN edited_at,
    DROP COLUMN timeliness_rating,
    DROP COLUMN communication_rating,
    DROP COLUMN professionalism_rating;

COMMIT;
