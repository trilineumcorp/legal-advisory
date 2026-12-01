BEGIN;
DROP TABLE IF EXISTS review_reports;
DROP TABLE IF EXISTS reviews;
DROP FUNCTION IF EXISTS check_review_booking_completed();
COMMIT;
