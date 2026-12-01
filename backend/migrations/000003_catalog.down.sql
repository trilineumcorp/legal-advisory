BEGIN;
DROP TABLE IF EXISTS legal_services;
DROP TABLE IF EXISTS legal_categories;
DROP FUNCTION IF EXISTS check_legal_category_depth();
COMMIT;
