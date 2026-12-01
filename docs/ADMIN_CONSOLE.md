# Admin console

The admin console is the web app operations staff use to run the platform: verifying lawyers, looking up bookings and payments, answering support tickets, and managing staff accounts. It was built in Phase 23. The code is in [`admin/`](../admin/README.md), a Next.js app (TypeScript, Tailwind CSS) that calls the API under `/api/v1/admin/*`.

The most important rule: **the API decides what each staff member may do.** The console reads the staff member's permissions only to hide links and buttons they could not use anyway. Every console endpoint checks its own permission on the server, and `backend/tests/console_test.go` tests every role against every endpoint.

## 1. Signing in

Staff sign in with a password and then a six-digit code from an authenticator app (TOTP, RFC 6238). The mobile app's `/auth/login` refuses staff accounts with `403 MFA_REQUIRED`.

| Step | Endpoint | What happens |
|---|---|---|
| 1 | `POST /auth/staff/login` | Checks the email and password. Returns a one-time challenge, valid for 5 minutes and 5 attempts, and says whether the staff member must set up an authenticator (`SETUP`) or enter a code (`VERIFY`). |
| 2 | `POST /auth/staff/mfa/setup` | First sign-in only. Returns the secret and an `otpauth://` link to enter in the authenticator app. |
| 3 | `POST /auth/staff/mfa/verify` | Checks the code. Each code works only once (`admin_users.mfa_last_step`). Returns the session tokens and `password_change_required`. |
| 4 | `POST /auth/staff/password` | Needed while the account still has its temporary password. Changes it and signs the staff member out everywhere, so they sign in again. Until then the API answers every staff request except this one and `GET /admin/me` with 403 `PASSWORD_CHANGE_REQUIRED`. |

**Secrets.** MFA secrets are stored encrypted with `MFA_ENCRYPTION_KEY`.
- Outside development the API refuses to start without this key.
- Locally a random key is generated at each start, so enrolments do not survive a restart.

**Session tokens.**
- Tokens live only in httpOnly cookies (`__Host-` prefix outside development); browser JavaScript never sees them.
- Server components and server actions send the token to the API.
- `proxy.ts` refreshes an expired access token using the refresh cookie.

**Rate limiting.**
- Wrong passwords count towards the existing sign-in rate limits.
- Wrong codes are limited by the challenge: after 5, the staff member starts again with the password.

### First super administrator

The first super administrator has to be created from the command line, because nobody can sign in to the console yet:

```bash
cd backend
go run ./cmd/staff create-super-admin -email ops@example.com -name "Ops Lead"
```

- The command prints a temporary password once.
- It refuses to run while an active super administrator exists.
- Every later staff account is created in the console, on the **Admin users** page.

## 2. Pages

All lists keep their page, search, filters and sort in the URL, so any view can be linked or bookmarked. Every page also has a loading state, an empty state and an error state with a retry link. Every change asks for confirmation in a dialog, and the API writes it to the audit log, with the reason where one is required.

| Page | Permission | What it does |
|---|---|---|
| Dashboard | `dashboard.read` | Eight cards: total users, total lawyers, pending verification, today's bookings, completed bookings, revenue (last 30 days and all time), refunds (last 30 days), open support tickets. Cards link to their pages only if the staff member may open them. |
| Users | `user.read`, `user.manage` | Clients and lawyers (staff are listed separately). Suspending an account signs it out everywhere; suspend and reinstate both need a reason of at least 10 characters. |
| Lawyers | `lawyer.read` | Profiles with verification attempts, rating and completed bookings. |
| Verification | `lawyer.verify`, `lawyer.manage` | The verification queue and a review page per attempt: application, personal, professional and enrolment information, practice areas, documents, status, submission history and status history. Approve (checklist), request more information, reject, suspend and reinstate. Each document link is a short-lived presigned URL issued for a stated reason. See [LAWYER_VERIFICATION.md](LAWYER_VERIFICATION.md). |
| Categories, Services | `catalog.manage` | Create, edit, activate and deactivate. Service prices are entered in rupees and stored in paise. |
| Bookings | `booking.read` | Filters by status, start date (India time), client and lawyer. The detail page shows the full status history. |
| Payments, Refunds | `payment.read`, `refund.read` | Cashfree orders and payments (with the provider shown; older payments may be Razorpay history), and refunds with their reason. No card data or Cashfree secret exists to show. |
| Reviews | `review.moderate` | From Phase 20. |
| Documents | `document.read_private` | Type, size, where the document was shared and the virus-scan status only. File names are not shown, because they can describe a legal matter, and files cannot be opened here. |
| Notifications | `notification.manage` | Push delivery log and counts for the last 24 hours. Device tokens are never shown. Warns when FCM is not configured. |
| Support, Disputes | `support.read`, `support.manage`, `booking.manage` to decide disputes | The support queue (assignee, status, priority, category and dispute filters, response deadlines) and the disputes list. The ticket page has the conversation with files, internal notes, assignment, priority, status, the dispute with its booking and decision form, and the full timeline. See [SUPPORT.md](SUPPORT.md). |
| Analytics | `report.read` | Users, lawyers, bookings, money, consultations and rating for a period, with charts over time, popular categories, lawyer activity and cancellation rate. See [ANALYTICS.md](ANALYTICS.md). |
| Reports | `report.read` | Totals for a period of up to 366 days (default: last 30): new accounts, bookings by status, gross booking value, revenue, refunds and payouts, all from the ledger. Exports to CSV (totals only, no personal data). |
| Settings | `settings.read`, `settings.update`, `settings.financial.update` | Platform settings. Only the commission, client fee and tax rates (basis points, with limits) can be changed. Financial settings need the financial permission. Each save carries the setting's version, so two people editing at once cannot overwrite each other. |
| Audit logs | `audit_log.read` | Search by action prefix (for example `payout.`), resource, actor, outcome and dates (default: last 30 days; at most a year). IP addresses are not shown. |
| Admin users | `admin_user.manage` | Create staff accounts (the temporary password is shown once, to the creator only), change roles, deactivate, reactivate and reset the authenticator. The API refuses changes to the staff member's own account and to the last active super administrator. |

The Payouts and Roles pages are still placeholders. The payouts API from Phase 22 is complete; its page comes in Phase 27.

## 3. API

Every list endpoint takes `page`, `page_size` (at most 100), `q` and `sort`, and answers `{items, page, page_size, total, sort}`. Sort keys come from a fixed list per endpoint (`pkg/listing`), so a request cannot inject SQL through the sort or filters. The OpenAPI tag **Admin console** in `backend/api/openapi.yaml` documents every endpoint.

| Area | Endpoints |
|---|---|
| Overview | `GET /admin/dashboard`, `GET /admin/reports/summary` |
| People | `GET /admin/users`, `GET /admin/users/{id}`, `POST /admin/users/{id}/suspend`, `POST /admin/users/{id}/reinstate`, `GET /admin/lawyers`, `GET /admin/lawyers/{id}` |
| Money | `GET /admin/bookings`, `GET /admin/bookings/{id}`, `GET /admin/payments`, `GET /admin/refunds` |
| Content | `GET /admin/documents`, `GET /admin/notifications/deliveries` |
| Support | `/admin/support/tickets` (list, detail, status, messages, assign, priority, attachments), `/admin/support/agents`, `/admin/disputes` (list, review, resolve); see [SUPPORT.md](SUPPORT.md) |
| Platform | `GET /admin/settings`, `PUT /admin/settings/{key}`, `GET /admin/audit-logs` |
| Staff | `GET/POST /admin/staff`, `GET /admin/staff/roles`, `PUT /admin/staff/{id}/roles`, `POST /admin/staff/{id}/deactivate`, `POST /admin/staff/{id}/reactivate`, `POST /admin/staff/{id}/reset-mfa` |

Migration `000026_admin_console` adds the TOTP replay guard, the temporary-password flag and `created_at` indexes for the lists.

## 4. Not done yet

- **Recovery codes.** A staff member who loses their authenticator needs an administrator to reset it.
- **QR code.** Enrolment shows the secret and the `otpauth://` link but no QR code.
- **Step-up re-authentication** before sensitive actions.
- **Support** is described in [SUPPORT.md](SUPPORT.md) (Phase 26): tickets from the apps, assignment, files and disputes.
- **Browser testing.** The pages are type-checked, linted, unit-tested and built, and the API behind them has integration tests, but the console has not been clicked through in a browser.
