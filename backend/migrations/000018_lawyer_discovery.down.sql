BEGIN;

DROP TRIGGER trg_reviews_refresh_lawyer_rating ON reviews;
DROP FUNCTION refresh_lawyer_rating();

DROP VIEW discovery_active_services;
DROP VIEW discovery_active_users;

DROP INDEX ix_lawyer_availability_lawyer;
DROP INDEX ix_lawyer_services_lawyer_mode_price;
DROP INDEX ix_lawyer_profiles_verified_at;
DROP INDEX ix_lawyer_profiles_experience;
DROP INDEX ix_lawyer_profiles_practice_states;

DROP INDEX ix_lawyer_profiles_discoverable_city;
CREATE INDEX ix_lawyer_profiles_discoverable_city ON lawyer_profiles (city)
    WHERE verification_status = 'APPROVED' AND is_accepting_bookings AND deleted_at IS NULL;

DROP INDEX ix_lawyer_profiles_search;
ALTER TABLE lawyer_profiles DROP COLUMN search_vector;

COMMIT;
