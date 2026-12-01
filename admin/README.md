# Legal Advisory Admin Console (Next.js)

Internal console for ADMIN, SUPER_ADMIN and SUPPORT staff. Design: [docs/ARCHITECTURE.md §6](../docs/ARCHITECTURE.md).

## Architecture

```
src/
  proxy.ts                    per-request CSP nonce + optimistic login redirect (Next 16 "proxy" = middleware)
  app/
    (auth)/login/             staff sign-in: password, then TOTP (enrolment on first sign-in)
    (auth)/change-password/   replaces a temporary password
    (console)/layout.tsx      authenticated shell: sidebar filtered by permissions, top bar
    (console)/<section>/      one route per section; each page enforces its own permission,
                              server actions in actions.ts call the API with the session cookie
    (console)/reports/export/ CSV download of the period summary
    api/bff/[...path]/        backend-for-frontend proxy → API /api/v1/admin/*
    api/auth/logout/          clears session cookies
    api/health/               load balancer probe
    forbidden/ not-found error
  lib/
    env.ts                    server-only env validation (zod); no NEXT_PUBLIC_ variables
    navigation.ts             sections, routes and required permissions (single source of truth)
    auth/                     permissions, cookie names, session lookup (GET /api/v1/admin/me), DAL guards
    api/                      server-side backend client, BFF path mapping
    security/                 CSP builder, safe redirects, same-origin checks
    console/                  list state in the URL, formatting, response schemas (zod), action helpers
  components/                 layout and UI primitives; console/ has the table, toolbar, pagination, dialogs
```

### Server-side authorization

- Tokens live only in httpOnly, Secure, SameSite=Strict cookies, using the `__Host-` prefix outside development. Browser JavaScript never sees them.
- `getSession()` asks the API who the token belongs to. Nothing in the cookie is trusted.
- Every page calls `requirePermission(...)`. A check in the layout alone is not enough, because layouts do not re-run on client navigation.
- The BFF only reaches `/api/v1/admin/*`. It rejects cross-origin writes and malformed paths.
- The backend enforces every permission again.

Pages and actions call `requirePermission(...)` only to send people to the right place; the API refuses anything the staff member may not do, whatever the console shows. There is no development bypass. Sign-in, pages and endpoints are described in [docs/ADMIN_CONSOLE.md](../docs/ADMIN_CONSOLE.md); create the first super administrator with `go run ./cmd/staff create-super-admin` in `backend/`.

Cache Components is disabled on purpose. Every page renders per request so the CSP nonce can be applied.

## Develop

```bash
cp .env.example .env.local
npm install
npm run dev            # http://localhost:3000
npm run check          # format:check, lint, typecheck, test, build
```
