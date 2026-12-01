-- 000018_lawyer_discovery: indexes and derived data for searching approved
-- lawyers (GET /lawyers). Every index is partial on discoverable profiles so
-- it stays small and only serves the public directory.

BEGIN;

-- Full-text search over the public profile text. 'simple' avoids English
-- stemming of Indian names and place names; weights rank name > headline/city > bio.
ALTER TABLE lawyer_profiles
    ADD COLUMN search_vector tsvector GENERATED ALWAYS AS (
        setweight(to_tsvector('simple', coalesce(display_name, '')), 'A')
        || setweight(to_tsvector('simple', coalesce(headline, '')), 'B')
        || setweight(to_tsvector('simple', coalesce(city, '')), 'B')
        || setweight(to_tsvector('simple', coalesce(bio, '')), 'C')
    ) STORED;

CREATE INDEX ix_lawyer_profiles_search ON lawyer_profiles USING gin (search_vector)
    WHERE verification_status = 'APPROVED' AND deleted_at IS NULL;

-- Case-insensitive city filter (the 000004 index is on the raw value).
DROP INDEX ix_lawyer_profiles_discoverable_city;
CREATE INDEX ix_lawyer_profiles_discoverable_city ON lawyer_profiles (lower(city))
    WHERE verification_status = 'APPROVED' AND is_accepting_bookings AND deleted_at IS NULL;

-- States of practice (IN-XX codes).
CREATE INDEX ix_lawyer_profiles_practice_states ON lawyer_profiles USING gin (practice_states)
    WHERE verification_status = 'APPROVED' AND deleted_at IS NULL;

-- Experience filter and sort.
CREATE INDEX ix_lawyer_profiles_experience ON lawyer_profiles (experience_years DESC, id)
    WHERE verification_status = 'APPROVED' AND deleted_at IS NULL;

-- Newest-verified sort.
CREATE INDEX ix_lawyer_profiles_verified_at ON lawyer_profiles (verified_at DESC, id)
    WHERE verification_status = 'APPROVED' AND deleted_at IS NULL;

-- Per-lawyer service lookups by consultation type and fee (fee range filter,
-- "fee from" and fee sorts).
CREATE INDEX ix_lawyer_services_lawyer_mode_price ON lawyer_services (lawyer_id, mode, price_amount)
    WHERE is_active AND deleted_at IS NULL;

-- Weekly rules by lawyer (slot computation and the availability filter).
CREATE INDEX ix_lawyer_availability_lawyer ON lawyer_availability (lawyer_id, weekday);

-- Read contracts for the directory query (owned by the users and services
-- modules respectively). Plain views are inlined by the planner, so they cost
-- nothing, and they expose only what discovery needs.
CREATE VIEW discovery_active_users AS
    SELECT id FROM users WHERE status = 'ACTIVE' AND deleted_at IS NULL;

CREATE VIEW discovery_active_services AS
    SELECT id, lawyer_id, legal_service_id, mode, duration_minutes, price_amount
      FROM lawyer_services WHERE is_active AND deleted_at IS NULL;

-- Rating aggregates on the profile follow the visible reviews, whichever code
-- path changes a review (creation, edit, moderation, deletion).
CREATE FUNCTION refresh_lawyer_rating() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
    v_lawyer uuid;
BEGIN
    FOREACH v_lawyer IN ARRAY (
        CASE TG_OP
            WHEN 'INSERT' THEN ARRAY[NEW.lawyer_id]
            WHEN 'DELETE' THEN ARRAY[OLD.lawyer_id]
            ELSE ARRAY[OLD.lawyer_id, NEW.lawyer_id]
        END)
    LOOP
        UPDATE lawyer_profiles lp
           SET rating_avg = r.avg_rating, rating_count = r.n
          FROM (SELECT round(avg(rating)::numeric, 2) AS avg_rating, count(*)::int AS n
                  FROM reviews WHERE lawyer_id = v_lawyer AND status = 'VISIBLE') r
         WHERE lp.id = v_lawyer
           AND (lp.rating_avg IS DISTINCT FROM r.avg_rating OR lp.rating_count <> r.n);
    END LOOP;
    RETURN NULL;
END;
$$;

CREATE TRIGGER trg_reviews_refresh_lawyer_rating
    AFTER INSERT OR DELETE OR UPDATE OF rating, status, lawyer_id ON reviews
    FOR EACH ROW EXECUTE FUNCTION refresh_lawyer_rating();

-- Backfill (no-op on a fresh database).
UPDATE lawyer_profiles lp
   SET rating_avg = r.avg_rating, rating_count = r.n
  FROM (SELECT lawyer_id, round(avg(rating)::numeric, 2) AS avg_rating, count(*)::int AS n
          FROM reviews WHERE status = 'VISIBLE' GROUP BY lawyer_id) r
 WHERE lp.id = r.lawyer_id;

COMMIT;
