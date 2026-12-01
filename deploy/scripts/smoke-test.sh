#!/usr/bin/env bash
# Starts the production stack with throwaway secrets and checks it end to end:
# the image builds, every container becomes healthy, migrations run, /health
# and /ready answer, the API reaches PostgreSQL over TLS as its
# least-privilege role, Redis accepts TLS only, and nothing listens on the host
# except the API on loopback. Then it removes everything it created.
#
#   ./scripts/smoke-test.sh            (from deploy/; needs Docker and openssl)
#
# The third-party secrets it writes are obviously fake (CF_SMOKETEST…,
# a throwaway RSA key); nothing contacts Cashfree, LiveKit or Firebase at
# start-up. Never run it against a real deployment's secrets directory.
# Commands in single quotes run inside the containers; their $ expand there.
# shellcheck disable=SC2016
set -euo pipefail
export MSYS_NO_PATHCONV=1

here="$(cd "$(dirname "$0")/.." && pwd)"
work="$(mktemp -d)"
# Git Bash on Windows: give Docker and openssl Windows-style paths.
if command -v cygpath >/dev/null 2>&1; then here="$(cygpath -m "$here")"; work="$(cygpath -m "$work")"; fi
port="${SMOKE_PORT:-18080}"
project="legaladvisory-smoke"
export SECRETS_DIR="$work/secrets" ENV_FILE="$work/production.env"
compose() { docker compose -p "$project" -f "$here/docker-compose.prod.yml" --env-file "$ENV_FILE" "$@"; }
cleanup() {
  compose down -v --remove-orphans >/dev/null 2>&1 || true
  rm -rf "$work"
}
trap cleanup EXIT
fail() { echo "FAIL: $*" >&2; compose logs --tail 40 >&2 || true; exit 1; }

echo "== secrets"
sh "$here/scripts/init-secrets.sh" "$SECRETS_DIR" >/dev/null
openssl rand -hex 24 | tr -d '\015' > "$SECRETS_DIR/cashfree_secret_key"
openssl rand -hex 32 | tr -d '\015' > "$SECRETS_DIR/livekit_api_secret"
key="$(openssl genrsa 2048 2>/dev/null | tr -d '\015' | awk '{printf "%s\\n", $0}')"
printf '{"type":"service_account","project_id":"smoke-test","client_email":"smoke@smoke-test.iam.gserviceaccount.com","private_key":"%s","token_uri":"https://oauth2.googleapis.com/token"}\n' "$key" \
  > "$SECRETS_DIR/fcm_service_account_json"
chmod 0644 "$SECRETS_DIR"/*

sed -e "s#^API_IMAGE=.*#API_IMAGE=legaladvisory-api:smoke#" \
    -e "s#^API_PORT=.*#API_PORT=$port#" \
    -e "s#^S3_BUCKET=.*#S3_BUCKET=legaladvisory-smoke-test#" \
    -e "s#^CASHFREE_APP_ID=.*#CASHFREE_APP_ID=CF_SMOKETEST0000#" \
    -e "s#^LIVEKIT_URL=.*#LIVEKIT_URL=wss://livekit.invalid#" \
    -e "s#^LIVEKIT_API_KEY=.*#LIVEKIT_API_KEY=smoke-test#" \
    "$here/production.env.example" > "$ENV_FILE"

echo "== build and start"
compose config --quiet || fail "compose file is invalid"
compose up -d --build --wait --wait-timeout 300 >/dev/null 2>&1 || fail "the stack did not become healthy"
[ "$(docker inspect "$(compose ps -aq migrate)" --format '{{.State.ExitCode}}')" = "0" ] || fail "migrations failed"

echo "== endpoints"
curl -fsS "http://127.0.0.1:$port/health" | grep -q '"status":"ok"' || fail "/health"
curl -fsS "http://127.0.0.1:$port/ready" | grep -q '"status":"ready"' || fail "/ready (database and Redis)"

echo "== database: TLS and least privilege"
psql_owner() {
  compose exec -T postgres sh -c 'PGPASSWORD="$(cat /run/secrets/postgres_password)" psql "host=127.0.0.1 sslmode=require user=$POSTGRES_USER dbname=$POSTGRES_DB" -tAc "$0"' "$1"
}
[ "$(psql_owner "SELECT bool_and(s.ssl)::text || ':' || count(*) FROM pg_stat_activity a JOIN pg_stat_ssl s USING (pid) WHERE a.usename = 'legaladvisory_api'")" != "" ] || fail "no API connection"
case "$(psql_owner "SELECT bool_and(s.ssl) FROM pg_stat_activity a JOIN pg_stat_ssl s USING (pid) WHERE a.usename = 'legaladvisory_api'")" in t) ;; *) fail "API connections are not TLS";; esac
[ "$(psql_owner "SELECT rolsuper OR rolcreaterole OR rolbypassrls FROM pg_roles WHERE rolname = 'legaladvisory_api'")" = "f" ] || fail "API role is over-privileged"
if compose exec -T postgres sh -c 'PGPASSWORD="$(cat /run/secrets/postgres_password)" psql "host=127.0.0.1 sslmode=disable user=$POSTGRES_USER dbname=$POSTGRES_DB" -tAc "SELECT 1"' >/dev/null 2>&1; then
  fail "PostgreSQL accepted a plain-text connection"
fi

echo "== redis: TLS only"
compose exec -T redis sh -c 'REDISCLI_AUTH="$(cat /run/secrets/redis_password)" redis-cli --tls --cacert /run/secrets/internal_ca -h redis ping' | grep -q PONG || fail "Redis over TLS"
if compose exec -T redis sh -c 'redis-cli -h redis ping' 2>/dev/null | grep -q PONG; then fail "Redis answered without TLS"; fi

echo "== exposure and hardening"
for s in postgres redis; do
  [ "$(docker inspect "$(compose ps -q $s)" --format '{{json .HostConfig.PortBindings}}')" = "{}" ] || fail "$s publishes a port"
done
[ "$(docker inspect "$(compose ps -q backend)" --format '{{.Config.User}} {{.HostConfig.ReadonlyRootfs}}')" = "65532:65532 true" ] || fail "backend user or filesystem"
if docker inspect "$(compose ps -q backend)" --format '{{json .Config.Env}}' | grep -qE "$(head -c 16 "$SECRETS_DIR/jwt_signing_key")"; then
  fail "a secret value is in the container environment"
fi

echo "OK: production stack healthy"
