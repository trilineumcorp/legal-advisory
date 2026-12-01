# Environment Variables

Every setting the platform reads, per service, with the value to use on Railway. Setup steps: [RAILWAY_SETUP.md](RAILWAY_SETUP.md). Architecture: [RAILWAY_ARCHITECTURE.md](RAILWAY_ARCHITECTURE.md).

How to read the tables:

- **Required** means required in production. The backend validates everything at start-up and refuses to run with a missing or unsafe value. The error names the variable, never its value. `api check-config` runs the same checks without starting the server.
- **Sealed** means: mark the variable *sealed* in Railway (its value is then never shown in the UI or returned by the API).
- **Railway value** uses Railway's reference syntax `${{Service.VAR}}`. A value in `<…>` is yours to supply.
- No real value appears in this document or in the repository. Generate secrets yourself; the `openssl` commands below do it locally.

Locally, the same variables come from `backend/.env` (see `backend/.env.example`) and `admin/.env.local` (see `admin/.env.example`).

## 1. legaladvisory-backend

### Runtime and HTTP

| Variable | Required | Sealed | Railway value / default | Notes |
|---|---|---|---|---|
| `APP_ENV` | yes | | `production` | `development`, `test`, `staging` or `production`. The image defaults to `production`. Anything other than development or test enables the production safety rules |
| `PORT` | yes | | `8080` | Railway injects `PORT`; set it explicitly so the domain's target port and `${{legaladvisory-backend.PORT}}` are stable. The server listens on it on every interface. 1–65535 |
| `HTTP_ADDR` | | | default `:8080` | Fallback when `PORT` is unset; `PORT` replaces its port |
| `CLIENT_IP_HEADER` | yes (Railway) | | `X-Real-IP` | Client IP set by Railway's edge, used for rate limits and audit logs. Only `X-Real-IP` or empty |
| `TRUSTED_PROXY_HOPS` | | | `0` | For X-Forwarded-For behind other proxies; not used on Railway |
| `HTTP_ENABLE_HSTS` | recommended | | `true` | Strict-Transport-Security on API responses (TLS ends at Railway's edge) |
| `CORS_ALLOWED_ORIGINS` | | | empty | Comma-separated browser origins, never `*`. Empty on Railway: the app is not a browser, and the admin console calls the API server-side |
| `HTTP_READ_HEADER_TIMEOUT`, `HTTP_READ_TIMEOUT`, `HTTP_WRITE_TIMEOUT`, `HTTP_IDLE_TIMEOUT` | | | `5s`, `15s`, `30s`, `120s` | |
| `HTTP_REQUEST_TIMEOUT` | | | `15s` | Must be shorter than `HTTP_WRITE_TIMEOUT` |
| `HTTP_SHUTDOWN_TIMEOUT` | | | `20s` | Graceful shutdown after SIGTERM; keep below `RAILWAY_DEPLOYMENT_DRAINING_SECONDS` |
| `HTTP_MAX_BODY_BYTES` | | | `1048576` | Files go directly to R2, not through the API |
| `READINESS_TIMEOUT` | | | `2s` | Bound on the `/ready` checks (at most 30s) |
| `RAILWAY_DEPLOYMENT_DRAINING_SECONDS` | yes (Railway) | | `30` | Railway setting: time from SIGTERM to SIGKILL. Railway's default is 0 |
| `LOG_LEVEL` / `LOG_FORMAT` | | | `info` / `json` | `debug` and non-JSON logs are refused outside development |
| `APP_NAME` | | | `legaladvisory-api` | Appears in logs |
| `API_DOCS_ENABLED` | | | `false` in production | Serves `/openapi.yaml` |

### PostgreSQL

| Variable | Required | Sealed | Railway value / default | Notes |
|---|---|---|---|---|
| `DATABASE_URL` | yes | yes | `postgresql://legaladvisory_api:${{API_DB_PASSWORD}}@${{Postgres.RAILWAY_PRIVATE_DOMAIN}}:5432/${{Postgres.POSTGRES_DB}}?sslmode=require` | The API's least-privilege login (member of `app_rw`), created by `migrate deploy`. Outside development it must use `sslmode=require` (or `verify-ca`/`verify-full`), unless the host is `*.railway.internal` |
| `API_DB_PASSWORD` | yes | yes | `<openssl rand -hex 32>` | Only referenced by `DATABASE_URL`. At least 24 characters; hex keeps the URL valid. Change it and redeploy to rotate |
| `MIGRATE_DATABASE_URL` | yes | yes | `postgresql://${{Postgres.POSTGRES_USER}}:${{Postgres.POSTGRES_PASSWORD}}@${{Postgres.RAILWAY_PRIVATE_DOMAIN}}:5432/${{Postgres.POSTGRES_DB}}?sslmode=require` | Schema owner, used only by the pre-deploy command `migrate deploy`. The API process never connects with it |
| `MIGRATE_STARTUP_WAIT` | | | `2m` | How long `migrate deploy` waits for the database (0–30m) |
| `DATABASE_MAX_CONNS` / `DATABASE_MIN_CONNS` | | | `20` / `2` | Pool size per replica. Keep replicas × max below the server's limit (100 by default) |
| `DATABASE_CONNECT_TIMEOUT` | | | `5s` | Per connection attempt (1s–1m) |
| `DATABASE_HEALTH_CHECK_PERIOD` | | | `30s` | Idle connections checked and broken ones replaced (1s–10m) |
| `DATABASE_MAX_CONN_LIFETIME` / `DATABASE_MAX_CONN_IDLE_TIME` | | | `1h` / `15m` | |
| `DATABASE_STARTUP_WAIT` | | | `1m` | Start-up retry window with backoff (0–10m). Wrong credentials fail at once |
| `MIGRATE_CONFIRM_DOWN` | | | unset | `yes` is needed to roll a migration back outside development (manual use only) |

### Redis

| Variable | Required | Sealed | Railway value / default | Notes |
|---|---|---|---|---|
| `REDIS_URL` | yes | yes | `${{Redis.REDIS_URL}}` | `redis://` is accepted outside development only on `*.railway.internal`; elsewhere `rediss://` (TLS) is required |
| `REDIS_CONNECT_TIMEOUT` | | | `5s` | Dial timeout (1s–1m) |
| `REDIS_STARTUP_WAIT` | | | `1m` | Start-up retry window (0–10m) |
| `RATE_LIMIT_ENABLED` | | | `true` | Cannot be false outside development |
| `RATE_LIMIT_PER_MINUTE` / `RATE_LIMIT_BURST` | | | `120` / same as per minute | Default per-IP limit on `/api/v1` |

### File storage (Cloudflare R2)

| Variable | Required | Sealed | Railway value / default | Notes |
|---|---|---|---|---|
| `STORAGE_DRIVER` | yes | | `r2` | `r2` (Railway), `s3` (S3-compatible with ambient credentials; MinIO locally) or `none` (development only) |
| `R2_ACCOUNT_ID` | yes* | | `<32-character account ID>` | *Or set `R2_ENDPOINT` |
| `R2_ENDPOINT` | | | derived: `https://<R2_ACCOUNT_ID>.r2.cloudflarestorage.com` | Set only for a jurisdiction endpoint (`https://<id>.eu.r2.cloudflarestorage.com`). Must be an R2 host over https (`http://localhost` only in development) |
| `R2_ACCESS_KEY_ID` | yes | yes | `<R2 API token access key ID>` | Token with Object Read & Write on this bucket only |
| `R2_SECRET_ACCESS_KEY` | yes | yes | `<R2 API token secret>` | Never sent to Flutter or the admin console |
| `R2_BUCKET_NAME` | yes | | `legaladvisory-private-prod` | The **private** bucket for legal documents, verification documents and attachments |
| `R2_PUBLIC_BASE_URL` | | | unset | Only for explicitly public assets in a separate public bucket or custom domain. https only. Must not be the private S3 endpoint. Unused today; legal documents never use it |
| `S3_BUCKET`, `S3_ENDPOINT`, `S3_PUBLIC_ENDPOINT`, `S3_USE_PATH_STYLE`, `S3_ACCESS_KEY_ID`, `S3_SECRET_ACCESS_KEY`, `AWS_REGION` | | | not used on Railway | For `STORAGE_DRIVER=s3` (local MinIO, or the self-hosted stack). Static S3 keys are refused outside development |

Presigned URLs last at most 15 minutes (default 5) and are not configurable by environment.

### Antivirus (ClamAV)

| Variable | Required | Sealed | Railway value / default | Notes |
|---|---|---|---|---|
| `ANTIVIRUS_PROVIDER` | yes | | `clamav` | `none` only in development |
| `CLAMAV_ADDRESS` | yes | | `${{legaladvisory-clamav.RAILWAY_PRIVATE_DOMAIN}}:3310` | clamd TCP address |
| `ANTIVIRUS_TIMEOUT` | | | `30s` | |

### Authentication and encryption keys

Generate each 32-byte key with `openssl rand -base64 32`, keep a copy in your password manager, and seal it.

| Variable | Required | Sealed | Railway value / default | Notes |
|---|---|---|---|---|
| `JWT_SIGNING_KEY` | yes | yes | `<base64, exactly 32 bytes>` | Ed25519 seed for access tokens |
| `JWT_KEY_ID`, `JWT_ISSUER`, `JWT_AUDIENCE` | | | `k1`, `legaladvisory-api`, `legaladvisory` | |
| `OTP_HMAC_KEY` | yes | yes | `<base64, at least 32 bytes>` | |
| `MFA_ENCRYPTION_KEY` | yes | yes | `<base64, at least 32 bytes>` | Encrypts staff TOTP secrets |
| `MESSAGE_ENCRYPTION_KEY` | yes | yes | `<base64, exactly 32 bytes>` | Encrypts chat messages |
| `MESSAGE_ENCRYPTION_KEY_ID` | | | `m1` | |
| `MESSAGE_ENCRYPTION_PREVIOUS_KEYS` | | yes | unset | `id:base64,…` keys still able to decrypt during a rotation |
| `ACCESS_TOKEN_TTL`, `REFRESH_TOKEN_TTL`, `SESSION_MAX_LIFETIME`, `OTP_TTL` | | | `15m`, `720h`, `2160h`, `5m` | |
| `OTP_DEV_LOG` | | | `false` | Refused outside development |
| `CHAT_WINDOW` | | | `168h` | |

### Payments (Cashfree)

| Variable | Required | Sealed | Railway value / default | Notes |
|---|---|---|---|---|
| `PAYMENTS_PROVIDER` | yes | | `cashfree` | |
| `CASHFREE_APP_ID` | yes | | `<production App ID>` | |
| `CASHFREE_SECRET_KEY` | yes | yes | `<production secret key>` | Also verifies webhooks |
| `CASHFREE_ENVIRONMENT` | yes | | `production` | `sandbox` everywhere else |
| `CASHFREE_API_VERSION` | | | `2026-01-01` | |
| `CASHFREE_WEBHOOK_SECRET` | | yes | unset | Previous key during a rotation |
| `CASHFREE_NOTIFY_URL` | | | unset | Optional per-order webhook URL (https) |
| `CASHFREE_TIMEOUT` | | | `10s` | |
| `CASHFREE_BASE_URL` | | | unset | Tests only; refused in production |

### Push notifications and video

| Variable | Required | Sealed | Railway value / default | Notes |
|---|---|---|---|---|
| `FCM_SERVICE_ACCOUNT_JSON` | yes | yes | `<service account key, one line of JSON>` | Firebase project service account (Cloud Messaging only) |
| `FCM_BASE_URL` | | | unset | Tests only; refused outside development |
| `LIVEKIT_URL` | yes | | `wss://<project>.livekit.cloud` | Must be `wss://` |
| `LIVEKIT_API_KEY` | yes | | `<LiveKit API key>` | Needed with the secret to issue room tokens |
| `LIVEKIT_API_SECRET` | yes | yes | `<LiveKit API secret>` | Never sent to Flutter; the app gets per-room tokens |
| `CONSULTATION_JOIN_EARLY`, `CONSULTATION_JOIN_GRACE`, `CONSULTATION_AUTO_COMPLETE_AFTER` | | | `10m`, `15m`, `2h` | |

### Secrets as files

Any variable can instead be given as `NAME_FILE=/path`, which the self-hosted Docker stack uses. On Railway, use sealed variables.

## 2. legaladvisory-admin

| Variable | Required | Sealed | Railway value / default | Notes |
|---|---|---|---|---|
| `APP_ENV` | yes | | `production` | Controls `__Host-` Secure cookies and the https checks. The image defaults to `production` |
| `PORT` | yes | | `3000` | Set explicitly for a stable domain target port; the standalone server reads it |
| `HOSTNAME` | | | `0.0.0.0` (set in the image) | Bind address |
| `API_BASE_URL` | yes | | `http://${{legaladvisory-backend.RAILWAY_PRIVATE_DOMAIN}}:${{legaladvisory-backend.PORT}}` | Backend origin without `/v1`. Outside development it must be https or a `*.railway.internal` host |
| `ADMIN_PUBLIC_URL` | yes | | `https://admin.example.com` | The console's public origin. State-changing requests must come from it (CSRF). https origin, no path |
| `API_TIMEOUT_MS` | | | `10000` | Admin server → API timeout (at most 60000) |
| `RAILWAY_DEPLOYMENT_DRAINING_SECONDS` | | | `15` | |

The admin console has **no** `NEXT_PUBLIC_*` variables and no secrets: staff sign in against the API, and tokens stay in httpOnly cookies on the admin server.

## 3. Postgres, Redis and ClamAV

Their variables (`POSTGRES_USER`, `POSTGRES_PASSWORD`, `POSTGRES_DB`, `REDIS_URL`, `RAILWAY_PRIVATE_DOMAIN`, …) are created by Railway's templates. Reference them; do not copy their values into other services. ClamAV needs none.

## 4. Flutter (build time, not Railway)

Passed with `--dart-define` when building the store releases. All are public by nature: the app contains no secrets.

| Define | Production value |
|---|---|
| `APP_ENV` | `production` |
| `API_BASE_URL` | `https://api.example.com` |
| `SUPPORT_EMAIL`, `SUPPORT_PHONE` | Support contact shown in the app |

The app never receives R2, Cashfree, FCM or LiveKit credentials. It receives presigned URLs, a Cashfree `payment_session_id`, LiveKit room tokens and its own push token.

## 5. Never set in production

`OTP_DEV_LOG=true`, `RATE_LIMIT_ENABLED=false`, `LOG_LEVEL=debug`, `STORAGE_DRIVER=none`, `ANTIVIRUS_PROVIDER=none`, `PAYMENTS_PROVIDER=none`, `CASHFREE_BASE_URL`, `FCM_BASE_URL`, `S3_ACCESS_KEY_ID` with `STORAGE_DRIVER=s3`, `CORS_ALLOWED_ORIGINS=*`, and any `http://` or `redis://` URL to a host outside `*.railway.internal`. The backend refuses all of these outside development.
