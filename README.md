# Legal Advisory

A legal-services marketplace. Clients discover **verified lawyers**, book and pay for consultations, consult by video, audio or chat, share documents privately, and leave reviews. Lawyers onboard, get verified, publish services and availability, run consultations and receive payouts. An internal team operates the platform through a web admin console.

> **Railway production infrastructure ready (not deployed):** the platform runs on Railway, not AWS. It has five services: the Go API and the Next.js admin (each from its own Dockerfile and root directory), PostgreSQL with PostGIS, Redis and ClamAV. Files live in Cloudflare R2.
>
> - The API listens on the platform's `PORT`, retries its database and Redis at start-up, and shuts down gracefully on SIGTERM.
> - A pre-deploy `migrate deploy` applies migrations and creates the API's least-privilege database login.
> - The whole topology was verified locally with Railway-style private networking ([docs/RAILWAY_ARCHITECTURE.md](docs/RAILWAY_ARCHITECTURE.md), [docs/RAILWAY_SETUP.md](docs/RAILWAY_SETUP.md), [docs/ENVIRONMENT_VARIABLES.md](docs/ENVIRONMENT_VARIABLES.md)).
>
> **Production Docker deployment ready:** a distroless, non-root API image with a built-in health check, and a production stack (`deploy/`, separate from the development compose file) of API, PostgreSQL and Redis. Every service talks TLS, the API uses a least-privilege database login, and secrets come from files generated on the server. A smoke test starts the whole stack in CI ([docs/DEPLOYMENT.md](docs/DEPLOYMENT.md)).
>
> **Performance pass complete:** API benchmarks on a seeded dataset (300,000 bookings, 1.6 million ledger lines), with no N+1 queries. Five slow admin queries went from 50–320 ms to 1–15 ms. Password hashing memory is bounded, image previews decode at screen size, and zod no longer ships to the browser ([docs/PERFORMANCE.md](docs/PERFORMANCE.md)).
>
> **Testing phase complete:** backend unit, integration and end-to-end tests (10 user scenarios through the real API, also under the race detector), Flutter unit, widget and integration tests (run on an Android emulator), and admin unit, component and build tests all pass. Testing found and fixed a double charge kept on a paid order and a missing cancellation reason in the app ([docs/TESTING.md](docs/TESTING.md)).
>
> **Status: Phase 26 — support and disputes complete.** Clients and lawyers open support requests in the app (with files) and talk to our team there; staff assign, answer, add internal notes, attach files and move tickets through OPEN, IN_PROGRESS, WAITING_FOR_USER, RESOLVED and CLOSED in the admin console. A client can dispute a booking after it ends: the lawyer answers, staff decide (full, partial or no refund), and the lawyer's earnings wait for the decision. Every action is audited and kept in an append-only ticket timeline ([docs/SUPPORT.md](docs/SUPPORT.md)). Analytics came in Phase 25 ([docs/ANALYTICS.md](docs/ANALYTICS.md)).

## Documentation

| Document | Contents |
|---|---|
| [docs/PRODUCT_REQUIREMENTS.md](docs/PRODUCT_REQUIREMENTS.md) | Roles, features by persona (P0/P1/P2), business rules, non-functional requirements |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | System context, modular monolith design, key flows, Flutter and admin architecture, deployment, CI/CD |
| [docs/DATABASE.md](docs/DATABASE.md) | Implemented database: conventions, integrity guarantees, index rationale, migration commands |
| [docs/DATABASE_SCHEMA.md](docs/DATABASE_SCHEMA.md) | Generated reference of every table, column, constraint, index and trigger |
| [docs/DATABASE_DESIGN.md](docs/DATABASE_DESIGN.md) | Original database design (Phase 1) |
| [docs/API_DESIGN.md](docs/API_DESIGN.md) | REST conventions, response envelope and error codes, endpoint catalogue per module, rate limits, domain events |
| [backend/api/openapi.yaml](backend/api/openapi.yaml) | OpenAPI 3.1 contract, which grows with each feature |
| [docs/SECURITY.md](docs/SECURITY.md) | Threat model, authentication, authorization matrix, payments, documents, secrets, logging, privacy |
| [docs/SECURITY_AUDIT.md](docs/SECURITY_AUDIT.md) | Security audit (November 2026): findings by severity, fixes, tooling results, open items |
| [docs/CI_CD.md](docs/CI_CD.md) | GitHub Actions CI, Railway promotion to development, staging and production, deployment verification, failure alerts, rollback |
| [docs/DOCKER_DEPLOYMENT.md](docs/DOCKER_DEPLOYMENT.md) | The backend and admin production images, how Railway runs them, and the local Docker Compose stack |
| [docs/RAILWAY_ARCHITECTURE.md](docs/RAILWAY_ARCHITECTURE.md) | Production on Railway: services, networking, health checks, migrations, R2 storage, security, verified behaviour |
| [docs/RAILWAY_SETUP.md](docs/RAILWAY_SETUP.md) | Step-by-step Railway and Cloudflare R2 dashboard setup, first deployment, operations |
| [docs/ENVIRONMENT_VARIABLES.md](docs/ENVIRONMENT_VARIABLES.md) | Every environment variable per service, with the Railway value and which to seal |
| [docs/DEPLOYMENT.md](docs/DEPLOYMENT.md) | The production image and the self-hosted Docker stack (an alternative to Railway): environment validation, secrets, operating |
| [docs/PERFORMANCE.md](docs/PERFORMANCE.md) | Performance pass: benchmarks, results on 300,000 bookings, fixes, what was left alone and why |
| [docs/TESTING.md](docs/TESTING.md) | Test suites and how to run them, the 10 end-to-end scenarios, defects found by testing |
| [docs/PAYMENTS.md](docs/PAYMENTS.md) | Cashfree flow, payment statuses, webhook processing, reconciliation, refunds and failure handling |
| [docs/BOOKINGS.md](docs/BOOKINGS.md) | Booking state machine, actions, refunds, expiry, locking and concurrency |
| [docs/AVAILABILITY.md](docs/AVAILABILITY.md) | Slot algorithm, time zones and DST, and how double booking is prevented |
| [docs/DEVELOPMENT_PLAN.md](docs/DEVELOPMENT_PLAN.md) | Target folder structure, engineering standards, phased plan, risks |

## Repository layout

```
legaladvisory/
├── backend/            Go modular monolith: cmd/api, internal/<18 modules>, pkg/, migrations/, tests/
├── frontend/           Flutter app, one app for CLIENT and LAWYER roles
├── admin/              Next.js + TypeScript + Tailwind admin console (ADMIN, SUPER_ADMIN, SUPPORT)
├── deploy/             Production Docker stack (docker-compose.prod.yml, secrets tooling, smoke test)
├── infrastructure/     Infrastructure notes (Railway + Cloudflare R2; no AWS)
├── docs/               Architecture and design documentation
├── .github/            CI workflows, Dependabot, PR template
└── docker-compose.yml  Local development: PostgreSQL (PostGIS), Redis, MinIO; profile "app" adds the backend and admin containers
```

Each app has its own README: [backend](backend/README.md), [frontend](frontend/README.md), [admin](admin/README.md), [infrastructure](infrastructure/README.md).

## Technology

| Area | Stack |
|---|---|
| Mobile | Flutter, Dart, Riverpod, GoRouter, Dio, Freezed, json_serializable |
| Backend | Go, chi, pgx, sqlc, River (Postgres job queue), PostgreSQL 16, Redis 7, JWT (Ed25519) |
| Admin | Next.js (App Router), TypeScript, Tailwind CSS, TanStack Query |
| Infrastructure | Docker, Railway (app services, PostgreSQL with PostGIS, Redis), Cloudflare R2, GitHub Actions |
| Integrations | Cashfree Payments, Firebase Cloud Messaging, LiveKit, Google Maps, email provider, SMS/OTP provider |

## Architecture in one paragraph

A single Go binary serves REST and WebSocket traffic and runs the background jobs, as the `legaladvisory-backend` service on Railway. Inside, the code is split into business modules (identity, lawyer, booking, payment, ledger, messaging, and others) that own their own tables and talk only through public interfaces and events. PostgreSQL is the system of record. A database exclusion constraint makes double booking impossible. Prices are always computed on the server, and a booking is confirmed only after Cashfree itself reports the payment successful (a signature-verified webhook or a server-side fetch), never on the app's word. Documents live in a private Cloudflare R2 bucket and are reached only through short-lived presigned URLs that are logged.

## Getting started

Prerequisites: Docker, Go 1.26+, Flutter 3.38+, and Node.js 22+. GNU make is optional.

```bash
# 1. Local infrastructure
docker compose up -d                    # PostgreSQL :55432, Redis :56379, MinIO (S3) :59000 on localhost
# or, everything in containers from the production Dockerfiles (docs/DOCKER_DEPLOYMENT.md):
# docker compose --profile app up -d --build --wait   # backend :58080, admin :53000

# 2. API
cd backend
cp .env.example .env
go run ./cmd/migrate up                 # or: make migrate-up
go run ./cmd/api                        # http://localhost:8080/health, /ready, /openapi.yaml, /api/v1/...

# 3. Admin console
cd ../admin
cp .env.example .env.local
npm install
npm run dev                             # http://localhost:3000

# 4. Mobile app
cd ../frontend
flutter pub get
dart run build_runner build --delete-conflicting-outputs --force-jit
flutter run --dart-define-from-file=env/dev.json
```

The development compose file and every `.env.example` contain local-only placeholder credentials. Production uses a separate stack and generated secrets (docs/DEPLOYMENT.md). Real secrets are never committed. On Railway they are sealed service variables (docs/ENVIRONMENT_VARIABLES.md).

To sign in to the admin console locally, create the first super administrator with `go run ./cmd/staff create-super-admin -email <email> -name "<name>"` in `backend/`. It prints a temporary password once; at first sign-in you set up an authenticator app and choose a new password. The mobile app starts signed out.

## Decisions requiring attention

These must be resolved before or during the phase noted. Defaults in the docs are placeholders until confirmed.

| ID | Decision | Default assumed in docs | Needed by |
|---|---|---|---|
| D-01 | Keep `frontend/` as the Flutter app folder, or rename to `mobile/` | **Resolved:** kept `frontend/` | Done |
| D-02 | Legal opinion on Bar Council of India rules on advertising and solicitation for a lawyer marketplace | Neutral listings, no paid ranking | Before beta |
| D-03 | Platform commission rate, client convenience fee, and GST treatment and invoicing | 15 % commission, no client fee, 18 % GST on any fee. Seeded as `pricing.*` platform settings in Phase 8; admins can change them in the database until the settings screens exist. | Phase 12 |
| D-04 | Cancellation and refund policy tiers | 100 / 50 / 0 % at 24 h / 2 h; seeded as the default policy in Phase 10 and snapshotted into each booking | Phase 12 |
| D-05 | Lawyer acceptance model: auto-confirm on payment, or lawyer must accept first | **Implemented in Phase 11 as:** the lawyer must accept a paid booking within 24 h (and 30 min before the start) or it is rejected and refunded in full | Phase 12 |
| D-06 | Payout mechanism: Cashfree Payouts, a marketplace split product, or manual bank transfer | To be re-decided after the switch to Cashfree (was RazorpayX Payouts) | Phase 27 |
| D-07 | Whether consultations may be recorded | Recording disabled | Phase 19 |
| D-08 | LiveKit Cloud or self-hosted LiveKit | LiveKit Cloud | Phase 19 |
| D-09 | SMS/OTP provider and email provider; DLT registration owner | Provider-agnostic interfaces | Phase 5 |
| D-10 | Can one account be both CLIENT and LAWYER | One role per account | Phase 5 |
| D-11 | Malware scanning: GuardDuty Malware Protection for S3 or ClamAV worker | **Resolved:** ClamAV (a private Railway service); production refuses to start without it | Done |
| D-12 | Data retention periods for chats, documents and financial records | See DATABASE_DESIGN §18 | Phase 28 |
| D-13 | Deployment platform and infrastructure as code | **Resolved:** Railway (no AWS); separate Railway environments for staging and production; Railway Infrastructure as Code captured with `railway config pull` after setup | Done |
| D-17 | Hosting region and data residency: Railway has no region in India (closest: Singapore); R2 location or jurisdiction for legal documents | Southeast Asia (Singapore), R2 APAC hint; confirm DPDP position | Before launch |
| D-14 | Domain names, Apple and Google developer accounts, Cashfree merchant KYC and production activation | Not started | Now |
| D-15 | Go module path: `github.com/trilineum/legaladvisory/backend` is a placeholder until the real Git host and organisation are known | Placeholder path | Before first push |
| D-16 | Android application ID and iOS bundle ID `com.trilineum.legaladvisory.legal_advisory` (from `flutter create`) | Placeholder ID | Before the first store build |
