# Docker Deployment

The two production images, how Railway runs them, and how to run the same images locally with Docker Compose. Railway project setup: [RAILWAY_SETUP.md](RAILWAY_SETUP.md). Variables: [ENVIRONMENT_VARIABLES.md](ENVIRONMENT_VARIABLES.md). The self-hosted single-server stack (`deploy/`): [DEPLOYMENT.md](DEPLOYMENT.md).

| Image | Dockerfile | Railway service (root directory) | Size |
|---|---|---|---|
| Go backend | `backend/Dockerfile` | `legaladvisory-backend` (`/backend`) | about 20 MB |
| Next.js admin | `admin/Dockerfile` | `legaladvisory-admin` (`/admin`) | about 86 MB |

Neither image contains PostgreSQL, Redis or any other service. They connect to the databases over the network: Railway's managed services in production, and the Compose services locally. Neither image contains a secret or an environment file. Everything is read at run time from the environment.

## 1. Backend image (`backend/Dockerfile`)

Multi-stage:

1. **Build** (`golang:<version>-alpine`, pinned by digest):
   - downloads and verifies modules;
   - builds three static binaries (`CGO_ENABLED=0`, `-trimpath`, stripped, with time-zone data embedded): `api`, `migrate` and `staff`.
2. **Runtime** (`gcr.io/distroless/static-debian12:nonroot`, pinned by digest):
   - only the three binaries and the distroless base, with CA certificates for outbound TLS to Cloudflare R2, Cashfree, FCM and LiveKit;
   - no shell, package manager, compiler or development tools.

| Requirement | How |
|---|---|
| Non-root | `USER 65532:65532` (numeric, so platforms can verify it) |
| CA certificates | Included in the distroless base |
| Port | Reads `PORT` (Railway injects it); falls back to `HTTP_ADDR`, then `:8080`. `EXPOSE 8080` is documentation only |
| Bind address | Every interface: `:PORT` listens on `0.0.0.0` and `::`, so both Railway's edge and its private network reach it |
| Graceful shutdown | On SIGTERM it stops accepting connections, drains in-flight requests (`HTTP_SHUTDOWN_TIMEOUT`, 20 s), stops background jobs, closes the database pool and Redis, and exits 0 |
| Health | `GET /health` (liveness) and `GET /ready` (PostgreSQL and Redis). There is no curl in the image, so `api healthcheck [-ready]` makes the check from inside the container; the Docker `HEALTHCHECK` uses it |
| Start-up | PostgreSQL and Redis are retried with backoff (`DATABASE_STARTUP_WAIT`, `REDIS_STARTUP_WAIT`); the configuration is validated before anything connects |
| Commands | No `ENTRYPOINT`; `CMD ["/app/api"]`, with `/app` on `PATH`. A platform can run `migrate deploy` (Railway's pre-deploy command) or `staff …` directly |
| Default environment | `APP_ENV=production`, so production safety rules apply unless overridden |

Build and check locally:

```bash
docker build -t legaladvisory-api backend
docker run --rm -e APP_ENV=production legaladvisory-api api check-config   # lists missing settings, never values
```

## 2. Admin image (`admin/Dockerfile`)

Multi-stage on `node:22.23.5-alpine` (pinned by digest):

1. **deps**: `npm ci` from the lockfile.
2. **build**: `next build` with `output: "standalone"`.
3. **Runtime**:
   - only `.next/standalone` (the server and the packages it actually uses: `next`, `react`, `react-dom`, `sharp` and their runtime dependencies) and `.next/static`;
   - no source, dev dependencies, TypeScript, ESLint or test tools.

| Requirement | How |
|---|---|
| Non-root | Runs as the image's `node` user (uid 1000); application files are owned by root and read-only to it |
| Port | The standalone server reads `PORT` (set by Railway); 3000 when unset |
| Hostname | `HOSTNAME=0.0.0.0` in the image, so the server listens on all interfaces, not the container's hostname |
| Backend URL | `API_BASE_URL` at run time. On Railway it is the backend's private address `http://<backend>.railway.internal:8080`; locally `http://backend:58080`. Outside development it must be https or a `*.railway.internal` host. No `NEXT_PUBLIC_*` variables exist, so one image serves every environment |
| Public origin | `ADMIN_PUBLIC_URL`, required outside development (CSRF origin behind the TLS-terminating edge) |
| Health | `GET /api/health`; the Docker `HEALTHCHECK` calls it with Node's `fetch` |
| Shutdown | Next's standalone server exits immediately on SIGTERM (exit code 143). Admin requests are short, and Railway switches traffic before stopping the old deployment |
| Telemetry | `NEXT_TELEMETRY_DISABLED=1` |

```bash
docker build -t legaladvisory-admin admin
```

## 3. On Railway

| | Backend | Admin |
|---|---|---|
| Builder | Dockerfile (found at the root directory) | Dockerfile |
| Root directory / watch paths | `/backend`, `/backend/**` | `/admin`, `/admin/**` |
| Start command | none (image `CMD`) | none (image `CMD`) |
| Pre-deploy | `migrate deploy` | none |
| Health check | `/ready`, 120 s | `/api/health`, 60 s |
| `PORT` | `8080` | `3000` |
| Draining seconds | 30 | 15 |

Full steps: RAILWAY_SETUP.md §6–§7.

## 4. Local Docker Compose (`docker-compose.yml`)

Development only, with local throwaway credentials. No cloud infrastructure: MinIO stands in for Cloudflare R2.

| Service | Image | Host port | Profile |
|---|---|---|---|
| `postgres` | `postgis/postgis:16-3.5` (PostgreSQL 16 with PostGIS) | 55432 | default |
| `redis` | `redis:7.4-alpine` (password, no persistence) | 56379 | default |
| `minio`, `minio-init` | `chainguard/minio` (pinned); `minio-init` creates the private bucket with `mc` | 59000, 59001 | default |
| `migrate` | `legaladvisory-api:local` → `migrate deploy` (one-shot, as on Railway) | none | `app` |
| `backend` | `legaladvisory-api:local` (built from `backend/Dockerfile`) | 58080 | `app` |
| `admin` | `legaladvisory-admin:local` (built from `admin/Dockerfile`) | 53000 | `app` |
| `clamav`, `livekit` | optional | 53310, 57880 | `antivirus`, `consultation` |

Two ways to work:

```bash
# A. Dependencies only; run the backend and admin natively (hot reload, integration tests).
docker compose up -d
cd backend && go run ./cmd/api          # :8080
cd admin && npm run dev                 # :3000

# B. Everything in containers, built from the production Dockerfiles.
docker compose --profile app up -d --build --wait
curl -fsS http://localhost:58080/ready
open http://localhost:53000              # admin console
docker compose --profile app down        # add -v to delete data
```

In B:

- Start-up order: the backend waits for `migrate` to finish, then for Redis to be healthy and the bucket to exist; the admin waits for the backend to be healthy.
- The containers run with `APP_ENV=development`. They use per-process keys and print OTP codes in the log, and there is no ClamAV, so nothing production-only is needed locally. The images themselves still default to `production`.
- The host port and the container `PORT` are the same (`API_PORT`, `ADMIN_PORT`), so the app sees the port the browser uses.
- Presigned upload URLs use `http://localhost:59000`, so they work from the host.
- Create a staff account with `docker compose --profile app run --rm --no-deps backend staff create-super-admin -email you@example.com -name "Your Name"`.

Override ports and passwords in `.env` (see `.env.example`).

## 5. Verified locally (Phase 32)

- **Builds:** both images build from a clean context.
- **Images:**
  - the backend image has no shell and runs as `65532:65532`;
  - the admin image runs as `node` and contains only runtime packages.
- **Compose:**
  - `docker compose --profile app up --build --wait` brought every service to healthy;
  - `migrate deploy` applied all 33 migrations and created the audit partitions;
  - `minio-init` created the bucket.
- **Health:**
  - backend `/health` returned `ok`, and `/ready` reported `postgres` and `redis` as `ok`;
  - admin `/api/health` returned `ok` and `/login` returned 200;
  - the backend answered on its injected `PORT` (58080).
- **Shutdown:** stopping the backend gave a graceful shutdown (`shutdown complete`, exit code 0).
- **Railway topology (Phase 31):** a simulation with `*.railway.internal` aliases, PostGIS with SSL, the pre-deploy step and a late-starting database passed with the same images.
