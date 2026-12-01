# Legal Advisory — System Architecture

Status: **v1 (Phase 1 — design; structure updated in Phase 2)**
Last updated: 2026-10-08

Related: [PRODUCT_REQUIREMENTS](PRODUCT_REQUIREMENTS.md) · [DATABASE_DESIGN](DATABASE_DESIGN.md) · [API_DESIGN](API_DESIGN.md) · [SECURITY](SECURITY.md) · [DEVELOPMENT_PLAN](DEVELOPMENT_PLAN.md)

---

## 1. Context

Legal Advisory is a two-sided marketplace connecting **clients** with **verified lawyers** for paid consultations (video/audio/chat), operated by an internal team (**admin, super admin, support**).

### 1.1 System context

```
                ┌───────────────────────┐          ┌────────────────────────┐
                │  Flutter mobile app   │          │  Next.js admin console │
                │  (CLIENT / LAWYER)    │          │ (ADMIN/SUPER_ADMIN/    │
                └──────────┬────────────┘          │  SUPPORT)              │
                           │ HTTPS + WSS           └──────────┬─────────────┘
                           │                                  │ HTTPS (BFF)
                    ┌──────▼──────────────────────────────────▼──────┐
                    │      Railway edge (TLS)                        │
                    └──────┬─────────────────────────────────────────┘
                           │        (admin → API over Railway's private network)
          ┌────────────────▼───────────────────┐
          │   Go modular monolith              │
          │   legaladvisory-backend            │
          │   (REST + WS + background jobs)    │
          └──┬─────────┬─────────┬────────┬────┘
             │         │         │        │
      ┌──────▼──┐ ┌────▼───┐ ┌───▼──────┐ ┌──▼─────────────────────────────┐
      │ Postgres│ │ Redis  │ │Cloudflare│ │ External: Cashfree, LiveKit,   │
      │ PostGIS │ │(Railway│ │ R2       │ │ FCM, ClamAV (private service), │
      │(Railway)│ │)       │ │ private  │ │ Email, SMS/OTP, Maps           │
      └─────────┘ └────────┘ └──────────┘ └────────────────────────────────┘
```

### 1.2 Quality attributes (priority order)

1. **Correctness of money and bookings** — no double booking, no client-supplied prices, backend-confirmed payments, auditable ledger.
2. **Confidentiality** — legal matters are sensitive. Private documents, strict IDOR protection, least privilege, audit logs.
3. **Operability** — one deployable backend, structured logs, metrics, traces, safe migrations.
4. **Evolvability** — modular monolith with enforced boundaries so modules can be extracted later.
5. **Performance** — p95 < 300 ms for read APIs at launch scale; horizontal scaling of stateless tasks.

---

## 2. Architectural decisions (summary)

| # | Decision | Rationale |
|---|----------|-----------|
| AD-1 | **Modular monolith** in Go, single repo, single binary with `api` and `worker` commands | Mandated. Simple ops, transactional consistency across modules, easy extraction later. |
| AD-2 | **PostgreSQL is the system of record**; Redis is cache/ephemeral only | Redis loss must never lose business data. |
| AD-3 | **Double-booking prevention via a Postgres exclusion constraint** on `(lawyer_id, time range)` for active bookings | Enforced by the database, race-proof across many API tasks. |
| AD-4 | **Money as integer minor units (paise)** + currency code; double-entry `ledger_entries` | No float errors; auditable earnings and payouts. |
| AD-5 | **Payment truth = verified Cashfree webhook or a server-side Cashfree API fetch** (verify after checkout, plus reconciliation). The Flutter SDK callback is a hint only. Cashfree replaced Razorpay (migration `000033_cashfree`); Razorpay rows remain as history. | Never trust the client. |
| AD-6 | **Background jobs in Postgres** (River queue, transactional enqueue) | Jobs are enqueued atomically with the business write (no lost events, no dual-write). Removes the need for a separate outbox. |
| AD-7 | **One Flutter app** with role-based route trees; admins never use mobile | Mandated. Role from backend `/me`, not from the client. |
| AD-8 | **Next.js admin uses a BFF pattern** — tokens live in httpOnly cookies on the Next.js server; the browser never sees JWTs | Mitigates XSS token theft for the most privileged users. |
| AD-9 | **OpenAPI 3.1 contract-first** (`backend/api/openapi.yaml`) generating Go server stubs/types, Dart client models, TS admin types | One contract across three codebases. |
| AD-10 | **Private object storage (Cloudflare R2, S3 API) + short-lived presigned URLs**, every grant logged | Documents never public. |
| AD-11 | **Railway** hosts the platform (Phase 31; RAILWAY_ARCHITECTURE.md). No AWS. Services are built from per-directory Dockerfiles; the project is captured as Railway Infrastructure as Code after setup | One managed platform for app services, PostgreSQL (PostGIS) and Redis; private networking; no infrastructure to operate. |
| AD-12 | **Single region**: the Railway region closest to India (Southeast Asia) at launch | Railway has no Indian region; data residency to be confirmed (README D-17). |

---

## 3. Backend — Go modular monolith

### 3.1 Technology choices

| Concern | Choice |
|---|---|
| Go version | 1.23+ |
| HTTP router | `go-chi/chi/v5` (stdlib-compatible `net/http`) |
| DB driver | `jackc/pgx/v5` with `pgxpool` |
| Query layer | `sqlc` (type-safe SQL, no ORM, parameterised queries only) |
| Migrations | `golang-migrate` (SQL up/down files) |
| Job queue | `riverqueue/river` (Postgres-backed) |
| Redis | `redis/go-redis/v9` |
| Validation | `go-playground/validator/v10` + explicit domain validation |
| JWT | `golang-jwt/jwt/v5` (EdDSA/Ed25519 signing) |
| Password hashing | `golang.org/x/crypto/argon2` (argon2id) |
| Logging | `log/slog` JSON handler with redaction |
| Observability | Structured JSON logs (Railway log explorer); OpenTelemetry traces and metrics to a hosted backend (Railway tracing or a Grafana stack) |
| Config | env vars only (12-factor), loaded into a typed struct and validated at start-up; secrets are sealed Railway variables (ENVIRONMENT_VARIABLES.md) |
| WebSocket | `coder/websocket` |
| Object storage | `aws-sdk-go-v2/service/s3` as an S3-compatible client for Cloudflare R2 (and MinIO locally); no AWS services |
| Testing | stdlib `testing`, `testify`, `testcontainers-go` (real Postgres/Redis) |

### 3.2 Module catalogue

Each module owns its tables, its HTTP handlers, its service layer, and its public Go interface. **No module reads or writes another module's tables.** Module packages live directly under `backend/internal/<module>/` (structure fixed in the Project Foundation phase).

| Module | Responsibility | Owns tables |
|---|---|---|
| `auth` | Registration, login, OTP, JWT, refresh rotation, staff MFA, sessions, password reset | `users` (credentials), `roles`, `user_roles`, `permissions`, `role_permissions`, `refresh_tokens`, `admin_users` |
| `users` | Account profile, client profiles, settings, account deletion | `client_profiles`, `user_settings` |
| `lawyers` | Onboarding, professional profile, practice areas, languages, verification workflow, search read model | `lawyer_profiles`, `lawyer_documents`, `lawyer_verifications`, `lawyer_practice_areas`, `lawyer_languages`, `languages`, `lawyer_search_index` |
| `categories` | Legal category catalogue | `legal_categories` |
| `services` | Service templates and lawyer services with server-side price bounds | `legal_services`, `lawyer_services` |
| `availability` | Weekly rules, date overrides, slot computation | `lawyer_availability`, `lawyer_time_slots` |
| `bookings` | Booking lifecycle, state machine, holds, cancellation policy, price calculation | `bookings`, `booking_status_history`, `cancellation_policies` |
| `payments` | Cashfree orders and payment sessions, server-side status checks, webhook verification, refunds, reconciliation (`pkg/cashfree`) | `payments`, `payment_events`, `payment_extra_captures` |
| `refunds` | Refund requests and provider processing | `refunds` |
| `reviews` | Ratings, reviews, lawyer responses, reports, moderation | `reviews`, `review_reports` |
| `consultations` | LiveKit room/token issuance, join windows, session events | `consultation_sessions` |
| `chat` | Conversations, participants, messages, realtime fan-out | `conversations`, `conversation_participants`, `messages` |
| `documents` | Upload/download via presigned URLs, ownership and sharing, access logs | `documents`, `document_access_logs` |
| `notifications` | In-app notifications, push (FCM), email, SMS, templates, device registry | `notifications`, `notification_devices`, `notification_deliveries`, `notification_templates` |
| `payouts` | Double-entry ledger, earnings, payout accounts, payouts | `ledger_accounts`, `ledger_entries`, `ledger_balances`, `lawyer_payout_accounts`, `payouts` |
| `support` | Support tickets and messages | `support_tickets`, `support_ticket_messages` |
| `admin` | Admin-only aggregations: dashboards, reports, platform settings | `platform_settings` (reads others via their public interfaces / reporting views) |
| `audit` | Append-only audit trail | `audit_logs` |

Shared platform packages live in `backend/pkg/`: `database` (pool, TxManager), `cache` (Redis), `logger` (redacting slog), `middleware`, `validator`, `response` (standard response envelope), `ratelimit` (Redis GCRA), `storage` (presigned object storage), `requestid`. Further packages (`authz`, `jobs`, `money`, `clock`, `observability`) are added under `pkg/` as their phases need them. Process wiring lives in `internal/app` (composition root), `internal/config`, `internal/server` and `internal/module` (the `Module` interface and shared `Deps`).

### 3.3 Module internal layout

```
internal/bookings/
├── module.go          # constructor, wires deps, registers routes + jobs
├── api.go             # public interface other modules may call (e.g. bookings.API)
├── events.go          # domain events published by this module
├── domain/            # entities, value objects, state machine, pure business rules (no I/O)
├── service/           # use cases / application services (transactions, orchestration)
├── store/             # sqlc queries + repository implementation (owns this module's SQL)
│   ├── queries/*.sql
│   └── gen/           # sqlc-generated code
├── http/              # handlers, request/response DTOs, route registration
└── jobs/              # River workers owned by this module
```

### 3.4 Module boundary rules (enforced in CI)

1. A module may import another module **only through its root package** (`internal/<x>`), i.e. `api.go` interfaces and `events.go` types. Importing `<x>/store`, `<x>/domain`, `<x>/service` from outside `<x>` is forbidden. Enforced by `go-arch-lint` (or a custom `go/analysis` check) in CI once modules have sub-packages.
2. **No cross-module SQL joins** in module stores. Cross-module reads go through APIs, or through explicitly owned read models (e.g. the lawyer search index) updated by events.
3. **Foreign keys across module tables are allowed** for integrity (it is one database), but they are documented as extraction seams.
4. Synchronous cross-module calls use interfaces; asynchronous reactions use **domain events**, dispatched as River jobs inside the publisher's DB transaction (exactly-once enqueue, at-least-once delivery, idempotent handlers).
5. Shared kernel is limited to: IDs (UUIDv7), money, clock, the authenticated principal, error types.

### 3.5 Transactions across modules

Some use cases need atomicity across modules (e.g. "payment captured → booking confirmed → ledger entries"). Pattern:

- `pkg/database.TxManager` provides `WithTx(ctx, func(ctx) error)`; the transaction travels in `ctx`, and each module's store picks it up.
- Prefer **one module owns the write; others react via events**. Example: `payments` marks the payment `CAPTURED` and enqueues `PaymentCaptured`; the `bookings` worker confirms the booking; the `payouts` worker posts ledger entries. Each handler is idempotent (keyed by payment ID).
- Where strict atomicity is required (booking hold creation), it lives inside one module.

### 3.6 Process model

One Go module, one container image, separate entry points:

| Entry point | Runs | Scaling | Status |
|---|---|---|---|
| `cmd/api` | HTTP REST + WebSocket gateway, plus the periodic background work | Horizontal, stateless, behind Railway's edge; listens on `PORT` | Exists (Project Foundation) |
| `cmd/worker` | River workers, periodic jobs (slot-hold expiry, booking auto-complete, payout batches, reconciliation, notification dispatch, cleanup) | Horizontal; River handles leasing and leader election for periodic jobs | Added with the first background job |
| `cmd/migrate deploy` | Migrations, audit-log partitions and the API's database role | Railway pre-deploy command, before each new deployment | Exists |

### 3.7 Request pipeline (api)

```
ALB → RealIP/RequestID → Recover → Access log (redacted) → OTel tracing
    → Security headers / CORS → Body size limit → Rate limit (Redis)
    → Authentication (JWT verify; optional on public routes)
    → Authorization (role + permission + resource ownership in service layer)
    → Validation → Handler → Service → Store
```

### 3.8 Error model

Every response uses the standard envelope: `{"success": true, "data": ..., "message": ...}` or `{"success": false, "error": {"code", "message", "details"}}`. Codes such as `BOOKING_SLOT_UNAVAILABLE` are stable and machine-readable. Internal errors return a generic `INTERNAL_ERROR`. The cause goes only to the redacted logs with the request ID, which clients receive in the `X-Request-Id` header. See API_DESIGN §1.

---

## 4. Key flows

### 4.1 Booking + payment (happy path)

```
Client app                API (booking)              API (payment)            Cashfree
    │ GET slots               │                            │                      │
    │────────────────────────►│ compute slots from rules,  │                      │
    │                         │ exceptions, active bookings│                      │
    │ POST /bookings          │                            │                      │
    │ {lawyer_service_id,     │                            │                      │
    │  start_at, Idem-Key}    │                            │                      │
    │────────────────────────►│ TX: price from DB,         │                      │
    │                         │ INSERT booking             │                      │
    │                         │ status=PENDING_PAYMENT,    │                      │
    │                         │ hold_expires_at=now+15m    │                      │
    │                         │ (exclusion constraint      │                      │
    │                         │  rejects overlaps → 409)   │                      │
    │◄────────────────────────│ booking                    │                      │
    │ POST /payments/orders {booking_id}                   │                      │
    │─────────────────────────────────────────────────────►│ POST /pg/orders      │
    │                                                      │ (amount from booking)►
    │◄─────────────────────────────────────────────────────│ order_id,            │
    │                                                      │ payment_session_id   │
    │ Cashfree Flutter SDK (Web Checkout) ────────────────────────────────────────►
    │ POST /payments/verify {order_id} (after any callback)│ GET /pg/orders/{id}/ │
    │─────────────────────────────────────────────────────►│ payments ────────────►
    │                                                      │                      │
    │                     PAYMENT_SUCCESS_WEBHOOK (signed) ◄──────────────────────│
    │                                                      │ verify signature,    │
    │                                                      │ store payment_event  │
    │                                                      │ (idempotent), TX:    │
    │                                                      │ payment=CAPTURED,    │
    │                                                      │ enqueue PaymentCaptured
    │                         │◄── worker: confirm booking ─│                     │
    │                         │ status=CONFIRMED, history,  │                     │
    │                         │ create conversation,        │                     │
    │                         │ notify both parties         │                     │
    │                         │ ledger: post entries        │                     │
```

Edge cases (designed, see API_DESIGN §Bookings):
- **Hold expired before capture** → booking `EXPIRED`. If a late capture arrives, the worker tries to re-activate the booking (constraint check); if the slot is taken, an automatic full refund is issued.
- **Duplicate webhooks** → `payment_events.provider_event_id` unique; handler is a no-op on replay.
- **Missed webhooks** → reconciliation (every 60 s) fetches the payments of open orders quiet for 2 minutes from Cashfree.
- **Pending payments** (UPI collect, bank delays) → verify answers 202; the webhook or reconciliation settles them.

### 4.2 Booking state machine

```
               ┌──────────────── EXPIRED (hold timed out, no capture)
               │
PENDING_PAYMENT ──capture──► CONFIRMED ──start window──► IN_PROGRESS ──► COMPLETED ──► (reviewable)
               │                 │  │                        │
               │                 │  └─lawyer declines──► CANCELLED_BY_LAWYER (full refund)
               │                 └─client cancels────► CANCELLED_BY_CLIENT (refund per policy)
               └─client abandons─► CANCELLED_BY_CLIENT (no payment)
IN_PROGRESS/CONFIRMED ──► NO_SHOW_CLIENT | NO_SHOW_LAWYER (refund per policy)
COMPLETED ──dispute within window──► DISPUTED ──admin resolution──► COMPLETED | REFUNDED
```

Transitions are defined in one place (`booking/domain/statemachine.go`); every transition writes `booking_status_history` with actor and reason.

### 4.3 Lawyer verification

```
DRAFT ──submit──► SUBMITTED ──admin picks up──► UNDER_REVIEW ──► APPROVED
                                                    │        └──► REJECTED (reason) ──resubmit──► SUBMITTED
                                                    └──► CHANGES_REQUESTED ──resubmit──► SUBMITTED
APPROVED ──admin──► SUSPENDED ──admin──► APPROVED
```

Only `APPROVED` lawyers with at least one active service and availability are visible in search.

### 4.4 Consultation (LiveKit)

Implemented in Phase 19; see [CONSULTATIONS.md](CONSULTATIONS.md).

- Room name derived from booking ID (`bk_<uuid>`); access needs a signed token.
- `POST /bookings/{id}/consultation/join` issues a LiveKit access token only if the caller is the booking's client or lawyer, the booking is `ACCEPTED` (from `start − 10 min` until the end) or `IN_PROGRESS` (until `end + 15 min`). Token TTL ≤ remaining window; grants limited to that room and what the mode may publish; identity = user ID.
- LiveKit webhooks (signed) update `consultation_sessions` and the append-only `consultation_events`, used as no-show and completion evidence.
- A sweep closes rooms that are over and, 2 hours after the end, completes attended consultations or flags the rest for staff.
- **Recording is disabled by default** (attorney–client confidentiality). See decisions requiring attention.

### 4.5 Chat

- A conversation is created per booking on confirmation (client + lawyer participants). Pre-booking enquiry chat is out of scope for v1.
- Send via `POST /conversations/{id}/messages` (persisted first), realtime fan-out via WebSocket `/ws`; cross-task fan-out over Redis Pub/Sub. Clients reconcile with `GET ...?after=<cursor>` on reconnect. Offline recipients get FCM push.
- Attachments reference `documents` (never inline binary).
- Admin/support can read conversations **only** via an audited, reason-required access path (dispute/support case).

### 4.6 Documents

```
App ─POST /documents/upload-url {booking_id, filename, content_type, size}─► API
API: booking party? sharing open? type/size/name/limit → INSERT documents(PENDING_UPLOAD)
     → presigned PUT (15 min, exact Content-Type + Content-Length; bucket default SSE-KMS)
App ─PUT─► S3 (private bucket)
App ─POST /documents/{id}/complete─► API: read object, verify size + magic bytes, SHA-256
     → antivirus.Scanner (ClamAV) → AVAILABLE | QUARANTINED (object deleted)
       | SCANNING (scanner unreachable; background rescan)
Download: GET /documents/{id}/download-url → authz → presigned GET (5 min) → document_access_logs row
```

Implemented in Phase 18; see [DOCUMENTS.md](DOCUMENTS.md).

### 4.7 Earnings and payouts

- On capture: ledger entries split the gross into `lawyer_payable` (pending), `platform_commission`, `gst_on_commission` (if applicable), `gateway_fee`.
- On booking `COMPLETED` + dispute window elapsed: pending → `lawyer_available`.
- Payout batch job (weekly, configurable) creates `payouts` from available balances; executed via a payouts provider (for example Cashfree Payouts) or exported for manual bank transfer (decision pending).
- Refunds post reversing entries; never update or delete ledger rows.

---

## 5. Mobile — Flutter

### 5.1 Stack

Flutter (stable), Dart 3, `flutter_riverpod` + `riverpod_annotation`/`riverpod_generator`, `go_router`, `dio`, `freezed` + `json_serializable`, `flutter_secure_storage`, `firebase_messaging`, `livekit_client`, `flutter_cashfree_pg_sdk` (Cashfree checkout), `google_maps_flutter`, `intl` (l10n), `cached_network_image`, `file_picker`/`image_picker`.

### 5.2 Structure (feature-first, layered within each feature)

```
frontend/                         # Flutter app (CLIENT + LAWYER)
├── lib/
│   ├── main.dart  app.dart       # bootstrap: AppConfig from --dart-define-from-file=env/<env>.json
│   ├── core/
│   │   ├── config/               # AppConfig (HTTPS enforced outside development)
│   │   ├── network/              # Dio client, AuthInterceptor (bearer + single-flight refresh), later realtime/push
│   │   ├── auth/                 # UserRole, AuthState (freezed union), AuthController
│   │   ├── router/               # GoRouter + pure resolveRedirect() role guard
│   │   ├── storage/              # TokenStorage: refresh token in Keychain/Keystore, access token in memory
│   │   ├── theme/  errors/  constants/  widgets/
│   └── features/
│       ├── auth/ home/ lawyers/ booking/ payments/ consultations/ chat/
│       ├── documents/ reviews/ notifications/ profile/ support/
│       └── lawyer/{onboarding, profile, availability, bookings, earnings, settings}/
│           each feature: data/ (dto, api, repository) · domain/ (models) · application/ (providers/notifiers) · presentation/ (screens, widgets)
├── env/                          # dev.json (non-secret); staging/prod injected by CI
├── test/
```

Environments are selected with `--dart-define-from-file` rather than native flavors; native flavors (separate bundle IDs, Firebase projects) are added when push notifications are integrated.

### 5.3 Role-based routing

- On launch: read refresh token from secure storage → `POST /auth/refresh` → `GET /me` returns `roles[]`, `onboarding_state`, `verification_status`.
- `authStateProvider` exposes `Unauthenticated | Authenticated(user)`. GoRouter `refreshListenable` + `redirect`:
  - unauthenticated → `/auth/*`
  - `CLIENT` → `/client/*` (StatefulShellRoute with tabs: Home, Bookings, Chat, Profile)
  - `LAWYER` with onboarding incomplete → `/lawyer/onboarding/*`
  - `LAWYER` pending verification → `/lawyer/verification-status` (limited shell)
  - `LAWYER` approved → `/lawyer/*` (tabs: Dashboard, Bookings, Chat, Earnings, Profile)
  - `ADMIN`/`SUPER_ADMIN`/`SUPPORT` only → "Use the admin console" screen; tokens discarded.
- Route guards are UX only. **Every permission is enforced by the backend.**
- A user holding both CLIENT and LAWYER roles: v1 = one role per account (decision pending).

### 5.4 Networking

- Dio `AuthInterceptor` attaches access token; on `401 TOKEN_EXPIRED` performs a **single-flight refresh** (mutex/queue) then retries; on refresh failure → logout.
- Generated Dart DTOs from OpenAPI (or hand-written Freezed DTOs validated against the spec in CI).
- `Idempotency-Key` header (UUIDv4) for booking creation, payment-order creation, and message send.
- No certificate pinning in v1 (decision pending); TLS 1.2+ only.

---

## 6. Admin — Next.js

### 6.1 Stack

Next.js (App Router), TypeScript (strict), Tailwind CSS, shadcn/ui (Radix primitives), TanStack Query, TanStack Table, react-hook-form + zod, `openapi-typescript` + `openapi-fetch` for typed API calls, Recharts for dashboards, Playwright + Vitest.

### 6.2 Structure

```
admin/
├── src/
│   ├── proxy.ts                         # Next 16 "proxy" (formerly middleware): CSP nonce + optimistic login redirect
│   ├── app/
│   │   ├── (auth)/login/
│   │   ├── (console)/layout.tsx         # session check, permission-filtered sidebar
│   │   │   ├── dashboard/ users/ lawyers/ verifications/ categories/ services/ bookings/
│   │   │   ├── payments/ refunds/ payouts/ reviews/ documents/ support/ notifications/
│   │   │   ├── reports/ settings/ audit-logs/ admin-users/ roles/   # each page enforces its permission
│   │   ├── api/bff/[...path]/route.ts   # BFF proxy → API /api/v1/admin/*: attaches token from httpOnly cookie
│   │   ├── api/auth/logout/  api/health/
│   │   └── forbidden/  not-found.tsx  error.tsx
│   ├── lib/  (env, navigation, auth/{permissions,cookies,session,dal}, api/, security/)
│   ├── components/  (layout/, ui/; data-table/ and forms/ added with features)
```

Cache Components is disabled: every page renders per request so the CSP nonce applies, and an authenticated console gains little from static shells.

### 6.3 Security model

- Login: email + password + **mandatory TOTP MFA** for all admin roles.
- Tokens set as `HttpOnly; Secure; SameSite=Strict` cookies (`__Host-` prefix) by the Next.js server; browser JS never sees them. CSRF: SameSite=Strict + Origin check on every mutating BFF call.
- UI hides actions the user lacks permissions for (from `/admin/me` permission list); **backend enforces** every permission.
- Sensitive actions (refunds above threshold, role changes, lawyer suspension, viewing private documents/chats) require a reason and are audited; selected ones require step-up MFA.

---

## 7. Deployment architecture (Railway)

Production runs on Railway (Phase 31). The AWS design that used to be here (ECS, RDS, ElastiCache, S3, CloudFront, Terraform) is **superseded and not used**. Full details are in [RAILWAY_ARCHITECTURE.md](RAILWAY_ARCHITECTURE.md), setup steps in [RAILWAY_SETUP.md](RAILWAY_SETUP.md), and variables in [ENVIRONMENT_VARIABLES.md](ENVIRONMENT_VARIABLES.md).

```
api.<domain>    → Railway edge → legaladvisory-backend  (root /backend, Dockerfile, health /ready, pre-deploy `migrate deploy`)
admin.<domain>  → Railway edge → legaladvisory-admin    (root /admin, Dockerfile, health /api/health)
private network (*.railway.internal): admin → backend; backend → Postgres (PostGIS), Redis, legaladvisory-clamav
Cloudflare R2: private documents bucket (S3 API, presigned URLs; keys only on the backend)
External: Cashfree, FCM, LiveKit Cloud; the Flutter apps ship through the App Store and Google Play
```

- **LiveKit**: LiveKit Cloud.
- **Environments**: `dev` (local docker-compose) plus Railway `staging` and `production` environments, each with its own databases and sealed variables.
- **Alternative**: `deploy/` runs the same images as a self-hosted Docker stack on one server (DEPLOYMENT.md).

### 7.1 CI/CD (GitHub Actions)

Details: [CI_CD.md](CI_CD.md).

| Workflow | Trigger | Steps |
|---|---|---|
| `ci.yml` | Every PR and push | Backend (gofmt, vet, golangci-lint, govulncheck, build, unit and integration tests, migrations, OpenAPI lint), admin (Prettier, ESLint, tsc, Vitest, build, npm audit), Flutter (analyze, test, integration flows), Docker images (build, Trivy, smoke test), security (gitleaks, OSV-Scanner, Trivy config; CodeQL optional); one required check, **CI passed** |
| `railway-deploy.yml` | CI success on `main` (staging); manual (production, approved) | Plan, preflight, fast-forward the environment branch (Railway deploys it), verify health, database, Redis and admin; failure notification |
| (Railway) | Push to `develop` | Railway auto-deploys the development environment after CI passes ("Wait for CI") |
| `contract-ci` | PR touching `backend/api/openapi.yaml` | Planned: breaking-change check (oasdiff), regenerate clients |
| `mobile-release` | tag `mobile-v*` | Planned: build signed AAB/IPA, upload to Play Console internal / TestFlight |

---

## 8. Cross-cutting concerns

- **IDs**: UUIDv7 (time-ordered) for all primary keys; booking/ticket human references (`LA-BK-…`) generated separately.
- **Time**: all timestamps `timestamptz` in UTC; lawyer availability rules stored in lawyer's IANA timezone; conversion at the edge.
- **Money**: `bigint` paise + `char(3)` currency (INR only in v1).
- **Localisation**: English first; Hindi + regional languages planned (strings externalised from day one).
- **Feature flags**: `platform_settings` table + cached in Redis.
- **Observability**: request ID propagated to logs, traces and the `X-Request-Id` response header; business metrics (bookings created/confirmed/expired, payment success rate, webhook lag).
- **Data retention**: see SECURITY §Data lifecycle.
