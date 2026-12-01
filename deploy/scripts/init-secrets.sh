#!/bin/sh
# Generates the secrets the production stack creates itself, on the server
# that runs it: database and Redis passwords, the API's keys, and a private
# CA with certificates for PostgreSQL and Redis (docs/DEPLOYMENT.md).
#
#   ./scripts/init-secrets.sh [secrets-dir]      (default: ./secrets)
#
# Existing files are never overwritten, so it is safe to run again.
# Third-party secrets (Cashfree, LiveKit, Firebase) are not created here:
# copy them from the providers into the files listed at the end. The stack
# refuses to start until they exist.
#
# Needs: openssl. Keep the directory out of version control and backups
# that are not encrypted; it is created with mode 0700.
set -eu
# Git Bash on Windows would rewrite "/CN=…" as a path; no effect elsewhere.
export MSYS_NO_PATHCONV=1

dir="${1:-./secrets}"
umask 077
mkdir -p "$dir/tls"
chmod 700 "$dir" "$dir/tls"

# Container users (postgres, redis, the API's 65532) must read the mounted
# files; the 0700 directory keeps everyone else on the host out.
finish() { chmod 0644 "$1"; }

new() { # new <file> <command…>: create a secret file unless it exists
  f="$dir/$1"; shift
  if [ -e "$f" ]; then echo "kept      $f"; return; fi
  "$@" > "$f"
  finish "$f"
  echo "created   $f"
}

# tr: some openssl builds (Windows) end lines with CR, which would end up
# inside passwords and URLs.
password() { openssl rand -hex 24 | tr -d '\015'; }      # 48 characters, URL-safe
key32()    { openssl rand -base64 32 | tr -d '\015'; }   # 32 random bytes, base64

new postgres_password       password
new postgres_app_password   password
new redis_password          password
new jwt_signing_key         key32
new otp_hmac_key            key32
new mfa_encryption_key      key32
new message_encryption_key  key32

db="${POSTGRES_DB:-legaladvisory}"
owner="${POSTGRES_OWNER:-legaladvisory_owner}"
new migrate_database_url sh -c "printf 'postgres://%s:%s@postgres:5432/%s?sslmode=verify-full\n' '$owner' \"\$(cat '$dir/postgres_password')\" '$db'"
new database_url         sh -c "printf 'postgres://legaladvisory_api:%s@postgres:5432/%s?sslmode=verify-full\n' \"\$(cat '$dir/postgres_app_password')\" '$db'"
new redis_url            sh -c "printf 'rediss://:%s@redis:6379/0\n' \"\$(cat '$dir/redis_password')\""

# Private CA (10 years) and server certificates (2 years) named after the
# compose services, so clients verify the hostname.
tls="$dir/tls"
if [ ! -e "$tls/internal-ca.crt" ]; then
  openssl req -x509 -newkey rsa:3072 -sha256 -days 3650 -nodes \
    -keyout "$tls/internal-ca.key" -out "$tls/internal-ca.crt" \
    -subj "/CN=Legal Advisory internal CA" >/dev/null 2>&1
  chmod 0600 "$tls/internal-ca.key"; finish "$tls/internal-ca.crt"
  echo "created   $tls/internal-ca.crt (keep internal-ca.key offline once certificates are issued)"
fi
for host in postgres redis; do
  if [ -e "$tls/$host.crt" ]; then echo "kept      $tls/$host.crt"; continue; fi
  openssl req -newkey rsa:2048 -nodes -keyout "$tls/$host.key" -out "$tls/$host.csr" \
    -subj "/CN=$host" >/dev/null 2>&1
  printf 'subjectAltName=DNS:%s,DNS:localhost,IP:127.0.0.1\nextendedKeyUsage=serverAuth\n' "$host" > "$tls/$host.ext"
  openssl x509 -req -in "$tls/$host.csr" -CA "$tls/internal-ca.crt" -CAkey "$tls/internal-ca.key" \
    -CAcreateserial -days 730 -sha256 -extfile "$tls/$host.ext" -out "$tls/$host.crt" >/dev/null 2>&1
  rm -f "$tls/$host.csr" "$tls/$host.ext"
  finish "$tls/$host.crt"; finish "$tls/$host.key"
  echo "created   $tls/$host.crt"
done

echo
echo "Now add the third-party secrets (one value per file, no quotes):"
for f in cashfree_secret_key livekit_api_secret fcm_service_account_json; do
  if [ -e "$dir/$f" ]; then echo "  present  $dir/$f"; else echo "  MISSING  $dir/$f"; fi
done
echo "cashfree_secret_key is the production Secret Key from the Cashfree merchant dashboard."
echo "fcm_service_account_json is the Firebase service account key, as one line of JSON."
