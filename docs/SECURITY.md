# Legal Advisory — Security Design

Status: **v1 (Phase 1 — design; structure updated in Phase 2)**
Last updated: 2026-10-08
Target: OWASP ASVS Level 2 · OWASP Mobile Top 10 · India DPDP Act 2023 alignment

---

## 1. Threat model (summary)

| Asset | Threats | Primary controls |
|---|---|---|
| Client legal matters (notes, chats, documents) | IDOR, insider snooping, bucket misconfiguration, URL leakage | Ownership checks in service layer, private S3 + SSE-KMS, 5-min presigned URLs, audited reason-gated staff access, app-level encryption of notes/messages |
| Money (payments, refunds, payouts) | Price tampering, forged payment callbacks, webhook spoofing/replay, refund abuse, payout redirection | Server-side pricing, webhook HMAC verification + event-ID dedupe, provider reconciliation, refund limits + step-up MFA, payout account change cooldown + notification, double-entry ledger |
| Accounts | OTP brute force, SMS pumping, credential stuffing, token theft | OTP attempt limits, per-phone/IP/global SMS caps, argon2id, lockout, short-lived JWT, refresh rotation with reuse detection, secure storage |
| Admin console | Phishing, XSS, CSRF, privilege escalation | Mandatory TOTP MFA, httpOnly cookies via BFF, strict CSP, SameSite=Strict + CSRF token, permission checks server-side, step-up for sensitive actions, audit logs |
| Lawyer verification | Fake lawyers / forged documents | Manual review checklist, document hash, Bar Council enrolment uniqueness, re-verification on regulated field change |
| Availability | Slot squatting (holding slots without paying), booking spam | 15-min holds, max 3 pending holds per client, per-user booking rate limits |
| Platform | DoS, scraping | Railway edge (TLS, per-domain limits), Redis rate limits keyed on the edge's client IP, response caps, pagination limits |

---

## 2. Authentication

### 2.1 Mobile users (CLIENT, LAWYER)
- **Primary factor**: phone OTP (6 digits, CSPRNG, 5-min TTL). OTP stored in Redis as an HMAC (not plaintext) keyed by phone + purpose; max 5 verify attempts then invalidated; resend cooldown 30 s; per-phone, per-IP, per-device and global hourly caps to prevent SMS pumping (toll fraud). Responses never reveal whether a phone is registered.
- **Optional password** (email login): argon2id (m=64 MiB, t=3, p=2, 16-byte salt; parameters versioned in PHC string, rehash on login when upgraded). Min length 10, checked against a breached-password list (k-anonymity HIBP API or local bloom filter). Account lockout with exponential backoff.
- **Lawyers** must verify email (used for verification decisions and payouts).

### 2.2 Staff (ADMIN, SUPER_ADMIN, SUPPORT)
- Invite-only (no self-registration). Email + password + **mandatory TOTP**. Recovery codes (hashed). MFA reset only by SUPER_ADMIN (audited) — and SUPER_ADMIN reset requires another SUPER_ADMIN.
- Staff sessions: access 10 min, refresh 8 h absolute, idle timeout 30 min.
- **Step-up MFA** (fresh TOTP within 5 min) for: refunds above threshold, payouts approval, admin user/role changes, financial settings, viewing private documents/chats.
- Optional IP allowlist per admin user / office VPN.

### 2.3 Tokens
| Token | Format | Lifetime | Storage |
|---|---|---|---|
| Access token | JWT, **EdDSA (Ed25519)**, claims: `sub`, `sid` (refresh family), `roles`, `typ=access`, `iat`, `exp`, `iss`, `aud`, `kid` | 15 min (mobile), 10 min (staff) | Mobile: memory; Admin: httpOnly cookie on BFF |
| Refresh token | Opaque 256-bit random, only SHA-256 hash stored in DB | 30 days sliding, 90 days absolute (mobile); 8 h (staff) | Mobile: `flutter_secure_storage` (Keychain / Android Keystore-backed EncryptedSharedPreferences); Admin: httpOnly cookie |
| Registration token | JWT, phone-bound, single use (jti in Redis) | 10 min | memory |

- **Refresh rotation**: every refresh issues a new refresh token and marks the old one `used_at`. Presenting an already-used token ⇒ **revoke the whole family** and alert (possible theft).
- **Revocation**: access tokens are short-lived; on suspension/password change/logout-all, all refresh tokens are revoked and a `user:{id}:revoked_before` timestamp in Redis lets the API reject outstanding access tokens immediately.
- Signing keys in sealed Railway variables; `kid`-based rotation with overlap window; JWKS not public (single issuer).
- Roles in the token are a hint for routing; authorization-critical checks re-read the user's status/roles (cached in Redis ≤ 60 s, invalidated on change).

---

### 2.4 Implementation (Phase 5)

| Control | Implementation |
|---|---|
| Password hashing | argon2id, m=64 MiB, t=3, p=2, 16-byte salt, PHC strings (`pkg/password`). Hashes are upgraded on login when parameters increase. A database CHECK requires the `$argon2id$` prefix. |
| Password policy | 10 to 128 characters. Must not be a common password or all one character, and must not contain the phone number, email local part or name. |
| Access tokens | EdDSA (Ed25519) JWT with `iss`, `aud`, `sub`, `sid`, `token_use=access`, `exp`, `iat`, `nbf`, `jti` and a `kid` header. 15 minutes. No roles in the token. |
| Authorization source | On every request the middleware verifies the token, then loads status, roles and permissions from PostgreSQL. The session must be active. The result is cached in Redis for at most 60 s and deleted on logout, revocation or password reset. |
| Refresh tokens | 256-bit random value; only the SHA-256 hash is stored. Each one rotates on use. Reuse revokes the whole session (`REUSE_DETECTED`, audited). 30-day sliding lifetime, 90-day absolute. |
| OTP | 6 digits from a CSPRNG, stored in Redis as an HMAC-SHA256 under `OTP_HMAC_KEY`. 5-minute TTL, 5 attempts, single use, scoped by purpose. 30 s resend cooldown applies to every request for a number, whether or not an account exists. |
| Verification tokens | After OTP verification, a single-use opaque token valid 10 minutes, bound to the phone and purpose. A token for one purpose cannot be used for another. |
| Brute force | Per-IP limits on every auth endpoint, and per-number limits on OTP send and verify. They fail closed if Redis is down. Login allows 5 attempts per identifier per 15 minutes, existing or not. After 5 consecutive failures the account locks for 15 minutes, doubling up to 24 hours. Unknown accounts run a dummy hash to equalise timing. |
| Enumeration | Wrong password and unknown account give the same response. OTP send and forgot-password responses are identical whether or not the account exists, and codes are delivered asynchronously. |
| Audit | Registration, login success, failure, denial and lockout, OTP failures, logout, logout-all, session revocation, refresh-token reuse and password reset are written to `audit_logs`. No secrets or raw identifiers are recorded. |
| Staff MFA | Staff sign in through `/auth/staff/*`: password, then a TOTP code (RFC 6238, ±1 step, each code usable once) against a 5-minute, 5-attempt challenge. Secrets are sealed with `MFA_ENCRYPTION_KEY`, which is required outside development. Temporary passwords must be changed at first sign-in. The mobile login still refuses staff with `MFA_REQUIRED`. Not yet: recovery codes and step-up re-authentication. See [ADMIN_CONSOLE.md](ADMIN_CONSOLE.md). |
| Admin console | Every console endpoint checks its permission in the API, and a test runs every role against every endpoint; the console's own checks only hide links. Staff cannot change their own account or remove the last super administrator. Console lists use fixed sort keys and parameterised filters. Document lists show no file names, the audit list shows no IP addresses, and the push log shows no device tokens. |
| Lawyer verification | Every decision, suspension and reinstatement needs its permission in the API (`lawyer.verify`, `lawyer.manage`, both to close an open review by suspension), only the assigned reviewer or a super admin decides, and each writes an audit entry plus an append-only `lawyer_status_events` row (admin, time, previous and new status, reason). Suspension reasons stay internal; the lawyer sees a neutral message. Rejected and suspended lawyers cannot be booked, paid for or rescheduled with. See [LAWYER_VERIFICATION.md](LAWYER_VERIFICATION.md). |
| Support and disputes | Requests are visible only to their requester (404 for anyone else) and to staff with `support.read`; internal notes, internal events and staff names never reach the requester. Attachments are private files (type-checked, virus-scanned) opened through 5-minute links, every link logged with who and why. Deciding a dispute needs `booking.manage`, a refund also `refund.create` (above ₹10,000 `refund.create.unlimited`); the refund amount is computed on the server from the booking. Every action writes an audit entry and an append-only timeline row; message text is never copied into either. Push notifications carry only the ticket or booking ID. See [SUPPORT.md](SUPPORT.md). |

## 3. Authorization

Three layers, all mandatory:

1. **Route-level role gate** (middleware): e.g. `/lawyer/*` requires LAWYER; `/admin/*` requires a staff role.
2. **Permission check** (staff): `authz.Require(ctx, "refund.create")` against role→permission map (DB, cached).
3. **Resource ownership / relationship check** in the **service layer** (not handlers): every query for a user-scoped resource includes the principal, e.g.
   ```sql
   SELECT … FROM bookings WHERE id = $1 AND (client_id = $2 OR lawyer_id = $3)
   ```
   Missing rows return `404` (not `403`) to avoid confirming existence. Repository functions for user-scoped data **require** a `Principal` argument; unscoped variants exist only in admin code paths, are named `…ForAdmin`, and always write an audit entry.

### 3.1 Default role → permission matrix

| Permission | SUPPORT | ADMIN | SUPER_ADMIN |
|---|:-:|:-:|:-:|
| dashboard.read | ✓ | ✓ | ✓ |
| user.read / lawyer.read / booking.read / payment.read | ✓ | ✓ | ✓ |
| user.manage / lawyer.manage | | ✓ | ✓ |
| lawyer.verify | | ✓ | ✓ |
| catalog.manage | | ✓ | ✓ |
| booking.manage | | ✓ | ✓ |
| refund.create (≤ threshold) | | ✓ | ✓ |
| refund.create.unlimited | | | ✓ |
| payout.read | | ✓ | ✓ |
| payout.manage | | | ✓ |
| review.moderate | ✓ | ✓ | ✓ |
| document.read_private (reason) | | ✓ | ✓ |
| conversation.read_private (reason) | | ✓ | ✓ |
| support.read / support.manage | ✓ | ✓ | ✓ |
| notification.manage | | ✓ | ✓ |
| report.read | | ✓ | ✓ |
| settings.read / settings.update | | ✓ | ✓ |
| settings.financial.update | | | ✓ |
| audit_log.read | | ✓ | ✓ |
| admin_user.manage / role.manage | | | ✓ |

Separation of duties: the same admin cannot both create and approve a payout batch; a SUPER_ADMIN cannot modify their own roles.

---

## 4. Input validation & injection

- All request DTOs validated (types, lengths, enums, formats: E.164 phone, email, UUID, RFC 3339) before reaching services; unknown JSON fields rejected (`DisallowUnknownFields`); body size limit 1 MB (JSON), uploads go directly to S3.
- **SQL injection**: only `sqlc`-generated parameterised queries; dynamic sorting via allowlisted enum → static SQL fragments; no string-concatenated SQL. CI greps for `fmt.Sprintf` near query execution.
- Free text (bios, reviews, messages) stored raw, **escaped on output**; admin renders with React (auto-escaping), no `dangerouslySetInnerHTML`. Push/email templates escape variables.
- Filenames: never used in S3 keys or filesystem paths; sanitised for `Content-Disposition`.
- SSRF: the server never fetches user-supplied URLs.

## 5. Payments security

Implemented in Phase 12; details in [PAYMENTS.md](PAYMENTS.md).

- **Never trust client amounts.** Since Phase 8 every price shown to a client is calculated by `pkg/pricing` from the lawyer's stored fee and the platform policy; request bodies cannot carry price components (strict decoding rejects them). `POST /payments/orders` takes only a booking ID; the Cashfree order is created server-side for the booking total (paise converted exactly to rupees). The captured amount is compared with the order and the booking total; a mismatch is never confirmed and is refunded in full (`AMOUNT_MISMATCH`).
- **The app never marks anything paid.** A success callback from the Cashfree Flutter SDK is not proof of payment. `POST /payments/verify` takes only the `order_id`; the server **fetches the order's payments from Cashfree** (`GET /pg/orders/{order_id}/payments`) and applies only what Cashfree reports. A booking is confirmed only by a verified webhook, that server-side fetch, or reconciliation.
- **Webhooks**: `x-webhook-signature` must equal Base64(HMAC-SHA256(`x-webhook-timestamp` + **raw request body**)) with the Cashfree secret key, compared in constant time over the exact bytes received (never a re-encoded body). On failure: 400, a warning log, an audit row (`payment.webhook_rejected`) and no state change; nothing is stored. Events are deduplicated by `x-idempotency-key` (unique constraint; a body hash for older webhook versions) and processed idempotently in the same transaction; statuses never move backwards, so replays are harmless.
- **No card data**: card and UPI details are entered in Cashfree's checkout and never reach the app or the API; stored webhook payloads are sanitised to a whitelist (customer details, card, UPI ID, bank reference, auth ID and gateway details are removed).
- **Reconciliation** (every 60 s): open orders quiet for 2 minutes are fetched from Cashfree; pending payments are left until final; abandoned orders are closed; refunds are sent and confirmed. Daily settlement-report reconciliation against the ledger is planned.
- **Secrets**: `CASHFREE_SECRET_KEY` (and the optional `CASHFREE_WEBHOOK_SECRET`) come only from the environment or `*_FILE` secret files in deployed environments, are used only by the backend, and are never logged; the logger redacts `x-client-secret`, `x-webhook-signature`, `client_secret`, `secret_key` and `payment_session_id`. The Flutter app receives only a per-order `payment_session_id` and the environment name; the admin console receives neither. Start-up validation: `CASHFREE_ENVIRONMENT=production` only in production and `sandbox` everywhere else; the API version must be a date; the base URL cannot be overridden in production. A test asserts that logs contain no secret, signature or card data.
- **Refunds**: cumulative ≤ captured amount (database check and row locks); each refund is recorded before it is sent and sent with our `refund_id`, so a retry after a timeout looks it up and adopts it instead of refunding twice. Refunds owed on historical Razorpay payments are never sent anywhere automatically: they are failed with a reason for staff.
- Payout account changes: re-verification (penny drop), 48-hour cooldown before payouts to a new account, notification to lawyer's email and phone.

## 6. File & document security

- Buckets: the **Cloudflare R2** documents bucket has no public access (no `r2.dev` URL, no custom domain); R2 encrypts objects at rest and is reached only over HTTPS. The backend's API token has Object Read & Write on that bucket only, and its keys never leave the backend. Incomplete multipart uploads expire after a day.
- Upload: presigned **PUT** limited to the exact key, `Content-Type` and `Content-Length` (≤ 10 MB as implemented), 15-minute expiry. Allowed MIME as implemented: `application/pdf`, `image/jpeg`, `image/png` (Word documents are planned). The server verifies the object on `complete`: size, magic bytes, SHA-256, then the malware scan.
- **Malware scanning** before `AVAILABLE`: ClamAV through the `antivirus.Scanner` integration point (implemented in Phase 18; DOCUMENTS.md §5). Another engine, such as GuardDuty Malware Protection for S3 or a cloud API, can implement the same interface. Scanning is required outside development. A file is never treated as clean when the scanner errors, and quarantined files are deleted and never downloadable.
- Download: presigned **GET**, 5-minute expiry, `response-content-disposition=attachment`, issued only after authorization; every issuance written to `document_access_logs`.
- Presigned URLs never logged; app does not cache documents unencrypted beyond the viewing session.
- Explicitly public assets, if ever needed, live in a **separate** public R2 bucket (`R2_PUBLIC_BASE_URL`); the private bucket is never made public.
- **Client profile photos (implemented in Phase 6):** they live in the private bucket and are served only via 15-minute presigned URLs. Uploads go straight to S3 with a signature that pins the content type and exact size. The server then decodes the image, checks that the real format matches the declared one, rejects decompression bombs by checking dimensions first, resizes it, and re-encodes it as a new JPEG. That strips EXIF and GPS data and any embedded payload. Upload IDs are bound to the uploading user and single-use.
- **Lawyer verification documents (implemented in Phase 7):**
  - **Storage.** Files live only in the private bucket under `lawyer-documents/<profile>/<upload>`. PostgreSQL holds metadata only: type, MIME, size, SHA-256, original file name, status and the verification attempt. The object key is never returned by any API.
  - **Upload.** A presigned PUT pins the type and exact size, up to 10 MB, and expires after 15 minutes. On completion the server reads the object, checks the magic bytes for PDF, JPEG or PNG, and computes the SHA-256. A mismatched file is deleted. Upload IDs are bound to the uploading user and single-use.
  - **Download.** Downloads use 5-minute presigned GETs with an attachment disposition. Lawyers can reach only their own documents.
  - **Staff access.** Staff need `lawyer.verify` and a stated reason, and every view is written to the audit log with that reason. The lawyer ID in the path must own the document.
  - **Retention.** Documents that were part of a submitted verification are kept as SUPERSEDED evidence when replaced or deleted. Other replaced files are deleted from storage.
  - **Scanning (Phase 18).** Verification documents are scanned before they are recorded. They fail closed, with 503, when the scanner is unreachable, and an infected file is refused (`DOCUMENT_BLOCKED`, audited as `lawyer.document.blocked`).
  - **Gaps.** Their URL issuance is audited in `audit_logs` (staff views) rather than in `document_access_logs`.
- **Booking documents and chat attachments (implemented in Phases 17–18, DOCUMENTS.md):**
  - **Access.** Only the booking's client and lawyer can reach them, and the server checks this against the booking on every request. Anyone else gets 404, and only the uploader can delete.
  - **Checks.** PDF, JPEG or PNG, as declared (signed into the PUT) and by magic bytes; at most 10 MB; 50 per booking; SHA-256 recorded; malware scan.
  - **Names.** File names are cleaned (base name only, no control or bidirectional-override characters, the extension matching the verified type) and never used in object keys.
  - **URLs and logging.** Downloads are served with the verified content type. Every upload URL, download URL, deletion and quarantine is written to `document_access_logs`.

## 6a. Consultation calls (implemented in Phase 19, CONSULTATIONS.md)

- The LiveKit API key and secret stay on the server, as environment variables. Apps receive only a JWT limited to one room, one identity and what the mode may publish, with no recording or admin grants, expiring when the join window closes.
- Only the booking's client and lawyer can get a token, within the window, checked on every request. Issuing one is audited; tokens are never logged.
- LiveKit webhooks are verified (HS256 with the secret, issuer, expiry, body SHA-256) before anything is read, and redelivered events are ignored.
- Recording is off (D-07). Attendance records are append-only because they decide refunds.

## 6b. Reviews (implemented in Phase 20, REVIEWS.md)

- A review's parties come from the booking, never the request. The database ties them to the booking and refuses later changes to who, what booking and when.
- Public reviews never identify the reviewer. Moderation data and reporters are visible only with `review.moderate`.
- Reporting is limited to the lawyer reviewed and clients with a completed consultation, so competitors and throwaway accounts cannot hide reviews. Writing and reporting are rate limited per user.
- Comments and report details are stored, not logged or copied into the audit log, and control and invisible formatting characters are removed.

## 6c. Push notifications (implemented in Phase 21, NOTIFICATIONS.md)

- Push text is fixed per type and data holds IDs only, so no legal detail, name, amount or review text reaches a lock screen, Google or Apple. Callers cannot pass text.
- The app builds deep links from the type and ID; a payload cannot choose a path, and opened screens still check access through the API.
- Device tokens are never returned, logged or stored with errors. A device stops receiving pushes when its session ends, and a token that moves to another user never receives the previous user's queued pushes.
- The FCM service account key is an environment variable on the server only.

## 6d. Earnings and payouts (implemented in Phase 22, EARNINGS.md)

- The ledger is append-only and every journal must balance, enforced by the database. Corrections are new, audited entries with a reason.
- Every amount is computed on the server from the booking's price fixed at booking time; the app sends no amounts. Staff payout amounts are checked against the available balance under a lock and again at commit.
- Payouts need two people: whoever creates one cannot send it. Status changes are limited by a database trigger, and a payout's lawyer and amount cannot change.
- Lawyers see only their own ledger. Reconciliation logs carry only issue counts; details stay in the database for staff with `payout.read`.

## 7. Transport, headers, platform

- TLS 1.2+ everywhere (ALB policy `ELBSecurityPolicy-TLS13-1-2-2021-06`), HSTS with preload on web domains.
- API headers: `Strict-Transport-Security`, `X-Content-Type-Options: nosniff`, `Referrer-Policy: no-referrer`, `Cache-Control: no-store` on authenticated responses.
- Admin: strict CSP with nonces, `frame-ancestors 'none'`, `Permissions-Policy`, no third-party scripts except vetted.
- CORS: API allows only the admin origin (mobile does not need CORS); credentials not allowed cross-origin since BFF is same-origin.
- Edge: Railway terminates TLS (1.2+) and redirects HTTP to HTTPS; application rate limits cover `/auth/*` and the API. A WAF in front of Railway is not used, because it would hide the client IP (RAILWAY_ARCHITECTURE §3).
- Network: only the API and admin have public domains. PostgreSQL, Redis and ClamAV are reachable only on Railway's private network (WireGuard-encrypted); there are no public database endpoints, except a temporary TCP proxy for one-off administration. PostgreSQL uses TLS (`sslmode=require`); Redis uses AUTH, and plain text is allowed only on `*.railway.internal`. The R2 token is scoped to the documents bucket (object read and write only).
- DB roles (migration `000030`, see DATABASE.md §8): `app_rw` (no DDL; no UPDATE/DELETE/TRUNCATE on append-only tables), schema owner `app_migrate` (DDL, used only by the migrate task), `app_ro` (reporting). Deployed, the API refuses to start as a superuser or schema owner. `DATABASE_URL` must use `sslmode=require` or stricter outside development (a `*.railway.internal` host is also accepted, because that network is encrypted).
- Security audit findings and fixes: [SECURITY_AUDIT.md](SECURITY_AUDIT.md).

## 8. Mobile app security

- Tokens only in secure storage; no sensitive data in `SharedPreferences` or logs.
- Release builds: obfuscation (`--obfuscate --split-debug-info`), `android:allowBackup=false`, no cleartext traffic (Network Security Config / ATS).
- Screens showing documents/chats set `FLAG_SECURE` (Android) and blur on app-switcher (iOS) — configurable.
- Deep links validated against router allowlist; Universal/App Links verified.
- Root/jailbreak detection: advisory only (P2). Play Integrity / App Attest for OTP abuse mitigation (P2, decision pending).
- Certificate pinning: not in v1 (operational risk); revisit.

## 9. Secrets management

- **No secrets in source code, images, or CI logs.** `.env` files are git-ignored; `.env.example` holds names only.
- Runtime secrets are **sealed Railway variables** (not visible in the UI or API, not copied to other environments); rotated (DB creds 30 days via `API_DB_PASSWORD` and a redeploy; JWT keys 90 days).
- Deployments come from Railway's GitHub integration; no cloud credentials are stored in GitHub.
- Secret scanning: GitHub secret scanning + push protection, `gitleaks` pre-commit and CI.

## 10. Logging & privacy

- Structured JSON logs with request ID, user ID (UUID only), route, status, latency.
- **Never logged**: passwords, OTPs, tokens (access/refresh/registration/LiveKit), Authorization/Cookie headers, Cashfree secret key, webhook signatures and payment session IDs, presigned URLs, message bodies, client notes, document names, full phone/email (masked: `+91******3210`), bank account numbers, request/response bodies of sensitive routes.
- `slog` redaction handler with a denylist of keys + typed `Secret`/`PII` wrappers whose `LogValue()` returns `[REDACTED]`.
- Error tracking (Sentry or equivalent) with PII scrubbing; mobile crash reports without user content.
- Log retention: 30 days hot (CloudWatch), 1 year archive.

## 11. Audit logging

Audited events (non-exhaustive): login success/failure (staff), MFA events, token reuse detection, role/permission changes, admin user lifecycle, user suspension/deletion, lawyer verification decisions, lawyer suspension, catalogue changes, settings changes, booking admin cancellations/dispute resolutions, refunds, payout approvals/marks, review moderation, private document/conversation access (with reason), data exports, webhook signature failures.
Properties: append-only (DB grants + trigger), partitioned, daily export to S3 with Object Lock, searchable in admin (`audit_log.read`), never contains secrets.

Lawyer onboarding actions recorded since Phase 7 (written in the same transaction as the change):

| Action | When |
|---|---|
| `lawyer.verification.submitted` | The lawyer submits; includes the attempt number and previous status. |
| `lawyer.verification.review_started` | A reviewer takes the submission. |
| `lawyer.verification.approved` | Approval, with the confirmed checklist. |
| `lawyer.verification.more_information_required` | More information is requested, with the reason. |
| `lawyer.verification.rejected` | Rejection, with the reason. |
| `lawyer.suspended` and `lawyer.reinstated` | Staff suspend or reinstate, with the reason. |
| `lawyer.document.uploaded`, `lawyer.document.deleted` | The lawyer changes documents. |
| `lawyer.document.viewed` | Staff obtain a document URL, with the stated reason. |
| `lawyer.profile.updated`, `lawyer.service.*`, `lawyer.pricing.updated`, `lawyer.availability.updated` | Onboarding changes (section name or changed values, never document content). |
| `catalog.category.created`, `.updated`, `.deactivated`, `.activated` | Admin catalogue changes (Phase 8), with the reason for status changes. |
| `catalog.service.created`, `.updated`, `.deactivated`, `.activated` | Admin service changes, including the price range and how many lawyer services were retired. |

## 12. Data protection & privacy (DPDP Act 2023)

- Explicit, versioned consent at registration (terms + privacy); separate opt-in for marketing.
- Purpose limitation: lawyers see only client name and booking data relevant to their booking; client phone/email are **not** shared with lawyers (communication stays in-platform).
- Data principal rights: access (export my data — P1), correction (profile edit), erasure (account deletion with legal retention exceptions), grievance officer contact in app.
- Public lawyer directory (Phase 9): responses are built from an explicit allowlist of fields. Private documents, KYC and enrolment details, bank and payout details, contact details, the office street address, PIN code and coordinates, booking settings and anything from verification review are never returned. Distance filtering uses the office location on the server only. Reviews never identify the client. An integration test (`TestDiscoveryHidesPrivateData`) seeds such data and checks every directory endpoint for it.
- Breach response runbook: detect → contain → assess → notify Data Protection Board and affected users as required → post-mortem.
- Data residency: all primary data in `ap-south-1`; third parties (Cashfree, FCM, LiveKit, email/SMS) documented in privacy policy as processors.
- App-level encryption (envelope encryption with KMS data keys, AES-256-GCM) for: `bookings.client_notes`, `messages.body`, `admin_users.mfa_secret_enc`, `lawyer_payout_accounts.account_number_enc`. Search over these fields is not supported by design.
  - **Implemented for chat messages (Phase 17):** `pkg/sealbox` seals `messages.body_enc` with AES-256-GCM, bound to the conversation and message IDs, with key IDs for rotation (`MESSAGE_ENCRYPTION_KEY`, `MESSAGE_ENCRYPTION_KEY_ID`, `MESSAGE_ENCRYPTION_PREVIOUS_KEYS`). The key is required outside development. Wrapping it with KMS is still to do (hardening phase). See CHAT.md §6.

## 13. Secure SDLC

- PR reviews required; CODEOWNERS for `payment`, `ledger`, `identity`, `migrations`.
- CI: `golangci-lint` (incl. `gosec`), `govulncheck`, `npm audit`/`osv-scanner`, Trivy image scan, Dependabot, gitleaks, Semgrep rules for IDOR patterns (repository calls without principal).
- Mandatory security tests: IDOR tests per user-scoped endpoint (user A cannot read user B's resources), webhook signature negative tests, concurrent booking tests (N parallel creates for one slot ⇒ exactly one success).
- Pre-launch: third-party penetration test and the Cashfree production activation checklist (production keys, webhook, app/domain whitelisting).

## 14. Incident response
- On-call alerts: webhook signature failure spikes, refund volume anomalies, auth failure spikes, OTP send spikes (SMS pumping), 5xx rate, payment success-rate drop, DB/Redis health.
- Kill switches (platform_settings): disable new bookings, disable OTP sends per country prefix, disable payouts, read-only mode.
