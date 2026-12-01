# Security audit

| | |
|---|---|
| Date | 19 November 2026 |
| Scope | Whole repository: Go API (`backend/`), Flutter app (`frontend/`), Next.js admin console (`admin/`), compose file, CI config, docs |
| State audited | Phases 1 to 26, uncommitted working tree on `main` |
| Result | No CRITICAL findings. 4 HIGH, all fixed. 4 MEDIUM: 3 fixed, 1 open. LOW items are listed with their status. |

The design itself is described in [SECURITY.md](SECURITY.md). This document records what was checked, what was found, what was changed, and what is still open.

## 1. Summary

| ID | Severity | Area | Finding | Status |
|---|---|---|---|---|
| H-1 | HIGH | Dependencies | Go 1.26.5 had 17 standard-library vulnerabilities reachable from our code (including `net/http`, `encoding/asn1`, `encoding/xml`), and `golang.org/x/crypto` was behind. | **Fixed** |
| H-2 | HIGH | Dependencies | Admin console: `zod` < 4.6.6, memory exhaustion while validating large constrained collections (GHSA-mrhx-c7xc-m3w5). | **Fixed** |
| H-3 | HIGH | Admin access | A staff member with a temporary password was sent to the password page only by the console. The API itself served them every admin endpoint, so the password could be used without ever being changed. | **Fixed** |
| H-4 | HIGH | Database permissions | The API connected as the schema owner, a superuser. The least-privilege roles in SECURITY.md existed only on paper. A compromised API could drop the append-only triggers and rewrite the audit log and the ledger. | **Fixed** |
| M-1 | MEDIUM | Database / transport | Without `sslmode`, a deployed `DATABASE_URL` used `prefer`, which silently falls back to plain text. | **Fixed** |
| M-2 | MEDIUM | Session management | Revoking sessions inside a transaction (for example, suspending a user) cleared the principal cache before the commit. A concurrent request could cache the still-active session again for up to 60 s. | **Fixed** |
| M-3 | MEDIUM | Dependencies | `github.com/go-chi/chi/v5` 5.3.2 (GHSA-j6qf-3m9c-vwj3, CVSS 4.8). govulncheck found no reachable path. | **Fixed** (upgraded) |
| M-4 | MEDIUM | Database / transport | `sslmode=require` encrypts but does not verify the server certificate. | **Fixed for the Docker deployment** (`verify-full` and verified Redis TLS, private CA; DEPLOYMENT.md). On Railway the database is reached over the WireGuard-encrypted private network with `sslmode=require` (its certificate is self-signed, so `verify-full` is not possible): see §6 |
| L-1 | LOW | Dependencies | 7 moderate npm advisories in development tooling (`@typescript-eslint/*`). | **Fixed** (`npm audit fix`) |
| L-2 | LOW | Code hygiene | Stale comment in the admin BFF said token refresh was "added with the authentication phase"; refresh already happens in `src/proxy.ts`. | **Fixed** |
| L-3 | LOW | Secrets scan | gitleaks hits are all test fixtures (random test webhook secrets, test passwords) or generated files in the git-ignored `.next/` build cache. | Accepted; no real secrets |
| L-4 | LOW | Static analysis | gosec: 10 findings, all reviewed as false positives or intended (§3.3). | Accepted |
| L-5 | LOW | Admin access | No step-up re-authentication before sensitive staff actions, and no MFA recovery codes. Both were already listed as not done. | Open, tracked in ADMIN_CONSOLE.md §4 |
| L-6 | LOW | Mobile | Flutter dependencies have newer versions available; OSV reports no advisories for the locked versions. No certificate pinning (a decision recorded in SECURITY.md §8). | Open / accepted |

## 2. Fixes

### H-1 Go toolchain and modules
- `backend/go.mod`: `toolchain go1.26.11`; `golang.org/x/crypto` v0.59.0, which also moved `x/sys` to v0.50.0 and `x/text` to v0.44.0.
- `backend/Dockerfile`: build image `golang:1.26.11-alpine`.
- Afterwards, `govulncheck` reports **No vulnerabilities found**.

### H-2 and L-1 Admin console dependencies
- `admin/package.json`: `zod` ^4.6.6, plus `npm audit fix` for the development tooling.
- Afterwards, `npm audit` reports **found 0 vulnerabilities**.

### H-3 Temporary staff passwords enforced by the API
- **The flag.** `authz.Principal` carries `PasswordChangeRequired`, loaded from `admin_users.must_change_password` on every request (`auth/store.go loadPrincipal`) and never taken from the client.
- **The gate.** `RequireStaff` and `RequirePermission` answer 403 `PASSWORD_CHANGE_REQUIRED` while the flag is set, and `Principal.Can` returns false.
- **Still allowed.** Only `POST /auth/staff/password` and `GET /admin/me` stay open, through `authz.RequireStaffPendingPasswordChange()`.
- **Spec.** The new code is in the OpenAPI `ErrorCode` enum.
- **Test.** `tests/staff_test.go` `TestStaffChangesTemporaryPassword` checks that `/admin/support/tickets`, `/admin/dashboard` and `/admin/categories` are refused before the change and work after it.

### H-4 Least-privilege database roles
- **Migration `000030_db_roles`** creates the NOLOGIN group roles:
  - `app_rw` (API and worker): DML only, with `schema_migrations` read-only. It has no UPDATE, DELETE or TRUNCATE on any table guarded by an append-only trigger (`audit_logs` and every partition, `ledger_entries`, `ledger_reconciliation_runs`, `booking_status_history`, `lawyer_status_events`, `consultation_events`, `document_access_logs`, `support_ticket_events`).
  - `app_ro`: SELECT only.
- **Schema.** CREATE on `public` is revoked from PUBLIC. Default privileges cover tables added by later migrations, and `ensure_audit_log_partition` revokes the same rights on each new monthly partition.
- **No passwords in source.** Login roles are created by `migrate deploy` (Railway pre-deploy) or the self-hosted stack's init script, with passwords from sealed variables or secret files.
- **Startup check.** `database.RequireLeastPrivilege` (`pkg/database/privileges.go`) runs in `app.Run` outside development and test. The API refuses to start if its login is a superuser (or `rds_superuser`), belongs to the schema owner, can create objects in `public`, can create roles, or bypasses row-level security.
- **The whole integration suite now runs the API as a member of `app_rw`** (`tests/dbtest_test.go`), so any query that needs more than DML fails in tests.
- **Role test.** `tests/db_roles_test.go` checks:
  - the startup check accepts `app_rw` and refuses the owner;
  - DDL, `DISABLE TRIGGER`, `DROP FUNCTION`, `TRUNCATE`, writes to `schema_migrations` and `session_replication_role` are all refused;
  - every append-only table is non-updatable for the role, including a partition created later.
- **The triggers still apply.** They remain the second line of defence, and the existing trigger tests run as the owner.

### M-1 Database TLS
`config.validateDeployed` refuses a `DATABASE_URL` without `sslmode=require`, `verify-ca` or `verify-full` outside development. Covered by the config tests.

### M-2 Principal cache after commit
- **New helper.** `database.AfterCommit` (in `pkg/database/database.go`) runs a function after the surrounding transaction commits, and never if it rolls back.
- **The fix.** `auth.Service.invalidatePrincipal` clears the cache at once and, inside a transaction, again after the commit.
- **Test.** `TestAfterCommitRunsOnlyAfterCommit`.

### M-3 chi
Upgraded to `github.com/go-chi/chi/v5` v5.4.0. All tests pass.

## 3. Tooling

| Tool | Target | Result |
|---|---|---|
| govulncheck v1.1.4 | backend, with tags `integration` | Before: 17 reachable stdlib vulnerabilities, 3 in imported packages. After: none. |
| OSV-Scanner v2.2.2 | `frontend/pubspec.lock` (182 packages), `admin/package-lock.json` (492), `backend/go.mod` (47) | Before: one (chi, M-3). After the upgrade, govulncheck is clean. |
| npm audit | admin | Before: 1 high, 7 moderate. After: 0. |
| gosec v2.22.8 | backend | 10 findings, all triaged (§3.3). |
| gitleaks v8.28.0 | whole repository, working tree | No real secrets (§3.4). |
| golangci-lint v2.14.0 | backend, with tags `integration,perf` | 0 issues |
| Redocly CLI 2 | `api/openapi.yaml` | Valid |
| Manual search | whole repository | §3.5 |

All test suites pass after the fixes:
- **Backend:** unit tests and the integration tests (`go test -tags integration ./...`).
- **Admin:** `npm run check` (types, lint, unit tests, production build).
- **Flutter:** `flutter analyze` (no issues) and `flutter test` (303 passed).

### 3.3 gosec triage

| Rule | Location | Why it is safe |
|---|---|---|
| G115 int overflow | `pkg/password` (Argon2 parameters), `pkg/totp` (time step), `pkg/antivirus` (chunk length) | The values come from constants or bounded configuration, or are at most the chunk size. |
| G101 hardcoded credentials | `internal/auth/errors.go` (error-code constants), `pkg/fcm` (Google token URL) | Not credentials. |
| G505 SHA-1 | `pkg/totp` | RFC 6238 TOTP with HMAC-SHA1 is what authenticator apps implement. HMAC-SHA1 is not affected by SHA-1 collisions. |
| G306 file mode 0644 | `cmd/migrate create`, `cmd/dbdoc` | Developer tools writing source files and docs into the repository. |

### 3.4 gitleaks triage
- **Test fixtures:** `config_test.go`, `livekit_test.go` and `payments_test.go` hold test-only webhook and API secrets; `auth_test.go` a test password; `earnings_test.go` an idempotency key.
- **Build cache:** 26 hits in generated files under the git-ignored `admin/.next/` cache.
- **Ignored env files:** `backend/.env` and `admin/.env*` are git-ignored. The committed `.env.example` files and `docker-compose.yml` contain only local placeholders such as `localdev-change-me`.

### 3.5 Manual search
Searched for:
- hardcoded secrets, API keys, passwords and tokens;
- string-built SQL;
- debug switches and TODO/FIXME/HACK;
- "bypass", "skip auth", "mock" and "fake" outside tests;
- temporary shortcuts.

What was found:
- **No mock authentication, fake authorization or production bypass.**
- **Development-only switches are refused by deployed config.** `OTP_DEV_LOG` (prints OTP codes) and ephemeral keys (JWT signing, OTP HMAC, MFA, chat encryption) are rejected outside development by `config.validateDeployed`, as are:
  - `LOG_LEVEL=debug`;
  - rate limiting turned off;
  - plain `redis://`, `ws://` LiveKit and non-HTTPS S3;
  - static S3 keys with `STORAGE_DRIVER=s3` (R2 uses its scoped API token);
  - no antivirus, no S3 and no payment gateway;
  - (new) a database without TLS.
- **Test fakes** (fake LiveKit and FCM servers) live only in `_test.go` files; the fake Cashfree server lives in `pkg/cashfree/cashfreetest`, which only tests import.

## 4. Areas reviewed

| Area | Verdict | Evidence |
|---|---|---|
| Authentication | Good | Phone OTP for clients and lawyers. Staff use password then TOTP: one-time challenge, codes not reusable, secrets encrypted. Argon2id. Failed passwords lock the account (`locked_until`). |
| JWT | Good | Ed25519, `kid`. Issuer, audience and expiry checked. 15-minute access tokens. Every request reloads the session and roles from the database (60 s cache, cleared on revoke), so a token's claims are never trusted alone. |
| Refresh tokens | Good | Opaque, stored as SHA-256 hashes, rotated on every use. Reuse revokes the whole token family. Absolute session lifetime. |
| RBAC | Good, H-3 fixed | `authz.RequireRoles` / `RequirePermission` on every route group; permissions come from database roles, never from the client. The admin console checks are for display only; the API authorizes every call. |
| IDOR | Good | Bookings, documents, chat, consultations, payments, payouts, notifications, availability, services, reviews and support queries are scoped by the caller's ID in SQL. Another user's resource answers 404, not 403. Covered by the integration tests ("privacy between requesters" and others). |
| SQL injection | Good | pgx with positional parameters everywhere. Dynamic `ORDER BY` / filters use allowlists (for example `?sort=password_hash` returns 422). No string-built values. |
| XSS | Good | React escaping, no `dangerouslySetInnerHTML` with user data. Strict nonce-based CSP with `frame-ancestors 'none'`. API responses are JSON with `nosniff`. Flutter renders text, not HTML. |
| CSRF | Good | Admin tokens live in httpOnly, Secure, `SameSite=Strict`, `__Host-` cookies. The BFF rejects changing requests whose `Origin` is not the console's. Server actions are protected by Next.js origin checks. The mobile API uses bearer tokens, so CSRF does not apply. |
| CORS | Good | Allowlist of the admin origin only, no credentials. The mobile app does not need CORS. |
| Rate limiting / brute force | Good | Redis limiter on OTP send and verify, login, staff login, MFA, refresh, bookings, uploads, reviews and reports. It fails closed if Redis is down. Account lockout after repeated password failures. |
| File uploads | Good | Presigned PUT straight to the private bucket. The server then checks size and sniffs the content type (PDF, JPEG, PNG only), and ClamAV scans the file (required when deployed). Attachments are bound to the uploader and usable once. |
| S3 / presigned URLs | Good | Private bucket. Uploads valid 15 min, downloads 5 min. Every download link is written to `document_access_logs` with a reason for staff. No public URLs. |
| Payment webhooks / Cashfree | Good | (Re-checked after the switch from Razorpay to Cashfree.) Signature = HMAC-SHA256(timestamp + raw body) compared with `hmac.Equal`. Events deduplicated by `x-idempotency-key`. A booking is confirmed only when Cashfree reports the payment successful (webhook or server-side fetch); the SDK callback is ignored. Prices and fees computed on the server (client price fields ignored). Card data never reaches us (Cashfree checkout). The secret key never leaves the backend. No secrets logged. |
| Admin access | Good, H-3 fixed | Staff only. MFA required. Permission per action. Cannot change own roles or remove the last super administrator. Every action audited. L-5 open. |
| Sensitive data / PII | Good | Chat messages encrypted at rest (AES-GCM via `pkg/sealbox`, key ring). Phone numbers masked in logs and audit entries (`logger.MaskPhone`). Push payloads carry only IDs and fixed text. Support audit entries do not contain message text. |
| Logs | Good | Access log records method, route pattern and status, never query strings or bodies. `pkg/logger` redacts token, password, secret, authorization, OTP and signature keys. The Flutter HTTP log runs in debug builds only, without headers or bodies. |
| Error messages | Good | `response.WriteError` maps unknown errors to a generic 500 with a request ID; details stay in the log. DSN parse errors are not echoed (they can contain the password). |
| Secrets | Good | All from environment (sealed Railway variables) or secret files. Deployed config refuses ephemeral or development keys. No secrets in the repository (§3.4). |
| Database permissions | H-4 and M-1 fixed, M-4 open | §2 |
| API validation | Good | `go-playground/validator` on every body, `MaxBytesReader` body limit, unknown enum values rejected, money in integer paise. |
| Session management | Good, M-2 fixed | Logout, logout everywhere, password change and suspension revoke sessions in the database and the cache. Session list per device. WebSocket chat authenticates in the first message, never in the URL. |
| Deep links | Good | The Flutter router accepts only its own routes. IDs from links and pushes must match `^[0-9A-Za-z-]{1,64}$` (`app_router.dart`, `notifications/application/deep_links.dart`). A push payload never chooses a path: the app builds the route from the type and ID, and anything unusable opens the inbox. The screen then loads through the API, which answers 404 for anything that is not the caller's. |

## 5. Verification
1. **Backend unit and integration tests** pass with the API connected as `app_rw`. That includes the new tests: `TestApplicationRoleIsLeastPrivilege`, `TestAfterCommitRunsOnlyAfterCommit` and `TestPrivilegeProblems`, plus the updated `TestStaffChangesTemporaryPassword` and `TestStaffManagement`.
2. **Migrations** reach version 30 and round-trip.
3. **Lint, spec lint, the admin console check and the Flutter checks** are clean (§3).

## 6. Open items and recommendations

| ID | Recommendation | When |
|---|---|---|
| M-4 | Railway: `sslmode=require` over the private network (self-signed server certificate; traffic also WireGuard-encrypted). If the database ever moves to a provider with a verifiable CA, switch to `sslmode=verify-full` with `sslrootcert`. | Revisit on any database move |
| Infra | ~~Terraform: create `app_migrate` and the login roles; run the monthly `ensure_audit_log_partition` job as `app_migrate`.~~ **Done for Railway (Phase 31):** `migrate deploy` (pre-deploy) runs as the owner, creates the API login in `app_rw` and the audit partitions 12 months ahead. | Done |
| L-5 | Step-up re-authentication for refunds, role changes and payouts; MFA recovery codes. | Phase 28 or before beta |
| L-6 | Upgrade the Flutter dependencies, and keep Dependabot and the OSV scan in CI. | Ongoing |
| Process | Add govulncheck, `npm audit --audit-level=high`, gitleaks and OSV-Scanner as CI jobs, so these checks run on every pull request. | Next CI change |
| Testing | External penetration test and a mobile (MASVS) review before launch. Nothing in this audit was tested against a deployed environment. | Before launch |

## 7. Rerunning the audit

```bash
cd backend
go run golang.org/x/vuln/cmd/govulncheck@v1.1.4 -tags integration ./...
go run github.com/securego/gosec/v2/cmd/gosec@v2.22.8 -quiet -exclude-generated ./...
go run github.com/zricethezav/gitleaks/v8@v8.28.0 dir .. --redact
go run github.com/google/osv-scanner/v2/cmd/osv-scanner@v2.2.2 scan source \
  -L ../frontend/pubspec.lock -L ../admin/package-lock.json -L go.mod
cd ../admin && npm audit
```
