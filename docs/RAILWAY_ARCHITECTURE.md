# Railway Production Architecture

Status: **designed and verified locally, not deployed** (Phase 31). The platform runs on [Railway](https://railway.com). **AWS is not used**: no ECS, RDS, ElastiCache, S3, CloudFront or Terraform for AWS. Step-by-step setup is in [RAILWAY_SETUP.md](RAILWAY_SETUP.md); every variable is listed in [ENVIRONMENT_VARIABLES.md](ENVIRONMENT_VARIABLES.md).

## 1. Overview

```
 Flutter app (App Store / Play)         Staff browser
        │ HTTPS + WSS                         │ HTTPS
        ▼                                     ▼
┌──────────────── Railway edge (TLS, X-Real-IP, X-Forwarded-Proto) ───────────────┐
│  api.<domain>  → legaladvisory-backend :8080       admin.<domain> → legaladvisory-admin :3000 │
└──────────────────────────────────────────────────────────────────────────────────┘
        │                                     │ server-side BFF calls
        │       Railway private network       │ http://legaladvisory-backend.railway.internal:8080
        │       (*.railway.internal, WireGuard-encrypted)
        ▼                                     │
┌──────────────────────────┐◄─────────────────┘
│ legaladvisory-backend    │── postgresql://…@postgres.railway.internal:5432 (sslmode=require) ──► Postgres (PostGIS)
│ Go modular monolith      │── redis://…@redis.railway.internal:6379 ─────────────────────────► Redis
│ /health  /ready          │── clamd TCP …@legaladvisory-clamav.railway.internal:3310 ──────────► ClamAV
└──────────┬───────────────┘
           │ HTTPS (server-side only)
           ├──► Cloudflare R2 (private bucket; S3 API; presigned URLs for apps)
           ├──► Cashfree Payments (orders, refunds; signed webhooks back to api.<domain>)
           ├──► Firebase Cloud Messaging (HTTP v1)
           └──► LiveKit Cloud (room tokens; signed webhooks back to api.<domain>)

 Flutter app ── PUT/GET with a short-lived presigned URL ──► Cloudflare R2 (never holds R2 keys)
```

## 2. Railway project

One Railway project, `legaladvisory`, with a `production` environment (and optionally `staging`, a separate environment with its own databases and variables).

| # | Service | Kind | Source | Public | Private address |
|---|---|---|---|---|---|
| 1 | `legaladvisory-backend` | App | GitHub repo, root `/backend`, `backend/Dockerfile` | `api.<domain>` → port 8080 | `legaladvisory-backend.railway.internal:8080` |
| 2 | `legaladvisory-admin` | App | GitHub repo, root `/admin`, `admin/Dockerfile` | `admin.<domain>` → port 3000 | not used |
| 3 | `Postgres` | Database | Railway **PostGIS** template | none | `postgres.railway.internal:5432` |
| 4 | `Redis` | Database | Railway Redis | none | `redis.railway.internal:6379` |
| 5 | `legaladvisory-clamav` | App | Docker image `clamav/clamav:1.4` | none | `legaladvisory-clamav.railway.internal:3310` |

Service 5 is required: the backend refuses to start in production without a virus scanner, because uploaded legal documents must be scanned (`ANTIVIRUS_PROVIDER=clamav`, SECURITY_AUDIT). If you rename a service, its private address and every `${{Service.VAR}}` reference change with it.

### Why the PostGIS template, not the plain Postgres database

The schema uses `postgis` (office locations and distance filters) plus `pgcrypto`, `citext`, `btree_gist` and `pg_trgm`. Railway's standard Postgres image does not include PostGIS, and Railway does not plan to add extensions to it. Railway's own **PostGIS** template (`railway.com/deploy/postgis`) uses the PostGIS team's image with SSL enabled through a self-signed certificate.

The template ships the floating tag `postgis/postgis:16-master`. Pin it to `postgis/postgis:16-3.5`, the release the local and self-hosted stacks use, so an image refresh cannot change the database underneath production. Railway notes that changing a database template's image takes it outside their support scope; the trade-off is a reproducible database. The complete migration set, the API's least-privilege role and the whole start-up sequence were verified against `postgis/postgis:16-3.5` with SSL on and `sslmode=require` (§9).

## 3. Backend service

| Setting | Value | Why |
|---|---|---|
| Root directory | `/backend` | Monorepo: only the Go module is the build context |
| Builder | Dockerfile (`backend/Dockerfile`, found automatically at the root directory) | Distroless, non-root, static binaries, base images pinned by digest |
| Watch paths | `/backend/**` | Admin or app changes do not redeploy the API |
| Start command | none (image `CMD ["/app/api"]`) | |
| Pre-deploy command | `migrate deploy` | §6 |
| Healthcheck path / timeout | `/ready`, 120 s | Traffic switches only when PostgreSQL and Redis answer |
| Restart policy | On failure, 10 retries | |
| Draining seconds | 30 (`RAILWAY_DEPLOYMENT_DRAINING_SECONDS`) | Longer than `HTTP_SHUTDOWN_TIMEOUT` (20 s); Railway's default is 0 (immediate SIGKILL) |
| `PORT` | 8080 (set explicitly) | A stable value for the domain's target port and for `${{legaladvisory-backend.PORT}}` |
| Replicas | 1 to start; more are safe | Stateless; background jobs lock rows; each replica holds up to `DATABASE_MAX_CONNS` connections |

Behaviour in the container:

- **Port and bind address.** The server listens on `PORT`, taken from the environment. Nothing in code or image fixes the production port. It binds every interface (`:PORT` = `0.0.0.0` and `::`), which serves the public edge and private networking, including legacy IPv6-only Railway environments. `HTTP_ADDR` (default `:8080`) is only a fallback when `PORT` is unset.
- **Health.** `GET /health` is liveness and checks no dependencies. `GET /ready` checks PostgreSQL and Redis within `READINESS_TIMEOUT`. Railway calls the health check only during a deploy, from host `healthcheck.railway.app`; the API does not filter hosts. For continuous monitoring, point an external uptime monitor at both endpoints.
- **Start-up.** PostgreSQL and Redis are each retried with exponential backoff (0.5 s up to 5 s) for `DATABASE_STARTUP_WAIT` and `REDIS_STARTUP_WAIT` (default 1 minute). This covers a database still starting after a platform restart. A wrong password or unknown database fails at once. Logs show the dependency and attempt, never the URL. A SIGTERM during the wait stops it.
- **Least privilege.** The API refuses to start if its database login is a superuser, owns the schema, can create objects or roles, or bypasses row security.
- **Graceful shutdown.** On SIGTERM: stop accepting connections, finish in-flight requests within `HTTP_SHUTDOWN_TIMEOUT`, stop background jobs, close the pool and Redis, and exit 0. Verified with a real SIGTERM (§9).
- **Client IP.** `CLIENT_IP_HEADER=X-Real-IP` (set by Railway's edge, which overwrites any client value) feeds rate limits and audit logs. `TRUSTED_PROXY_HOPS` stays 0. Do not put a second proxy (for example a proxied Cloudflare record) in front of Railway: X-Real-IP would then be the proxy's address.

### Database connection pool

| Variable | Default | Notes |
|---|---|---|
| `DATABASE_MAX_CONNS` / `DATABASE_MIN_CONNS` | 20 / 2 | Per replica. Keep replicas × max + admin sessions below the server's `max_connections` (100 by default) |
| `DATABASE_CONNECT_TIMEOUT` | 5 s | Per connection attempt |
| `DATABASE_HEALTH_CHECK_PERIOD` | 30 s | Idle connections checked and broken ones replaced (for example after a database restart) |
| `DATABASE_MAX_CONN_LIFETIME` / `_IDLE_TIME` | 1 h / 15 min | |
| `DATABASE_STARTUP_WAIT` | 1 min | Retry window at start-up |

### Redis

Redis holds only ephemeral data: cache, OTP state, rate-limit counters and pub/sub. Losing it never loses business data (AD-2). Connections are validated with `PING` at start-up and retried, with 3 s read and write timeouts so a stalled Redis fails requests quickly instead of hanging them.

At run time each use decides what an outage means:

- **Fails closed:** sign-in, OTP and other abuse-sensitive limits refuse requests.
- **Fails open:** caches and the general API rate limit let requests through.
- **Readiness:** `/ready` reports 503 while Redis is unreachable.

Railway Redis has no TLS. The backend accepts `redis://` outside development only when the host is on Railway's private network (`*.railway.internal`).

## 4. Admin service

| Setting | Value |
|---|---|
| Root directory | `/admin` |
| Builder | Dockerfile (`admin/Dockerfile`): `npm ci`, `next build` (standalone output), run as user `node` |
| Watch paths | `/admin/**` |
| Start command | none (image `CMD ["node", "server.js"]`, which reads `PORT` and binds `HOSTNAME=0.0.0.0`) |
| Healthcheck | `/api/health`, 60 s |
| `PORT` | 3000 (set explicitly; the public domain targets it) |
| Draining seconds | 15 |

- **Authentication.** The admin console signs staff in against the backend: password plus TOTP, with tokens kept only in httpOnly, Secure, `__Host-` cookies on the admin server (BFF, AD-8). The browser never calls the API directly and never sees a token.
- **API URL.** `API_BASE_URL` points at the backend's private address (`http://<backend>.railway.internal:8080`). Admin traffic never leaves Railway, and the API needs no CORS entry for the console. Plain `http://` is accepted outside development only for `*.railway.internal` hosts.
- **CSRF.** State-changing BFF and logout requests must carry an `Origin` equal to `ADMIN_PUBLIC_URL`. This is required outside development, because behind Railway's TLS-terminating edge the URL the server sees is not the browser's. Server Actions use Next's own Origin and Host check, which works with the edge's `X-Forwarded-Host`.

## 5. Storage: Cloudflare R2

- **Bucket.** One private bucket holds legal documents, verification documents and chat attachments. It has no public access and no `r2.dev` URL.
- **Driver.** The backend uses the S3-compatible API (`STORAGE_DRIVER=r2`): region `auto`, path-style addressing, endpoint `https://<account id>.r2.cloudflarestorage.com`. Checksums are sent only when the API requires them, so presigned upload URLs need no extra headers from the app.
- **Credentials.** An R2 API token with **Object Read & Write on that bucket only**. Its key ID and secret live only in the backend service's sealed variables and are never sent to Flutter or the admin console.
- **Access.**
  - The apps upload and download with **presigned URLs** that the backend issues after checking access. These URLs last at most 15 minutes; uploads are bound to the exact content type and size, and every grant is logged (DOCUMENTS.md).
  - Uploaded documents are scanned by ClamAV before use.
  - An unsigned request for an object is refused; a test checks this.
- **Public assets (optional).** `R2_PUBLIC_BASE_URL` is only for explicitly public assets kept in a separate public bucket or custom domain. Nothing uses it today. Legal documents never do, and the backend rejects the private S3 endpoint as a public URL.
- **Location.** Create the bucket with the APAC location hint. Data-residency requirements (DPDP) may call for a jurisdiction-restricted bucket; see the open decision in §8.

## 6. Migrations (pre-deploy)

Railway runs the **pre-deploy command** `migrate deploy` in a separate container from the new image, with the service's variables and private network. It runs after the build and before the new deployment starts. If it fails, the deployment does not proceed and the previous version keeps serving.

`migrate deploy`:

1. Waits for PostgreSQL (`MIGRATE_STARTUP_WAIT`, default 2 minutes, with backoff).
2. Applies all pending migrations as the schema owner (`MIGRATE_DATABASE_URL`) under golang-migrate's advisory lock, so concurrent runs are safe.
3. Creates the monthly `audit_logs` partitions for the current month and the next 12. The API's role cannot create tables, and each new partition is append-only for it. Every deploy extends the window. If the project could go a year without a deploy, add an optional Railway cron service: the same repository and Dockerfile, start command `migrate deploy`, schedule `0 3 1 * *`, and the backend's database variables. It is idempotent.
4. Creates or updates the API's login role from `DATABASE_URL`: the user name and password in that URL become a `LOGIN` role that is a member of `app_rw` only (migration 000030), with `CONNECT` on the database. Names and passwords are quoted on the server. The role is refused if it is a superuser or can create roles or bypass row security. Running it again resets the password, which is how the password is rotated.
5. Prints versions, the number of partition months and the role name, never URLs or passwords.

Because the old deployment keeps serving while the new one starts, every migration must work with both the old and the new code: expand first, contract in a later release. Rollback means redeploying the previous image. Schema rollback (`migrate down`) is manual and needs `MIGRATE_CONFIRM_DOWN=yes`.

**Trade-off.** `MIGRATE_DATABASE_URL` (the owner) is a variable of the backend service, because Railway runs pre-deploy commands with the service's variables. The API process itself connects only with `DATABASE_URL` (least privilege). Mark both as sealed.

## 7. Security summary

| Concern | Control |
|---|---|
| Secrets | Railway **sealed** variables: not visible in the UI or API, not copied to other environments. Nothing secret is in the repository, the images or this documentation |
| Transport | TLS at Railway's edge (TLS 1.2+, HTTP redirected to HTTPS). Private-network traffic is WireGuard-encrypted. PostgreSQL also uses TLS (`sslmode=require`). Outbound calls to R2, Cashfree, FCM and LiveKit use HTTPS |
| Plain-text exceptions | Only `*.railway.internal` hosts, checked in code (backend config, admin env), never a public host |
| Database | The API connects as a member of `app_rw`: rows only, no DDL, no rewriting of append-only tables. The owner credential is used only by `migrate deploy` |
| Exposure | Only the backend and admin have public domains. Postgres, Redis and ClamAV have none. Open a database TCP proxy only temporarily (RAILWAY_SETUP §11) |
| Files | Private R2 bucket; presigned URLs of 15 minutes at most; R2 keys only on the backend |
| Mobile | The app holds no secrets: API base URL (build-time `--dart-define`), presigned URLs, Cashfree `payment_session_id`, LiveKit room tokens |
| Payments | Cashfree secret key only on the backend; webhooks verified on the raw body (PAYMENTS.md) |
| Logs | JSON logs (Railway log explorer); secrets, tokens and connection URLs are redacted or never logged |

## 8. Decisions and limits to note

- **Region.** Railway has no region in India. Choose the closest (Southeast Asia, Singapore) for every service and the R2 location hint. AD-12 (`ap-south-1`) no longer applies; whether this satisfies data-residency obligations for legal documents is a legal decision to confirm before launch.
- **Backups.** Turn on Railway's volume backups for the Postgres volume (daily, plus weekly). Railway has no point-in-time recovery for template databases; if needed, add a scheduled `pg_dump` to R2 later.
- **ClamAV memory.** clamd needs about 2 to 3 GB of RAM to load signatures. The first start downloads signatures, which takes minutes. Optionally give it a volume at `/var/lib/clamav`.
- **Edge limits.** Requests may run 15 minutes while data flows, and request bodies must finish uploading within 5 minutes. Large files go directly to R2, not through the API.
- **Config as code.** Railway's `railway.toml` and `railway.json` are deprecated: they are not available to new services and stop being read on 2026-12-01. This repository therefore ships Dockerfiles and documented settings, not a config file. After setup, capture the project as Railway Infrastructure as Code with `railway config pull` (RAILWAY_SETUP §13).
- **Superseded.** ARCHITECTURE.md §7 (AWS), `infrastructure/` (AWS Terraform plans) and the AWS bucket policy are no longer the deployment target. `deploy/` (the self-hosted Docker Compose stack) remains an alternative for running on a single server.

## 9. Verified locally

A local simulation reproduced the Railway topology. Containers used `*.railway.internal` network aliases and Railway's PostGIS image (`postgis/postgis:16-3.5` with SSL on). The production backend and admin images were built from this repository. Results:

- `migrate deploy` waited for the database, applied all 33 migrations, created the API role, and was idempotent on a second run.
- The API passed its least-privilege check and served `/health` and `/ready` on the injected `PORT=9123`.
- The admin served on `PORT=4100` and reached the backend over the private address. A cross-origin write was rejected with 403.
- SIGTERM led to a graceful shutdown with exit code 0.
- An API started before PostgreSQL retried and became ready once the database came up.
- No password appeared in the logs.

Automated tests cover:

- `PORT` precedence.
- R2 configuration rules.
- The private-network TLS exception.
- An R2-mode presigned upload and download against the local S3-compatible server.
- The API role, including password rotation and refusal of over-privileged roles.
- The client-IP header.
- The admin environment and origin checks.
