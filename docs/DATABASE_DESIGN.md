# Legal Advisory — Database Design

Status: **v1 (Phase 1 — design; structure updated in Phase 2)**
Engine: PostgreSQL 16 with PostGIS (Railway) · Extensions: `pgcrypto`, `btree_gist`, `pg_trgm`, `citext`, `postgis`
Last updated: 2026-10-08

> **Implemented in Phase 3.** This is the original design. The authoritative schema is the SQL in `backend/migrations/`; see [DATABASE.md](DATABASE.md) for the implemented design and its differences from this document (§9), and [DATABASE_SCHEMA.md](DATABASE_SCHEMA.md) for the generated reference.

---

## 1. Conventions

| Convention | Rule |
|---|---|
| Primary keys | `id uuid` — UUIDv7 generated in the application (time-ordered, index-friendly). |
| Timestamps | `timestamptz`, UTC. Every mutable table has `created_at`, `updated_at` (trigger-maintained). |
| Soft delete | `deleted_at timestamptz NULL` only where business requires (users, profiles, reviews, documents). Financial tables are never deleted. |
| Money | `bigint` amount in minor units (paise) + `currency char(3)` (`'INR'`). No `numeric`/float money in app code. |
| Enums | Postgres `text` + `CHECK` constraint (easier migrations than native `ENUM`). |
| Naming | `snake_case`, plural table names, FK columns `<entity>_id`, indexes `ix_<table>_<cols>`, uniques `ux_…`, checks `ck_…`. |
| Optimistic locking | `version int` on rows edited concurrently by humans (profiles, services, settings). |
| Ownership | Each table is owned by exactly one backend module (column "Module" below). |
| PII | Columns holding PII are marked **(PII)**; highly sensitive marked **(SPII)** and encrypted at application level where noted. |
| Append-only | `booking_status_history`, `payment_events`, `ledger_entries`, `audit_logs`, `document_access_logs` — no UPDATE/DELETE (enforced by DB grants + trigger). |

---

## 2. Entity-relationship overview

```
users ─┬─< user_roles >── roles ──< role_permissions >── permissions
       ├─< refresh_tokens
       ├── client_profiles (1:1)
       ├── admin_users (1:1, staff only)
       ├── lawyer_profiles (1:1) ─┬─< lawyer_documents
       │                          ├─< lawyer_verifications
       │                          ├─< lawyer_practice_areas >── legal_categories ─< legal_services
       │                          ├─< lawyer_languages >── languages
       │                          ├─< lawyer_services >── legal_services
       │                          ├─< lawyer_availability (weekly rules)
       │                          └─< lawyer_time_slots (date overrides / blocks)
       ├─< notification_devices
       └─< notifications

bookings >── client(users), lawyer(lawyer_profiles), lawyer_services
   ├─< booking_status_history
   ├─< payments ─< payment_events
   │           └─< refunds
   ├── reviews (0..1) ─< review_reports
   ├── conversations (0..1) ─< conversation_participants, ─< messages
   ├─< documents ─< document_access_logs
   └── consultation_sessions

ledger_accounts ─< ledger_entries >── (booking, payment, refund, payout)
payouts >── lawyer_profiles
support_tickets ─< support_ticket_messages
audit_logs (actor → users)
platform_settings, notification_templates, cancellation_policies
```

---

## 3. Identity & access (module: `identity`)

### users
| Column | Type | Notes |
|---|---|---|
| id | uuid PK | |
| phone_e164 | text UNIQUE NULL (PII) | E.164; required for CLIENT/LAWYER |
| phone_verified_at | timestamptz NULL | |
| email | citext UNIQUE NULL (PII) | required for LAWYER and staff |
| email_verified_at | timestamptz NULL | |
| password_hash | text NULL | argon2id PHC string; NULL for OTP-only users |
| full_name | text (PII) | |
| status | text | `ACTIVE`, `SUSPENDED`, `PENDING_DELETION`, `DELETED` |
| primary_role | text | `CLIENT`, `LAWYER`, `STAFF` — determines app experience |
| locale | text default `'en-IN'` | |
| timezone | text default `'Asia/Kolkata'` | IANA |
| last_login_at | timestamptz | |
| failed_login_count | int default 0 | |
| locked_until | timestamptz NULL | |
| terms_version_accepted | text | |
| terms_accepted_at | timestamptz | |
| deletion_requested_at | timestamptz NULL | |
| created_at, updated_at, deleted_at | timestamptz | |

Indexes: `ux_users_phone` (partial, `WHERE deleted_at IS NULL`), `ux_users_email` (partial), `ix_users_status`.

### roles
`id smallint PK`, `code text UNIQUE` (`CLIENT`, `LAWYER`, `ADMIN`, `SUPER_ADMIN`, `SUPPORT`, + custom staff roles), `name`, `description`, `is_system bool`, `is_staff bool`, timestamps.

### permissions *(added — required for "Roles and permissions")*
`id smallint PK`, `code text UNIQUE` (e.g. `lawyer.verify`, `refund.create`, `refund.create.unlimited`, `admin_user.manage`, `document.read_private`, `conversation.read_private`, `settings.financial.update`, `audit_log.read`), `description`.

### role_permissions *(added)*
`role_id`, `permission_id`, PK(role_id, permission_id).

### user_roles
| Column | Type | Notes |
|---|---|---|
| user_id | uuid FK users | |
| role_id | smallint FK roles | |
| granted_by | uuid FK users NULL | |
| granted_at | timestamptz | |
PK(user_id, role_id). Check (app-level + trigger): a user cannot hold both a staff role and CLIENT/LAWYER.

### admin_users
Staff extension of `users` (1:1).
| Column | Type | Notes |
|---|---|---|
| user_id | uuid PK FK users | |
| employee_code | text UNIQUE NULL | |
| mfa_secret_enc | bytea (SPII) | TOTP secret, envelope-encrypted with KMS data key |
| mfa_enabled_at | timestamptz NULL | login refused until set |
| mfa_recovery_codes_hash | text[] | argon2id hashes |
| invited_by | uuid FK users | |
| invited_at, activated_at, deactivated_at | timestamptz | |
| ip_allowlist | cidr[] NULL | optional |

### refresh_tokens *(added — required for rotation)*
| Column | Type | Notes |
|---|---|---|
| id | uuid PK | |
| user_id | uuid FK users | |
| family_id | uuid | all rotations of one login session share a family |
| token_hash | bytea UNIQUE | SHA-256 of opaque random token (token itself never stored) |
| parent_id | uuid NULL | previous token in the chain |
| device_id | text NULL | app install ID |
| user_agent, ip | text, inet | (PII) |
| issued_at, expires_at | timestamptz | |
| used_at | timestamptz NULL | set on rotation |
| revoked_at | timestamptz NULL | |
| revoke_reason | text NULL | `LOGOUT`, `REUSE_DETECTED`, `PASSWORD_CHANGE`, `ADMIN`, `ACCOUNT_SUSPENDED` |

Reuse of a token with `used_at IS NOT NULL` → revoke entire `family_id`. Index `ix_refresh_tokens_user_active (user_id) WHERE revoked_at IS NULL`.

OTP codes, OTP attempt counters, and rate-limit counters are **Redis-only** (TTL-bound), never in Postgres.

---

## 4. Profiles (module: `profile`)

### client_profiles *(added)*
`user_id uuid PK FK users`, `avatar_object_key text NULL`, `city text`, `state text`, `preferred_languages text[]`, `date_of_birth date NULL (PII)`, `gender text NULL`, `profile_completed_at timestamptz NULL`, timestamps, `version int`.

### user_settings *(added)*
`user_id PK`, `notify_push bool`, `notify_email bool`, `notify_sms bool`, `marketing_opt_in bool`, `marketing_opt_in_at`, timestamps.

---

## 5. Lawyers (module: `lawyer`)

### lawyer_profiles
| Column | Type | Notes |
|---|---|---|
| id | uuid PK | |
| user_id | uuid UNIQUE FK users | |
| display_name | text | |
| slug | citext UNIQUE | public profile handle |
| headline | text | |
| bio | text | max 5000 |
| gender | text NULL | |
| avatar_object_key | text NULL | public-assets bucket |
| bar_council_state | text | e.g. `MAHARASHTRA_GOA` |
| enrolment_number | text (PII) | |
| enrolment_date | date | |
| experience_years | smallint | derived from enrolment_date, overridable by admin |
| courts | text[] | practising courts |
| education | jsonb | [{degree, institution, year}] |
| office_address | jsonb (PII) | structured address |
| office_location | geography(Point,4326) NULL | from Google Maps place picker |
| city, state | text | for filters |
| timezone | text default `'Asia/Kolkata'` | |
| onboarding_step | text | `PERSONAL`, `PROFESSIONAL`, `DOCUMENTS`, `REVIEW`, `DONE` |
| verification_status | text | `DRAFT`, `SUBMITTED`, `UNDER_REVIEW`, `CHANGES_REQUESTED`, `APPROVED`, `REJECTED`, `SUSPENDED` |
| verified_at | timestamptz NULL | |
| is_accepting_bookings | bool default true | vacation mode |
| min_notice_minutes | int default 120 | |
| booking_horizon_days | int default 30 | |
| buffer_minutes | int default 0 | |
| rating_avg | numeric(3,2) | denormalised, updated by review module event |
| rating_count | int | |
| completed_bookings_count | int | |
| is_featured | bool | |
| created_at, updated_at, deleted_at, version | | |

Unique: `ux_lawyer_enrolment (bar_council_state, enrolment_number) WHERE deleted_at IS NULL`.
Indexes: `ix_lawyer_profiles_status`, GIST on `office_location`, `(city)`.

### lawyer_documents
Verification documents (separate from consultation `documents` — different access policy).
| Column | Type | Notes |
|---|---|---|
| id | uuid PK | |
| lawyer_id | uuid FK lawyer_profiles | |
| verification_id | uuid FK lawyer_verifications NULL | submission it belongs to |
| doc_type | text | `BAR_ENROLMENT_CERT`, `BAR_ID_CARD`, `GOVT_ID`, `CERT_OF_PRACTICE`, `PHOTO`, `OTHER` |
| object_key | text | private bucket key |
| mime_type, size_bytes, sha256 | text, bigint, bytea | |
| status | text | `PENDING_UPLOAD`, `UPLOADED`, `AVAILABLE`, `QUARANTINED`, `SUPERSEDED` |
| created_at, updated_at | | |

### lawyer_verifications
One row per submission attempt (history preserved).
| Column | Type | Notes |
|---|---|---|
| id | uuid PK | |
| lawyer_id | uuid FK | |
| attempt_no | int | |
| status | text | `SUBMITTED`, `UNDER_REVIEW`, `CHANGES_REQUESTED`, `APPROVED`, `REJECTED` |
| submitted_snapshot | jsonb | copy of profile fields at submission |
| assigned_to | uuid FK users NULL | reviewer |
| checklist | jsonb | reviewer checklist results |
| decision_reason | text NULL | shown to lawyer on reject/changes |
| internal_notes | text NULL | staff-only |
| submitted_at, review_started_at, decided_at | timestamptz | |
| decided_by | uuid FK users NULL | |
Unique `(lawyer_id, attempt_no)`; partial unique `ux_one_open_verification (lawyer_id) WHERE status IN ('SUBMITTED','UNDER_REVIEW')`.

### languages *(added — master list)*
`code text PK` (ISO 639-1/3, e.g. `en`, `hi`, `mr`), `name`, `native_name`, `is_active`.

### lawyer_languages
`lawyer_id`, `language_code FK languages`, `proficiency text NULL`. PK(lawyer_id, language_code).

### lawyer_practice_areas
`lawyer_id`, `category_id FK legal_categories`, `is_primary bool`, `years_experience smallint NULL`. PK(lawyer_id, category_id). Partial unique: one primary per lawyer.

### lawyer_services
| Column | Type | Notes |
|---|---|---|
| id | uuid PK | |
| lawyer_id | uuid FK | |
| legal_service_id | uuid FK legal_services | template |
| title | text | defaults from template |
| description | text | |
| mode | text | `VIDEO`, `AUDIO`, `CHAT`, `IN_PERSON` |
| duration_minutes | smallint | must be in template's allowed set |
| price_amount | bigint | paise; CHECK between template min/max (validated in app; template bounds can change) |
| currency | char(3) default `'INR'` | |
| is_active | bool | |
| created_at, updated_at, deleted_at, version | | |
Index `(lawyer_id) WHERE is_active AND deleted_at IS NULL`.

---

## 6. Catalogue (module: `catalog`)

### legal_categories
`id uuid PK`, `parent_id uuid NULL FK self`, `slug citext UNIQUE`, `name`, `description`, `icon_object_key`, `sort_order int`, `is_active bool`, timestamps. Max depth 2 (enforced in app).

### legal_services
Admin-defined service templates.
`id uuid PK`, `category_id FK legal_categories`, `slug UNIQUE`, `name`, `description`, `allowed_modes text[]`, `allowed_durations smallint[]`, `min_price_amount bigint`, `max_price_amount bigint`, `currency`, `is_active`, timestamps. CHECK `min_price_amount <= max_price_amount`.

---

## 7. Scheduling (module: `scheduling`)

Slots are **computed**, not pre-materialised: `available = weekly rules ∪ extra windows − blocked windows − active bookings(+buffer) − before min-notice − beyond horizon`.

### lawyer_availability (weekly recurring rules)
| Column | Type | Notes |
|---|---|---|
| id | uuid PK | |
| lawyer_id | uuid FK | |
| weekday | smallint | 0=Mon … 6=Sun (ISO) |
| start_time, end_time | time | local to `timezone`; CHECK start < end |
| timezone | text | snapshot of lawyer TZ |
| effective_from, effective_to | date NULL | |
| created_at, updated_at | | |
Exclusion: no overlapping rules for the same lawyer/weekday:
`EXCLUDE USING gist (lawyer_id WITH =, weekday WITH =, timerange(start_time,end_time) WITH &&)` (via a custom `timerange` type or int-minute ranges).

### lawyer_time_slots (date-specific overrides)
| Column | Type | Notes |
|---|---|---|
| id | uuid PK | |
| lawyer_id | uuid FK | |
| kind | text | `BLOCKED` (time off) or `EXTRA` (additional availability) |
| period | tstzrange | absolute UTC range |
| reason | text NULL | private to lawyer |
| created_at | | |
GIST index `(lawyer_id, period)`.

> Name kept as `lawyer_time_slots` per requirements; semantically "availability overrides".

---

## 8. Bookings (module: `booking`)

### bookings
| Column | Type | Notes |
|---|---|---|
| id | uuid PK | |
| reference | text UNIQUE | human-readable `LA-BK-26X7Q9` |
| client_id | uuid FK users | |
| lawyer_id | uuid FK lawyer_profiles | |
| lawyer_service_id | uuid FK lawyer_services | |
| service_snapshot | jsonb | title, mode, duration, category at booking time |
| mode | text | copied from service |
| scheduled_period | tstzrange NOT NULL | `[start, end)` |
| blocking_period | tstzrange NOT NULL | `scheduled_period` extended by lawyer buffer |
| status | text | see state machine (ARCHITECTURE §4.2) |
| is_active_slot | bool GENERATED / maintained | true when status ∈ (`PENDING_PAYMENT`,`CONFIRMED`,`IN_PROGRESS`) |
| hold_expires_at | timestamptz NULL | for PENDING_PAYMENT |
| price_amount | bigint | base service price snapshot |
| platform_fee_amount | bigint | client-side convenience fee if any (default 0) |
| tax_amount | bigint | |
| total_amount | bigint | **server-computed**; amount charged |
| currency | char(3) | |
| commission_rate_bps | int | snapshot of commission (basis points) |
| client_notes | text NULL (SPII) | matter description; app-level encrypted |
| cancellation_policy_id | uuid FK cancellation_policies | snapshot reference |
| cancelled_by | uuid NULL, cancelled_at, cancellation_reason | |
| completed_at | timestamptz NULL | |
| idempotency_key | text | from client header |
| created_at, updated_at, version | | |

**Double-booking guarantee:**
```sql
ALTER TABLE bookings ADD CONSTRAINT ex_bookings_no_overlap
  EXCLUDE USING gist (lawyer_id WITH =, blocking_period WITH &&)
  WHERE (is_active_slot);
```
- An INSERT or UPDATE that would overlap an active booking fails with SQLSTATE `23P01` → API `409 BOOKING_SLOT_UNAVAILABLE`.
- Expiry job sets `status='EXPIRED', is_active_slot=false` for holds past `hold_expires_at` (and the booking create path also treats expired holds as free by running expiry for the lawyer inside the same transaction before insert).
- Unique `ux_bookings_idem (client_id, idempotency_key)`.
- Indexes: `(client_id, created_at DESC)`, `(lawyer_id, lower(scheduled_period))`, `(status, hold_expires_at) WHERE status='PENDING_PAYMENT'`.

### booking_status_history (append-only)
`id`, `booking_id FK`, `from_status`, `to_status`, `actor_type` (`CLIENT`,`LAWYER`,`ADMIN`,`SYSTEM`), `actor_id uuid NULL`, `reason text NULL`, `metadata jsonb`, `created_at`. Index `(booking_id, created_at)`.

### cancellation_policies *(added)*
`id`, `name`, `rules jsonb` (ordered tiers: `{min_hours_before, refund_bps}`), `is_default bool`, `effective_from`, `created_by`, `created_at`. Immutable once referenced (new version = new row).

### consultation_sessions *(added; module: `consultation`)*
`id`, `booking_id UNIQUE FK`, `provider` (`LIVEKIT`), `room_name UNIQUE`, `client_joined_at`, `lawyer_joined_at`, `client_left_at`, `lawyer_left_at`, `total_client_seconds`, `total_lawyer_seconds`, `ended_at`, `raw_events_count`, timestamps.

---

## 9. Payments (module: `payment`)

### payments
| Column | Type | Notes |
|---|---|---|
| id | uuid PK | |
| booking_id | uuid FK bookings | |
| payer_id | uuid FK users | |
| provider | text | `CASHFREE` (default); `RAZORPAY` on historical rows from before the gateway changed |
| provider_order_id | text UNIQUE | Cashfree `order_id` (`la_<payment id>`); `order_…` on Razorpay rows |
| provider_payment_id | text UNIQUE NULL | Cashfree `cf_payment_id`; `pay_…` on Razorpay rows |
| provider_session_id | text NULL | Cashfree `payment_session_id` for the open order (returned to the payer's app; not a secret) |
| failed_attempt_ids | text[] | Cashfree payment IDs of failed attempts already counted (each counted once; ≤ 100) |
| amount | bigint | == booking.total_amount at order creation |
| currency | char(3) | |
| status | text | `CREATED`, `AUTHORIZED`, `CAPTURED`, `FAILED`, `REFUNDED_PARTIAL`, `REFUNDED_FULL` |
| method | text NULL | upi/card/netbanking/wallet |
| gateway_fee_amount, gateway_tax_amount | bigint NULL | from provider |
| failure_code, failure_reason | text NULL | |
| captured_at | timestamptz NULL | |
| last_reconciled_at | timestamptz NULL | |
| created_at, updated_at, version | | |
Partial unique: only one non-failed payment per booking: `ux_payments_booking_live (booking_id) WHERE status <> 'FAILED'`.

### payment_events (append-only)
| Column | Type | Notes |
|---|---|---|
| id | uuid PK | |
| provider | text | |
| provider_event_id | text UNIQUE | Cashfree `x-idempotency-key` header (or `sha256_<body hash>`) → idempotency |
| event_type | text | `cashfree.payment_success_webhook`, `cashfree.payment_failed_webhook`, `cashfree.refund_status_webhook`, … |
| payment_id | uuid FK NULL | resolved after parse |
| signature_valid | bool | invalid signatures are rejected **and not stored** beyond a security log line; stored here only for valid events |
| payload | jsonb | sanitised to a whitelist (customer details, card, UPI ID, bank reference and gateway details are stripped) |
| received_at | timestamptz | |
| processed_at | timestamptz NULL | |
| processing_error | text NULL | |

### refunds
| Column | Type | Notes |
|---|---|---|
| id | uuid PK | |
| payment_id | uuid FK | |
| booking_id | uuid FK | |
| provider_refund_id | text UNIQUE NULL | Cashfree `cf_refund_id` (`rfnd_…` on Razorpay rows) |
| amount | bigint | CHECK > 0; sum of non-failed refunds ≤ payment amount (enforced in service with `SELECT … FOR UPDATE` on payment) |
| reason_code | text | `CLIENT_CANCEL`, `LAWYER_CANCEL`, `LAWYER_NO_SHOW`, `ADMIN`, `LATE_CAPTURE_CONFLICT`, `DISPUTE` |
| reason_note | text NULL | |
| status | text | `REQUESTED`, `INITIATED`, `PROCESSED`, `FAILED` |
| requested_by | uuid NULL | NULL = system |
| idempotency_key | text UNIQUE | our `refund_id` (`RF<refund id>`) sent to Cashfree; looked up before creating, so retries never refund twice |
| processed_at, failed_at, failure_reason | | |
| created_at, updated_at | | |

---

## 10. Ledger & payouts (module: `ledger`)

Double-entry: every financial event creates ≥ 2 entries that sum to zero per `journal_id`.

### ledger_accounts *(added)*
`id`, `code text UNIQUE` (e.g. `PLATFORM:CASH_CLEARING`, `PLATFORM:COMMISSION_REVENUE`, `PLATFORM:GATEWAY_FEES`, `PLATFORM:GST_PAYABLE`, `PLATFORM:REFUNDS`, `LAWYER:<lawyer_id>:PENDING`, `LAWYER:<lawyer_id>:AVAILABLE`, `LAWYER:<lawyer_id>:PAID_OUT`), `owner_type`, `owner_id NULL`, `currency`, `normal_side` (`DEBIT`/`CREDIT`), `created_at`.

### ledger_entries (append-only)
| Column | Type | Notes |
|---|---|---|
| id | uuid PK | |
| journal_id | uuid | groups balanced entries |
| account_id | uuid FK ledger_accounts | |
| direction | text | `DEBIT` / `CREDIT` |
| amount | bigint | CHECK > 0 |
| currency | char(3) | |
| event_type | text | `PAYMENT_CAPTURED`, `EARNING_RELEASED`, `REFUND`, `PAYOUT`, `ADJUSTMENT` |
| booking_id, payment_id, refund_id, payout_id | uuid NULL | references |
| idempotency_key | text | UNIQUE with (account_id) — replay-safe |
| description | text | |
| created_by | uuid NULL | admin for adjustments |
| created_at | timestamptz | |
Deferred constraint trigger verifies Σdebits = Σcredits per `journal_id` at commit. Balances via `SUM` with a materialised `ledger_balances` table updated in the same transaction (for fast reads).

### lawyer_payout_accounts *(added)*
`id`, `lawyer_id`, `account_holder_name (PII)`, `account_number_enc bytea (SPII)`, `account_last4`, `ifsc`, `bank_name`, `provider_fund_account_id` (payouts provider, per D-06), `verification_status`, `is_default`, timestamps.

### payouts
`id`, `lawyer_id FK`, `payout_account_id FK`, `amount`, `currency`, `status` (`PENDING_APPROVAL`, `APPROVED`, `PROCESSING`, `PAID`, `FAILED`, `CANCELLED`), `batch_id uuid`, `provider_payout_id NULL`, `utr text NULL`, `period_start`, `period_end`, `approved_by`, `approved_at`, `paid_at`, `failure_reason`, `idempotency_key UNIQUE`, timestamps.

---

## 11. Messaging (module: `messaging`)

### conversations
`id`, `booking_id uuid UNIQUE FK NULL` (v1 always set), `type` (`BOOKING`, `SUPPORT` reserved), `status` (`OPEN`, `READ_ONLY`, `CLOSED`), `closes_at timestamptz`, `last_message_at`, timestamps.

### conversation_participants
`conversation_id`, `user_id`, `role` (`CLIENT`, `LAWYER`), `last_read_message_id uuid NULL`, `muted bool`, `joined_at`. PK(conversation_id, user_id). Index `(user_id, conversation_id)`.

### messages
| Column | Type | Notes |
|---|---|---|
| id | uuid PK (v7 → natural ordering/cursor) | |
| conversation_id | uuid FK | |
| sender_id | uuid FK users | |
| kind | text | `TEXT`, `DOCUMENT`, `SYSTEM` |
| body | text NULL (SPII) | max 4000 chars; app-level encrypted |
| document_id | uuid FK documents NULL | |
| client_message_id | text | sender's idempotency key; UNIQUE(conversation_id, sender_id, client_message_id) |
| edited_at, deleted_at | timestamptz NULL | |
| created_at | | |
Index `(conversation_id, id DESC)`.

---

## 12. Documents (module: `document`)

### documents
| Column | Type | Notes |
|---|---|---|
| id | uuid PK | |
| owner_id | uuid FK users | uploader |
| booking_id | uuid FK NULL | context; access = booking participants |
| context | text | `BOOKING`, `MESSAGE`, `SUPPORT_TICKET` |
| support_ticket_id | uuid NULL | |
| object_key | text UNIQUE | `docs/{yyyy}/{mm}/{uuid}` — no user-provided names in keys |
| original_filename | text (PII) | sanitised; returned only via Content-Disposition |
| mime_type | text | allowlist |
| size_bytes | bigint | ≤ 20 MB |
| sha256 | bytea NULL | |
| status | text | `PENDING_UPLOAD`, `UPLOADED`, `SCANNING`, `AVAILABLE`, `QUARANTINED`, `DELETED` |
| scan_result | text NULL | |
| retention_until | timestamptz NULL | |
| created_at, updated_at, deleted_at | | |

### document_access_logs (append-only)
`id`, `document_id FK`, `actor_id FK users`, `actor_role`, `action` (`UPLOAD_URL_ISSUED`, `DOWNLOAD_URL_ISSUED`, `DELETED`, `ADMIN_VIEW`), `reason text NULL` (required for admin), `ip inet`, `user_agent`, `created_at`. Index `(document_id, created_at)`.

---

## 13. Reviews (module: `review`)

### reviews
| Column | Type | Notes |
|---|---|---|
| id | uuid PK | |
| booking_id | uuid **UNIQUE** FK bookings | one review per booking (DB-enforced) |
| client_id | uuid FK users | |
| lawyer_id | uuid FK lawyer_profiles | |
| rating | smallint | CHECK 1–5 |
| comment | text NULL | max 2000 |
| status | text | `VISIBLE`, `HIDDEN_PENDING_REVIEW`, `HIDDEN`, `DELETED` |
| lawyer_response | text NULL | |
| lawyer_responded_at | timestamptz NULL | |
| moderated_by, moderated_at, moderation_reason | | |
| editable_until | timestamptz | |
| created_at, updated_at | | |
Eligibility (service layer, inside TX with `FOR SHARE` on booking): booking.status = `COMPLETED`, booking.client_id = caller, within review window.
Index `(lawyer_id, status, created_at DESC)`.

### review_reports
`id`, `review_id FK`, `reporter_id FK users`, `reason_code` (`SPAM`, `ABUSIVE`, `FALSE_INFO`, `PRIVACY`, `OTHER`), `details`, `status` (`OPEN`, `ACTIONED`, `DISMISSED`), `resolved_by`, `resolved_at`, `created_at`. UNIQUE(review_id, reporter_id).

---

## 14. Notifications (module: `notification`)

### notifications
`id`, `user_id FK`, `type` (e.g. `BOOKING_CONFIRMED`), `title`, `body`, `data jsonb` (deep-link params; no sensitive content), `channels text[]`, `read_at NULL`, `created_at`. Index `(user_id, created_at DESC)`, partial `(user_id) WHERE read_at IS NULL`.

### notification_devices
`id`, `user_id FK`, `platform` (`ANDROID`, `IOS`), `fcm_token text UNIQUE`, `device_id`, `app_version`, `last_seen_at`, `revoked_at NULL`, timestamps. Token removed on logout and when FCM reports unregistered.

### notification_deliveries *(added)*
`id`, `notification_id NULL`, `user_id`, `channel` (`PUSH`, `EMAIL`, `SMS`), `template_code`, `provider_message_id`, `status` (`QUEUED`, `SENT`, `DELIVERED`, `FAILED`), `error`, `created_at`, `updated_at`. Recipient address is **not** stored (only user ID).

### notification_templates *(added)*
`code` PK, `channel`, `locale`, `subject`, `body` (Go `text/template`), `version`, `is_active`, timestamps. (DLT template IDs for Indian SMS stored here.)

---

## 15. Support (module: `support`)

### support_tickets
`id`, `reference UNIQUE` (`LA-ST-…`), `requester_id FK users`, `booking_id NULL`, `category` (`BOOKING`, `PAYMENT`, `REFUND`, `ACCOUNT`, `LAWYER_CONDUCT`, `TECHNICAL`, `OTHER`), `subject`, `status` (`OPEN`, `PENDING_CUSTOMER`, `PENDING_INTERNAL`, `RESOLVED`, `CLOSED`), `priority` (`LOW`..`URGENT`), `assigned_to NULL`, `first_response_at`, `resolved_at`, `sla_due_at`, timestamps.

### support_ticket_messages *(added)*
`id`, `ticket_id FK`, `author_id FK`, `is_internal_note bool`, `body`, `document_id NULL`, `created_at`.

---

## 16. Audit & settings

### audit_logs (module: `audit`, append-only)
| Column | Type | Notes |
|---|---|---|
| id | uuid PK | |
| occurred_at | timestamptz | |
| actor_id | uuid NULL | NULL = system |
| actor_roles | text[] | |
| actor_ip | inet NULL | |
| action | text | e.g. `lawyer.verification.approved`, `refund.created`, `auth.login.failed`, `admin_user.role_granted`, `document.admin_viewed` |
| resource_type, resource_id | text, uuid | |
| outcome | text | `SUCCESS`, `DENIED`, `FAILURE` |
| reason | text NULL | operator-provided justification |
| changes | jsonb NULL | before/after diff with sensitive fields redacted |
| request_id | text | correlation |
Partitioned monthly by `occurred_at` (declarative partitioning). DB role used by the app has INSERT/SELECT only. Exported daily to S3 (Object Lock, compliance mode) for tamper evidence.

### platform_settings *(added; module: `admin`)*
`key text PK`, `value jsonb`, `is_financial bool`, `updated_by`, `updated_at`, `version`. Changes audited.

---

## 17. Search read model (module: `search`)

### lawyer_search_index *(added)*
Denormalised row per searchable lawyer, rebuilt on events (profile/services/availability/review changes):
`lawyer_id PK`, `display_name`, `city`, `state`, `location geography`, `category_ids uuid[]`, `language_codes text[]`, `modes text[]`, `min_price bigint`, `max_price bigint`, `experience_years`, `rating_avg`, `rating_count`, `next_available_at timestamptz`, `gender`, `is_featured`, `search_document tsvector`, `updated_at`.
Indexes: GIN on `search_document`, GIN on `category_ids`, `language_codes`; GIN trigram on `display_name`; GIST on `location`; btree on `min_price`, `rating_avg`, `next_available_at`.

---

## 18. Data lifecycle

| Data | Retention | Deletion method |
|---|---|---|
| User PII on account deletion | 30-day grace, then anonymise (name → "Deleted user", phone/email nulled, avatar deleted) | job |
| Bookings, payments, refunds, ledger, payouts | ≥ 8 years (tax/accounting) — **confirm with CA** | never deleted; PII detached |
| Messages & booking documents | configurable (default: 1 year after booking completion, or on deletion of both parties) — **confirm with counsel** | hard delete object + row tombstone |
| Lawyer verification documents | while account active + 3 years | |
| Audit logs | 7 years (S3 Glacier after 1 year) | |
| Refresh tokens | purge 30 days after expiry | job |
| payment_events payloads | 2 years, then payload nulled | job |

## 19. Migration strategy
- `golang-migrate` numbered SQL files, every migration with `down` (except irreversible data migrations, documented).
- Expand → migrate → contract for breaking changes; migrations must be backward-compatible with the previous deployed version (rolling deploys).
- No long locks: `CREATE INDEX CONCURRENTLY` in non-transactional migrations; `NOT VALID` then `VALIDATE CONSTRAINT`.
- Reference data (roles, permissions, languages, initial categories) seeded via idempotent migrations; **no fake/demo data in production**. Local dev fixtures live separately under `backend/testdata/` and are never loaded in staging/prod.
