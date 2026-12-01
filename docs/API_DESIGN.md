# Legal Advisory — API Design

Status: **v1 (Phase 1 design; response format and core infrastructure implemented in Phase 4)**
Last updated: 2026-10-08

The machine-readable contract is [`backend/api/openapi.yaml`](../backend/api/openapi.yaml) (OpenAPI 3.1). Endpoints are added to it as they are implemented, and a backend test fails if a served route is undocumented. This document defines conventions and the planned endpoint catalogue per module.

---

## 1. Conventions

| Topic | Rule |
|---|---|
| Base URL | `https://api.<domain>/api/v1` |
| Format | JSON (`application/json; charset=utf-8`), `snake_case` fields |
| Auth | `Authorization: Bearer <access_jwt>` (mobile). Admin calls arrive via the Next.js BFF, which sets the same header server-side. |
| IDs | UUID strings. Never sequential integers in URLs. |
| Time | RFC 3339 UTC (`2026-10-08T09:30:00Z`); clients render in local timezone. |
| Money | `{ "amount": 150000, "currency": "INR" }` — amount in paise. Display strings are formatted client-side. |
| Pagination | Cursor-based: `?limit=20&cursor=<opaque>` (limit 1–100, default 20) returns `data: { "items": [...], "next_cursor": "..." \| null }`. Admin lists may also use `page`/`page_size` with a total count. |
| Filtering/sorting | Explicit query params; sort fields allowlisted (`sort=rating_desc`). |
| Idempotency | `Idempotency-Key` header (UUID) **required** on: create booking, create payment order, cancel booking, create refund, send message, create payout batch. Stored 24 h in Redis + DB unique keys; replay returns the original response. |
| Concurrency | `ETag`/`If-Match` (row `version`) on PATCH of profiles, services, settings → `412` on conflict. |
| Responses | Every JSON response uses the standard envelope (below). |
| Versioning | URI major version (`/api/v1`). Additive changes only within a version. Mobile sends `X-App-Version`; server may return `426 APP_UPDATE_REQUIRED`. |
| Rate limiting | `/api/v1` responses carry `RateLimit-Limit`, `RateLimit-Remaining` and `RateLimit-Reset`. Over the limit: `429 RATE_LIMITED` with `Retry-After`. |
| Request IDs | `X-Request-Id` is echoed when well-formed, otherwise generated, and returned on every response. Every server log line for the request carries it. |

### Response envelope

Success:
```json
{ "success": true, "data": { "id": "0192..." }, "message": "Booking created." }
```
`data` is always present. It is `{}` when there is nothing to return. `message` is optional.

Error:
```json
{
  "success": false,
  "error": {
    "code": "VALIDATION_FAILED",
    "message": "One or more fields are invalid.",
    "details": {
      "fields": [ { "field": "phone", "code": "e164", "message": "must be a phone number in international format, e.g. +919876543210" } ]
    }
  }
}
```
- `code` is stable and machine-readable. Clients branch on it, never on `message`.
- `message` is safe to show to users.
- `details` is always an object, possibly empty. Known keys are `fields` for validation, `retry_after_seconds` for rate limits, and `checks` for readiness.

**Internal errors are never exposed.** Any unexpected failure, panic, database error or upstream error returns `500 INTERNAL_ERROR` with a generic message. The cause is logged server-side only, tagged with the request ID.

| Code | HTTP | Meaning |
|---|---|---|
| `BAD_REQUEST`, `MALFORMED_JSON` | 400 | Malformed request or JSON body |
| `UNSUPPORTED_MEDIA_TYPE` | 415 | Body is not `application/json` |
| `PAYLOAD_TOO_LARGE` | 413 | Body over 1 MiB |
| `UNAUTHENTICATED`, `TOKEN_EXPIRED` | 401 | Missing, invalid or expired token. `TOKEN_EXPIRED` arrives with the authentication phase. |
| `FORBIDDEN` | 403 | Not allowed |
| `NOT_FOUND` | 404 | Unknown resource. Also used instead of 403 for resources the caller may not know exist, and for malformed IDs, to prevent ID enumeration. |
| `METHOD_NOT_ALLOWED` | 405 | Wrong HTTP method |
| `CONFLICT` and domain codes such as `BOOKING_SLOT_UNAVAILABLE` | 409 | Conflicts with current state |
| `VALIDATION_FAILED` | 422 | Invalid fields, listed in `details.fields` |
| `RATE_LIMITED` | 429 | Too many requests; see `Retry-After` |
| `INTERNAL_ERROR` | 500 | Unexpected failure |
| `SERVICE_UNAVAILABLE`, `REQUEST_TIMEOUT` | 503 | Dependency unavailable, or the request exceeded its deadline (15 s by default) |

The full list is `ErrorCode` in the OpenAPI document. A test fails if code defines an undocumented one.

### Authorization notation
Below, **Auth** column: `public`, `any` (any authenticated user), `client`, `lawyer`, `lawyer:approved`, `participant` (booking/conversation party), `perm:<code>` (staff permission).

---

## 2. Endpoint catalogue

### 2.1 Auth & identity (`auth`): implemented in Phase 5

All paths are under `/api/v1`. The OpenAPI document has the full request and response schemas.

| Method | Path | Auth | Description |
|---|---|---|---|
| POST | `/auth/otp/send` | public | `{phone, purpose: REGISTER\|LOGIN}`. Sends a 6-digit code: always for REGISTER, and for LOGIN only when an active account exists. The response is identical either way. |
| POST | `/auth/otp/verify` | public | `{phone, purpose: REGISTER\|LOGIN\|PASSWORD_RESET, code}` returns a single-use `verification_token`, valid 10 minutes. A code allows 5 attempts. |
| POST | `/auth/register/client` | public | `{verification_token, full_name, email?, password, terms_version, device_id?}` returns 201 with tokens and the user. The role is fixed by the endpoint. |
| POST | `/auth/register/lawyer` | public | Same, with `email` required. It also creates a `DRAFT` lawyer profile. |
| POST | `/auth/login` | public | `{identifier (phone or email), password, device_id?}` returns tokens and the user. |
| POST | `/auth/login/otp` | public | `{verification_token (LOGIN), device_id?}` returns tokens and the user. |
| POST | `/auth/refresh` | public | `{refresh_token}` returns a rotated token pair. Reusing an old refresh token revokes the session. |
| POST | `/auth/logout` | any | Ends the current session. |
| POST | `/auth/logout-all` | any | Ends every session of the user. |
| POST | `/auth/password/forgot` | public | `{phone}` sends a PASSWORD_RESET code if an active account exists. The response is the same either way. |
| POST | `/auth/password/reset` | public | `{verification_token (PASSWORD_RESET), new_password}` sets the password and signs out all sessions. |
| GET | `/me/sessions` | any | Active sessions, with the current one flagged. |
| DELETE | `/me/sessions/{sessionID}` | owner | Ends one session. Another user's session returns 404. |
| GET | `/admin/me` | staff | Staff identity and effective permissions for the admin console. Other roles get 403. |

Auth error codes: `INVALID_CREDENTIALS`, `TOKEN_EXPIRED`, `SESSION_REVOKED`, `INVALID_REFRESH_TOKEN`, `ACCOUNT_SUSPENDED`, `MFA_REQUIRED`, `TOO_MANY_ATTEMPTS`, `ACCOUNT_EXISTS`, `EMAIL_ALREADY_REGISTERED`, `ACCOUNT_NOT_FOUND`, `INVALID_OTP`, `INVALID_VERIFICATION_TOKEN`, `WEAK_PASSWORD`.

Staff sign-in (Phase 23; details in [ADMIN_CONSOLE.md](ADMIN_CONSOLE.md)): `POST /auth/staff/login` (password, returns a challenge), `POST /auth/staff/mfa/setup` (first sign-in: secret and `otpauth://` link), `POST /auth/staff/mfa/verify` (code, returns tokens and `password_change_required`), `POST /auth/staff/password` (replaces a temporary password). The mobile `/auth/login` still answers staff with `403 MFA_REQUIRED`. The admin console endpoints (`/admin/dashboard`, `/admin/users`, `/admin/bookings`, `/admin/staff` and the rest) are listed in ADMIN_CONSOLE.md §3 and the OpenAPI tag "Admin console".

Not yet built:
- **Staff step-up and recovery codes.**
- **Email verification and changing the password while signed in:** both arrive with profile settings.

### 2.2 Profile & settings (`users`): implemented in Phase 6

These endpoints take **no user ID**. They always act on the authenticated caller, so a user cannot address another user's data. Unknown body fields such as `id`, `user_id`, `email` or `role` are rejected.

| Method | Path | Auth | Description |
|---|---|---|---|
| GET | `/me` | any | The caller's profile. Returns an explicit allowlist of fields and an `ETag`. |
| PUT | `/me` | any | Full replacement of `full_name`, `locale` and `timezone`, plus `profile` for clients: address, preferred languages, date of birth and gender. Optional `If-Match` returns 412 on a stale ETag. Phone and email are not editable here. |
| PUT | `/me/notification-preferences` | any | `{push, email, sms, marketing}`. Marketing consent is time-stamped and cleared on withdrawal. |
| POST | `/me/avatar/upload-url` | client | `{content_type: jpeg\|png\|webp, size_bytes ≤ 5 MB}` returns `upload_id` plus a presigned PUT, valid 10 minutes. The signature pins the type and exact size. |
| POST | `/me/avatar/complete` | client | `{upload_id}`. The image is decoded, its type checked, resized to at most 512 px and re-encoded as JPEG, which strips EXIF and GPS data. The upload ID is scoped to the caller and single-use. |
| DELETE | `/me/avatar` | client | Removes the photo and its stored object. |
| POST | `/me/deletion-request` | client, lawyer | `{current_password, reason?}`. Refused while bookings are open or a lawyer's earnings are unsettled. Starts a 30-day grace period and signs out every session. |
| DELETE | `/me/deletion-request` | client, lawyer | Cancels a pending request; sign in again first. |

Profile photos are stored in the private bucket and served only through 15-minute presigned URLs. Lawyers' public photos will be part of their professional profile (lawyers module).

Users error codes: `PRECONDITION_FAILED`, `INVALID_IMAGE`, `UPLOAD_NOT_FOUND`, `DELETION_ALREADY_REQUESTED`, `NO_DELETION_REQUEST`, `ACCOUNT_HAS_OPEN_BOOKINGS`, `ACCOUNT_HAS_UNSETTLED_BALANCE`, plus `INCORRECT_PASSWORD` from re-authentication.

### 2.3 Catalogue (`categories`, `services`): implemented in Phase 8

Categories and services are configured by admins and always loaded from the API. The mobile app does not hardcode them.

| Method | Path | Auth | Description |
|---|---|---|---|
| GET | `/categories` | public | Tree of active categories (two levels). Cached 5 minutes. |
| GET | `/services?category_id=` or `?category=slug` | public | Active services of active categories, with allowed consultation types, durations and fee range in paise. A top-level category includes its subcategories' services. |
| GET | `/services/{id}` | public | One active service; otherwise 404. |
| GET | `/languages` | public | Planned. |

A category is active for clients and lawyers only when it and its parent are active. Deactivating a category hides its services from the catalogue and stops lawyers adding them. Existing lawyer services and practice areas are kept.

**Pricing is calculated on the server** (`pkg/pricing`). A lawyer sets only the consultation fee, within the service's range. From that fee and the pricing policy in `platform_settings`, the server derives:

```
platform_fee = round(fee × client_fee_rate)        convenience fee, 0 by default
tax          = round(platform_fee × tax_rate)      GST on the convenience fee
total        = fee + platform_fee + tax            what the client pays
commission   = round(fee × commission_rate)        platform share, 15 % by default
earnings     = fee − commission                    what the lawyer receives
```

Rounding is half-up to whole paise. Clients see `consultation_fee`, `platform_fee`, `tax` and `total`. Only the lawyer sees the commission and earnings. Request bodies cannot carry price components, and an invalid policy fails closed with a 500 rather than showing a wrong price. Policy values are placeholders until decision D-03.


### 2.4 Lawyer discovery (`lawyers`): implemented in Phase 9

| Method | Path | Auth | Description |
|---|---|---|---|
| GET | `/lawyers` | public | Search approved lawyers. Filters, sorts and pagination below. |
| GET | `/lawyers/{id_or_slug}` | public | Public profile with active services, client prices and the review summary. |
| GET | `/lawyers/{id_or_slug}/services` | public | Active services, cheapest first, each with the server-calculated client price. |
| GET | `/lawyers/{id_or_slug}/reviews` | public | Visible reviews, newest first, cursor-paginated, with average, count and star distribution. Reviewers are shown only as "Verified client". |
| GET | `/lawyers/{id_or_slug}/availability?service_id=&duration_minutes=&from=&days=` | public | Bookable slots per day for up to 14 days, computed on the server. |

**Filters** (all combine with AND):

| Filter | Parameters | Notes |
|---|---|---|
| Text search | `q` (2–100 chars) | Prefix match over name, headline, city and bio (full-text, works in Indian scripts), fuzzy name match (trigram), and practice-area names. |
| Legal category | `category` (slug) or `category_id` | A top-level category includes its subcategories. |
| Service | `service` (slug) or `service_id` | A service from `GET /services`. |
| Location | `city`, `state` (`IN-XX` state of practice), `lat` + `lng` + `radius_km` (default 25, max 500) | City is case-insensitive. Distance uses PostGIS on the office location, which is never returned. |
| Language | `language` | ISO 639 code. |
| Experience | `min_experience`, `max_experience` | Years. |
| Consultation type | `mode` | VIDEO, AUDIO, CHAT, IN_PERSON. |
| Fee | `min_fee`, `max_fee` | Consultation fee in paise. |
| Availability | `available_on` (date) or `available_within_days` (1–14) | Checked against each lawyer's real calendar. |
| Rating | `min_rating` | 1–5. |

The service, consultation type and fee filters must all be met by **one** active service, so "in person under ₹1,000" never matches a lawyer whose only cheap service is a video call.

**Sorts:** `relevance` (default with `q`), `recommended` (default otherwise: featured, then rating), `rating`, `experience`, `fee_low`, `fee_high`, `distance` (needs `lat`/`lng`) and `newest` (most recently verified). Ties are broken by ID, so the order is total.

**Pagination** is keyset-based: `limit` (1–100) and `cursor`. The cursor encodes the sort, the sort key and the last ID, and is rejected with any other sort. With an availability filter the server reads candidates in ranked batches and checks each one's slots. It checks at most 500 lawyers per request, so a page may be short while `next_cursor` is still set.

**Discoverability** has one definition: APPROVED, profile not deleted, accepting bookings, user account ACTIVE, and at least one active service. DRAFT, SUBMITTED, UNDER_REVIEW, MORE_INFORMATION_REQUIRED, REJECTED and SUSPENDED lawyers never appear, and unknown and hidden lawyers both return 404 on every endpoint.

**Never returned:** private documents and their metadata, KYC and enrolment details (enrolment number and date), bank or payout details, contact details (phone, email, user ID), office street address, PIN code and coordinates, booking settings, and anything from verification review (internal notes, snapshots, checklist, reviewer). Clients see the client price only, never the commission or the lawyer's earnings. The rating appears once 3 visible reviews exist.

**Slots** are computed, never stored. They come from the weekly rules plus EXTRA overrides, minus BLOCKED overrides and the blocking periods of confirmed, in-progress and held bookings. They respect minimum notice, the booking horizon and the buffer after each consultation, and start on 15-minute boundaries in the lawyer's time zone (DST-safe).

**Query design:**
- One SQL statement ranks lawyers, using a LATERAL aggregate over the lawyer's matching active services. Profiles, practice areas, languages and category names for the page are then loaded in one query each, never per lawyer.
- Cross-module reads go through two read views: `discovery_active_users` from users and `discovery_active_services` from services.
- Plans were checked on 18,000 approved lawyers and 42,000 services. Typical searches take 5–25 ms and the heaviest about 60 ms. Run the check with `go test -tags perf -run TestExplainSearch ./internal/lawyers/` and `PERF_DATABASE_URL`; the dataset and the endpoint benchmarks are described in [PERFORMANCE.md](PERFORMANCE.md).

### 2.5 Lawyer onboarding & self-service (`lawyers`, `services`, `availability`): implemented in Phases 7, 8 and 10

All endpoints require the LAWYER role and act on the caller's own profile; none takes a lawyer ID. Service and document IDs belonging to another lawyer return 404.

| Step | Method | Path | Description |
|---|---|---|---|
| | GET | `/lawyer/onboarding` | Status, current step, `can_submit` and a checklist of all 13 steps with `complete`, `editable` and `missing`. Includes the latest decision and its reason. |
| | GET | `/lawyer/profile` | The lawyer's own profile, all sections. |
| 1 | PUT | `/lawyer/profile/personal` | `{display_name, gender}` |
| 2 | PUT | `/lawyer/profile/professional` | `{headline, bio ≥ 50 chars, experience_years, education[]}`. Experience cannot exceed the years since enrolment. |
| 3 | PUT | `/lawyer/profile/bar-enrolment` | `{bar_council_state, enrolment_number, enrolment_date}`. One enrolment per lawyer (409 `ENROLMENT_ALREADY_REGISTERED`). |
| 4 | PUT | `/lawyer/profile/practice-areas` | `{areas: [{category_id, is_primary, years_experience}]}`. 1–10 active categories, exactly one primary. |
| 5 | PUT | `/lawyer/profile/languages` | `{languages: [{code, proficiency}]}` with ISO 639 codes. |
| 6 | PUT | `/lawyer/profile/jurisdiction` | `{courts[], practice_states[]}`, states as `IN-XX`. |
| 7 | PUT | `/lawyer/profile/office` | `{address, location?, timezone}`. Only the city and state are public. |
| 8 | PUT | `/lawyer/profile/consultation-types` | `{modes}`. IN_PERSON needs an office. A mode used by active services cannot be removed (409 `CONSULTATION_TYPE_IN_USE`). |
| 9 | GET/POST | `/lawyer/services` | `{legal_service_id, title?, description?, mode, duration_minutes, price_amount, is_active?}`. The mode, duration and fee are checked against the service and the lawyer's consultation types; an inactive draft may use a type not enabled yet. At most 20 active services. Every service carries a `pricing` breakdown. |
| 9 | GET/PATCH/DELETE | `/lawyer/services/{id}` | Owner only. PATCH changes any of title, description, consultation type, duration, fee and active status. DELETE is a soft delete. |
| 10 | PUT | `/lawyer/pricing` | `{items: [{service_id, price_amount}]}`. All items are validated before any is written. |
| 10 | POST | `/lawyer/pricing/preview` | `{price_amount, legal_service_id?}` returns what the client pays and what the lawyer earns. |
| 11 | GET/PUT | `/lawyer/availability` | View: settings, weekly rules (with IDs), dates and blocks in the next 90 days, observed holidays. PUT replaces everything: `{timezone, rules: [{weekday, start, end}], min_notice_minutes, booking_horizon_days, buffer_minutes, slot_interval_minutes?, observe_public_holidays?}`. |
| 11 | PUT | `/lawyer/availability/settings` | `{timezone, min_notice_minutes, booking_horizon_days, buffer_minutes, slot_interval_minutes: 15\|30\|60, observe_public_holidays}` |
| 11 | POST, PATCH, DELETE | `/lawyer/availability/rules`, `/lawyer/availability/rules/{id}` | One weekly range at a time; several per day; overlap → 409 `OVERLAPPING_HOURS`. |
| 11 | GET | `/lawyer/availability/dates?from=&to=` | Custom and blocked dates. |
| 11 | PUT | `/lawyer/availability/dates/{date}` | Custom hours `{hours: [{start, end}], reason?}` replacing the weekly hours that date. |
| 11 | POST | `/lawyer/availability/dates/{date}/block` | Block the whole date. |
| 11 | DELETE | `/lawyer/availability/dates/{date}` | Unblock / remove custom hours. |
| 11 | GET, POST | `/lawyer/availability/blocks` | Block a slot: `{start_at, end_at}` or `{date, start, end}` in the lawyer's zone, ≤ 31 days; overlapping block → 409 `BLOCK_OVERLAPS`. |
| 11 | DELETE | `/lawyer/availability/blocks/{id}` | Remove a block. |
| 11 | GET | `/lawyer/availability/slots?duration_minutes=&from=&days=` | Preview the slots clients see. |
| 12 | GET | `/lawyer/documents` | Document metadata only. |
| 12 | POST | `/lawyer/documents/upload-url` | `{doc_type, content_type: pdf\|jpeg\|png, size_bytes ≤ 10 MB, filename}` returns a presigned PUT valid 15 minutes. |
| 12 | POST | `/lawyer/documents/complete` | `{upload_id}`. Checks magic bytes and records the SHA-256. Replaces the current document of that type. Up to 5 OTHER documents. |
| 12 | GET | `/lawyer/documents/{id}/download-url` | A 5-minute presigned URL. |
| 12 | DELETE | `/lawyer/documents/{id}` | Submitted documents are kept as evidence and only hidden. |
| 13 | POST | `/lawyer/verification/submit` | `{declaration: true}`. Allowed from DRAFT, MORE_INFORMATION_REQUIRED or REJECTED once steps 1–12 are complete. Otherwise 422 `ONBOARDING_INCOMPLETE` with `details.steps`. Returns 202. |
| | GET | `/lawyer/verification` | Status and attempt history with decision reasons. No reviewer identity or internal notes. |

**Editability.** Every section is locked (409 `PROFILE_LOCKED`) while the verification is SUBMITTED or UNDER_REVIEW. Suspended lawyers get 409 `PROFILE_SUSPENDED`. After approval, the verified sections return 409 `REVERIFICATION_REQUIRED`: personal, Bar enrolment, practice areas, jurisdiction and documents. The other sections stay editable.

**Status machine.** The database trigger `trg_lawyer_profiles_verification_transition` enforces the same rules:

```
DRAFT ─┐
MORE_INFORMATION_REQUIRED ─┼─ submit ─► SUBMITTED ─ start-review ─► UNDER_REVIEW ─┬─ approve ─► APPROVED ⇄ SUSPENDED
REJECTED ─┘                                                                       ├─ request-information ─► MORE_INFORMATION_REQUIRED
                                                                                   └─ reject ─► REJECTED
```

Since Phase 24, applicants can be suspended too (from SUBMITTED, UNDER_REVIEW, MORE_INFORMATION_REQUIRED or REJECTED; an open review is closed as REJECTED), and reinstating returns the lawyer to the status they had. Every change is recorded in `lawyer_status_events` and the audit log. The review endpoint `GET /admin/verifications/{id}` returns the application, the lawyer's state and contact, all attempts and the status history. Bookings return 409 `LAWYER_UNAVAILABLE` when rescheduling with a lawyer who is not approved. See [LAWYER_VERIFICATION.md](LAWYER_VERIFICATION.md).

Planned: date overrides, `is_accepting_bookings` toggle, and a re-verification request flow for approved lawyers.

Lawyers error codes: `PROFILE_LOCKED`, `PROFILE_SUSPENDED`, `REVERIFICATION_REQUIRED`, `ONBOARDING_INCOMPLETE`, `INVALID_STATUS_TRANSITION`, `INVALID_DOCUMENT`, `DOCUMENT_LIMIT_REACHED`, `CONSULTATION_TYPE_IN_USE`, `LAWYER_PROFILE_NOT_FOUND`, `ENROLMENT_ALREADY_REGISTERED`, `REVIEW_ASSIGNED_TO_ANOTHER_REVIEWER`. Services error codes: `SERVICE_ALREADY_EXISTS`, `SERVICE_LIMIT_REACHED`, `SERVICE_TEMPLATE_RETIRED`, `SERVICE_TEMPLATE_IN_USE`, `CATEGORY_INACTIVE`, `SLUG_ALREADY_EXISTS`. Categories error codes: `SLUG_ALREADY_EXISTS`, `PARENT_CATEGORY_INACTIVE`.

### 2.6 Bookings (`bookings`): engine implemented in Phases 10–11

See [BOOKINGS.md](BOOKINGS.md) for the state machine and [AVAILABILITY.md](AVAILABILITY.md) for slot locking.

| Method | Path | Auth | Description |
|---|---|---|---|
| POST | `/bookings` | client | `{lawyer_service_id, start_at, idempotency_key}` → `201 PENDING` with a 15-minute `hold_expires_at` and the server price. A retry with the same key → `200` with the same booking; a reused key → `422 IDEMPOTENCY_KEY_REUSED`. **The body never contains a price.** A time that is not an offered slot, or is taken → `409 BOOKING_SLOT_UNAVAILABLE`. |
| GET | `/bookings` | client, lawyer | Own bookings; `status` (comma list), `from`, `to`, `order`, cursor. |
| GET | `/bookings/{id}` | participant | Booking with `allowed_actions`; 404 for anyone else. |
| POST | `/bookings/{id}/cancel` | participant | `{reason}` (required for lawyers). Client refund by policy; a lawyer cancellation refunds in full. |
| POST | `/bookings/{id}/reschedule` | participant | `{start_at, reason?}` to propose; `{response: accept\|decline\|withdraw}` to answer. |
| POST | `/bookings/{id}/accept` | lawyer (owner) | CONFIRMED → ACCEPTED |
| POST | `/bookings/{id}/reject` | lawyer (owner) | `{reason}`; a paid booking is refunded in full |
| POST | `/bookings/{id}/start` | lawyer (owner) | ACCEPTED → IN_PROGRESS, from 10 minutes before until the end |
| POST | `/bookings/{id}/complete` | lawyer (owner) | IN_PROGRESS → COMPLETED |
| GET | `/lawyer/earnings` | lawyer | Read-only earnings computed from the lawyer's own bookings (Phase 16): `from`/`to` (dates in the lawyer's time zone, default last 30 days, at most 366), `limit`, `cursor`. Returns `today`, `earned` and `pending` totals (`gross`, `commission`, `net`, `count`) and the lines. The rules are in [BOOKINGS.md §9](BOOKINGS.md#9-lawyer-earnings-read-only). |
| POST | `/bookings/quote`, `/bookings/{id}/cancel/preview`, `/bookings/{id}/report-no-show`, `/bookings/{id}/dispute` | | Planned. |

Errors: `409 INVALID_BOOKING_TRANSITION` (details: `status`, `requested`), `409 BOOKING_TIME_WINDOW`, `409 RESCHEDULE_LIMIT_REACHED`, `409 BOOKING_SLOT_UNAVAILABLE`, `422 IDEMPOTENCY_KEY_REUSED`.

**Create booking algorithm** (single transaction; implemented in Phase 10, full reasoning in [AVAILABILITY.md](AVAILABILITY.md)):
1. Load the active lawyer service; the lawyer must be publicly bookable.
2. Take the lawyer's calendar lock (`pg_advisory_xact_lock`); bookings and conflicting availability changes run one at a time per lawyer.
3. Replay an earlier booking with the same idempotency key.
4. Expire stale holds of this lawyer overlapping the period.
5. Re-check that `start_at` is exactly an offered slot (hours, dates, holidays, blocks, bookings with buffers, notice, horizon, slot interval).
6. Compute the price on the server (`pkg/pricing`); snapshot the service and the default cancellation policy.
7. `INSERT bookings` with `blocking_period = [start, end + buffer)`; the exclusion constraint guarantees no overlap (`23P01` → 409); insert `booking_status_history`.
8. Planned with payments: client pending-hold limit and the `BookingHoldExpiry` job.

### 2.7 Payments (`payments`): implemented in Phase 12

See [PAYMENTS.md](PAYMENTS.md) for the flow, statuses, webhook processing and reconciliation.

| Method | Path | Auth | Description |
|---|---|---|---|
| POST | `/payments/orders` | client (booking owner) | `{booking_id}` only. Creates the Cashfree order (`POST /pg/orders`, API version `2026-01-01`) for the server-computed booking total with a unique `order_id` (`la_<payment id>`), or returns the booking's open order (`200`); `201` when new. Returns the payment with `checkout {provider, order_id, payment_session_id, environment, amount, currency}` for the Cashfree Flutter SDK; no secret is returned. Booking → PAYMENT_PENDING. `409 BOOKING_NOT_PAYABLE`; `422 PAYMENT_CONTACT_REQUIRED` (no verified Indian mobile number); `503 PAYMENT_PROVIDER_UNAVAILABLE` (retry is safe: the same `order_id` is reused). |
| POST | `/payments/verify` | client (payer) | `{order_id}` only, sent after the SDK returns (success, failure or cancel). The SDK callback is not proof: the server fetches the order's payments from Cashfree (`GET /pg/orders/{order_id}/payments`) and applies them like the webhook. `200` with the resulting status; `202` when the latest attempt is pending or Cashfree is unreachable. |
| GET | `/payments/{id}` | client (payer) | Status, amount, refunded amount, method, failed attempts. |
| POST | `/webhooks/cashfree` | public (signature) | Verifies `x-webhook-signature` = Base64(HMAC-SHA256(`x-webhook-timestamp` + raw body, secret key)) in constant time over the exact bytes received (`400 INVALID_WEBHOOK_SIGNATURE`); stores the sanitised event once per `x-idempotency-key` (webhook version 2025-01-01+; a body hash otherwise) and processes it in the same transaction; `200 {status: processed\|duplicate}`; `500` rolls back so Cashfree retries. Handles `PAYMENT_SUCCESS_WEBHOOK`, `PAYMENT_FAILED_WEBHOOK`, `PAYMENT_USER_DROPPED_WEBHOOK`, `PAYMENT_CHARGES_WEBHOOK`, `REFUND_STATUS_WEBHOOK`, `AUTO_REFUND_STATUS_WEBHOOK`. |
| GET | `/bookings/{id}/payment` | participant | Planned (lawyer summary). |
| POST | `/webhooks/livekit` | public (signature) | Planned: LiveKit JWT-signed webhook → consultation session events |

Cashfree captures successful payments itself; there is no separate capture step. Payment states, refunds (`POST /pg/orders/{order_id}/refunds` with our `refund_id`, adopted on retry) and reconciliation are described in docs/PAYMENTS.md. Payments taken through Razorpay before the gateway changed remain as history (`provider = RAZORPAY`).

### 2.8 Refunds (`payments`): foundation implemented in Phase 12

Refunds are created by the server for bookings in REFUND_PENDING, duplicate payments and amount mismatches, and sent and confirmed by reconciliation and `refund.*` webhooks ([PAYMENTS.md §7](PAYMENTS.md)). Planned endpoints:

| Method | Path | Auth |
|---|---|---|
| GET | `/bookings/{id}/refunds` | participant |
| POST | `/admin/refunds` | perm:`refund.create` | `{booking_id, amount, reason_code, note}` + Idempotency-Key + step-up above threshold |
| GET | `/admin/refunds` | perm:`refund.read` |
| POST | `/admin/refunds/{id}/retry` | perm:`refund.create` |

### 2.9 Consultations (`consultations`): implemented in Phase 19

See [CONSULTATIONS.md](CONSULTATIONS.md). Only the booking's client and lawyer are participants; anyone else gets 404.

| Method | Path | Auth | Description |
|---|---|---|---|
| GET | `/bookings/{id}/consultation` | participant | Status, join window, `can_join` and `join_blocked_reason`, attendance, timeline; the office for in-person. `409 CONSULTATION_NOT_AVAILABLE` before payment. |
| POST | `/bookings/{id}/consultation/join` | participant | Within the join window; a lawyer joining starts it. `{kind: LIVEKIT\|CHAT\|IN_PERSON, livekit?: {url, token, room, identity, expires_at, publish_video}, consultation}`. Call again to reconnect. `409 CONSULTATION_NOT_OPEN`, `409 CONSULTATION_ENDED`, `503` without LiveKit. |
| POST | `/bookings/{id}/consultation/leave` | participant | Records leaving a chat or in-person consultation. |
| POST | `/bookings/{id}/consultation/end` | lawyer (owner) | Completes the booking and closes the room. |
| POST | `/webhooks/livekit` | public (signature) | LiveKit events, verified by the signed `Authorization` JWT and body hash; `401 INVALID_WEBHOOK_SIGNATURE`. Records attendance; redelivered events are ignored. |

### 2.10 Chat (`chat`): implemented in Phase 17

See [CHAT.md](CHAT.md) for the access rules, attachments, the WebSocket protocol and encryption. Only the booking's client and lawyer are participants; anyone else gets 404.

| Method | Path | Auth | Description |
|---|---|---|---|
| GET | `/conversations` | client, lawyer | Own conversations, most recent activity first, with `unread_count` and `last_message`; cursor pagination. |
| GET | `/conversations/unread` | client, lawyer | `{conversations, messages}` unread totals. |
| GET | `/bookings/{id}/conversation` | participant | The booking's conversation, created on first open. `409 CHAT_NOT_AVAILABLE` before payment. |
| GET | `/conversations/{id}` | participant | One conversation (status, `can_send`, participants with read positions). |
| GET | `/conversations/{id}/messages?before=&after=&limit=` | participant | History, oldest first; `before`/`after` take message IDs. |
| POST | `/conversations/{id}/messages` | participant | `{client_message_id, kind: TEXT\|DOCUMENT, body?, document_id?}`. 201; a retry with the same `client_message_id` returns 200. `409 CONVERSATION_READ_ONLY`, `409 ATTACHMENT_ALREADY_SENT`, `422 CLIENT_MESSAGE_ID_REUSED`, `422 INVALID_DOCUMENT`. 30 per minute per user. |
| POST | `/conversations/{id}/read` | participant | `{last_read_message_id}`; only moves forward. |
| POST | `/conversations/{id}/attachments` | participant | `{content_type: pdf\|jpeg\|png, size_bytes ≤ 10 MB, filename}` returns `{document_id, upload}` (presigned PUT, 15 minutes). 20 per hour per user. |
| GET | `/conversations/{id}/attachments/{documentId}/url` | participant | 5-minute link to a file sent in the conversation; logged. |
| GET (WS) | `/ws` | client, lawyer | WebSocket; auth via the first message `{type:"auth", token}` (never the query string). Server events: `message.created`, `conversation.read`. Heartbeat 25 s. Close codes in CHAT.md §5. Planned events: `booking.updated`, `notification.created`. |

### 2.11 Documents (`documents`): implemented in Phase 18

See [DOCUMENTS.md](DOCUMENTS.md). Booking documents only; chat attachments use the chat endpoints (§2.10). Only the booking's client and lawyer are participants; anyone else gets 404.

| Method | Path | Auth | Description |
|---|---|---|---|
| POST | `/documents/upload-url` | participant | `{booking_id, content_type: pdf\|jpeg\|png, size_bytes ≤ 10 MB, filename}` → `{document_id, upload}` (presigned PUT, 15 minutes, signed for the exact type and length). `409 DOCUMENTS_NOT_AVAILABLE` (unpaid), `409 DOCUMENTS_READ_ONLY`, `409 DOCUMENT_LIMIT_REACHED` (50 per booking). 30 per hour per user. |
| POST | `/documents/{id}/complete` | owner | Verifies the object (size, magic bytes), records the SHA-256 and scans for malware. Returns the document, AVAILABLE or SCANNING. `422 INVALID_DOCUMENT`, `422 DOCUMENT_BLOCKED`. |
| GET | `/bookings/{id}/documents` | participant | `{items, can_upload, read_only_reason, limits}`. SCANNING and QUARANTINED files are shown to their uploader only. |
| GET | `/documents/{id}/download-url` | participant | Presigned GET (5 minutes; the verified content type; images inline, PDFs as attachments), logged. `409 DOCUMENT_SCANNING`, `422 DOCUMENT_BLOCKED`. Staff access with `document.read_private` and a reason is planned. |
| DELETE | `/documents/{id}` | owner | Deletes the object and marks the row DELETED; logged and audited. 403 for the other party. |

### 2.12 Reviews (`reviews`): implemented in Phase 20
See [REVIEWS.md](REVIEWS.md).

| Method | Path | Auth | Description |
|---|---|---|---|
| GET | `/bookings/{id}/review` | client (owner) | The review, or whether one can be written |
| POST | `/bookings/{id}/review` | client (owner) | `{rating, professionalism, communication, timeliness, comment?}`; `409 REVIEW_EXISTS`, `422 BOOKING_NOT_COMPLETED`, `422 REVIEW_WINDOW_CLOSED` |
| PATCH | `/reviews/{id}` | author | `409 REVIEW_EDIT_WINDOW_CLOSED`, `409 REVIEW_NOT_EDITABLE` |
| POST | `/reviews/{id}/reports` | lawyer reviewed, or client with a completed consultation | `{reason_code, details?}`; `409 REVIEW_ALREADY_REPORTED` |
| GET | `/admin/reviews`, `/admin/reviews/{id}` | `review.moderate` | Queue and detail with reports and evidence |
| POST | `/admin/reviews/{id}/moderate` | `review.moderate` | `{action: HIDE or RESTORE, reason}` |
| POST | `/reviews/{id}/response` | lawyer (subject) | Planned for Phase 27 |

### 2.13 Notifications (`notifications`): implemented in Phase 21
See [NOTIFICATIONS.md](NOTIFICATIONS.md).

| Method | Path | Auth | Description |
|---|---|---|---|
| GET | `/notifications` | client, lawyer | cursor |
| POST | `/notifications/read` | client, lawyer | `{ids[]}` or `{all:true}`; returns the unread count |
| GET | `/notifications/unread-count` | client, lawyer | |
| GET, PUT | `/notifications/preferences` | client, lawyer | push per category |
| POST | `/devices` | client, lawyer | register or refresh an FCM token |
| DELETE | `/devices/{id}` | owner | |

### 2.14 Earnings & payouts (`payouts`): implemented in Phase 22
See [EARNINGS.md](EARNINGS.md).

| Method | Path | Auth | Description |
|---|---|---|---|
| GET | `/lawyer/earnings?from=&to=` | lawyer | balances, paid out, period and lifetime totals |
| GET | `/lawyer/transactions?type=` | lawyer | ledger statement, cursor |
| GET | `/lawyer/payouts` | lawyer | payouts and status, cursor |
| GET | `/admin/payouts`, `/admin/lawyers/{id}/earnings` | `payout.read` | |
| POST | `/admin/payouts` | `payout.manage` | `{lawyer_id, amount?, note?, idempotency_key}` |
| POST | `/admin/payouts/{id}/processing`, `/complete`, `/fail`, `/reverse` | `payout.manage` | a second person sends |
| POST | `/admin/lawyers/{id}/adjustments` | `payout.manage` | `{amount, reason, idempotency_key}` |
| GET, POST | `/admin/ledger/reconciliation` | `payout.read`, `payout.manage` | runs, run now |
| GET | `/lawyer/transactions/export` | lawyer | Planned (CSV) |
| GET/POST | `/lawyer/payout-accounts` | lawyer:approved | Planned: bank account with penny drop (Phase 27) |

### 2.15 Support and disputes (`support`): implemented in Phase 26
| Method | Path | Auth | Notes |
|---|---|---|---|
| GET/POST | `/support/tickets` | client, lawyer | Own tickets; open one (category, subject, message, optional own booking). Rate limited. |
| GET | `/support/tickets/{id}` | requester | Messages, attachments and timeline without internal notes or events. |
| POST | `/support/tickets/{id}/messages` | requester | Body and/or `document_ids`; reopens a ticket waiting for the user or resolved. 409 `TICKET_CLOSED`. |
| POST | `/support/tickets/{id}/close` | requester | Final. Not while a dispute is open. |
| POST | `/support/tickets/{id}/attachments/upload-url`, `.../{documentID}/complete`, GET `.../download-url` | requester | Presigned upload and download (5 minutes), PDF/JPEG/PNG up to 10 MB, scanned. |
| GET/POST | `/bookings/{id}/dispute` | client (POST), client or lawyer (GET) | Raise within 7 days of the booking ending, nothing refunded (409 `BOOKING_NOT_DISPUTABLE`, `DISPUTE_EXISTS`). |
| POST | `/bookings/{id}/dispute/response` | lawyer | Once (409 `DISPUTE_ALREADY_ANSWERED`). |
| POST | `/bookings/{id}/dispute/withdraw` | client | While open. |

Staff endpoints are under `/admin/support/*` and `/admin/disputes/*` (section 2.16). Every action is audited and recorded in the ticket's append-only timeline. Details: [SUPPORT.md](SUPPORT.md).

### 2.16 Admin (`/admin/*`, staff only, all audited)

| Area | Endpoints | Permission(s) |
|---|---|---|
| Dashboard | `GET /admin/dashboard/metrics?from=&to=` | `dashboard.read` |
| Analytics | `GET /admin/analytics?from=&to=&interval=`: totals, time series, popular categories and lawyer activity for a period (Phase 25, [ANALYTICS.md](ANALYTICS.md)) | `report.read` |
| Users | `GET /admin/users`, `GET /admin/users/{id}`, `POST /admin/users/{id}/suspend`, `/unsuspend`, `/force-logout`, `POST /admin/users/{id}/deletion/process` | `user.read`, `user.manage` |
| Lawyers | `POST /admin/lawyers/{id}/suspend` and `/reinstate` with a reason (Phase 7). Planned: `GET /admin/lawyers`, `GET /admin/lawyers/{id}`, `PATCH /admin/lawyers/{id}/visibility` (featured). | `lawyer.read`, `lawyer.manage` |
| Verification (Phase 7) | `GET /admin/verifications?status=` (FIFO queue), `GET /admin/verifications/{id}` (snapshot and document metadata), `POST …/start-review` (assigns the caller), `POST …/approve` (full checklist), `POST …/request-information` and `POST …/reject` (reason shown to the lawyer), `POST /admin/lawyers/{id}/documents/{doc_id}/view-url` (reason required, audited). Only the assigned reviewer or a super admin decides. | `lawyer.verify` |
| Categories (Phase 8) | `GET /admin/categories?status=`, `GET /admin/categories/{id}`, `POST /admin/categories`, `PATCH /admin/categories/{id}`, `POST …/deactivate` (cascades to subcategories) and `POST …/activate`, each with a reason | any staff role to read, `catalog.manage` to change |
| Services (Phase 8) | `GET /admin/services?status=&category_id=` (with active lawyer service counts), `GET /admin/services/{id}`, `POST /admin/services`, `PATCH /admin/services/{id}` (refused if it would strand active lawyer services), `POST …/deactivate` (optional `retire_lawyer_services`) and `POST …/activate` | any staff role to read, `catalog.manage` to change |
| Bookings | `GET /admin/bookings`, `GET /admin/bookings/{id}`, `POST /admin/bookings/{id}/cancel`, `POST /admin/bookings/{id}/resolve-dispute` | `booking.read`, `booking.manage` |
| Payments | `GET /admin/payments`, `GET /admin/payments/{id}`, `GET /admin/payments/{id}/events`, `POST /admin/payments/{id}/reconcile` | `payment.read`, `payment.manage` |
| Refunds | see §2.8 | `refund.*` |
| Payouts | `GET /admin/payouts`, `POST /admin/payout-batches` (generate), `POST /admin/payout-batches/{id}/approve`, `POST /admin/payouts/{id}/mark-paid`, `/mark-failed` | `payout.read`, `payout.manage` (step-up) |
| Reviews | `GET /admin/reviews?reported=true`, `POST /admin/reviews/{id}/hide`, `/restore`, `POST /admin/review-reports/{id}/dismiss` | `review.moderate` |
| Documents | `GET /admin/documents`, `GET /admin/documents/{id}/view-url` (reason), `POST /admin/documents/{id}/quarantine` | `document.read_private` |
| Conversations | `GET /admin/conversations/{id}/messages` (reason, linked ticket/dispute) | `conversation.read_private` |
| Notifications | CRUD `/admin/notification-templates`, `GET /admin/notification-deliveries` | `notification.manage` |
| Support | `GET /admin/support/tickets`, `PATCH /admin/support/tickets/{id}` (assign/status/priority), `POST …/messages` (reply or internal note) | `support.read`, `support.manage` |
| Reports | `GET /admin/reports/{financial\|bookings\|lawyers}?from=&to=&format=csv` | `report.read` |
| Holidays (Phase 10) | `GET /admin/holidays?year=&state=`, `POST /admin/holidays {date, name, state_code?}`, `DELETE /admin/holidays/{id}`; public `GET /holidays` | any staff role to read, `settings.update` to change |
| Settings | `GET/PATCH /admin/settings` | `settings.read`, `settings.update`, `settings.financial.update` (SUPER_ADMIN) |
| Audit logs | `GET /admin/audit-logs?actor=&action=&resource=&from=&to=` | `audit_log.read` |
| Admin users | `GET/POST /admin/admin-users` (invite), `PATCH /admin/admin-users/{id}` (roles, deactivate), `POST /admin/admin-users/{id}/reset-mfa` | `admin_user.manage` (step-up) |
| Roles | `GET /admin/roles`, `GET /admin/permissions`, `POST/PATCH /admin/roles` (custom roles) | `role.manage` |

### 2.17 Operational
| Method | Path | Auth | Description |
|---|---|---|---|
| GET | `/health` | public | Liveness only, no dependency checks. Not rate limited. |
| GET | `/ready` | public | PostgreSQL and Redis checks. Returns 503 when not ready and never includes error details. Not rate limited. |
| GET | `/openapi.yaml` | public | The OpenAPI document. Served only when `API_DOCS_ENABLED` is true, which is the default outside production. |
| GET | `/metrics` | internal | Prometheus format, private port |

---

## 3. Rate limits (initial)

| Scope | Limit |
|---|---|
| `/auth/otp/send` | 3 / phone / 10 min; 10 / IP / hour; global circuit breaker on SMS spend |
| `/auth/otp/verify` | 5 attempts / OTP; 20 / IP / hour |
| `/auth/login/password`, `/admin/auth/*` | 5 / account / 15 min (then lockout w/ backoff); 30 / IP / hour |
| Authenticated default | 120 req / user / min |
| Public search | 60 req / IP / min |
| `/bookings` POST | 10 / user / hour |
| Upload URL issuance | 30 / user / hour |
| Webhooks | rate limited per IP; authenticated by signature; body ≤ 256 KB |

Implemented with Redis GCRA (`pkg/ratelimit`, built on `go-redis/redis_rate`) and the `middleware.RateLimit` middleware. Keys are the client IP, resolved from `X-Forwarded-For` using only trusted proxy hops, or the user ID once authentication exists. `RATE_LIMIT_PER_MINUTE` and `RATE_LIMIT_BURST` set the default per-IP limit on `/v1`. That limit fails open when Redis is unavailable, so a cache outage does not take the API down. Abuse-sensitive endpoints such as OTP and login will use fail-closed limits.

## 4. Domain events (internal, River jobs)

| Event | Publisher | Consumers |
|---|---|---|
| `UserRegistered` | identity | notification (welcome), profile |
| `LawyerVerificationDecided` | lawyer | notification, search, audit |
| `LawyerProfileChanged` / `LawyerServicesChanged` / `AvailabilityChanged` | lawyer/scheduling | search |
| `BookingCreated` | booking | (hold expiry scheduler) |
| `BookingConfirmed` | booking | messaging (create conversation), notification, consultation (schedule reminders), search (next_available) |
| `BookingCancelled` | booking | payment (refund), notification, messaging (read-only), ledger |
| `BookingCompleted` | booking | ledger (release after window), review (enable), notification |
| `PaymentCaptured` / `PaymentFailed` | payment | booking, ledger, notification |
| `RefundProcessed` / `RefundFailed` | payment | ledger, notification, booking |
| `ReviewSubmitted` / `ReviewVisibilityChanged` | review | lawyer (rating aggregate), search, notification |
| `MessageCreated` | messaging | notification (push if offline) |
| `PayoutPaid` / `PayoutFailed` | ledger | notification |

All handlers are idempotent (unique keys per event + consumer).
