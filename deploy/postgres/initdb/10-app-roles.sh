#!/bin/sh
# Runs once, when the database volume is first initialised (docker-entrypoint-initdb.d).
#
# The API must not connect as the schema owner (it would refuse to start:
# database.RequireLeastPrivilege). This creates the group roles from
# migration 000030 ahead of it and the API's login role inside app_rw, with
# the password from the postgres_app_password secret. Migrations, run later
# by the owner, grant app_rw its row access.
#
# To rotate the API password later: ALTER ROLE legaladvisory_api PASSWORD '…';
# then update the database_url secret and restart the backend.
set -eu

app_password="$(cat /run/secrets/postgres_app_password)"
if [ "${#app_password}" -lt 24 ]; then
  echo "postgres_app_password must be at least 24 characters" >&2
  exit 1
fi

psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" \
  -v app_password="$app_password" <<'SQL'
CREATE ROLE app_rw NOLOGIN;
CREATE ROLE app_ro NOLOGIN;
CREATE ROLE legaladvisory_api LOGIN PASSWORD :'app_password' IN ROLE app_rw;
-- Nobody but the owner and the API connects to this database.
REVOKE CONNECT ON DATABASE :"DBNAME" FROM PUBLIC;
GRANT CONNECT ON DATABASE :"DBNAME" TO legaladvisory_api;
SQL
