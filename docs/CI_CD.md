# CI/CD

How code goes from a pull request to Railway. Status: **workflows written and verified locally; no environment is connected yet, and nothing deploys until the setup in §3 is done and enabled.** Platform: [RAILWAY_ARCHITECTURE.md](RAILWAY_ARCHITECTURE.md). Images: [DOCKER_DEPLOYMENT.md](DOCKER_DEPLOYMENT.md).

| Workflow | File | Runs on |
|---|---|---|
| CI | `.github/workflows/ci.yml` | Every pull request, every push to any branch, manual |
| Railway deploy | `.github/workflows/railway-deploy.yml` | After CI succeeds on `main` (to staging); manually (any environment) |

## 1. Flow

```
feature branch ──PR──► develop ──PR──► main
       │                  │              │
      CI                 CI             CI ──success──► Railway deploy (automatic)
                          │                              plan → preflight → promote → verify
                          ▼                              moves branch `staging` → Railway deploys staging
              Railway auto-deploys `develop`
              to the development environment          Railway deploy (manual, approved)
              ("Wait for CI": only after CI passes)   moves branch `production` → Railway deploys production
```

| Railway environment | Deploys branch | Who moves the branch | Gate |
|---|---|---|---|
| development | `develop` | Merged pull requests | Railway **Wait for CI**: the deployment waits until every GitHub Actions run on the commit has finished, and is skipped if one failed |
| staging | `staging` | `railway-deploy.yml`, automatically after CI passes on `main` | CI passed on that exact commit; preflight; `DEPLOY_ENABLED=true` on the GitHub environment |
| production | `production` | `railway-deploy.yml`, **manual run only** | Same as staging, plus the GitHub environment's **required reviewers** |

Railway builds and deploys every environment from GitHub itself (backend from `/backend`, admin from `/admin`, each with its Dockerfile). GitHub Actions never uploads code to Railway. The deploy workflow only decides which commit a branch points to, after CI has passed, and then verifies the result. Staging and production branches move only forward (fast-forward); the workflow refuses to rewrite them.

Why not "Wait for CI" on staging and production: Railway waits for *every* workflow run on the commit, including the deploy workflow that is itself waiting for Railway. Those branches only ever receive commits on which CI already passed, so the check is done before the branch moves.

PostgreSQL (PostGIS), Redis and ClamAV are Railway services in each environment (RAILWAY_SETUP.md). The Flutter app is not deployed to Railway (§8).

## 2. CI (`ci.yml`)

| Job | Runs when | Checks |
|---|---|---|
| Detect changes | always | Which parts changed. Pushes to `develop` and `main` and manual runs check everything |
| Backend (Go) | `backend/**` changed | `gofmt`; `go mod tidy` clean; `go vet` (all build tags); **golangci-lint v2.14.0** (static analysis, including gosec); **govulncheck v1.9.0**; build of `api`, `migrate` and `staff`; unit tests with `-race`; OpenAPI lint; migrations up / down all / up; schema reference up to date; integration tests with `-race` against PostGIS, Redis and MinIO |
| Admin (Next.js) | `admin/**` changed | `npm ci`; Prettier; **ESLint**; `tsc`; Vitest; `next build`; `npm audit --omit=dev --audit-level=high` |
| Flutter | `frontend/**` changed | Generated code up to date; `dart format`; `flutter analyze`; `flutter test`; integration flows (headless) |
| Docker images | backend, admin, `deploy/` or compose changed | Build both production images; **Trivy** image scan (HIGH/CRITICAL with a fix fails); admin image serves on `PORT`; self-hosted stack smoke test |
| Security scans | always | **Secret scanning**: gitleaks over the full git history. **Dependency scanning**: OSV-Scanner over `backend/go.mod`, `admin/package-lock.json` and `frontend/pubspec.lock`. **Static analysis** of Dockerfiles and config: Trivy misconfiguration |
| CodeQL | repository variable `CODEQL_ENABLED=true` | GitHub code scanning (Go, JavaScript/TypeScript, `security-extended`). Free on public repositories; private ones need GitHub Code Security |
| **CI passed** | always | One check that fails if any job failed or was cancelled. Skipped jobs count as passed. Make this the required status check |

Practices:

- Third-party actions are pinned to full commit SHAs, and scanner images and tools to versions; Dependabot proposes updates.
- The workflow token is read-only.
- Test credentials are throwaway CI values for the service containers.
- No Railway credential is used in CI.

Test fixtures that look like secrets carry an inline `gitleaks:allow` comment, so real secrets in tests are still caught.

## 3. One-time setup (manual)

Nothing below exists yet; do it in this order. No value is given here, and none may be committed.

### 3.1 Railway

1. In the Railway project, create three **environments**: `development`, `staging` and `production`. Each gets its own `Postgres` (PostGIS template), `Redis`, `legaladvisory-clamav`, `legaladvisory-backend` and `legaladvisory-admin`, set up as in RAILWAY_SETUP.md §2–§7.
   - `APP_ENV` is `staging` in development and staging, and `production` in production. Every deployed environment runs the production safety rules; `APP_ENV=development` is only for local machines.
   - Use the Cashfree sandbox outside production.
   - Do not reuse secrets between environments.
2. In each environment, set the source of both app services:
   - repository connected;
   - root directory `/backend` or `/admin`;
   - **branch** `develop`, `staging` or `production` respectively;
   - automatic deploys **on**.
   - Turn **Wait for CI** on in **development only**.
3. Create the branches `staging` and `production` from the current `main` before connecting them.
4. Create one **project token per environment** (project settings → Tokens) for `staging` and `production`. A project token is scoped to one environment. Do not use an account or workspace token.
5. Project → Settings → **Webhooks**: add a webhook to your team channel (Slack and Discord are supported directly). It fires on every deployment status change in every environment, including failed builds and crashes that GitHub cannot see.

### 3.2 GitHub

1. **Environments** (Settings → Environments): `development`, `staging` and `production`.

   | | Secrets | Variables |
   |---|---|---|
   | development | none | `BACKEND_URL`, `ADMIN_URL` (https origins) |
   | staging | `RAILWAY_TOKEN` (the staging project token) | `BACKEND_URL`, `ADMIN_URL`, `DEPLOY_ENABLED=false` |
   | production | `RAILWAY_TOKEN` (the production project token) | `BACKEND_URL`, `ADMIN_URL`, `DEPLOY_ENABLED=false` |

   For `production`, also set **required reviewers** and **deployment branches: `main` only**.
2. **Repository** (Settings → Secrets and variables → Actions):
   - secret `DEPLOY_ALERT_WEBHOOK_URL` (optional): a Slack-compatible incoming webhook for failed deployments;
   - variable `CODEQL_ENABLED=true` (optional): turns on CodeQL code scanning (§2).
3. **Rules** (Settings → Rules):
   - `main` and `develop`: changes through pull requests only; require the **CI passed** check; block force pushes.
   - `staging` and `production`: block force pushes and deletions, and restrict updates to the deploy workflow (bypass for GitHub Actions only).
4. Settings → Actions → General → **Workflow permissions**: read-only by default. Each workflow asks for more only where needed: the promote job gets `contents: write`, and the failure job gets `issues: write`.

### 3.3 Verify, then enable deployments

1. Actions → **Railway deploy** → Run workflow → environment `staging`.
   - **Preflight** checks that the token is accepted, that both URLs are https, and that each Railway service has its required settings with the right `APP_ENV`. Variable names are read, never values, and sealed variables cannot be listed.
   - It fails only on `DEPLOY_ENABLED` once everything else is correct.
   - Fix whatever it reports.
2. Set `DEPLOY_ENABLED=true` on `staging`. From then on, every successful CI run on `main` deploys to staging.
3. Repeat for `production` when staging has run as expected. Production still deploys only when someone runs the workflow and a reviewer approves it.

## 4. Railway deploy (`railway-deploy.yml`)

| Job | What it does |
|---|---|
| Plan | Chooses the environment and commit. Automatic runs: staging, the commit CI just passed on `main`. Manual runs: the chosen environment, and the given commit or the head of `main` (`develop` for development). Refuses commits that are not on `main` and commits on which **CI has not passed** |
| Preflight | Runs in the GitHub environment (production waits here for approval). Runs `.github/scripts/preflight.sh`: `DEPLOY_ENABLED=true`, `RAILWAY_TOKEN` present and accepted by Railway (Railway CLI 5.71.0), https URLs, required Railway variables present, `APP_ENV` correct. Nothing has changed yet if it fails |
| Promote | Fast-forwards the environment branch (`staging` or `production`) to the commit; Railway then builds and deploys it. If the branch is already there, it only verifies. It refuses to move a branch backwards (§6) |
| Verify | `.github/scripts/verify-deployment.sh` (§5) waits up to 20 minutes for the new release, then checks it |
| Notify failure | If any job failed: opens or updates a GitHub issue labelled `deploy-failure`, with the commit, job results, run link and rollback pointer, and posts to `DEPLOY_ALERT_WEBHOOK_URL` if set |

Deployments to one environment never run concurrently and are never cancelled half-way.

A manual run with **verify_only** checks a running environment without changing anything. This is how development is verified, because Railway deploys it directly.

## 5. Deployment verification

`verify-deployment.sh` checks from the outside, exactly as users reach the services. It prints status codes and check names, never response bodies.

| Check | How | Fails when |
|---|---|---|
| Backend health and **release** | `GET $BACKEND_URL/health` until `data.release` is the deployed commit. Railway sets `RAILWAY_GIT_COMMIT_SHA` on GitHub deployments; the backend reports it | Not the expected commit within 20 minutes (build, pre-deploy migration or health check failed on Railway) |
| **Database connectivity** | `GET $BACKEND_URL/ready` → `postgres` check `ok` | The backend cannot query PostgreSQL |
| **Redis connectivity** | the same response → `redis` check `ok` | Redis unreachable |
| **Admin availability** | `GET $ADMIN_URL/api/health` with the expected release, then `GET $ADMIN_URL/login` → 200 | The admin console is not serving the new version |

Railway's own deployment health checks (`/ready` for the backend, `/api/health` for the admin) already stop a broken release from receiving traffic. The previous deployment keeps serving, and this verification then fails and alerts.

Run it by hand against any environment, or against the local stack:

```bash
BACKEND_URL=https://api.example.com ADMIN_URL=https://admin.example.com \
EXPECTED_RELEASE=<commit sha> .github/scripts/verify-deployment.sh
```

## 6. Failures and rollback

**Alerts:**

- the deploy workflow opens or updates a `deploy-failure` issue and posts to the webhook;
- Railway's project webhook reports failed builds, failed pre-deploy migrations and crashes in every environment;
- for development, Railway skips a deployment whose CI failed, and the CI failure is visible on the pull request and commit.

**Roll back** with Railway's deployment rollback. It is the fastest and restores exactly what ran before:

1. Railway → project → environment → service (`legaladvisory-backend` and/or `legaladvisory-admin`) → **Deployments**.
2. On the last good deployment, click **⋮** → **Rollback** → confirm. Railway restores that deployment's **image and variables** and switches traffic once it is healthy.
3. Roll back the backend and the admin together if both changed.
4. Run **Railway deploy** with `verify_only` for that environment. `EXPECTED_RELEASE` defaults to the branch head, so the release check will report the older commit; read the result accordingly, or pass the rolled-back commit as `sha`.

Limits and follow-up:

- **Retention:** rollback is possible only for deployments whose image Railway still keeps: 72 hours on Hobby, 120 hours on Pro, 360 hours on Enterprise (24 hours on trial). For older deployments, use **Redeploy** on that deployment. It rebuilds from the original source with the original variables.
- **Database:** migrations are not rolled back. They are written to be compatible with the previous release (expand first, contract later; RAILWAY_ARCHITECTURE §6), so the older code runs on the newer schema. A schema rollback is a manual `migrate down` with `MIGRATE_CONFIRM_DOWN=yes`. Data is restored from Railway's Postgres volume backups only as a last resort.
- **The branch still points at the bad commit.** Railway serves the rolled-back deployment until the next deploy. Fix forward: merge the fix to `main`, and CI plus the deploy workflow promote it as usual. Pointing `staging` or `production` at an older commit (a rebuild from source instead of a rollback) is deliberately not automated: a maintainer does it with `git push --force-with-lease` after lifting the branch rule, and the incident issue should record it.
- **A failed promotion changes nothing:** a failed preflight stops before the branch moves. A failed build or pre-deploy migration on Railway leaves the previous deployment serving.

## 7. Secrets

| Secret | Where | Used by |
|---|---|---|
| `RAILWAY_TOKEN` (staging, production) | GitHub **environment** secrets only | Preflight (CLI checks). Promotion itself needs no Railway credential |
| `DEPLOY_ALERT_WEBHOOK_URL` | GitHub repository secret (optional) | Failure notifications |
| Application secrets (database, R2, Cashfree, …) | Railway **sealed** variables per environment | The running services only; never in GitHub |

No credential is hardcoded in a workflow or script. Railway project tokens are scoped to one environment, so the staging token cannot touch production. The preflight refuses an account-level `RAILWAY_API_TOKEN`.

## 8. Flutter releases (not Railway)

The mobile app ships through Google Play and the App Store, built separately from the Railway deployments. CI checks every change (§2). Release builds point at the production API:

```bash
cd frontend
flutter build appbundle --release --dart-define=APP_ENV=production --dart-define=API_BASE_URL=https://api.example.com
flutter build ipa --release --dart-define=APP_ENV=production --dart-define=API_BASE_URL=https://api.example.com
```

- Signing material stays out of the repository and out of these workflows: the Android upload keystore with its passwords, and the iOS distribution certificate with its provisioning profiles.
- Upload to Play Console (internal testing first) and to App Store Connect (TestFlight first).
- Release after the backend version the app needs is live in production.
- Store submissions need open decisions settled first (README D-14, D-16).
- A signed `mobile-release` workflow can be added once the signing secrets and store accounts exist.

## 9. Running the workflows locally

Every check in both workflows can run on a developer machine. Docker provides the scanners, so the versions are exactly CI's.

```bash
# CI: backend
cd backend && gofmt -l . && go mod tidy -diff && go vet ./... && go vet -tags integration,perf ./...
go run github.com/golangci/golangci-lint/v2/cmd/golangci-lint@v2.14.0 run --build-tags integration,perf ./...
go run golang.org/x/vuln/cmd/govulncheck@v1.9.0 ./...
docker compose up -d && make test-integration
# CI: admin and Flutter
cd admin && npm run check && npm audit --omit=dev --audit-level=high
cd frontend && flutter analyze && flutter test && flutter test integration_test -d flutter-tester
# CI: security (repository root)
docker run --rm -v "$PWD:/repo" zricethezav/gitleaks:v8.30.0 dir /repo --redact          # `git` mode in CI
docker run --rm -v "$PWD:/repo" -w /repo ghcr.io/google/osv-scanner:v2.2.4 scan source \
  -L backend/go.mod -L admin/package-lock.json -L frontend/pubspec.lock
docker run --rm -v "$PWD:/repo" -w /repo aquasec/trivy:0.76.2 config --severity HIGH,CRITICAL --exit-code 1 \
  --skip-dirs frontend --skip-dirs admin/node_modules .
# Workflow files
docker run --rm -v "$PWD:/repo" -w /repo rhysd/actionlint:1.7.8
# Deploy: preflight and verification against the local stack
APP_RELEASE=$(git rev-parse HEAD) docker compose --profile app up -d --build --wait
TARGET_ENV=staging DEPLOY_ENABLED=true RAILWAY_TOKEN=x SKIP_RAILWAY=1 \
  BACKEND_URL=https://api.example.com ADMIN_URL=https://admin.example.com .github/scripts/preflight.sh
BACKEND_URL=http://localhost:58080 ADMIN_URL=http://localhost:53000 EXPECTED_RELEASE=$(git rev-parse HEAD) \
  .github/scripts/verify-deployment.sh
```

What cannot run locally: the GitHub-only parts (environments, approvals, the issue and webhook notification, CodeQL upload) and the real Railway calls, which need a project token.

Pinned scanner images (digests at the time of writing):

| Tool | Image | Digest |
|---|---|---|
| gitleaks | `zricethezav/gitleaks:v8.30.0` | `sha256:691af3c7c5a48b16f187ce3446d5f194838f91238f27270ed36eef6359a574d9` |
| OSV-Scanner | `ghcr.io/google/osv-scanner:v2.2.4` | `sha256:f7ba4be68bac8086b1f88fd598fdca1ca67239c79ad2c2b5c78e03a82e5187c4` |
| Trivy | `aquasec/trivy:0.76.2` | `sha256:8f6bb947dbc528902e11f2f5be52f7b519f6a39d5d148f41166f2040499768fb` |
| actionlint | `rhysd/actionlint:1.7.8` | `sha256:96d4a8c87dbbfb3bdd324f8fdc285fc3df5261e2decc619a4dd7e8ee52bbfd46` |
