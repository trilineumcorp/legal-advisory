# Legal Advisory API (Go)

Modular monolith serving the REST API. Design: [docs/ARCHITECTURE.md](../docs/ARCHITECTURE.md).

## Layout

```
api/openapi.yaml    OpenAPI 3.1 contract (embedded; served at /openapi.yaml outside production)
cmd/api/            entry point (loads .env locally, config, graceful shutdown)
cmd/migrate/        schema migrations (embedded SQL): up, down, goto, status, force, create
cmd/dbdoc/          generates docs/DATABASE_SCHEMA.md from the migrated database
internal/
  app/              composition root: connects infrastructure, builds modules, runs HTTP server
  config/           typed env configuration with production safety checks
  module/           Module interface + shared Deps
  server/           router, global middleware, /health, /ready, /openapi.yaml
  auth/ users/ lawyers/ categories/ services/ availability/ bookings/ payments/ refunds/
  reviews/ consultations/ chat/ documents/ notifications/ payouts/ support/ admin/ audit/
                    business modules: each owns its tables and registers its own routes under /api/v1
pkg/
  database/         pgx pool, TxManager (context-carried transactions), SQLSTATE helpers
  cache/            Redis client + namespaced JSON cache
  logger/           slog with automatic redaction of secrets
  middleware/       request ID, client IP, recoverer, access log, security headers, body limit, CORS
  validator/        strict JSON decoding, struct validation, path/query/pagination parsing
  response/         standard success/error envelope, error codes, error-to-response mapping
  ratelimit/        Redis-backed rate limiter (GCRA)
  storage/          private object storage contract (S3 adapter arrives with documents)
  requestid/        request ID context helpers
migrations/         SQL migrations, embedded into the binaries (see docs/DATABASE.md)
tests/              black-box router tests; integration tests behind the `integration` build tag
```

Module boundary rule: a module may import another module's root package only. Never import its sub-packages, and never touch its tables.

## Run locally

```bash
docker compose up -d          # from the repo root: PostgreSQL + Redis
cd backend
cp .env.example .env
go run ./cmd/migrate up       # or: make migrate-up
go run ./cmd/api              # http://localhost:8080/health, /ready, /openapi.yaml
```

Without GNU make, run the commands from the Makefile directly, for example `go run ./cmd/api`.

## Checks

```bash
make fmt-check vet lint test  # what CI runs (plus govulncheck, migrations, integration tests)
make test-integration         # needs docker compose up; creates and drops a throwaway database
```

## API conventions

- **Responses:** every response uses the envelope `{"success": true, "data": ..., "message": ...}` or `{"success": false, "error": {"code", "message", "details"}}`. Write them with `pkg/response`.
- **Handlers:** handlers can return errors through `response.Wrap`. Expected failures are `*response.Error` values. Anything else becomes a generic `INTERNAL_ERROR`, and the cause is logged with the request ID.
- **Documenting routes:** document every new route in `api/openapi.yaml`, or `TestOpenAPIMatchesRouter` fails. Lint the spec with `npx @redocly/cli lint api/openapi.yaml`.
