# Railway Setup

How to create the production platform on Railway from nothing. Architecture and reasoning: [RAILWAY_ARCHITECTURE.md](RAILWAY_ARCHITECTURE.md). Every variable: [ENVIRONMENT_VARIABLES.md](ENVIRONMENT_VARIABLES.md).

Nothing here assumes a Railway service already exists. No credentials are given: generate or copy each one where a step says so. In the values below:

- `${{Service.VAR}}` is Railway's reference-variable syntax;
- `<…>` is a value you supply.

The sections are in order. Do not connect a repository to a service until its variables are set (§6, §7); connecting starts a deployment.

## 0. Before you start

- A Railway workspace on a plan that allows the needed memory (ClamAV needs about 3 GB).
- The GitHub repository connected to Railway (Railway's GitHub app with access to the repo).
- A Cloudflare account with R2 enabled.
- DNS control for your domain. The examples use `api.example.com` and `admin.example.com`.
- Locally: `openssl` (to generate secrets) and Go (only for §11).
- Production credentials for Cashfree, Firebase (FCM service account) and LiveKit Cloud.

## 1. Project

1. Railway dashboard → **New Project** → **Empty Project**. Name it `legaladvisory`.
2. Project settings → choose the region for new services: Southeast Asia (Singapore), the closest to India. See RAILWAY_ARCHITECTURE §8 on data residency.
3. Use the `production` environment. A staging environment, if wanted, is created later from **Environments** with its own databases and variables. Sealed variables are not copied between environments.

## 2. PostgreSQL with PostGIS (service 3)

The schema needs PostGIS, which Railway's standard Postgres database does not include.

1. In the project: **+ Create** → **Template** → search **PostGIS** (Railway's template, `railway.com/deploy/postgis`) → deploy. Name the service `Postgres`.
2. Service → **Settings** → **Source** → image: replace `postgis/postgis:16-master` with `postgis/postgis:16-3.5`, then redeploy. This pins the version (RAILWAY_ARCHITECTURE §2).
3. **Variables**: confirm that `POSTGRES_USER`, `POSTGRES_PASSWORD` and `POSTGRES_DB` exist. The backend references them in §6. The password must be URL-safe (letters and digits); if it is not, set a new hex value before first use.
4. **Networking**: no public domain and no TCP proxy. Private networking is on by default; the service is reachable as `postgres.railway.internal:5432` (`${{Postgres.RAILWAY_PRIVATE_DOMAIN}}`).
5. **Backups**: on the service's volume, enable daily and weekly backups.
6. Once it is running, check the extensions. In **Database** → **Query**, run:

   ```sql
   SELECT name FROM pg_available_extensions
    WHERE name IN ('postgis','pgcrypto','citext','btree_gist','pg_trgm') ORDER BY 1;
   ```

   All five must be listed. Then check TLS with `SHOW ssl;`, which must return `on`.

## 3. Redis (service 4)

1. **+ Create** → **Database** → **Redis**. Name it `Redis`.
2. No public access (no TCP proxy).
3. Check that **Variables** has `REDIS_URL` with a `*.railway.internal` host. The backend accepts plain `redis://` only on the private network.

Persistence is not required: Redis holds only ephemeral data.

## 4. ClamAV (service 5)

1. **+ Create** → **Docker Image** → `clamav/clamav:1.4`. Name the service `legaladvisory-clamav`.
2. **Settings** → resources: at least 3 GB memory. Optionally add a volume at `/var/lib/clamav` so signatures survive restarts.
3. No public domain. Wait until the logs show that clamd is listening on TCP 3310. The first signature download takes several minutes.

## 5. Cloudflare R2 (outside Railway)

1. Cloudflare dashboard → **R2** → **Create bucket**:
   - name `legaladvisory-private-prod` (3–63 lowercase letters, digits and hyphens);
   - location hint **Asia-Pacific**;
   - default storage class Standard.
2. Bucket → **Settings**:
   - **Public access**: leave the `r2.dev` URL **disabled** and add **no** custom domain;
   - **CORS**: none needed, because the mobile app is not a browser and the admin console links to downloads;
   - **Object lifecycle**: add a rule to abort incomplete multipart uploads after 1 day.
3. R2 → **Manage R2 API tokens** → **Create API token**:
   - permission **Object Read & Write**;
   - apply to **specific bucket**: `legaladvisory-private-prod` only;
   - TTL as per your rotation policy.

   Copy the **Access Key ID** and **Secret Access Key** once; Cloudflare does not show the secret again. Copy the **account ID** too; the S3 endpoint shown is `https://<account id>.r2.cloudflarestorage.com`.
4. Optional: only if you will serve explicitly public assets, create a **separate** public bucket with a custom domain. That domain becomes `R2_PUBLIC_BASE_URL`. Never make the private bucket public.

## 6. Backend service (service 1)

1. **+ Create** → **Empty Service**. Name it `legaladvisory-backend`. Do not attach the repo yet.
2. **Settings** → **Build**:
   - **Builder**: Dockerfile;
   - **Dockerfile path**: `Dockerfile` (relative to the root directory set in step 6);
   - **Watch paths**: `/backend/**`.
3. **Settings** → **Deploy**:
   - **Custom start command**: leave empty (the image runs `/app/api`).
   - **Pre-deploy command**: `migrate deploy`.
   - **Healthcheck path**: `/ready`; **timeout**: `120`.
   - **Restart policy**: On failure, max retries `10`.
   - Replicas: `1` to start.
4. **Variables**: use the **Raw Editor**. Mark every row in the "sealed" column of ENVIRONMENT_VARIABLES.md as **sealed**. The service-specific values:

   ```bash
   APP_ENV=production
   PORT=8080
   RAILWAY_DEPLOYMENT_DRAINING_SECONDS=30
   CLIENT_IP_HEADER=X-Real-IP
   HTTP_ENABLE_HSTS=true
   # Owner: migrations only (pre-deploy). Sealed.
   MIGRATE_DATABASE_URL=postgresql://${{Postgres.POSTGRES_USER}}:${{Postgres.POSTGRES_PASSWORD}}@${{Postgres.RAILWAY_PRIVATE_DOMAIN}}:5432/${{Postgres.POSTGRES_DB}}?sslmode=require
   # The API's own least-privilege login, created by `migrate deploy`. Sealed.
   API_DB_PASSWORD=<openssl rand -hex 32>
   DATABASE_URL=postgresql://legaladvisory_api:${{API_DB_PASSWORD}}@${{Postgres.RAILWAY_PRIVATE_DOMAIN}}:5432/${{Postgres.POSTGRES_DB}}?sslmode=require
   REDIS_URL=${{Redis.REDIS_URL}}
   STORAGE_DRIVER=r2
   R2_ACCOUNT_ID=<account id>
   R2_ACCESS_KEY_ID=<token access key id>
   R2_SECRET_ACCESS_KEY=<token secret>
   R2_BUCKET_NAME=legaladvisory-private-prod
   ANTIVIRUS_PROVIDER=clamav
   CLAMAV_ADDRESS=${{legaladvisory-clamav.RAILWAY_PRIVATE_DOMAIN}}:3310
   ```

   Then add the application secrets (generate each with `openssl rand -base64 32`): `JWT_SIGNING_KEY`, `OTP_HMAC_KEY`, `MFA_ENCRYPTION_KEY` and `MESSAGE_ENCRYPTION_KEY`. Add the provider settings: `PAYMENTS_PROVIDER=cashfree` with the `CASHFREE_*` values, `FCM_SERVICE_ACCOUNT_JSON` (the key file as one line of JSON) and the `LIVEKIT_*` values. ENVIRONMENT_VARIABLES.md lists each one and what it must look like. Leave `CORS_ALLOWED_ORIGINS` empty: no browser calls the API directly.
5. **Settings** → **Networking**:
   - **Custom domain** `api.example.com`, target port `8080`;
   - add the CNAME record Railway shows at your DNS provider. If the provider is Cloudflare, use **DNS only** (grey cloud): an extra proxy would hide the client IP.
6. **Settings** → **Source** → **Connect repo**: choose the repository, branch `main`, **Root directory** `/backend`. This starts the first deployment.

## 7. Admin service (service 2)

1. **+ Create** → **Empty Service**. Name it `legaladvisory-admin`.
2. **Build**: Builder Dockerfile, Dockerfile path `Dockerfile`, watch paths `/admin/**`.
3. **Deploy**:
   - start command empty (the image runs `node server.js`);
   - no pre-deploy command;
   - healthcheck path `/api/health`, timeout `60`;
   - restart policy On failure, `10`.
4. **Variables**:

   ```bash
   APP_ENV=production
   PORT=3000
   RAILWAY_DEPLOYMENT_DRAINING_SECONDS=15
   API_BASE_URL=http://${{legaladvisory-backend.RAILWAY_PRIVATE_DOMAIN}}:${{legaladvisory-backend.PORT}}
   ADMIN_PUBLIC_URL=https://admin.example.com
   API_TIMEOUT_MS=10000
   ```

   The admin console holds no secrets of its own: staff sign in against the API, and its cookies are set per session.
5. **Networking**: custom domain `admin.example.com`, target port `3000`, CNAME at your DNS provider (DNS only).
6. **Source** → **Connect repo**: same repository, branch `main`, **Root directory** `/admin`.

## 8. First deployment: what to check

Deploy in this order. The databases and ClamAV are already running from §2–§4.

1. **Backend deploy logs:**
   - pre-deploy prints `version: 33 (latest available: 33)`, `audit partitions: 13 months ensured` and `api role: created legaladvisory_api (member of app_rw)`;
   - the application logs `http server listening` with `"addr":":8080"`;
   - the health check on `/ready` passes.

   If the pre-deploy fails, the deployment stops and nothing changes. Read the message (missing extension, unreachable database, too-short `API_DB_PASSWORD`), fix it, and redeploy.
2. From your machine:
   - `curl -fsS https://api.example.com/health` succeeds with `"status":"ok"` in the body;
   - `curl -fsS https://api.example.com/ready` reports `ready` with `postgres` and `redis`.
3. **Admin:** `https://admin.example.com/api/health` returns `ok`, and `https://admin.example.com/login` shows the sign-in page.
4. If the backend exits at start with `invalid configuration`, the log names each wrong setting (never its value). `api check-config` performs the same validation.

## 9. Health checks

| Service | Railway health check | Meaning | Timeout |
|---|---|---|---|
| legaladvisory-backend | `/ready` | Process up, PostgreSQL and Redis reachable | 120 s |
| legaladvisory-admin | `/api/health` | Next.js server up | 60 s |
| Postgres, Redis | (managed) | | |
| legaladvisory-clamav | none; watch its logs | | |

Railway checks only during deploys. Add an external uptime monitor for `https://api.example.com/health`, `https://api.example.com/ready` and `https://admin.example.com/api/health`.

## 10. Third-party callbacks

- **Cashfree**: dashboard webhook URL `https://api.example.com/api/v1/webhooks/cashfree`, webhook version 2025-01-01 or later (PAYMENTS.md §13).
- **LiveKit Cloud**: webhook URL `https://api.example.com/api/v1/webhooks/livekit`.
- **Flutter release builds**: `--dart-define=APP_ENV=production --dart-define=API_BASE_URL=https://api.example.com`. The app needs nothing else from Railway, and receives no R2, Cashfree, FCM or LiveKit secret.

## 11. First super administrator (one-off)

The image has no shell, so run the staff tool from a trusted machine through a temporary database proxy:

1. `Postgres` → **Settings** → **Networking** → add **TCP proxy**. Note the host and port.
2. From `backend/`, with the API role (no owner rights needed):

   ```bash
   DATABASE_URL='postgresql://legaladvisory_api:<API_DB_PASSWORD>@<proxy host>:<proxy port>/<POSTGRES_DB>?sslmode=require' \
   APP_ENV=production go run ./cmd/staff create-super-admin -email <ops email> -name "<name>"
   ```

   It prints a temporary password once. At first sign-in the administrator enrols TOTP and must change the password.
3. **Remove the TCP proxy** immediately afterwards.

## 12. Operations

- **Deploys.** A push to `main` that touches `/backend/**` or `/admin/**` redeploys only that service. Migrations run first; the old version serves until the new one passes its health check, then gets SIGTERM and up to the draining time to finish.
- **Rollback.** Service → **Deployments** → previous deployment → **Rollback**. Migrations are forward-only and written to be compatible with the previous release (RAILWAY_ARCHITECTURE §6).
- **Rotating secrets.**
  - `API_DB_PASSWORD`: set a new value and redeploy. The pre-deploy step sets the new password before the new version starts. The old deployment's pooled connections keep working until it stops.
  - JWT, OTP and encryption keys: follow SECURITY.md.
  - R2: create a new token, update both R2 variables, redeploy, then revoke the old token.
- **Scaling.** Raise backend replicas as needed. Keep `replicas × DATABASE_MAX_CONNS` below the database's connection limit.
- **Logs.** The backend writes JSON; filter in Railway's log explorer by `level`, `request_id` or `dependency`.

## 13. Keep the setup as code (after it works)

Railway's `railway.toml` and `railway.json` are deprecated and cannot be used for new services. Capture the finished project with Railway's Infrastructure as Code instead:

```bash
railway login && railway link            # select the legaladvisory project
railway config pull                      # writes .railway/railway.ts from the live project
railway config plan                      # must show no changes
```

Review the generated file, keep secrets as `preserve()` (sealed values never leave Railway), and commit it. Future changes then go through `railway config plan` and `railway config apply` (or Railway's GitHub Action).
