#!/usr/bin/env bash
# Pre-deployment checks for a Railway environment (docs/CI_CD.md §4). Fails,
# and so blocks the deployment, unless:
#   - the environment has been explicitly enabled (DEPLOY_ENABLED=true, a
#     GitHub environment variable set only after the setup was verified);
#   - the GitHub environment has its secret and URLs;
#   - the Railway project token works and the Railway services carry the
#     settings the backend and admin need, with APP_ENV matching the target.
#
# Never prints a variable's value: only names and pass/fail.
#
#   TARGET_ENV=staging DEPLOY_ENABLED=true RAILWAY_TOKEN=… \
#   BACKEND_URL=https://… ADMIN_URL=https://… .github/scripts/preflight.sh
#
# SKIP_RAILWAY=1 skips the Railway CLI checks (local dry runs without a token).
# VERIFY_ONLY=1 checks only the URLs (verifying a running environment changes
# nothing, so it needs neither the token nor DEPLOY_ENABLED).
set -euo pipefail

errors=0
bad() { echo "::error::$*"; errors=$((errors + 1)); }
ok() { echo "ok    $*"; }

case "${TARGET_ENV:-}" in
  development | staging | production) ok "target environment: $TARGET_ENV" ;;
  *) bad "TARGET_ENV must be development, staging or production"; exit 1 ;;
esac

for name in BACKEND_URL ADMIN_URL; do
  value="${!name:-}"
  if [[ "$value" =~ ^https://[A-Za-z0-9.-]+(:[0-9]+)?/?$ ]]; then ok "$name is an https origin"; else bad "$name must be set to an https origin (GitHub environment variable)"; fi
done
if [ "${VERIFY_ONLY:-}" = 1 ]; then
  [ "$errors" -eq 0 ] && { echo "Preflight (verify only) passed."; exit 0; }
  exit 1
fi

if [ "${DEPLOY_ENABLED:-}" = true ]; then ok "deployments enabled for $TARGET_ENV"; else
  bad "DEPLOY_ENABLED is not 'true' for $TARGET_ENV: verify the Railway setup and secrets (docs/CI_CD.md §3), then set the GitHub environment variable DEPLOY_ENABLED=true"
fi

if [ -n "${RAILWAY_TOKEN:-}" ]; then ok "RAILWAY_TOKEN is set"; else bad "RAILWAY_TOKEN is missing (GitHub environment secret: a Railway project token for this environment)"; fi
[ -z "${RAILWAY_API_TOKEN:-}" ] || bad "RAILWAY_API_TOKEN must not be set: use only the project-scoped RAILWAY_TOKEN"

if [ "${SKIP_RAILWAY:-}" = 1 ] || [ "$errors" -gt 0 ]; then
  [ "$errors" -eq 0 ] && echo "skip  Railway checks (SKIP_RAILWAY=1)"
else
  command -v railway >/dev/null || { bad "railway CLI not installed"; exit 1; }
  if railway status --json >/dev/null 2>&1; then ok "Railway project token accepted"; else bad "Railway rejected RAILWAY_TOKEN (expired, revoked or for another project)"; fi

  # Variable NAMES that must exist on each service. Sealed variables are not
  # returned by the CLI, so only non-secret settings are listed here; the
  # backend validates the rest at start-up and the deployment fails its
  # health check without them.
  check_service() { # service expected-app-env name...
    local service=$1 expected=$2 json
    shift 2
    if ! json="$(railway variables --service "$service" --environment "$TARGET_ENV" --json 2>/dev/null)"; then
      bad "cannot read variables of service $service in $TARGET_ENV"
      return
    fi
    for name in "$@"; do
      if printf '%s' "$json" | jq -e --arg n "$name" 'has($n) and (.[$n] | tostring | length > 0)' >/dev/null; then
        ok "$service: $name is set"
      else
        bad "$service: $name is missing"
      fi
    done
    if printf '%s' "$json" | jq -e --arg e "$expected" '.APP_ENV == $e' >/dev/null; then
      ok "$service: APP_ENV matches $expected"
    else
      bad "$service: APP_ENV must be $expected in the $TARGET_ENV environment"
    fi
  }
  # Every deployed environment runs the production safety rules: production
  # uses APP_ENV=production; development and staging use APP_ENV=staging
  # (sandbox payments). APP_ENV=development is for local machines only.
  app_env=staging
  [ "$TARGET_ENV" = production ] && app_env=production
  check_service legaladvisory-backend "$app_env" PORT CLIENT_IP_HEADER STORAGE_DRIVER R2_BUCKET_NAME \
    ANTIVIRUS_PROVIDER CLAMAV_ADDRESS PAYMENTS_PROVIDER CASHFREE_ENVIRONMENT LIVEKIT_URL
  check_service legaladvisory-admin "$app_env" PORT API_BASE_URL ADMIN_PUBLIC_URL
fi

if [ "$errors" -gt 0 ]; then
  echo "Preflight failed with $errors problem(s); nothing was deployed."
  exit 1
fi
echo "Preflight passed."
