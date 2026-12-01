#!/bin/sh
# Starts PostgreSQL with TLS required for every network connection.
#
# PostgreSQL refuses a private key that others can read, but secrets mounted
# by Docker Compose keep the host file's owner and mode. The key is copied
# into the container's private tmpfs, owned by postgres with mode 0600, and
# the server is started from there.
set -eu

install -d -m 0700 -o postgres -g postgres /var/run/postgresql/tls
install -m 0600 -o postgres -g postgres /run/secrets/postgres_tls_key /var/run/postgresql/tls/server.key
install -m 0644 -o postgres -g postgres /run/secrets/postgres_tls_cert /var/run/postgresql/tls/server.crt

exec docker-entrypoint.sh postgres \
  -c ssl=on \
  -c ssl_cert_file=/var/run/postgresql/tls/server.crt \
  -c ssl_key_file=/var/run/postgresql/tls/server.key \
  -c ssl_min_protocol_version=TLSv1.2 \
  -c hba_file=/etc/legaladvisory/pg_hba.conf \
  -c password_encryption=scram-sha-256 \
  -c log_connections=on \
  -c log_min_duration_statement=500 \
  -c shared_buffers="${PG_SHARED_BUFFERS:-256MB}" \
  -c max_connections="${PG_MAX_CONNECTIONS:-100}"
