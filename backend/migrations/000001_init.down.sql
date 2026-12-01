-- Extensions are intentionally left installed: they are database-wide, may be
-- pre-installed by the platform (e.g. the PostGIS image installs
-- postgis_topology and postgis_tiger_geocoder), and may be used by objects
-- outside this schema. Only the objects this migration owns are removed.

BEGIN;
DROP FUNCTION IF EXISTS forbid_mutation();
DROP FUNCTION IF EXISTS set_updated_at();
COMMIT;
