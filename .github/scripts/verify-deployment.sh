#!/usr/bin/env bash
# Verifies a deployment from the outside (docs/CI_CD.md §5):
#   1. the backend serves the expected commit (GET /health -> data.release);
#   2. the backend is ready: PostgreSQL and Redis reachable (GET /ready);
#   3. the admin console serves the expected commit and its sign-in page.
#
#   BACKEND_URL=https://api.example.com ADMIN_URL=https://admin.example.com \
#   EXPECTED_RELEASE=<commit sha> .github/scripts/verify-deployment.sh
#
# EXPECTED_RELEASE empty: skip the commit check (e.g. a service that does not
# know its commit). WAIT_SECONDS (default 1200) bounds the wait for the new
# release: Railway builds the image and runs the pre-deploy migrations first.
# Prints status codes and check names only, never response bodies or headers.
set -euo pipefail

: "${BACKEND_URL:?BACKEND_URL is required}"
: "${ADMIN_URL:?ADMIN_URL is required}"
EXPECTED_RELEASE="${EXPECTED_RELEASE:-}"
WAIT_SECONDS="${WAIT_SECONDS:-1200}"
INTERVAL="${INTERVAL:-15}"
BACKEND_URL="${BACKEND_URL%/}"
ADMIN_URL="${ADMIN_URL%/}"

if ! command -v curl >/dev/null || ! command -v jq >/dev/null; then echo "curl and jq are required" >&2; exit 2; fi

fail() { echo "::error::$*"; exit 1; }
# GET url -> sets STATUS and BODY (body kept in memory only).
get() {
  local out
  out="$(curl -sS --max-time 10 -H 'Cache-Control: no-cache' -w '\n%{http_code}' "$1" 2>/dev/null || printf '\n000')"
  STATUS="${out##*$'\n'}"
  BODY="${out%$'\n'*}"
}

# 1 and 3a: wait until both services report the expected release.
wait_release() { # name url jq-path
  local name=$1 url=$2 path=$3 deadline=$((SECONDS + WAIT_SECONDS)) seen=""
  while :; do
    get "$url"
    if [ "$STATUS" = 200 ]; then
      seen="$(printf '%s' "$BODY" | jq -r "$path // empty" 2>/dev/null || true)"
      if [ -z "$EXPECTED_RELEASE" ] || [ "$seen" = "$EXPECTED_RELEASE" ]; then
        echo "ok    $name healthy${seen:+, release ${seen:0:12}}"
        return 0
      fi
    fi
    if [ "$SECONDS" -ge "$deadline" ]; then
      fail "$name: expected release ${EXPECTED_RELEASE:0:12}, last seen '${seen:0:12}' (HTTP $STATUS) after ${WAIT_SECONDS}s"
    fi
    echo "wait  $name: HTTP $STATUS, release '${seen:0:12}'; retrying in ${INTERVAL}s"
    sleep "$INTERVAL"
  done
}

wait_release backend "$BACKEND_URL/health" '.data.release'

# 2: readiness = database and Redis connectivity, as seen by the backend.
get "$BACKEND_URL/ready"
if [ "$STATUS" != 200 ]; then
  # A 503 lists the checks in error.details; name the failing ones.
  failing="$(printf '%s' "$BODY" | jq -r '[.error.details.checks[]? | select(.status != "ok") | .name] | join(", ")' 2>/dev/null || true)"
  fail "backend /ready returned HTTP $STATUS: ${failing:-database or Redis} unreachable"
fi
for check in postgres redis; do
  state="$(printf '%s' "$BODY" | jq -r --arg n "$check" '.data.checks[] | select(.name == $n) | .status' 2>/dev/null || true)"
  [ "$state" = ok ] || fail "backend readiness check '$check' is '${state:-missing}'"
  echo "ok    backend -> $check connectivity"
done

wait_release admin "$ADMIN_URL/api/health" '.release'
get "$ADMIN_URL/login"
[ "$STATUS" = 200 ] || fail "admin /login returned HTTP $STATUS"
echo "ok    admin sign-in page available"

echo "Deployment verified."
