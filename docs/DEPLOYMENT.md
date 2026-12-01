# Production deployment with Docker

The production stack runs on one host: the API, PostgreSQL (with PostGIS) and Redis, plus a one-shot migration job. It is defined in `deploy/docker-compose.prod.yml` and shares nothing with the development stack in `docker-compose.yml`.

**Production runs on Railway** ([RAILWAY_ARCHITECTURE.md](RAILWAY_ARCHITECTURE.md), [RAILWAY_SETUP.md](RAILWAY_SETUP.md)). The same image runs there, with PostgreSQL (PostGIS), Redis and ClamAV as Railway services and Cloudflare R2 for files. This document covers the image itself and the self-hosted Docker stack in `deploy/`, which remains an alternative for a single server. AWS is not used.

The image has no `ENTRYPOINT`; its `CMD` is `/app/api`, and `/app` is on `PATH`. A platform can therefore run `migrate deploy` or `staff …` directly. In the compose stack the backend service sets `entrypoint: ["/app/api"]`, so `run --rm backend check-config` works as before. The server listens on `PORT` when it is set.

| File | Purpose |
|---|---|
| `backend/Dockerfile` | Multi-stage build to a distroless, non-root image containing `api`, `migrate` and `staff` |
| `deploy/docker-compose.prod.yml` | The production stack |
| `deploy/production.env.example` | Settings that are not secret; copy to `production.env` |
| `deploy/scripts/init-secrets.sh` | Generates passwords, keys and the internal TLS certificates on the server |
| `deploy/postgres/` | TLS start-up, `pg_hba.conf` (TLS required), and the first-start script that creates the API's login role |
| `deploy/redis/start.sh` | TLS-only Redis with a password from a secret file |
| `deploy/scripts/smoke-test.sh` | Starts the whole stack with throwaway secrets and checks it; also run by CI (`ci.yml`, Docker images job) |

## 1. The image

Build:

```bash
docker build -t legaladvisory-api:1.0.0 --build-arg VERSION=1.0.0 backend
```

- **Build.** Go 1.26.11 builds static binaries (no cgo, `-trimpath`, symbols stripped, time zone data embedded). Base images are pinned by digest.
- **Runtime.** The base is `gcr.io/distroless/static-debian12:nonroot`: no shell, no package manager, CA certificates included. The image is about 80 MB.
- **User.** UID 65532, never root.
- **Health check.** Distroless has no curl, so the image checks itself with `api healthcheck` (GET `/health`, which means the process is serving). The compose file uses `api healthcheck -ready` instead (GET `/ready`, which checks PostgreSQL and Redis).
- **Configuration.** None is baked in apart from `APP_ENV=production` and `HTTP_ADDR=:8080`.

Commands in the image:

| Command | What it does |
|---|---|
| `api` | Serve |
| `api check-config` | Validate the environment and exit; prints only which settings are wrong, never values |
| `api healthcheck [-ready]` | Health check |
| `api version` | Print the build version |
| `migrate up\|status\|…` | Migrations, as the schema owner |
| `staff create-super-admin -email … -name …` | Create the first administrator |

## 2. Environment validation

The API validates its whole configuration before it opens a connection, and exits listing every problem. With `APP_ENV=production` it refuses to start without:
- JSON logs at info level or above;
- TLS to PostgreSQL (`sslmode=require` or stricter) and Redis (`rediss://`);
- configured JWT, OTP, MFA and message-encryption keys (no generated development keys);
- rate limiting on, and no OTP printed to logs;
- S3 storage with no static keys, the ClamAV scanner, and Cashfree production keys;
- LiveKit and Firebase configured.

It then checks that its database login is not a superuser or the schema owner (SECURITY_AUDIT H-4).

**Secrets as files.** Any variable can be given as a file: `NAME_FILE=/run/secrets/name` (`internal/config.WithSecretFiles`). The compose file passes every secret this way, so `docker inspect` shows only paths. Setting both `NAME` and `NAME_FILE`, or naming an unreadable file, is an error. `migrate` and `staff` read their database URL the same way.

## 3. The stack

```
        reverse proxy / load balancer (TLS)
                     │  127.0.0.1:8080
   ┌─────────────── edge network ───────────────┐
   │  backend (api)  ──► S3, Cashfree, FCM, LiveKit
   └──────┬──────────────────────────────────────┘
          │ TLS, verified hostnames (private CA)
   ┌──────┴─────── data network (internal) ───────┐
   │  postgres :5432 (hostssl only)   redis :6379 (TLS only)
   │  migrate (one-shot, schema owner)            │
   └──────────────────────────────────────────────┘
```

**Networks.** PostgreSQL and Redis are only on `data`, an internal network: no published ports and no route to the internet. The API is on both networks and publishes port 8080 on 127.0.0.1 only. Put a TLS-terminating reverse proxy or load balancer in front of it, and keep `TRUSTED_PROXY_HOPS=1`.

**TLS everywhere inside.**
- **Certificates.** `init-secrets.sh` creates a private CA and certificates named `postgres` and `redis`.
- **PostgreSQL** accepts only `hostssl` connections with scram-sha-256.
- **Redis** has no plain-text port.
- **Verification.** The API and the migration job use `sslmode=verify-full` and `rediss://`, and trust the internal CA through `SSL_CERT_DIR`. Public CAs stay trusted for S3, Cashfree, FCM and LiveKit. This closes SECURITY_AUDIT M-4 for this deployment.

**Database roles.**
- **The owner.** `POSTGRES_OWNER` (default `legaladvisory_owner`) owns the schema and is used only by `migrate`.
- **The API's login.** On first start, `postgres/initdb/10-app-roles.sh` creates `legaladvisory_api` inside `app_rw`, with the password from the `postgres_app_password` secret. Migration 000030 gives `app_rw` row access only. Only the owner and the API may connect to the database.

**Start-up order.** PostgreSQL and Redis become healthy, then `migrate up` runs and must exit 0, then the API starts. The API is healthy once `/ready` passes.

**Hardening.**

| Service | Settings |
|---|---|
| backend | Read-only filesystem with a tmpfs `/tmp`; every capability dropped; `no-new-privileges`; memory limit 1 GB (password hashing may use 4 × 64 MiB); process limit 512 |
| postgres, redis | Read-only filesystem; `no-new-privileges`; only the capabilities their entrypoints need to switch to the `postgres` and `redis` users |
| All | Log rotation (5 × 20 MB per container) |

**Redis** holds only expiring keys (rate limits, OTPs, caches, chat fan-out). It runs without persistence, evicts the keys closest to expiry under memory pressure, and has `FLUSHALL`, `FLUSHDB`, `CONFIG` and `DEBUG` disabled.

**ClamAV** is required by the API in production:
- **Bundled:** run with `--profile antivirus` and `CLAMAV_ADDRESS=clamav:3310`. It needs about 1 GB of memory and several minutes to download signatures on first start.
- **External:** point `CLAMAV_ADDRESS` at an existing scanner.

Uploads are refused while the scanner is unreachable.

## 4. First deployment

On the server, with Docker Engine and the Compose plugin (2.24 or later), and openssl:

```bash
git clone … && cd legaladvisory/deploy

# 1. Secrets: generated here; never copied from a laptop, never committed.
./scripts/init-secrets.sh
#    Then add the provider secrets, one value per file:
#      secrets/cashfree_secret_key        Cashfree production secret key (also verifies webhooks)
#      secrets/livekit_api_secret         LiveKit API secret
#      secrets/fcm_service_account_json   Firebase service account key, one line of JSON
chmod 0644 secrets/*        # readable by the container users; secrets/ itself stays 0700

# 2. Settings
cp production.env.example production.env   # fill in CORS, S3 bucket, Cashfree App ID, LiveKit URL and key
docker compose -f docker-compose.prod.yml --env-file production.env run --rm --no-deps backend check-config

# 3. Start
docker compose -f docker-compose.prod.yml --env-file production.env up -d --build --wait
curl -fsS http://127.0.0.1:8080/ready

# 4. First administrator (prints a temporary password once)
docker compose -f docker-compose.prod.yml --env-file production.env run --rm --no-deps \
  --entrypoint /app/staff backend create-super-admin -email you@example.com -name "Your Name"
```

**S3 credentials.** Static `S3_*` keys are refused in production. The SDK's default chain is used instead:
- **On EC2:** an instance profile, with an IMDSv2 hop limit of 2 so containers can reach it.
- **Elsewhere:** use `STORAGE_DRIVER=r2` with the R2 token's keys as secret files (`R2_ACCESS_KEY_ID_FILE`, `R2_SECRET_ACCESS_KEY_FILE`).

## 5. Operating

**Upgrade:**
```bash
git pull
docker compose -f docker-compose.prod.yml --env-file production.env up -d --build --wait
```
`migrate` runs again first; it is a no-op when nothing is pending. To use a registry instead of building on the server, set `API_IMAGE=registry/legaladvisory-api:<version>` and run `pull` before `up`.

**Status and logs.** `docker compose … ps` shows each container's health, and `docker compose … logs -f backend` shows the API's JSON logs. `/ready` reports each dependency as ok or fail, without details.

**Backups.** Run `pg_dump` as the owner from the postgres container, for example nightly to encrypted storage off the host. The `postgres-data` volume holds the database.

**Rotating secrets:**

| Secret | How |
|---|---|
| API database password | `ALTER ROLE legaladvisory_api PASSWORD '…'`, update `secrets/postgres_app_password` and `secrets/database_url`, then restart `backend` |
| Redis password | Update `secrets/redis_password` and `secrets/redis_url`, then restart `redis` and `backend` |
| Message encryption key | Move the old key to `MESSAGE_ENCRYPTION_PREVIOUS_KEYS` (CHAT.md) before replacing it |
| JWT signing key | Rotation signs everyone out |
| TLS certificates | They expire after 2 years: delete `secrets/tls/<service>.*`, rerun `init-secrets.sh`, restart. Keep `internal-ca.key` offline once certificates are issued. |

**Rolling back the schema.** `migrate down 1` is refused outside development unless `MIGRATE_CONFIRM_DOWN=yes` is set; restoring a backup is usually safer.

## 6. Verification

`deploy/scripts/smoke-test.sh` runs locally and in CI (`.github/workflows/ci.yml`, Docker images job, alongside shellcheck). It uses throwaway secrets, including obviously fake provider values, then:
1. builds the image and starts every service;
2. waits for all health checks;
3. checks that migrations exited 0, that `/health` and `/ready` answer, and that the API's database connections use TLS as `legaladvisory_api`;
4. checks that the role cannot create roles or bypass row-level security;
5. checks that PostgreSQL rejects plain text and Redis answers only over TLS;
6. checks that PostgreSQL and Redis publish no ports, that the API runs as 65532 on a read-only filesystem, and that no secret value appears in its environment;
7. removes everything.

Also verified by hand on 19 November 2026 (Docker Desktop 4, Compose v2):
- A Redis outage turns `/ready` into 503 (`redis: fail`) while `/health` stays 200, and the API recovers when Redis returns.
- `down` and `up` keep the data, and `migrate` is a no-op the second time.
- The database network has no internet route.
- The API refuses to start with the owner's credentials.

**Not covered:**
- the admin console and the mobile app (built and released separately);
- a TLS-terminating reverse proxy in front of the API;
- off-host backups;
- multi-host or high-availability setups (use Railway for those).
