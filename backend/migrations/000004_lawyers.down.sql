BEGIN;
DROP TABLE IF EXISTS lawyer_services;
DROP FUNCTION IF EXISTS check_lawyer_service_against_template();
DROP TABLE IF EXISTS lawyer_languages;
DROP TABLE IF EXISTS lawyer_practice_areas;
DROP TABLE IF EXISTS lawyer_documents;
DROP TABLE IF EXISTS lawyer_verifications;
DROP TABLE IF EXISTS lawyer_profiles;
COMMIT;
