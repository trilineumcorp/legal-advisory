# Database

Status: **Implemented in Phase 3** (migrations `000001`–`000013`); permissions seeded in Phase 5 (`000014`); client profile details in Phase 6 (`000015`); lawyer onboarding in Phase 7 (`000016`); catalogue completion and pricing settings in Phase 8 (`000017`); lawyer discovery in Phase 9 (`000018`); availability engine in Phase 10 (`000019`); booking engine in Phase 11 (`000020`); payments in Phase 12 (`000021`)
Engine: PostgreSQL 16 with `pgcrypto`, `citext`, `btree_gist`, `pg_trgm` and `postgis`.

| Document | Use it for |
|---|---|
| This file | Conventions, integrity guarantees, index rationale, commands, operations |
| [DATABASE_SCHEMA.md](DATABASE_SCHEMA.md) | Every table, column, constraint, index and trigger. Generated from the live schema |
| [DATABASE_DESIGN.md](DATABASE_DESIGN.md) | The original Phase 1 design. Section 9 below lists where the implementation differs |

---

## 1. Layout

44 tables in 12 migrations, plus 1 seed migration. Each table has exactly one owning backend module (`backend/internal/<module>`).

| Migration | Tables |
|---|---|
| `000001_init` | Extensions; `set_updated_at()` and `forbid_mutation()` helpers |
| `000002_identity` | users, roles, permissions, role_permissions, user_roles, refresh_tokens, admin_users, client_profiles, user_settings |
| `000003_catalog` | legal_categories, legal_services |
| `000004_lawyers` | lawyer_profiles, lawyer_verifications, lawyer_documents, lawyer_practice_areas, lawyer_languages, lawyer_services |
| `000005_availability` | lawyer_availability, lawyer_time_slots |
| `000006_bookings` | cancellation_policies, bookings, booking_status_history, consultation_sessions |
| `000007_payments` | payments, payment_events, refunds |
| `000008_reviews` | reviews, review_reports |
| `000009_support_documents_chat` | support_tickets, documents, document_access_logs, support_ticket_messages, conversations, conversation_participants, messages |
| `000010_notifications` | notifications, notification_devices, notification_templates, notification_deliveries |
| `000011_ledger_payouts` | lawyer_payout_accounts, payouts, ledger_entries |
| `000012_audit_settings` | audit_logs (monthly partitions), platform_settings |
| `000013_seed_reference_data` | Seed: 5 roles, 12 categories with 36 subcategories, 19 service templates |
| `000014_seed_permissions` | Seed: 29 staff permissions and the role-to-permission matrix |
| `000015_client_profile_details` | Client address (line1/line2/PIN code/country), avatar timestamp, `ACCOUNT_DELETION_REQUESTED` revoke reason |
| `000016_lawyer_onboarding` | Lawyer onboarding: MORE_INFORMATION_REQUIRED status, 13 onboarding steps, consultation modes and practice states, document file names and one current document per type, decision attribution, and the verification transition trigger |
| `000017_catalog_pricing` | Reference data: the Documentation, Immigration and Other categories with a service each, product display names for six categories (only where still unedited), and the `pricing.*` platform settings |
| `000018_lawyer_discovery` | Directory search: generated `search_vector` with GIN index, partial indexes for each filter and sort, the `discovery_active_users` and `discovery_active_services` read views, and the trigger that keeps `rating_avg`/`rating_count` in step with visible reviews |
| `000019_availability_engine` | `lawyer_date_overrides` (custom hours or blocked dates), `public_holidays` (with fixed-date national holidays for 2026–2027), `slot_interval_minutes` and `observe_public_holidays` on lawyer profiles, and the default cancellation policy |
| `000020_booking_engine` | Booking state machine with 12 statuses (trigger + `booking_transition_allowed`), lawyer acceptance, rescheduling and refund columns, checks tying each status to its data, the overlap constraint over every status that holds time, and expiry/refund indexes |
| `000021_payments` | Payment statuses CREATED, AUTHORIZED, CAPTURED, FAILED, REFUND_PENDING, REFUNDED with their transitions; `refunded_amount` and `failed_attempts`; one open order per booking (`ux_payments_booking_open`); provider payment, order and refund IDs on `payment_events`; refund reasons BOOKING_REFUND and DUPLICATE_PAYMENT; refund-pending index (see PAYMENTS.md) |

```
users ─┬─< user_roles >── roles ─< role_permissions >── permissions
       ├─< refresh_tokens          ├── admin_users (staff)      ├── client_profiles / user_settings
       └── lawyer_profiles ─┬─< lawyer_verifications ─< lawyer_documents
                            ├─< lawyer_practice_areas >── legal_categories ─< legal_services
                            ├─< lawyer_languages                                   │
                            ├─< lawyer_services >──────────────────────────────────┘
                            ├─< lawyer_availability, lawyer_time_slots
                            ├─< lawyer_payout_accounts ─< payouts
                            └─< bookings >── users (client)
                                   ├─< booking_status_history     ├── consultation_sessions
                                   ├─< payments ─< payment_events ├── reviews ─< review_reports
                                   │      └─< refunds             ├── conversations ─< conversation_participants ─< messages
                                   ├─< documents ─< document_access_logs
                                   └─< support_tickets ─< support_ticket_messages
ledger_entries >── lawyer_profiles, bookings, payments, refunds, payouts
notifications, notification_devices, notification_deliveries >── users;  notification_templates
audit_logs (no FKs, partitioned by month);  platform_settings
```

## 2. Conventions

| Topic | Rule |
|---|---|
| Primary keys | `uuid`. The application generates UUIDv7, which is time-ordered and index-friendly. `gen_random_uuid()` is the default fallback. Pure link tables use composite keys of their foreign keys: user_roles, role_permissions, lawyer_practice_areas, lawyer_languages, conversation_participants. `audit_logs` is keyed by `(id, occurred_at)` because partitioned tables must include the partition key. |
| Timestamps | `timestamptz` (UTC). Mutable tables have `created_at` and `updated_at`, and the `trg_updated_at` trigger maintains `updated_at`. Link tables use `granted_at` or `joined_at`. Append-only tables have only `created_at`, or `occurred_at` and `received_at`. |
| Soft delete | `deleted_at` exists only where history must survive deletion: users, lawyer_profiles, lawyer_services, legal_categories, legal_services, reviews, documents, messages and lawyer_payout_accounts. A CHECK ties `deleted_at` to the status or active flag. Uniqueness indexes are partial (`WHERE deleted_at IS NULL`) so identifiers become reusable. |
| Status fields | `text` + `CHECK (status IN (...))`. This is easier to evolve than Postgres enums. Booking and payment transitions are enforced by triggers. |
| Money | `bigint` paise + `currency char(3)`, with `CHECK (currency = 'INR')` in v1. Never floats. |
| Naming | `ux_` unique, `ix_` index, `ck_` check, `fk_` composite foreign key, `ex_` exclusion constraint, `trg_` trigger. |
| Optimistic locking | `version integer` on rows edited by people: users, profiles, services, bookings, payments, settings. |
| Sensitive data | The application encrypts these before storing: `bookings.client_notes_enc`, `messages.body_enc`, `admin_users.mfa_secret_enc`, `lawyer_payout_accounts.account_number_enc`. Refresh tokens are stored only as SHA-256 hashes. Passwords must be argon2id PHC strings, enforced by a CHECK. |
| Transactions | Every migration file is wrapped in `BEGIN`/`COMMIT`. A unit test enforces this. |

## 3. Integrity guarantees

The application validates input too, but these rules hold even if application code is wrong. Each one is proven by a test in `backend/tests/schema_test.go`.

| Guarantee | Mechanism | Test |
|---|---|---|
| **No double booking** | Application: per-lawyer `pg_advisory_xact_lock` plus an exact slot re-check in the booking transaction (Phase 10, see AVAILABILITY.md). Database: `ex_bookings_no_overlap`, a GiST exclusion on `(lawyer_id, blocking_period)` for active statuses (PENDING_PAYMENT, CONFIRMED, IN_PROGRESS). The losing concurrent insert gets SQLSTATE `23P01`. Back-to-back `[)` ranges are allowed. Cancelled, expired and finished bookings free the slot. | `TestDoubleBookingIsImpossibleUnderConcurrency` (12 parallel transactions, exactly 1 succeeds), `TestBookingSlotRules`, `TestConcurrentBookingOfTheSameSlot` (API races), `TestDatabaseRejectsOverlapWithoutTheAppLock` |
| Booking service belongs to the booked lawyer | Composite FK `(lawyer_service_id, lawyer_id)` → `lawyer_services(id, lawyer_id)` | `TestBookingSlotRules` |
| Only client accounts book | Trigger `check_user_account_type('CLIENT')` | `TestBookingSlotRules` |
| **Server-computed, immutable price** | `ck_bookings_total` requires `total = price + fee + tax`. `trg_bookings_immutable_terms` forbids changing parties, schedule or money after insert. | `TestBookingMoneyAndStateMachine` |
| Booking state machine | `booking_transition_allowed()` with `trg_bookings_transition` (rewritten in 000020: 12 statuses, see BOOKINGS.md). New bookings start in PENDING. Paid statuses need `paid_at`; refunds need an amount; reschedule proposals exist only in RESCHEDULE_REQUESTED; the time changes only by an accepted reschedule, keeping the length. | `TestBookingMoneyAndStateMachine`, `TestBookingStateMachineMatchesDatabase` |
| **Payment equals booking total; payer is the client** | Trigger `trg_payments_match_booking`. Composite FK `(booking_id, payer_id)` → `bookings(id, client_id)`. | `TestPaymentsIntegrity` |
| One open order (CREATED/AUTHORIZED) per booking; status never moves backwards | Partial unique `ux_payments_booking_open` (000021); `trg_payments_transition` | `TestPaymentsIntegrity` |
| **Webhook idempotency** | `ux_payment_events_provider_event (provider, provider_event_id)`. Events are immutable; only processing fields may change, and the payload may be nulled. | `TestPaymentsIntegrity` |
| **Refunds ≤ captured amount**, even concurrently | `trg_refunds_total` locks the payment row (`FOR UPDATE`) and sums non-failed refunds. A composite FK ties the refund's booking to the payment's booking. | `TestRefundsCannotExceedCapturedAmount` |
| **Review only for a completed booking, by its client, once** | Trigger `trg_reviews_booking_completed`. Composite FK `(booking_id, client_id, lawyer_id)` → bookings. `ux_reviews_booking`. | `TestReviewsRequireCompletedBookingAndAreUnique` |
| Chat sender is a participant | Composite FK `(conversation_id, sender_id)` → `conversation_participants` | `TestChatSenderMustBeParticipant` |
| **Ledger journals balance** | Deferred constraint trigger `trg_ledger_entries_balanced` checks Σdebit = Σcredit per journal at COMMIT. Lawyer accounts require `lawyer_id`. Entries are append-only. Idempotency is `UNIQUE NULLS NOT DISTINCT (idempotency_key, account, direction, lawyer_id)`. | `TestLedgerJournalsMustBalance` |
| Payout four-eyes rule; correct bank account | `ck_payouts_four_eyes` requires approver ≠ creator. Composite FK `(payout_account_id, lawyer_id)`. | `TestPayoutSeparationOfDuties` |
| Lawyer service within template bounds | `trg_lawyer_services_template` checks mode, duration and price range | `TestLawyerServiceMustRespectTemplate` |
| Availability rules do not overlap | `ex_lawyer_availability_no_overlap` on weekday, minute range and effective dates. Same-kind overrides are covered by `ex_lawyer_time_slots_no_overlap`. | `TestAvailabilityRulesCannotOverlap` |
| Roles match account type | `trg_user_roles_match_account` allows staff roles only on STAFF accounts and CLIENT/LAWYER roles only on matching accounts | `TestRolesMustMatchAccountType` |
| Active staff must have MFA | `ck_admin_users_active_requires_mfa` | `TestRolesMustMatchAccountType` |
| Category tree ≤ 2 levels | `trg_legal_categories_depth` | `TestCategoryDepthIsLimited` |
| **Lawyer verification workflow** | `lawyer_verification_transition_allowed()` with `trg_lawyer_profiles_verification_transition` (migration 000016). New profiles start in DRAFT. Only submit, start-review, approve, request-information, reject, suspend and reinstate moves are possible, so no code path can jump to APPROVED. | `TestLawyerStatusTransitionsEnforcedByDatabase` |
| Verification decisions are attributable | `ck_lawyer_verifications_decided` requires `decided_at` and `decided_by` on a decision, and a reason of 10–2000 characters for MORE_INFORMATION_REQUIRED and REJECTED | `TestLawyerVerificationMoreInformationAndRejection` |
| One current document per type | `ux_lawyer_documents_current (lawyer_id, doc_type)` over live statuses, except OTHER | `TestLawyerDocuments` |
| In-person consultations need an office | `ck_lawyer_profiles_in_person_office` | `TestLawyerSectionValidation` |
| One schedule per lawyer and date | `ux_lawyer_date_overrides (lawyer_id, date)`; `ck_lawyer_date_overrides_hours` ties CUSTOM to non-empty hours and BLOCKED to none | `TestAvailabilityDatesBlocksAndHolidays` |
| Blocked slots never overlap | `ex_lawyer_time_slots_no_overlap` | `TestAvailabilityDatesBlocksAndHolidays` |
| Lawyer rating matches visible reviews | `trg_reviews_refresh_lawyer_rating` recomputes `rating_avg` and `rating_count` on every review insert, rating or status change and delete | `TestLawyerPublicReviews` |
| Append-only evidence | `forbid_mutation()` on ledger_entries and audit_logs, which is cloned to every partition. Guard triggers on booking_status_history, document_access_logs and payment_events allow only the actor-ID anonymisation or processing updates. | `TestAuditLogsArePartitionedAndAppendOnly`, `TestBookingMoneyAndStateMachine` |
| Staff document access has a reason | `ck_document_access_logs_reason` | Covered by the schema; tested with the documents feature |

Error codes the application maps:

| SQLSTATE | Meaning | API mapping |
|---|---|---|
| `23P01` | Exclusion violation, such as a slot taken | `409 BOOKING_SLOT_UNAVAILABLE` |
| `23505` | Unique violation | `409 CONFLICT` or an idempotent replay |
| `23503` | Foreign key violation | `404` or `422` depending on context |
| `23514` | Check violation, including rule triggers | `422 VALIDATION_FAILED`. Unexpected ones are logged as bugs. |
| `42501` | Append-only or immutable rule | `500`. This is always a bug. |

## 4. Indexes by query

Every index serves a known query. Partial indexes keep hot ones small.

| Query | Index |
|---|---|
| Login by phone or email | `ux_users_phone`, `ux_users_email` (partial, not deleted) |
| Admin user search and list | `ix_users_full_name_trgm` (GIN trigram), `ix_users_type_status_created` |
| Account deletion job | `ix_users_pending_deletion` |
| Refresh rotation, logout-all, reuse detection, purge | `ux_refresh_tokens_hash`, `ix_refresh_tokens_user_active`, `ix_refresh_tokens_family`, `ix_refresh_tokens_expires` |
| Discovery: approved lawyers by city, distance, name and rating | `ix_lawyer_profiles_discoverable_city` (on `lower(city)` since 000018), `ix_lawyer_profiles_discoverable_location` (GiST), `ix_lawyer_profiles_display_name_trgm`, `ix_lawyer_profiles_rating` |
| Discovery: text search, state, experience and newest sorts (000018) | `ix_lawyer_profiles_search` (GIN on the generated `search_vector`), `ix_lawyer_profiles_practice_states` (GIN), `ix_lawyer_profiles_experience`, `ix_lawyer_profiles_verified_at`; all partial on APPROVED |
| Discovery: matching services per lawyer (type and fee filters, fee sorts) | `ix_lawyer_services_lawyer_mode_price` (partial on active) |
| Slot computation: weekly rules | `ix_lawyer_availability_lawyer` |
| Discovery filters by category and language | `ix_lawyer_practice_areas_category`, `ix_lawyer_languages_language` |
| Price filter and lawyer's services | `ix_lawyer_services_template_price`, `ix_lawyer_services_lawyer_active` |
| Category tree; templates per category | `ix_legal_categories_parent_sort`, `ix_legal_services_category` |
| Verification queue (FIFO) and "assigned to me" | `ix_lawyer_verifications_queue`, `ix_lawyer_verifications_assignee` |
| Slot computation: overrides and bookings in a time range | GiST indexes behind `ex_lawyer_time_slots_no_overlap` and `ex_bookings_no_overlap` |
| Client and lawyer booking history | `ix_bookings_client_start`, `ix_bookings_lawyer_start` |
| Hold expiry, reminders, auto-complete jobs | `ix_bookings_hold_expiry`, `ix_bookings_active_start`, `ix_bookings_active_end` |
| Payment reconciliation; refunds in flight | `ix_payments_unsettled`, `ix_refunds_in_flight` |
| Webhook worker | `ix_payment_events_unprocessed` |
| Lawyer profile reviews; moderation queues | `ix_reviews_lawyer_visible`, `ix_reviews_pending_moderation`, `ix_review_reports_open` |
| Chat history (cursor) and inbox | `ix_messages_conversation (conversation_id, created_at DESC, id DESC)`, `ix_conversation_participants_user` |
| Notification inbox and unread badge | `ix_notifications_user_created`, `ix_notifications_user_unread` |
| Push fan-out | `ix_notification_devices_user_active` |
| Lawyer balances and statements | `ix_ledger_entries_lawyer_account` |
| Support queue and "my tickets" | `ix_support_tickets_queue`, `ix_support_tickets_assignee`, `ix_support_tickets_requester` |
| Audit viewer by actor, resource or action | `ix_audit_logs_actor`, `ix_audit_logs_resource`, `ix_audit_logs_action`, partitioned by month |

Some "who did this" foreign keys deliberately have no index: `cancelled_by`, `approved_by`, `moderated_by`, `decided_by`, `granted_by`, `created_by` and `updated_by`. They point at `users`, which are anonymised rather than deleted. Indexing them would slow writes on hot tables without helping any query. Add an index if a feature starts filtering by one of them.

## 5. Seed data

`000013_seed_reference_data` inserts only production reference data:

- **Roles:** CLIENT, LAWYER, SUPPORT, ADMIN, SUPER_ADMIN.
- **Legal categories:** 12 practice areas with 36 subcategories, based on Indian legal practice.
- **Service templates:** 19 consultation and document-review templates with allowed modes and durations.

Inserts use `ON CONFLICT DO NOTHING`, so later admin edits are never overwritten. The template price bounds of ₹299–₹25,000 for consultations and ₹499–₹50,000 for document reviews are **placeholders** pending the pricing decision D-03.

No users, lawyers, bookings or other personal data are seeded. These were not seeded either and are created in the phases that use them:
- **Permissions and role-permission links:** seeded in Phase 5 by `000014_seed_permissions`: 29 permissions, with SUPER_ADMIN holding all, ADMIN 24 and SUPPORT 9, following SECURITY.md §3.1.
- **Cancellation policies and platform settings:** created by an admin or a later migration.
- **Notification templates:** added with the notifications phase.

## 6. Commands

From `backend/`. The tool reads `MIGRATE_DATABASE_URL`, falling back to `DATABASE_URL`, from the environment or from `backend/.env`.

```bash
docker compose up -d                      # from the repo root (Postgres on localhost:55432)

go run ./cmd/migrate status               # current vs latest version
go run ./cmd/migrate up                   # apply all pending migrations
go run ./cmd/migrate up 1                 # apply the next one
go run ./cmd/migrate down 1               # roll back the last one
go run ./cmd/migrate down all             # roll back everything (refused outside development/test)
go run ./cmd/migrate goto 7               # move to a specific version
go run ./cmd/migrate force 7              # clear a dirty state after fixing a failed migration
go run ./cmd/migrate create add_x_to_y    # new NNNNNN_add_x_to_y.{up,down}.sql pair

go run ./cmd/dbdoc                        # regenerate docs/DATABASE_SCHEMA.md
go test -tags integration ./tests/...     # schema tests (needs TEST_DATABASE_URL)
```

The same commands are available as Makefile targets: `migrate-up`, `migrate-down`, `migrate-status`, `migrate-new`, `db-doc`, `db-reset` and `test-integration`.

- **Embedded migrations:** the SQL files are compiled into the binary (`backend/migrations/embed.go`). Deployments run the same files as development, as a one-off task before the API is updated.
- **Rolling back outside development:** this requires `MIGRATE_CONFIRM_DOWN=yes`. `down all` is always refused there.
- **Integration tests:** they create a throwaway database (`la_test_<random>`) on the `TEST_DATABASE_URL` server, migrate it, and drop it afterwards. That account must be allowed to `CREATE DATABASE`.

## 7. Writing migrations

1. Use `migrate create`, which numbers the files and wraps them in `BEGIN`/`COMMIT`. Every up needs a working down.
2. **Expand, migrate, contract.** Each migration must work with the previously deployed API version, because deploys are rolling. Add nullable columns or columns with defaults first, backfill, then tighten.
3. **Avoid long locks.** Use `CREATE INDEX CONCURRENTLY` (in a migration without `BEGIN`/`COMMIT`, with a comment explaining why). Add constraints as `NOT VALID`, then `VALIDATE CONSTRAINT` separately.
4. **Name tables to the conventions.** Add the table to the catalogue in `cmd/dbdoc` and regenerate `DATABASE_SCHEMA.md`, or CI fails. Attach `attach_updated_at_trigger()` when the table has `updated_at`.
5. **Test new rules.** Add a test to `tests/schema_test.go` for every new integrity rule.

## 8. Operations

- **Audit log partitions:** monthly partitions exist for the current month plus 12. `migrate deploy` calls `ensure_audit_log_partition` for the current month and the next 12 on every deploy, as the owner. `audit_logs_default` catches stray rows and should stay empty, so alert if it does not. Old partitions are archived with `DETACH PARTITION`, then exported to S3 Object Lock.
- **Extensions in production (Railway):** `postgis`, `btree_gist`, `pg_trgm`, `citext` and `pgcrypto` need the PostGIS database (Railway's PostGIS template, image `postgis/postgis:16-3.5`); Railway's plain Postgres image lacks PostGIS. Migrations run as the template's owner account. The down migration of `000001` leaves extensions installed, because they are database-wide.
- **Roles** (migration `000030_db_roles`):
  - **The schema owner** (`app_migrate` when deployed) runs migrations and the partition job. It needs CREATEROLE the first time, unless infrastructure creates `app_rw` and `app_ro` in advance.
  - **`app_rw`** (NOLOGIN group) is for the API and worker. It has DML only: no DDL, nothing on `schema_migrations` beyond SELECT, and no UPDATE, DELETE or TRUNCATE on any table with an append-only trigger, including every `audit_logs` partition (`ensure_audit_log_partition` revokes these on new partitions too).
  - **`app_ro`** (NOLOGIN group) is for reporting, SELECT only.
  - Default privileges give tables from later migrations the same grants. A new append-only table must revoke UPDATE, DELETE and TRUNCATE from `app_rw` in its own migration; `tests/db_roles_test.go` fails if it does not.
  - **Login roles.** On Railway, the pre-deploy command `migrate deploy` creates (or re-passwords) the API's login from `DATABASE_URL` as a member of `app_rw` only, and refuses an over-privileged role. The self-hosted stack creates it in its init script. Passwords are never in source.
  - **Startup check.** Outside development and test, the API refuses to start if its login is a superuser, the schema owner, can create objects in `public`, can create roles or bypasses row-level security (`database.RequireLeastPrivilege`).
  - **Tests.** The integration tests run the API as a member of `app_rw`.
- **Retention jobs** (see DATABASE_DESIGN §18) null `payment_events.payload` after 2 years, purge expired refresh tokens and old notifications, and delete documents past `retention_until`.

## 9. Differences from the Phase 1 design

| Design (DATABASE_DESIGN.md) | Implementation | Reason |
|---|---|---|
| `languages` master table | `lawyer_languages.language_code` validated as an ISO 639 code | No seed data is allowed beyond roles, categories and services |
| `ledger_accounts` table | Fixed `ledger_entries.account` values plus `lawyer_id` | Same; also simpler balance queries |
| `ledger_balances` table | Balances computed with `SUM` over `ix_ledger_entries_lawyer_account` | Add a materialised balance table when volume requires it |
| `lawyer_search_index` read model | Indexes on the source tables | Build the read model with the discovery phase if query plans need it |
| `bookings.is_active_slot` column | Exclusion constraint predicate on `status` | One source of truth |
| `bookings.cancellation_policy_id NOT NULL` | Nullable FK plus a required `cancellation_policy_snapshot` | Bookings keep their exact terms even without a policy row |
| `messages.body text` | `messages.body_enc bytea` | Makes application-level encryption explicit |
| Weekday 0–6 | ISO weekday 1–7 | Matches `EXTRACT(isodow)` |
| `users.primary_role` | `users.account_type` (CLIENT, LAWYER, STAFF) plus `user_roles` | The account type drives routing and role consistency |
| Not in design | `cancellation_policies` rules immutable; booking and payment state machines and immutable booking terms in triggers; refund cap trigger | Enforce money rules in the database |
