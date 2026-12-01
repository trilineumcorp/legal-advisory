# Testing

How the platform is tested, how to run each suite, and what the testing phase (Phase 27, November 2026) found and fixed. Every suite below passes on the current tree. No test is skipped or disabled to make it pass.

## 1. Results

| Suite | Count | Result | Command |
|---|---|---|---|
| Backend unit tests | 160 tests in 35 packages | Pass, also under the race detector | `go test ./...` |
| Backend integration tests (database, API, authorization, concurrency, payments, webhooks, bookings) | 184 tests, including the 10 end-to-end scenarios | Pass, also under the race detector | `go test -tags integration ./tests/` |
| Flutter unit and widget tests | 308 | Pass | `flutter test` |
| Flutter integration tests | 6 journeys | Pass headless, and on an Android emulator (Pixel 9, API 36) | `flutter test integration_test -d <device>` |
| Admin unit tests | 68 in 10 files | Pass | `npm test` |
| Admin component tests | 22 in 4 files | Pass | `npm test` |
| Admin build test | type-check and production build | Pass | `npm run check` |

Static checks pass too:
- **Backend:** golangci-lint (0 issues), OpenAPI lint.
- **Flutter:** `flutter analyze`, `dart format`.
- **Admin:** Prettier, ESLint, `tsc`.

## 2. Backend

All integration tests use a throwaway PostgreSQL database created from `TEST_DATABASE_URL`, migrated to the latest version, and dropped at the end, together with Redis and MinIO from `docker compose`. **The API under test connects as a member of `app_rw`**, the least-privilege role it uses when deployed, so a query that needs more than row access fails in tests. Fixtures use the schema owner.

Only the outside world is faked:
- **Cashfree:** `pkg/cashfree/cashfreetest`. It enforces Cashfree's order and refund rules, signs webhooks with the real algorithm (timestamp + raw body), and can be taken down or slowed to force timeouts.
- **LiveKit room API and webhooks:** signed like LiveKit.
- **FCM:** a fake server.
- **ClamAV:** a fake clamd speaking the real protocol.
- **SMS:** a capturing sender.

| Kind | Where |
|---|---|
| Unit | `internal/*/…_test.go`, `pkg/*/…_test.go` (state machines, pricing, slot algorithm, tokens, crypto, validation, middleware, logging redaction) |
| Repository and database | `tests/schema_test.go` (every constraint and trigger), `tests/db_roles_test.go` (least privilege), migration round trip |
| API | every module's `tests/*_test.go` drives the real router over HTTP; `tests/openapi_test.go` checks every route and error code is in the contract |
| Authorization | `tests/auth_test.go`, `staff_test.go`, `console_test.go`, per-module access tests (404 for other users' records, 403 for missing permissions) |
| Concurrency | `TestConcurrentBookingOfTheSameSlot`, `TestConcurrentBookingActions`, `TestConcurrentCapturesOfTwoOrders`, `TestConcurrentPaymentRequestsAndWebhooks`, refunds racing the captured total, and the end-to-end races below |
| Payments and webhooks | `tests/payments_test.go`, `earnings_test.go`, `pkg/cashfree` (Cashfree orders and sessions, success, failure, user drop, pending, webhook signatures, duplicate webhooks, API timeouts, network interruption, reconciliation, refunds, historical Razorpay rows, ledger) |
| Bookings | `tests/bookings_test.go`, `availability_test.go` (state machine against the database, cancellation policy, reschedule, expiry) |

### End-to-end scenarios (`backend/tests/e2e_test.go`)

Each scenario drives a whole journey through the HTTP API, with payments, consultations, documents, storage and virus scanning all configured.

| # | Scenario | Test | What it proves |
|---|---|---|---|
| 1 | Client registration → login → search → lawyer → service → slot → payment → confirmation → consultation → completion → review | `TestE2EClientJourney` | OTP registration and password sign-in; search by city and category; the server sets the price (a client price field is refused); a held slot disappears from availability; checkout plus a signed webhook confirms the booking; the lawyer accepts; the consultation cannot be joined early; both parties get separate LiveKit tokens and attendance is recorded; the lawyer ends it and the booking is COMPLETED with exactly the expected status history; the client reviews once (the lawyer cannot), and the review appears publicly. |
| 2 | Lawyer registration → onboarding → document upload → submit → admin approval → discoverable | `TestE2ELawyerOnboardingToDiscovery` | Every onboarding step; three documents uploaded through presigned URLs, then type-checked and virus-scanned to AVAILABLE; hidden while a draft and while under review; support staff cannot review or approve; the admin's approval is audited; the lawyer then appears in search and on a public profile (office address withheld) and can be booked at their own price. |
| 3 | Payment failure | `TestE2EPaymentFailure` | A declined payment leaves the booking unpaid, the lawyer unable to accept and the slot still held. A valid signature for a failed payment confirms nothing. A retry reuses the same order (no second charge) and confirms. A hold never paid expires and frees the slot. |
| 4 | Client cancellation | `TestE2EClientCancellation` | Strangers cannot cancel. More than 24 h ahead the refund is full; it is sent to Cashfree exactly once, and the booking becomes REFUNDED and the slot free again. 10 h ahead the refund is half; within 2 h there is none. |
| 5 | Lawyer cancellation | `TestE2ELawyerCancellation` | Another lawyer cannot cancel; a reason is required; even 30 minutes before the start the client gets a full refund; the consultation never opens. |
| 6 | Refund | `TestE2ERefund` | A declined paid booking is refunded in full. A refund still pending at Cashfree is never sent twice. `REFUND_STATUS_WEBHOOK` settles it, and a redelivery changes nothing. The client sees the refunded amount, and each step is audited. |
| 7 | Two users book the same slot at once | `TestE2ESimultaneousBookingOfOneSlot` | Five rounds of two simultaneous requests: always exactly one booking, the other gets 409 `BOOKING_SLOT_UNAVAILABLE`. The winner pays and is confirmed; the database never holds two live bookings for one slot. |
| 8 | Another user's booking | `TestE2EUnauthorizedBookingAccess` | Another client and another lawyer get 404 or 403 on twelve endpoints: read, cancel, reschedule, consultation, join, documents, upload, payment, order, review, dispute and chat. Nothing leaks, the booking is not in their lists, and nothing changes. A guessed ID answers the same way. |
| 9 | Unauthorized document access | `TestE2EUnauthorizedDocumentAccess` | The booking's lawyer downloads through a 5-minute presigned link. Without the signature, storage refuses the object. Strangers get 404 with no hint the document exists, support staff 403, no token 401. Verification documents stay private to their lawyer, and a document cannot be fetched through the other route. Downloads are logged. |
| 10 | Duplicate payment webhook | `TestE2EDuplicatePaymentWebhook` | Eight simultaneous deliveries of one event: all acknowledged, exactly one processed, with one stored event, one confirmation and one capture audit. The ledger is unchanged by replays. A second, different successful payment reported for the same order is recorded and flagged for staff to refund from the Cashfree dashboard; the booking and ledger are unchanged (see §5). |

## 3. Flutter

- **Unit tests:** models, validators, error mapping, outcome rules, deep links.
- **Widget tests:** these pump the whole app (router, screens, controllers, repositories, interceptor) against a fake HTTP transport and a scripted checkout.
- **`integration_test/app_flows_test.dart`:** whole journeys under the integration-test binding:
  - Scenario 1: registration through confirmation;
  - Scenario 2: document upload and submission;
  - Scenario 3: payment failure;
  - Scenarios 4 and 6: cancellation and refund;
  - Scenario 5: lawyer cancellation;
  - Scenario 8: another user's booking.

  On an emulator or device it uses the real engine and plugins. CI runs it headless.
- **`test_live/`:** the data layer against a running API (manual).

## 4. Admin console

- **Unit tests** (`src/lib/__tests__`): API envelope, list state, permissions and navigation, chart scales, report and support helpers, the security headers and CSP.
- **Component tests** (`src/components/__tests__`, jsdom and Testing Library):
  - **Navigation:** the sidebar renders exactly the pages a staff member's permissions allow, and nothing without a session; the current page is marked; sign-out is a POST form.
  - **Confirmed actions:** nothing runs until confirmed; the reason is required with its minimum length; API refusals and field messages are shown; the button is disabled while running (no double submit).
  - **Inline forms:** they show errors and success.
  - **Lists:** sortable headers link to the next sort and keep the filters; pagination; the search toolbar is a GET form that keeps the view.
  - **Display:** badges; the error state shows the API's message, not its code; the verification timeline.
- **Build test:** `npm run check` runs formatting, lint, type-check, the tests and the production build.

## 5. Defects found and fixed

| Severity | Defect | Fix |
|---|---|---|
| HIGH | **A second captured payment on an already-paid order was silently kept.** Razorpay can report two successful payments for one order, for example when a bank confirms an earlier, timed-out attempt after the client paid again. The webhook handler treated the second as a duplicate event, so the client was charged twice with no record or refund. Found by Scenario 10. (Since the switch to Cashfree, which accepts one successful payment per order, such a report is recorded and flagged for staff to refund from the Cashfree dashboard.) | Migration `000031_payment_extra_captures` and `internal/payments/extra.go`. Such a payment is recorded, audited and refunded in full after the commit. The refund is idempotent through a Razorpay note, retried by reconciliation after an outage, and settled by the refund webhook. See PAYMENTS.md §5. |
| MEDIUM | **The app did not say why a paid booking ended.** When a lawyer cancelled or declined a paid booking, it moved straight to "Refund in progress", and the reason the server sent was never shown. Found by the Scenario 5 integration test. | The refund banners now start with who ended the booking and their reason (for example: The lawyer cancelled this booking. "Called to court."). Widget tests cover each case. |

No other test failed during this phase.

## 6. Running everything

```bash
docker compose --profile consultation up -d          # PostgreSQL, Redis, MinIO, LiveKit

cd backend
set -a && . ./.env && set +a
go test -count=1 ./...                                # unit
go test -tags integration -count=1 ./tests/           # integration and end-to-end
go test -tags integration -run TestE2E -v ./tests/    # the end-to-end scenarios only

cd ../frontend
flutter test
flutter test integration_test -d flutter-tester       # or -d <emulator id>

cd ../admin
npm run check                                         # format, lint, types, tests, build
```

**The race detector** needs a 64-bit C compiler. CI runs every backend suite with `-race`. On Windows without one, run it in a container:

```bash
docker run --rm --env-file <env with host.docker.internal> -v "$PWD:/src" -w /src golang:1.26.11 \
  go test -race -tags integration ./tests/
```

## 7. Not covered

- **Real Cashfree.** No automated test calls the Cashfree sandbox or opens the native checkout SDK. Payments are covered against the fake server and a scripted checkout; the SDK wiring (environment, session and error mapping) has unit tests. Before launch, run one booking end to end against the Cashfree sandbox on an Android and an iOS device, including a UPI payment and a refund.
- **Video calls on a device.** LiveKit room behaviour is tested through signed webhooks and token checks, not with real media.
- **iOS.** Integration tests ran on Android only.
- **Browser testing of the admin console.** Covered by component tests and the build, not by clicking through in a browser.
- **Soak testing.** A 10-second concurrent load test exists (PERFORMANCE.md); there is no long-running soak test.
