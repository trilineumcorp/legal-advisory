# Legal Advisory — Development Plan

Status: **Phase 26 (Support and disputes) complete**
Last updated: 2026-11-18

---

## 1. Repository layout

Monorepo. `frontend/` holds the Flutter app (decision D-01: keep the name). Items marked *(later)* are added by the phase that needs them.

```
legaladvisory/
├── README.md  docker-compose.yml  .env.example
├── .gitignore  .gitattributes  .editorconfig
├── .github/
│   ├── workflows/                  # ci.yml, railway-deploy.yml (docs/CI_CD.md); contract-ci, mobile-release (later)
│   ├── dependabot.yml
│   └── pull_request_template.md
├── docs/                           # this documentation set; ADRs and runbooks (later)
├── backend/
│   ├── cmd/api/                    # HTTP API entry point; cmd/worker (later)
│   ├── internal/
│   │   ├── app/ config/ server/ module/        # composition root, config, router, Module contract
│   │   └── auth/ users/ lawyers/ categories/ services/ availability/ bookings/ payments/ refunds/
│   │       reviews/ consultations/ chat/ documents/ notifications/ payouts/ support/ admin/ audit/
│   │           └── <module>/{module.go, api.go, events.go, domain/, service/, store/, http/, jobs/}
│   ├── pkg/                        # database, cache, logger, middleware, validator, storage, response, requestid
│   ├── migrations/                 # NNNNNN_name.up.sql / .down.sql (golang-migrate)
│   ├── tests/                      # router tests; integration tests (build tag "integration")
│   ├── api/openapi.yaml            # API contract (later, with the first endpoints)
│   └── Makefile  Dockerfile  .golangci.yml  .env.example  go.mod
├── frontend/                       # Flutter app (CLIENT + LAWYER)
│   ├── lib/{core,features}/        # see ARCHITECTURE §5.2
│   ├── env/                        # dev.json (non-secret); staging/prod injected by CI
│   ├── test/
│   └── pubspec.yaml  analysis_options.yaml  build.yaml
├── admin/                          # Next.js admin console
│   ├── src/{app,components,lib}/  proxy.ts
│   ├── src/lib/__tests__/          # vitest; Playwright e2e (later)
│   └── package.json  next.config.ts  eslint.config.mjs  .prettierrc.json  vitest.config.mts  .env.example
└── infrastructure/                 # Railway + Cloudflare R2 notes (no AWS; see infrastructure/README.md)
```

---

## 2. Engineering standards

- **Definition of Done**: code + tests (unit, integration for stores/HTTP, IDOR tests for user-scoped endpoints), OpenAPI updated, migrations reversible, audit events for privileged actions, docs updated, CI green, reviewed.
- Trunk-based development; short-lived branches; Conventional Commits; squash merge.
- Backend coverage target ≥ 80 % on `domain/` and `service/` of booking, payment, ledger, identity.
- Every integration behind an interface with an in-memory fake for tests and local dev.
- ADRs for any decision that changes this design.

---

## 3. Phases

Durations are estimates for a team of ~2 backend, 2 Flutter, 1 web, 0.5 DevOps, 0.5 QA. Each phase ends with a demo and a go/no-go.

### Phase 1 — Discovery & design ✅
- Workspace inspection, requirements, architecture, DB, API, security, plan.
- **Exit**: decisions in README "Decisions requiring attention" resolved.

### Phase 2 — Project foundation ✅
Done:
- Repo hygiene: `.gitignore`, `.gitattributes` (LF), `.editorconfig`, PR template, Dependabot, git init.
- `docker-compose.yml`: PostgreSQL 16 + PostGIS and Redis 7, bound to localhost.
- Backend: Go module, 18 module packages behind a `Module` interface, typed env config with production safety checks, redacting logger, chi router with request ID / client IP / recoverer / access log / security headers / body limit / CORS, problem+json errors, strict JSON validation, pgx pool + TxManager, Redis cache, storage contract, `/healthz` and `/readyz`, first migration (extensions + helper triggers), Makefile, distroless Dockerfile, golangci-lint config, unit + router + integration tests.
- Flutter: Riverpod, GoRouter role guard (client / lawyer / staff-blocked), Dio with auth interceptor and single-flight refresh, secure token storage, Freezed + json_serializable models, theme, placeholder screens, tests.
- Admin: Next.js 16 + TypeScript + Tailwind, server-side session lookup and per-page permission guards, permission-filtered navigation, BFF proxy, CSP nonces via `proxy.ts`, ESLint + Prettier + Vitest, env validation.
- CI workflows for backend, mobile and admin.

Moved to later phases: OpenAPI contract and codegen (implemented in Phase 4; endpoints are added to it as they ship), River job queue and `cmd/worker` (first background job), sqlc (first queries), MinIO / Mailpit / LiveKit in compose (their integration phases), Terraform (Phase 29 hardening, or earlier once D-13 is decided), shadcn/ui (with the first data-heavy admin screens).

### Phase 3 — Database foundation ✅
Done:
- 12 schema migrations covering all 44 tables, plus a reference-data seed (roles, 12+36 legal categories, 19 service templates). No personal or sample data.
- Integrity enforced in the database: double-booking exclusion constraint, booking and payment state machines, immutable booking terms, payment = booking total, refund cap, review eligibility, balanced ledger journals, append-only evidence tables, four-eyes payouts.
- `cmd/migrate` (embedded migrations: up/down/goto/status/force/create) and `cmd/dbdoc` (generated schema reference).
- Database tests (23, including concurrent double-booking and refund races) on a throwaway database; CI runs migrations up/down/up and checks the schema reference is current.
- Docs: [DATABASE.md](DATABASE.md), generated [DATABASE_SCHEMA.md](DATABASE_SCHEMA.md).

Carried into Phase 5: seed permissions and role-permission links with the authentication feature.

### Phase 4 — Backend core infrastructure ✅
Done:
- Standard response envelope for every response, with internal errors never exposed. Panics, database and upstream failures become a generic `INTERNAL_ERROR`, and the cause is logged with the request ID.
- Request-scoped structured logging tagged with `request_id`, a request timeout on `/v1`, and a Redis GCRA rate limiting foundation: a per-IP default, fail-open or fail-closed per policy, `RateLimit-*` and `Retry-After` headers.
- Request validation helpers: strict JSON, field errors with safe messages, UUID path parameters (malformed IDs return 404), cursor pagination and enum query parameters.
- `GET /health` and `GET /ready` (dependency checks with a timeout, no error leakage), plus `GET /openapi.yaml` outside production.
- OpenAPI 3.1 foundation (`backend/api/openapi.yaml`): envelopes, error codes, shared responses, headers and parameters. Tests keep it matched to the router and the error codes, and Redocly lint is clean.
- New configuration with validation: request and readiness timeouts, rate limits that cannot be disabled outside development, and the API docs switch.
- The Flutter error parsing and the admin BFF and session lookup moved to the envelope.

### Phase 5 — Authentication & authorization ✅
Done (backend):
- **Accounts:** client and lawyer registration, with the phone proven by OTP and the role fixed by the endpoint. Lawyers also get a DRAFT profile.
- **Sign-in:** phone or email plus password, and OTP sign-in. Ed25519 access tokens; rotating refresh tokens with reuse detection; logout, logout-all and per-session revocation; forgot and reset password via OTP; `GET /me` and `GET /me/sessions`.
- **RBAC:** authentication middleware that loads the principal from the database (roles are never taken from the client or the token), `authz.RequireRoles`, `RequireStaff` and `RequirePermission`, and the permission seed (migration 000014). `GET /admin/me` is the first staff-only route.
- **Brute-force protection:** per-IP and per-subject rate limits that fail closed, account lockout, constant-time handling of unknown accounts, and OTP attempt limits and cooldowns.
- **Audit logging** of every security-relevant auth event.
- **Tests:** unit tests for passwords, tokens and RBAC, plus 23 end-to-end auth tests on PostgreSQL and Redis. They cover invalid credentials, expired, revoked and forged tokens, invalid and reused refresh tokens, wrong role, cross-user access, duplicate registration, lockout, OTP limits, suspension and password reset. Mutation checks confirmed the key security tests fail when protections are removed.
- **API prefix:** moved to `/api/v1`, with the admin BFF and the Flutter base URL updated.

Carried forward:
- **Staff sign-in:** TOTP MFA, enrolment and step-up (admin console phase).
- **Mobile auth screens:** wiring the Flutter app to these endpoints (with the onboarding phase).
- **SMS provider:** an integration is needed before staging (decision D-09). Until then OTP codes appear in the development log only.

### Phase 6 — Client/User module ✅
Done (backend):
- **Profile:** `GET /me` with an explicit allowlist of fields and an ETag. `PUT /me` is a full replacement covering name, locale and time zone, plus the client's address, preferred languages, date of birth and gender, with `If-Match` concurrency.
- **Notification preferences** with time-stamped marketing consent.
- **Profile photo:** a presigned direct upload to private S3, followed by server-side validation and JPEG re-encoding that strips metadata. Served by short-lived URLs.
- **Account deletion request:** requires the password, is blocked by open bookings or unsettled earnings, starts a 30-day grace period with sign-out everywhere, and can be cancelled. Every change is audited.
- **IDOR by design:** no endpoint takes a user ID. Tests try ID paths, query parameters, body IDs and another user's upload ID, and a mutation check confirmed the upload-ownership test fails if that scoping is removed.
- **Infrastructure:** the S3 storage adapter, with MinIO in docker compose and CI; migration 000015; public APIs on the auth, lawyers, bookings and payouts modules for cross-module checks.

Carried forward:
- **Anonymisation job:** anonymising accounts after the grace period comes with the background worker.
- **Phone and email changes:** verified flows for changing them.
- **Mobile profile screens.**

### Phase 7 — Lawyer onboarding & verification ✅
Done (backend):
- **13-step onboarding API.** Steps 1–8 are profile sections under `PUT /lawyer/profile/*`: personal, professional, Bar enrolment, practice areas, languages, jurisdiction, office and consultation types. Steps 9–11 are services, pricing and weekly availability, owned by the services and availability modules. Step 12 is documents and step 13 is submission. `GET /lawyer/onboarding` returns a server-computed checklist with what is missing.
- **Statuses:** DRAFT, SUBMITTED, UNDER_REVIEW, MORE_INFORMATION_REQUIRED, APPROVED, REJECTED and SUSPENDED. Allowed transitions are enforced in the service layer and again by a database trigger (migration 000016).
- **Editing rules.** Sections lock while SUBMITTED or UNDER_REVIEW. After approval, verified sections need re-verification, while languages, office, services, pricing and availability stay editable. Suspended lawyers cannot edit.
- **Verification documents.** A presigned upload goes to private S3. The server checks magic bytes, records the SHA-256 and stores metadata only in PostgreSQL. Downloads use 5-minute URLs. Replaced documents that were part of a submission are kept as evidence.
- **Admin review.** The queue is FIFO. Start-review assigns the reviewer, and only that reviewer (or a super admin) decides. Approval needs the full checklist. Requests for information and rejections need a reason the lawyer sees. Staff document views need a reason and are audited. Suspend and reinstate need `lawyer.manage`.
- **Audit log** entries for submission, review start, approval, more-information requests, rejection, suspension, reinstatement, document upload, view and delete, and every section change.
- **Public directory (minimal):** `GET /lawyers` with category, city, language and mode filters, and `GET /lawyers/{idOrSlug}`. Only APPROVED, active and bookable lawyers with a live service are shown, through one predicate. Private fields are never included.
- **Catalogue:** public `GET /categories` tree and `GET /service-templates` (renamed `GET /services` in Phase 8). Service prices, durations and modes are validated against the template on the server.
- **Tests:** unit tests for the checklist, editability, cursors and file names. Six integration tests cover the full workflow, hidden-in-every-status checks, RBAC, document IDOR, private storage, validation and the database trigger. Mutation checks confirmed the visibility and audit tests fail when broken.

Carried forward:
- **Notifications** for verification decisions arrive with the notifications foundation.
- **Malware scanning** of uploaded documents is not yet done. Documents are AVAILABLE right after the content-type check.
- **Admin CRUD** for categories and service templates, and the admin console screens (verification queue and document viewer).
- **Flutter** onboarding wizard and verification status screens.
- **Re-verification flow** for approved lawyers who need to change verified sections.

### Phase 8 — Legal categories, services & pricing ✅
Done (backend):
- **Admin-managed catalogue.** Staff list categories and services, including inactive ones. Admins with `catalog.manage` create, update, deactivate and reactivate them under `/admin/categories` and `/admin/services`. Every change is audited with the acting admin, and deactivation needs a reason.
- **Category rules.** Two levels at most. Deactivating a parent also deactivates its subcategories. A subcategory cannot be activated under an inactive parent. Slugs come from the name unless given and must be unique.
- **Service rules.** Each service defines the allowed consultation types, durations and fee range. An admin change that would leave active lawyer services outside the new rules is refused with the number affected. Deactivating a service stops new lawyer services; `retire_lawyer_services` also switches off existing ones.
- **Public catalogue:** `GET /categories` and `GET /services`, which replaces `/service-templates`, filtered by category or slug and including subcategories, plus `GET /services/{id}`. Services of inactive categories are hidden.
- **Default catalogue (migration 000017).** It adds Documentation, Immigration and Other, each with a service. Six display names now match the product list, for example Property Law and Tax Law. Seeded names are changed only while an admin has not edited them.
- **Lawyer service configuration:** service, title, description, duration, consultation type, fee and active status, including changing the consultation type and saving inactive drafts. Changes write only the columns that changed, so a service on a retired template can still be renamed or switched off.
- **Server-side pricing (`pkg/pricing`).** The lawyer sets only the consultation fee. The server calculates the client price (fee, convenience fee, GST and total) and the lawyer's share (commission and earnings) from the pricing policy in `platform_settings`. Lawyer services, public profiles and `POST /lawyer/pricing/preview` all return this breakdown. Price components sent by a client are rejected, and an invalid policy fails closed.
- **Flutter:** a catalogue data layer (models, repository and Riverpod providers) that loads categories and services from the API. Nothing is hardcoded.
- **Tests:** unit tests for pricing (rounding, parts always add up, extremes), slugs and optional fields. Five integration tests cover the public catalogue, the category and service lifecycles, admin RBAC, lawyer service configuration and pricing policy changes. Mutation checks confirmed the guard and permission tests fail when broken.

Carried forward:
- **Pricing policy values** (commission, convenience fee, GST) are placeholders until decision D-03. Admin endpoints for settings come with the settings phase.
- **Admin console screens** for the catalogue, and category icons.
- **Booking quotes** will use `services.Quote`, which already returns the server price.

### Phase 9 — Lawyer discovery ✅
Done (backend):
- **Search API.** `GET /lawyers` has text search, filters for legal category, service, location (city, state, distance), language, experience, consultation type, fee range, availability and rating, eight sort orders and keyset pagination. The service, consultation type and fee filters apply to the same service.
- **Lawyer endpoints.** `GET /lawyers/{id}` with `/services`, `/reviews` and `/availability`, all by ID or slug and all 404 for anyone not discoverable.
- **Visibility.** Only APPROVED lawyers with an active account who accept bookings and offer an active service appear. Private documents, KYC and enrolment details, bank and contact details and verification notes are never returned.
- **Slot engine** (`availability.Calendar`). Slots come from weekly rules and overrides, minus bookings, with notice, horizon and buffer applied. It is DST-safe and unit-tested, and it serves both the availability filter and the slot endpoint. Bookings expose only their busy periods.
- **Database (migration 000018).** A full-text search column with a GIN index, partial indexes for every directory filter and sort, a per-lawyer services index by type and fee, and two read views that replace direct reads of other modules' tables. A trigger keeps each lawyer's rating in step with their visible reviews.
- **Performance.** Plans were checked with EXPLAIN ANALYZE on 18,000 approved lawyers: 5–60 ms per search. JIT is now off for API connections, where it added about 10 ms to heavier queries.
- **Tests.** Integration tests cover every filter, including a negative case per filter and 30 invalid inputs. They paginate under all seven deterministic sorts plus relevance and the availability filter, and check that only approved lawyers are visible. They also cover services, reviews, availability, data hiding and search in Indian scripts. Unit tests cover the slot engine, the query builder (all input bound as parameters) and cursors. Three mutation checks confirmed the tests fail when visibility, keyset paging or the availability check break. A test also caught Devanagari words being split during search, which is now fixed.

Carried forward:
- **Map and Flutter work:** Google Maps view, client search and filter screens, the profile screen, and the slot picker.
- **Override management:** lawyer endpoints for BLOCKED and EXTRA overrides (the slot engine already uses them).
- **Search read model:** a materialised read model if the directory outgrows the current plan; it is not needed at the measured volume.

### Phase 10 — Lawyer availability engine ✅
Done (backend):
- **Inputs.** Weekly hours with several ranges per day, custom hours for a date, blocked dates, blocked slots, extra time, public holidays and existing bookings. Settings cover time zone, minimum notice, booking horizon, buffer and slot interval (15, 30 or 60 minutes).
- **APIs.**
  - Lawyers: `GET/PUT /lawyer/availability`, `PUT …/settings`, create, update and delete of weekly rules, `PUT/DELETE …/dates/{date}` and `POST …/dates/{date}/block`, `GET/POST …/blocks` and `DELETE …/blocks/{id}`, and a slot preview.
  - Admins: `GET/POST/DELETE /admin/holidays`.
  - Public: `GET /holidays`.
- **One slot engine** (`availability.Calendar`) serves the public slots, the lawyer preview, the directory filter and the booking check. It is timezone-safe and tested for DST in both directions.
- **Booking holds** (`POST /bookings`, `GET /bookings/{id}`). The server checks the exact slot, sets the price and includes the buffer. Idempotency keys are replayed safely, and expired holds are released.
- **Double booking is impossible.** Bookings and conflicting availability changes take a per-lawyer advisory lock in one transaction and re-check under it. The `ex_bookings_no_overlap` exclusion constraint is the final guarantee. Blocking time that is already booked is refused.
- **Concurrency tests.**
  - Two clients race for one slot, then 12 clients in each of five rounds, then requests of different lengths that overlap: exactly one booking wins every time, and the rest fail cleanly with 409.
  - A same-key double submit produces one booking.
  - The database alone also refuses concurrent overlaps.
  - Mutation checks: removing the slot re-check or the retry replay fails the tests, and removing the lock still leaves exactly one winner because of the constraint.
- **Algorithm documented** in [AVAILABILITY.md](AVAILABILITY.md). Migration 000019 adds date overrides, public holidays and the two new settings, and seeds a default cancellation policy (tiers are placeholders until D-04).
- **Test helper fix.** An OTP test helper could read a previous code; that flake is fixed.

Carried forward:
- **Payments:** payment, confirmation, cancellation and the hold-expiry job come with booking and payments (next phase).
- **Pending-hold limit:** a cap on unpaid holds per client.
- **Screens:** Flutter availability and booking screens, and the admin holiday screen.

### Phase 11 — Booking engine ✅
Done (backend):
- **Twelve statuses with a strict state machine:** PENDING, PAYMENT_PENDING, CONFIRMED, ACCEPTED, REJECTED, RESCHEDULE_REQUESTED, IN_PROGRESS, COMPLETED, CANCELLED, NO_SHOW, REFUND_PENDING and REFUNDED. The rules exist in Go (`bookings.Transitions`) and in a database trigger. A test proves the two agree on all 144 status pairs, and invalid transitions return `409 INVALID_BOOKING_TRANSITION`.
- **API.**
  - `POST /bookings`: the server sets the price; the client sends a 15-minute hold request with an idempotency key.
  - `GET /bookings`: own bookings, with filters and a cursor.
  - `GET /bookings/{id}`.
  - `POST /bookings/{id}/cancel`, `reschedule` (propose, accept, decline or withdraw), `accept`, `reject`, `start` and `complete`.
  - Each response lists the caller's `allowed_actions`.
- **Cancellation refunds** follow the policy snapshotted into each booking. Lawyer cancellations and rejections refund in full, and money owed moves the booking to REFUND_PENDING.
- **Rescheduling** keeps the original slot until the other party accepts. The new slot is re-checked under the calendar lock, with at most 2 reschedules and a 2-hour cutoff.
- **Expiry sweep** every 30 s. Unpaid holds are cancelled, paid bookings not accepted in time are auto-rejected and refunded, and unanswered reschedule requests lapse. Several instances can sweep safely (`SKIP LOCKED`).
- **Payment hooks** for the payments module: start, fail, capture (exact amount; a late capture is refunded, never revived) and refund completed.
- **Transactions and history.** Every change is one transaction: lock, ownership check, transition check, guarded update, status history and audit. A fixed lock order prevents deadlocks.
- **Authorization.** Only the booking's client and lawyer can see or act on it; anyone else gets 404. Lawyer actions return 403 to clients, and the commission is never shown to clients.
- **Tests.**
  - Covered: lifecycle, refunds by notice, rejection, expiry, payment events, rescheduling, access control and the database state machine.
  - Concurrency: cancel vs reject, accept vs reject, cancel and accept together, double cancel, two reschedules into one slot, reschedule vs new booking, and capture vs expiry.
  - Mutation checks: removing the row lock and status guard broke the races, and removing the ownership check failed the access test.
- **Documentation:** [BOOKINGS.md](BOOKINGS.md). Migration 000020 replaces the earlier status model (development data is mapped).

Carried forward:
- **No-shows:** reporting endpoints.
- **Staff:** admin booking views.
- **Other:** a pending-hold cap per client, reminders, and the Flutter booking screens.

### Phase 12 — Razorpay payments ✅ (gateway since replaced by Cashfree)
> **Gateway change:** Razorpay was later replaced by Cashfree Payments (API version 2026-01-01, official Flutter SDK, migration `000033_cashfree`). The design below carried over: server-side amounts, one open order per booking, idempotent apply under row locks, verified webhooks stored once, reconciliation and recorded-before-sent refunds. What changed: checkout uses a `payment_session_id`; verify takes only the `order_id` and asks Cashfree; webhooks are signed over timestamp + raw body with the secret key; Cashfree captures payments itself. Historical Razorpay rows are kept. See [PAYMENTS.md](PAYMENTS.md).

Done (backend, as built on Razorpay):
- **Orders:** `POST /payments/orders` takes only a booking ID and charges the server-computed total. There is one open order per booking (advisory lock and unique index), so double taps and parallel requests get the same order. A provider outage returns 503 and writes nothing.
- **Verification:** `POST /payments/verify` checks the checkout signature, then fetches the payment from Razorpay. The app's report alone never marks anything paid, and an outage returns 202.
- **Webhook:** `POST /webhooks/razorpay` verifies the HMAC of the raw body in constant time. Each event is stored once, sanitised (no card or contact data), and stored and processed in one transaction; a failure rolls back and returns 500 so Razorpay retries.
- **Statuses:** CREATED, AUTHORIZED, CAPTURED, FAILED, REFUND_PENDING and REFUNDED, guarded by a database trigger and never moved backwards. Authorized payments are captured by the server.
- **Safety:** a late capture after expiry is refunded, as is a second payment for the same booking (also when two captures race), and a captured amount that differs from the order is refunded without confirming.
- **Reconciliation** every 60 s: open orders are fetched from Razorpay, abandoned orders closed, booking refunds queued, and refunds sent and confirmed.
- **Refund foundation:** each refund is recorded before it is sent and carries its ID to Razorpay, so a retry adopts an earlier attempt instead of refunding twice.
- **Config:** read from the environment only, validated at start-up (test keys outside production, an https base URL, and a minimum webhook-secret length). Secrets, signatures and card data are never logged; a test checks the logs.
- **Tests:** 14 integration tests against a fake Razorpay server with real signatures.
  - Covered: duplicate, forged and delayed webhooks; out-of-order events; payment failure and retry; outages during order, verify, reconcile and refund; duplicate requests; amount mismatch; duplicate payment.
  - Concurrency: parallel orders, parallel webhooks and verify, and two captures racing.
  - Mutation checks: removing signature verification, event dedupe or the already-paid guard each fails a test.

Carried forward:
- **Ledger:** accounts, double-entry posting on capture and refund, and balance tables.
- **Notifications:** booking confirmed and cancelled, refund processed, and reminders.
- **Flutter:** booking flow, Razorpay checkout, confirmation, booking history and detail, cancel with refund preview and refund status; the lawyer's bookings list, detail, accept and reject.
- **Admin:** bookings, payments (with events) and refunds, including admin-initiated refunds.
- **Other:** daily settlement reconciliation, and an end-to-end run in the payment gateway's test mode (now the Cashfree sandbox; the exit check for a full paid booking).

### Phase 13 — Flutter authentication ✅
Done (mobile app, [frontend/README.md](../frontend/README.md)):
- **Screens:**
  - Splash restores the session and offers a retry when offline.
  - Three-page onboarding is shown at every launch while signed out.
  - Sign-in works by password (phone or email) or by SMS code.
  - Registration covers client or lawyer, a verified phone, then details with terms consent.
  - The OTP screen supports autofill and a resend countdown.
  - Forgot and reset password.
  - An access-restricted screen.
- **Layers:**
  - Dio API client.
  - `AuthRepository` for every `/auth/*` endpoint and `/me`.
  - Riverpod `AuthController` (app-wide session) and `AuthFlowController` (verification flows).
  - Freezed and json_serializable models.
- **Tokens:** the refresh token is kept in Keychain or Keystore and the access token only in memory. Refresh tokens rotate, persisted before use. Refreshes are single-flight, so a rotated token is never presented twice.
- **Session expiry:** an expired access token is refreshed and the request retried. A rejected refresh, a revoked session or a suspended account signs the user out with a message. Offline or server errors never do. The session is re-checked when the app returns to the foreground.
- **Role-based routing:**
  - CLIENT and LAWYER are confined to `/client/*` and `/lawyer/*`.
  - Staff (the server answers `MFA_REQUIRED`, or staff roles are found) are signed out on the server and shown the restricted screen.
  - Roles come only from the server.
- **Error handling:**
  - Loading states and double-submit protection on every form.
  - Field errors from the API (for example `WEAK_PASSWORD`).
  - Lockouts and cooldowns with wait times from `Retry-After`.
  - Generic text for 5xx, so server details are never shown.
- **Tests:**
  - 83 unit and widget tests run the real router, screens, controller, repository and interceptor against a fake HTTP transport.
  - Mutation checks: letting staff in, letting clients reach `/lawyer`, or signing out on a network blip each fails a test.
  - `test_live/` exercises the same code against the running Go API: register (client and lawyer), refresh rotation, logout, password and OTP sign-in, password reset revoking sessions, and cold-start restore.

Carried forward:
- **Legal links:** Terms of Service and Privacy Policy pages (the consent version is `AppConstants.termsVersion`).
- **Platform setup:** SMS autofill (Android SMS Retriever) and certificate pinning.
- **Sessions:** a "signed-in devices" screen (`GET /me/sessions`) and sign out of all devices.

### Phase 14 — Client mobile application ✅
Done (mobile app, [frontend/README.md](../frontend/README.md)). Every screen reads the real API; nothing is bundled except UI text and standard reference lists (ISO state codes and language names).
- **Navigation:** a client shell with Home, Search, Bookings and Account. Phones get a bottom bar and wide screens a navigation rail with card grids. Detail pages are deep-linkable: each loads its data from the IDs in its path.
- **Home:** greeting, search bar, legal categories, the next booking (with "complete payment" for an unpaid hold), recommended lawyers and quick actions. Each section loads, fails and retries independently.
- **Discovery:**
  - Categories screen.
  - Lawyer search with debounced text and a filter sheet covering category, service, mode, city, state, language, experience, fee range, rating, availability and sort. Every filter maps to a `GET /lawyers` parameter.
  - Removable filter chips and cursor pagination.
- **Lawyer card:** photo (a monogram; see below), name, verified badge, experience, practice areas, languages, rating, starting fee and consultation modes.
- **Lawyer profile:** about, practice, services with server prices, rating summary, reviews, and a paginated reviews screen.
- **Booking flow:**
  - Pick a service, then a slot (days in local time, 14 at a time), then confirm with the server price breakdown.
  - `POST /bookings` carries an idempotency key and never a price; a slot taken meanwhile sends the user back to pick another.
  - Payment shows a live hold countdown, opens Razorpay checkout through a `CheckoutGateway` interface, and lets the server verify. It waits for the server to confirm and never marks anything paid itself.
- **Bookings:** Upcoming and Past tabs (paginated) and booking details with a plain-language status. The actions come from the server's `allowed_actions`: pay, cancel with an optional reason, propose a reschedule, and accept, decline or withdraw one. The details show refund information and a copyable booking reference.
- **Account:**
  - Profile editing, saved with `If-Match`; a concurrent change elsewhere shows "Load latest".
  - Photo upload straight to a presigned URL.
  - Settings: notification toggles (reverted on failure), signed-in devices, sign out of all devices, and account deletion and cancelling it.
  - Support, with contact channels from the build config (`SUPPORT_EMAIL`, `SUPPORT_PHONE`).
- **States everywhere:** loading skeletons, empty states, error states with retry, and pull-to-refresh. Riverpod's silent automatic retry is off; failures are shown.
- **Platform:**
  - Release builds now have the `INTERNET` permission (it was missing).
  - Cleartext HTTP is allowed in debug builds only, for the local API.
  - Android backup is disabled (the app holds a refresh token).
  - iOS gets a photo-library usage description and Android 11+ intent queries for the email and phone links.
- **Tests:**
  - 117 in total, of which 34 are new: model and repository tests, and widget tests driving the whole app against a fake API (home, search with pagination and filters, profile → service → slot → confirm → pay → confirmed, slot taken, payment failure, bookings tabs, cancellation, reschedule response, consultation placeholders, profile If-Match, notifications, support config, wide layout).
  - Mutation checks: ignoring the pagination cursor, dropping `If-Match`, or skipping server verification after checkout each fails a test.
  - `test_live/client_live_test.dart` parses the client reads and account calls against the running API.

Carried forward:
- **Consultation, chat and documents:** these screens exist and show the real booking, but say plainly that the features are not available yet. Chat arrived in Phase 17 and booking documents in Phase 18; consultation calls are Phase 19.
- **Writing reviews:** arrived in Phase 20.
- **Support tickets:** in-app support tickets (Phase 28).
- **Lawyer photos:** the API does not publish them. The only lawyer photo is a private verification document, so cards show a monogram until lawyers can upload a public profile photo.
- **Refund preview:** a cancellation refund preview needs `/bookings/{id}/cancel/preview`; the dialog explains the policy instead.
- **Live check gaps:** profile, services, availability and the full booking and payment flow need a development database with an approved lawyer, and a Cashfree sandbox run on a device.

### Phase 15 — Client booking experience ✅
Done (mobile app, [frontend/README.md](../frontend/README.md)):
- **Flow:** Lawyer profile → Select service → Select date → Select slot → Booking summary → Payment → Confirmation, with a five-step progress indicator (Service, Date & time, Summary, Payment, Done).
- **Final amount from the backend:** continuing from the time screen holds the slot (`POST /bookings`, with one idempotency key per chosen time, so a retry after a network drop never makes a second hold). The summary shows that held booking as the server returned it:
  - lawyer, service, consultation type, duration, date, time and reference;
  - consultation fee, convenience fee and GST when they apply, and the total;
  - a live hold countdown.

  Checkout never opens if the server's order amount differs from the total shown.
- **Razorpay:** the server creates the order for the booking total, then checkout opens through `CheckoutGateway`.
- **Server-decided outcome:** after checkout the app reports a success to `/payments/verify`, then reads the booking from the server. `resolveOutcome()` turns the server's booking (with the callback only as a hint) into the result:
  - **Success** only when the server shows the booking paid, even if the callback said "failed".
  - **Confirming** when the callback said "success" but the server has not recorded it yet. The screen polls every 3 s for 2 minutes and keeps the user informed when offline.
  - **Failed** and **Cancelled** keep the hold: "Try again" while it lasts, or "Choose another time", which releases it.
  - **Expired** when the hold ran out, including a timeout while on the summary.
  - **Refunded** when a payment landed after the hold ended.
- **Handled cases:** payment success, failure and cancellation; expired slot; booking (hold) timeout; network interruption before checkout (retry, nothing charged) and after checkout (never shown as a failure); a slot taken meanwhile; a booking no longer payable.
- **Leaving a fresh hold:** the app asks, then releases the time.
- **Result screens:** an animated status badge, a plain-language message, the booking card and next actions. "Back" from a finished payment goes home, not back into the flow.
- **Fixed bug:** the result badge created its animation controller lazily inside `dispose()`.
- **Tests:**
  - 21 new tests: 6 for the outcome rules and 15 flow tests covering every case above, the full path from the lawyer profile, the fee breakdown taken from the booking (not the service list), idempotency on retry, a mismatched order amount, and releasing a hold.
  - Mutation checks: trusting the success callback, dropping the amount check, removing the expiry redirect, or minting a new idempotency key per retry each fails a test.

Carried forward:
- **Device run:** an end-to-end run in the Cashfree sandbox on a device, against a development database with an approved lawyer and published availability. The flow is so far tested against the fake API and fake checkout.

### Phase 16 — Lawyer mobile experience ✅
Done (mobile app, [frontend/README.md](../frontend/README.md); one read-only backend endpoint):
- **Routing:** a LAWYER signs in to a lawyer dashboard with its own tab bar: Dashboard, Bookings, Earnings and Account. The role comes from the server session. The router keeps lawyers inside `/lawyer/*` and clients out of it.
- **Dashboard:**
  - today's earnings, today's bookings and pending earnings, from the server;
  - pending actions: paid bookings to accept and reschedule requests;
  - today's and upcoming bookings;
  - verification status.
- **Before approval:** the dashboard shows verification progress (steps done out of 12), what each unfinished step is missing, and the next step or submission. Bookings, Earnings and Transactions show an "available once you are verified" state and load nothing. The server already hides unverified lawyers from search and refuses bookings for them.
- **Onboarding and verification:**
  - an onboarding checklist from `GET /lawyer/onboarding`;
  - submitting needs the declaration, and ONBOARDING_INCOMPLETE is explained;
  - submission history with decision reasons;
  - verification documents go straight to private storage through a presigned PUT, and are viewed through short-lived links.
- **Profile:**
  - section editors for personal details, professional details with education, Bar enrolment (24 Bar Councils), courts and states, office, and consultation types;
  - practice areas with a primary area, and languages with proficiency.
  
  Locked sections (in review, or needing re-verification after approval) are read-only and say why. Server field errors show on the fields.
- **Services and pricing:**
  - services built from the catalogue templates, limited to the lawyer's consultation types;
  - fees in rupees, with a live server preview of what the client pays and what the lawyer keeps;
  - active/inactive toggle and delete;
  - bulk pricing.
- **Availability:**
  - weekly hours, with several ranges a day;
  - settings: notice, horizon, buffer, interval and public holidays;
  - date exceptions (blocked days and custom hours) and blocked slots;
  - upcoming holidays.
- **Bookings:**
  - Requests, Upcoming and Past tabs;
  - booking details with the client's name and the actions in `allowed_actions`: accept, decline (a reason is required), start, complete, cancel (with a reason), and propose or answer a reschedule.
- **Earnings:** `GET /lawyer/earnings` (new; rules in [BOOKINGS.md §9](BOOKINGS.md#9-lawyer-earnings-read-only)) computes earnings from bookings:
  - completed and paid bookings are EARNED;
  - paid bookings still ahead are PENDING;
  - both are net of commission at the rate snapshotted on each booking;
  - refunds and cancellations are left out until payouts settle them.
  
  The app shows the period, today and pending figures, preset and custom ranges, and a paginated transactions list. Nothing is written; payouts still come in Phase 27.
- **Other screens:**
  - Reviews: the lawyer's public reviews once verified.
  - Notifications: says plainly that there is no inbox API yet and links to the delivery settings.
  - Consultation, chat and booking documents: reuse the Phase 14 screens, which say the features are not available yet. Chat arrived in Phase 17, documents in Phase 18; consultation calls are Phase 19.
  - Settings and support: shared with the client app, with lawyer routes.
- **Fixed during the phase:**
  - Earnings and Transactions queried the API before the approval check.
  - Loading placeholders inside forms (practice areas, service templates, pricing) were scrolling lists nested in a scrolling page and failed layout.
  - The OpenAPI `LawyerSummary.verification_status` now references the `VerificationStatus` enum (the old `CHANGES_REQUESTED` name is still accepted by the app).
- **Tests:**
  - Backend: an earnings integration test (kinds, period, today, cancelled and unpaid bookings excluded, the commission at the booking's own rate, pagination, other lawyers' bookings invisible, client access refused, validation) and a test that the SQL commission matches `pkg/pricing`.
  - Flutter: 166 in total, of which 31 are new. They cover models and the repository (status fallback, onboarding progress, earnings parsing, the presigned upload without the API token, the 10 MB limit) and widget tests driving the whole app against a fake API:
    - routing;
    - unverified and approved dashboards, and the approval gate;
    - accepting and declining bookings, with a reason;
    - server-allowed actions only, and action failures;
    - profile section save, locks and server field errors;
    - adding a service with the price preview;
    - weekly hours;
    - verification submit, and the document upload;
    - earnings, reviews, notifications and settings.
  - Mutation checks: removing the bookings approval gate, or sending `declaration: false`, each fails a test.

Carried forward:
- **Device run:** on a device against a development database: a lawyer from registration through approval to a completed consultation.
- **Notifications inbox:** needs a notifications API.
- **Public profile photo:** lawyers cannot upload one yet.
- **Vacation mode:** the `is_accepting_bookings` toggle (Phase 28 settings).

### Phase 17 — Booking chat ✅
Done (backend, app and [CHAT.md](CHAT.md); no new migration, the chat tables were in 000009):
- **Who may chat:** one conversation per paid booking, between its client and its lawyer only.
  - Open from payment until 7 days after completion (`CHAT_WINDOW`).
  - Read-only once the booking is cancelled, rejected, refunded or no-show.
  - Never for unpaid bookings.
  - Decided from the booking on every request. Anyone else, including the other lawyer, gets 404; staff get 403.
- **REST API:**
  - inbox with unread counts, and unread totals;
  - the booking's conversation, created on first open;
  - history with `before`/`after` cursors;
  - idempotent sends (`client_message_id`), read receipts that only move forward;
  - attachment uploads and 5-minute download links.

  OpenAPI documents all of it.
- **Attachments:** PDF, JPEG and PNG up to 10 MB go straight to the private bucket through presigned URLs.
  - When the message is sent, the server checks owner, booking, size and magic bytes, and records the SHA-256.
  - Every URL issued is logged in `document_access_logs`.
  - Abandoned uploads are cleaned up daily.
  - The new `documents` module owns this API, for reuse by booking documents.
- **Realtime:** a WebSocket at `/api/v1/ws` authenticated by its first frame (never the URL), with 25 s heartbeats and token-expiry closes (4002).
  - Fan-out between API instances uses one confirmed Redis pattern subscription per instance. Events carry IDs only; each instance decrypts for its own sockets.
  - The route is excluded from the request timeout. Non-upgrade requests get a JSON 426.
- **Encryption at rest:** message text is AES-256-GCM (`pkg/sealbox`), bound to its row, with key IDs for rotation (`MESSAGE_ENCRYPTION_KEY`, `MESSAGE_ENCRYPTION_PREVIOUS_KEYS`). The key is required outside development.
- **App:**
  - chat screen: history, optimistic sends with retry on the same ID, photo and PDF attachments, "Seen" receipts, earlier messages, read-only and unpaid states;
  - Messages inbox, and a Messages entry with an unread badge in both account hubs.
  - The realtime client reconnects with backoff and jitter, refreshes the token on 4002, re-authenticates before expiry, detects silent sockets, reconnects on app resume, and catches up with `?after=` after every reconnect.
- **Logging:** no message text, file names, tokens or URLs are logged; failures are logged with IDs only.
- **Tests:**
  - Backend: 10 integration tests for chat, plus unit tests for encryption, the availability rules and config.
  - Flutter: 31 new tests (197 in total).
  - Mutation checks:
    - Removing the read-only check, encryption, or both participant checks each fails a test. Either participant check alone is enough to stop strangers.
    - In the app, generating a new ID on retry, skipping the reconnect catch-up, or putting the token in the URL each fails a test.

Carried forward:
- **Push notifications** for offline recipients (with the notifications module).
- **Staff access:** reason-gated conversation access for disputes (`conversation.read_private`).
- **Message features:** editing and deletion, typing indicators, system messages.
- **Security hardening:** KMS-wrapped message keys. (Attachment malware scanning arrived in Phase 18.)
- **Device run:** a two-device run of chat against a deployed API.

### Phase 18 — Secure document management ✅
Done (backend, app and [DOCUMENTS.md](DOCUMENTS.md); no new migration, the tables were in 000009):
- **Flow:** the app asks for upload permission, the backend issues a presigned PUT, the app uploads straight to the private bucket, and the backend checks and records the metadata.
  - Presigned PUTs last 15 minutes and are signed for the exact content type and length.
  - Downloads use 5-minute presigned GETs served with the verified content type, and a new link is requested every time a file is opened.
  - Only the uploader can delete; the object goes, and the record and its history stay.
- **Endpoints:**
  - `POST /documents/upload-url`, `POST /documents/{id}/complete`
  - `GET /bookings/{id}/documents`, `GET /documents/{id}/download-url`
  - `DELETE /documents/{id}`
- **Access control:** only the booking's two parties can reach its documents; anyone else gets 404 and staff get 403.
  - Uploads follow the booking's sharing rules (`bookings.SharingFor`, now shared with chat): never paid gives 409, read-only after the booking ends or 7 days after completion. Downloads and owner deletes still work then.
  - Files waiting for a scan, and blocked files, are visible to their uploader only. Chat attachments and booking documents are isolated from each other.
- **Validation:**
  - PDF, JPEG and PNG only, as declared and by magic bytes; 1 byte to 10 MB; at most 50 per booking, under a per-booking lock; 30 uploads per user per hour; SHA-256 recorded.
  - Safe file names: base name only, no control, format or bidirectional-override characters, no leading dots, the extension matching the verified type, at most 255 bytes.
  - Opaque, validated object keys, so no path traversal.
- **Antivirus integration point:** the `antivirus.Scanner` interface with a ClamAV (clamd INSTREAM) client, configured through `ANTIVIRUS_PROVIDER`, `CLAMAV_ADDRESS` and `ANTIVIRUS_TIMEOUT`, and an optional `clamav` service in docker compose.
  - Required outside development: startup fails without it.
  - A threat quarantines the file: the object is deleted, and the event is logged and audited (`422 DOCUMENT_BLOCKED`).
  - An unreachable scanner leaves the file in SCANNING, never treated as clean. A background job rescans it, and downloads and chat sends wait.
  - Chat attachments and lawyer verification documents are scanned too. Verification documents fail closed.
- **Audit:**
  - `document_access_logs` records every upload URL, download URL, deletion and quarantine, with the actor, IP and user agent.
  - `audit_logs` records uploads, deletions and quarantines.
  - Logs contain no file names, content, URLs or tokens.
- **Storage hardening:** downloads are served with the verified `Content-Type`, and the `Content-Disposition` header no longer goes empty for names it cannot encode. The production bucket contract and policy are in `infrastructure/` (Block Public Access, SSE-KMS, TLS only, task role only).
- **App:** a Documents screen (client and lawyer) replaces the placeholder:
  - who shared each file, "Being checked" and "Blocked by the virus scan" states;
  - upload with a size check before sending, open through a fresh short-lived link, delete own files with confirmation;
  - read-only and unpaid states.

  The photo and PDF picker is now shared with chat.
- **Tests:**
  - Backend: 5 integration tests on MinIO with a fake clamd, plus unit tests for the scanner client, file names and config.
  - Flutter: 10 new tests (207 in total).
  - Mutation checks:
    - Backend: letting the other party delete, treating a scanner error as clean, or skipping the party check each fails a test.
    - App: offering delete on others' files, or uploading with the API client, each fails a test.

Carried forward:
- **Staff access:** reason-gated document access for disputes (`document.read_private`, `ADMIN_VIEW`).
- **Retention:** retention periods (D-12).
- **More file types:** Word documents.
- **Push notifications** for new files.
- **Provisioning:** the production bucket and ClamAV, in the hardening phase.

### Phase 19 — Consultation system ✅
Done (backend, app and [CONSULTATIONS.md](CONSULTATIONS.md); migration 000022):
- **Modes:** video and audio in LiveKit rooms, chat in the booking's chat, in person at the lawyer's office with a check-in. `AUDIO` is in-app; real phone calls need a telephony decision.
- **APIs:** `GET /bookings/{id}/consultation`, `POST .../join`, `.../leave`, `.../end` and the signed `POST /webhooks/livekit`.
- **LiveKit security:**
  - The API key and secret stay on the server.
  - Tokens are limited to one room, one identity and what the mode may publish (the microphone only for audio), with no recording or admin grants, and expire with the window.
  - Webhooks are verified (signature, issuer, body hash) before anything is read, and redelivered events are ignored.
- **Access and window:** only the booking's two parties, checked on every request (404 otherwise). The room opens 10 minutes before the start for an accepted booking, and stays open until the end, or 15 minutes past it once started (`CONSULTATION_JOIN_EARLY`, `CONSULTATION_JOIN_GRACE`). A lawyer joining starts the consultation.
- **Tracking:**
  - The status (scheduled, started, completed, cancelled, no-show) comes from the booking.
  - Participant joined and left go in an append-only `consultation_events`.
  - Per party: first join, last leave, total time, late by, left early by.
- **Sweep (every minute):** closes rooms that are over, retrying if LiveKit fails. Two hours after the end (BR-B7) it auto-completes if both attended, and otherwise flags who was absent, with no money moved.
- **App:** a consultation screen for all four modes.
  - **Connection failure and reconnection:** the SDK resumes brief losses; lost connections rejoin with a fresh token up to 4 times with growing delays, then offer "Join" again. A closed window, a closed room or a second device stop the retries with an explanation.
  - **Late join and early leave:** the lobby says how late it is and when it still ends. Leaving early asks first and says until when you can rejoin. The other party leaving is explained.
  - A denied microphone or camera keeps you in the call. Android and iOS permissions added.
- **Local development:** an optional `livekit` service in docker compose (`--profile consultation`).
- **Tests:**
  - Backend: 8 integration tests, plus unit tests for the rules, tokens, webhooks and config.
  - A live test against a real LiveKit server in Docker: our token accepted, a forged one refused, real webhooks verified, rooms closed.
  - Flutter: 26 new tests (232 in total), on a fake call engine.
  - Mutation checks: 5 on the backend and 4 in the app, all caught.

Carried forward:
- **Staff tools:** deciding flagged no-shows and their refunds, and disputes.
- **Device run:** a real two-device call. So far `participant_joined` has only been exercised with signed test events, and the app against a fake engine.
- **Phone calls** with masked numbers.
- **Completing without attendance:** `POST /bookings/{id}/complete` does not check that the client attended.
- **Push notifications** for chat messages, shared documents and the room opening.

### Phase 20 — Ratings and reviews ✅
Done (backend, app, admin pages and [REVIEWS.md](REVIEWS.md); migration 000023):
- **Reviews:** only the client of a paid, completed booking, once, for 30 days. Overall, professionalism, communication and timeliness ratings with an optional comment. Editable for 7 days.
- **Database constraints:** one review per booking, parties tied to the booking, ratings range checked, and triggers refusing reviews of unfinished bookings, changes to a review's identity, and changes to its ratings or text after the edit window.
- **Reports and moderation:** the lawyer reviewed and clients with a completed consultation can report, once each. Three open reports hide a review until a moderator decides. `GET/POST /admin/reviews...` with `review.moderate`, a required reason and audit records.
- **Aggregation:** average, total, distribution and aspect averages from visible reviews, with keyset pagination.
- **Flutter and admin:** rating form, booking entry, report action, aspects on public reviews; a moderation queue and decision page in the console.
- **Tests:** integration, unit and widget tests, and 12 mutation checks that each failed a test.

Carried forward:
- **Lawyer responses** to reviews (Phase 27).
- **Staff sign-in:** the moderation pages cannot be reached by real staff until MFA sign-in ships.
- **Completing without attendance:** see Phase 19; moderators can see missing attendance on a review.

### Phase 21 — Push notifications ✅
Done (backend, app and [NOTIFICATIONS.md](NOTIFICATIONS.md); migration 000024):
- **Events:** booking created, confirmed, rejected, rescheduled and reminders (24 h, 1 h, 10 min); payment success and failure; consultation started and completed; refund processed; review reminder; new booking, new review and verification updates for lawyers.
- **Delivery:** notifications are written in the transaction of the change they report and sent by a background dispatcher through the FCM HTTP v1 API, per device, with retries, dead-token removal and expiry.
- **Privacy:** fixed text per type and IDs only in data; callers cannot pass text. Tokens are never returned or logged.
- **Devices:** registration and token refresh, one token per install, tied to the session: signing out stops pushes.
- **Preferences and history:** push per category under the existing master switch; inbox with pagination, unread count and mark read.
- **App:** foreground banners, background and cold-start taps, deep links built in the app from the type and booking ID, inbox and settings.

Carried forward:
- **On devices:** delivery is tested against a fake FCM server only. iOS needs the push capability and an APNs key.
- **Other events:** cancellations, chat messages, shared documents and hidden reviews (Phase 26).

### Phase 22 — Lawyer earnings ✅
Done (backend, app and [EARNINGS.md](EARNINGS.md); migration 000025):
- **Immutable ledger:** every payment, refund, release, payout, payout failure or reversal and adjustment posts a balanced, append-only journal in the transaction of the change, once per event. Balances are sums of entries; nothing is updated in place.
- **Tracked:** booking amount, platform fee, refunds (in proportion to the price), adjustments, payouts and payout reversals.
- **Payouts:** PENDING, PROCESSING, COMPLETED, FAILED, REVERSED, with a server-checked amount, a per-lawyer lock and a database overdraft check, idempotent creation, and a second person to send. The lawyer is notified of the outcome.
- **Lawyer views:** earnings dashboard, transaction history and payout status from the server, in the app; the bookings-based report is gone.
- **Reconciliation:** payments, refunds and payouts against the ledger, journal balance and negative balances, every 6 hours and on demand, with stored results.
- **Tests:** integration and unit tests, and 18 mutation checks.

Carried forward:
- **Sending money:** staff transfer payouts outside the system and record the result; bank accounts, penny drop and automated payouts wait on D-06 (Phase 27).
- **Admin pages** for payouts and reconciliation (the API is complete; Phase 27).

### Phase 23 — Admin console ✅
Done (backend, Next.js console and [ADMIN_CONSOLE.md](ADMIN_CONSOLE.md); migration 000026):
- **Staff sign-in:** password, then TOTP (RFC 6238) with enrolment on first sign-in, replay protection and a short-lived challenge; temporary passwords must be changed. MFA secrets are encrypted (`MFA_ENCRYPTION_KEY`). The first super administrator is created with `cmd/staff`.
- **Pages:** dashboard (8 cards), users, lawyers, verification, categories, services, bookings, payments, refunds, reviews, documents (metadata only), notifications, support (thread, replies, internal notes, status), reports (with CSV export), settings (fee and tax rates), audit logs and staff accounts.
- **Lists:** server-side pagination, search, filters and sorting kept in the URL; loading, empty and error states; confirmation dialogs with reasons for every change.
- **Authorization:** every console endpoint checks its permission in the API (tested as a matrix); the console's own checks only hide what would be refused.

Carried forward:
- **Not built:** recovery codes, a QR code for enrolment (the secret and `otpauth://` link are shown), step-up re-authentication, the payouts and roles pages, and staff-created tickets (users cannot open tickets yet).
- **Not run in a browser:** pages are type-checked, linted, unit-tested and built; the API behind them has integration tests.

### Phase 24 — Lawyer verification in the admin console ✅
Done (backend, console and [LAWYER_VERIFICATION.md](LAWYER_VERIFICATION.md); migration 000027):
- **Review page:** application, personal, professional and enrolment information, practice areas, documents (opened with an audited reason), verification status, submission history and status history, in one view.
- **Actions:** approve (checklist), request more information, reject, suspend, and reinstate. Each needs its permission in the API and writes an audit entry and an append-only status history row: the admin, the time, the previous and new status, and the reason (optional for approval).
- **Suspension:** now also of applicants (an open review is closed as rejected; they cannot resubmit); reinstating returns the lawyer to their earlier status.
- **Not bookable:** rejected and suspended lawyers cannot be booked, a slot held earlier cannot be paid for, and existing bookings cannot be rescheduled. Existing bookings are kept and counted for staff.

Carried forward:
- **Existing bookings of a suspended lawyer** are not cancelled or refunded automatically; staff handle them (Phase 26, disputes).
- **Not run in a browser,** as for Phase 23.

### Phase 25 — Analytics ✅
Done (backend, console and [ANALYTICS.md](ANALYTICS.md); migration 000028):
- **Metrics:** users (total, new, active), lawyers (total, approved, pending, approved in the period), bookings (paid, completed, cancelled), revenue, platform fees, refunds, consultations (by mode, average call length) and average rating, for any period of up to 366 days.
- **Charts:** bookings over time, revenue over time, popular legal categories, lawyer activity (active lawyers per day, week or month, and the most active lawyers), and cancellation rate with who cancelled. Date presets and a custom range scope every figure.
- **Queries:** aggregated in Postgres over indexed date ranges (nine new partial or covering indexes), one row per bucket plus totals via `GROUPING SETS`, top 10 lists; one read-only, repeatable-read snapshot per report with a statement timeout; cached for a minute. A test checks each query uses its index.

Carried forward:
- **Active users** are approximated by sessions issued (sign-ins and token refreshes); there is no event tracking.
- **Not run in a browser,** as for Phases 23 and 24; charts are unit-tested for geometry and formatting.

### Phase 26 — Support and disputes ✅
Done (backend, admin console, Flutter and [SUPPORT.md](SUPPORT.md); migration 000029):
- **Tickets:** clients and lawyers open support requests (categories BOOKING, PAYMENT, REFUND, LAWYER, TECHNICAL, OTHER), reply with files and close them; statuses OPEN, IN_PROGRESS, WAITING_FOR_USER, RESOLVED, CLOSED (resolved tickets close after 7 quiet days).
- **Staff:** assign (to staff with `support.manage`), respond, change status and priority, add internal notes, attach files; queue filters for assignee, status, priority, category and disputes.
- **Disputes:** a client disputes a booking within 7 days of it ending; the lawyer is notified and answers once; staff review and decide (full, partial or no refund). The lawyer's earnings for the booking are held until the decision; a refund goes through the booking, payments and the ledger like any other.
- **Audit:** every action writes an audit entry and a row in the ticket's append-only timeline; message text never goes into either.
- **Screens:** Flutter requests list, new request, conversation with files and activity, dispute form and status (client), dispute response (lawyer); admin queue, ticket page and disputes list.

Carried forward:
- **Push for cancellations, chat messages and shared documents**; flagged no-show decisions outside disputes; reason-gated conversation access for staff (Phase 28).
- **Disputes on bookings already partly refunded** go through a normal support request (a dispute needs a booking with nothing refunded).
- **Not run on a device or in a browser**; covered by integration, widget and unit tests.

### Phase 27 — Lawyer responses & payout execution (2 weeks)
- Lawyer responses to reviews.
- Payout accounts (penny drop), payout batches and schedule (payouts provider or manual export per decision D-06), payout webhooks.
- Flutter: lawyer review responses, payout account.
- Admin: payouts and reconciliation pages, role management, step-up for payouts.
- **Exit**: money flows reconcile from capture to payout in ledger reports.

### Phase 28 — Support, settings, deletion & admin completeness (2 weeks)
- Push notifications for booking cancellations, chat messages and shared documents; staff decisions on flagged no-shows; reason-gated conversation access.
- Settings (notification preferences, vacation mode), kill switches, account deletion with anonymisation job, data export (P1).
- Staff recovery codes, notification templates.
- **Exit**: all P0/P1 features in PRODUCT_REQUIREMENTS complete.

### Phase 29 — Hardening & production readiness (3 weeks)
- ~~Terraform prod environment on AWS~~ superseded by Phase 31 (Railway): production services, backups and uptime monitoring per RAILWAY_SETUP.md.
- Load tests (k6) on search, slots, booking create; DB query review (`EXPLAIN`), index tuning.
- Observability dashboards, alerts, runbooks (payments incident, webhook backlog, DB failover, key rotation).
- Third-party pentest + fixes; DPDP privacy review; Cashfree production activation; app store compliance (account deletion, privacy labels, data safety form).
- Backup/restore drill; disaster recovery test.
- **Exit**: launch readiness review signed off.

### Phase 30 — Beta & launch (2 weeks + ongoing)
- Closed beta with invited lawyers (real onboarding, real verification) → public launch.
- Post-launch: P2 features (calendar sync, Hindi localisation, broadcasts, law firm accounts, OpenSearch if needed).

### Phase 31 — Railway production infrastructure ✅ (designed and verified locally; not deployed)
Done ([RAILWAY_ARCHITECTURE.md](RAILWAY_ARCHITECTURE.md), [RAILWAY_SETUP.md](RAILWAY_SETUP.md), [ENVIRONMENT_VARIABLES.md](ENVIRONMENT_VARIABLES.md)):
- **Platform:** Railway replaces the planned AWS deployment. There are five services:
  - `legaladvisory-backend` and `legaladvisory-admin`, each from its own Dockerfile and root directory;
  - PostgreSQL from Railway's PostGIS template, pinned to `postgis/postgis:16-3.5`;
  - Redis;
  - ClamAV.

  Files live in Cloudflare R2.
- **Backend:**
  - **Listening:** serves on `PORT` on every interface, with the edge's `X-Real-IP` as the client IP.
  - **Start-up and shutdown:** PostgreSQL and Redis are retried with backoff; a configurable pool health-check period; graceful SIGTERM.
  - **Storage:** an `r2` storage driver (region `auto`, path style, checksums only when required).
  - **Plain text:** allowed only on `*.railway.internal`.
  - **Image:** `CMD` instead of `ENTRYPOINT`, so platform commands work.
  - **Hardening:** `FCM_BASE_URL` is refused in production.
- **Migrations:** the pre-deploy `migrate deploy` waits for the database, migrates, creates the audit-log partitions 12 months ahead, and creates or re-passwords the API's least-privilege login from `DATABASE_URL`.
- **Admin:**
  - a standalone Next.js image, run as a non-root user on `PORT`;
  - `API_BASE_URL` over the private network;
  - `ADMIN_PUBLIC_URL` is the CSRF origin behind the TLS-terminating edge.
- **Verified:** a local simulation of the Railway topology (private-network aliases, PostGIS with SSL, injected ports, SIGTERM, a late database). New tests cover configuration rules, the R2 driver against MinIO, the API role and audit partitions, the client-IP header, and the admin environment and origin checks.

Not done (manual, RAILWAY_SETUP.md): creating the Railway project, the R2 bucket and tokens, domains, the first super administrator, uptime monitoring, and capturing the project with `railway config pull`.

**Total to launch: ~29–31 weeks** (estimate; depends on team size and decision turnaround).

---

## 4. Risk register

| Risk | Impact | Mitigation |
|---|---|---|
| Bar Council of India advertising/solicitation rules restrict lawyer marketplaces | Legal/regulatory, could force product changes | Legal opinion before launch (D-02); neutral listing presentation; no paid ranking |
| Payment gateway onboarding for a legal marketplace (Cashfree KYC, category approval, payout eligibility) | Launch blocker | Complete Cashfree merchant KYC and production activation before launch |
| SMS DLT registration (India) delays OTP | Launch blocker | Register entity, sender ID and templates now (before Phase 5 ends) |
| Double booking / payment race bugs | Financial + trust | DB exclusion constraint, idempotency, concurrency tests, reconciliation |
| LiveKit media connectivity on poor networks | UX | Audio fallback, TURN via LiveKit Cloud, reconnect handling |
| Scope size | Schedule | Strict P0/P1/P2 discipline; phase gates |
| Confidentiality breach | Severe | Security controls in SECURITY.md, pentest, least privilege, audit |
