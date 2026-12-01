# Payments (Cashfree Payment Gateway)

Status: **Implemented** (backend, Flutter app, admin console). Code: `backend/internal/payments`, `backend/pkg/cashfree` (API client, webhook verification, test fake `cashfreetest`), `frontend/lib/features/payments`. Migrations `000021_payments`, `000033_cashfree`.

Cashfree replaced Razorpay as the payment gateway (migration `000033_cashfree`). Payments taken through Razorpay before the change are kept untouched as history (`provider = 'RAZORPAY'`); see §10.

**The backend is the source of truth.** The app opens Cashfree checkout with a `payment_session_id` from the server and then asks the server what happened. **A success callback from the Flutter SDK is not proof of payment.** A booking is confirmed only after the server has learned from Cashfree itself — a signature-verified webhook or a server-side API call — that a payment for the exact amount it charged succeeded.

Official references: [Cashfree PG API](https://www.cashfree.com/docs/api-reference/payments/latest/orders/create) (version `2026-01-01`), [Flutter SDK](https://www.cashfree.com/devstudio/preview/pg/mobile/hybrid), [webhook verification](https://www.cashfree.com/devstudio/preview/pg/tools/webhookVerification).

## 1. Flow

```
Flutter app                        Backend                                      Cashfree
───────────                        ───────                                      ────────
POST /bookings ────────────────▶   price computed on the server (PENDING, 15-min hold)
POST /payments/orders ─────────▶   lock booking → amount = booking total ────▶ POST /pg/orders
                       ◀─────────  checkout {order_id, payment_session_id,      (order_id = la_<payment id>)
                                   environment, amount}                         (booking → PAYMENT_PENDING)
CFSessionBuilder + Web Checkout
doPayment ──────────────────────────────────────────────────────────────────▶ customer pays
                                                      ◀──── PAYMENT_SUCCESS_WEBHOOK (signed)
                                   verify signature on the raw body →
                                   store event once → lock payment →
                                   CAPTURED → booking CONFIRMED
SDK callback (success / error)
POST /payments/verify {order_id} ▶ GET /pg/orders/{order_id}/payments ───────▶
                                   same apply; 202 while pending
GET /bookings/{id} (poll) ─────▶   the booking as the server sees it
```

Three paths can apply a payment, and all of them go through the same idempotent function (`applyProviderPayment`) under the same row lock:

| Path | Trigger | Trust basis |
|---|---|---|
| Webhook `POST /webhooks/cashfree` | Cashfree | HMAC-SHA256 of timestamp + raw body with the secret key |
| `POST /payments/verify` | The app, after the SDK returns (any result) | A server-side fetch of the order's payments from Cashfree; the request carries only the order ID |
| Reconciliation (every 60 s) | The server | The same server-side fetch |

Whichever arrives first wins; the others find the work done.

## 2. Orders

- **Amount:** the booking total computed by the server, in paise, converted exactly to rupees with two decimals (`cashfree.Amount`). The app sends only the booking ID; the amount in the response is for display, and the app refuses to open checkout if it differs from the total it showed.
- **order_id:** `la_` + the payment row's UUID in hex (35 characters; Cashfree allows 3–45 of `A-Za-z0-9_-`). It is created before the API call, so a create that timed out is retried with the same `order_id`: Cashfree answers 409 `order_already_exists` and the server adopts the existing order instead of creating a second one. Requests also carry `x-idempotency-key`.
- **Customer:** `customer_id` is the user's UUID; `customer_phone` is the verified Indian mobile number on the account as 10 digits (required by Cashfree; without it the order is refused with 422 `PAYMENT_CONTACT_REQUIRED`); email and name are sent when present. They are sent to Cashfree only, never stored with the payment or logged.
- **Expiry:** `order_expiry_time` is the later of the booking hold's end and now + 16 minutes (Cashfree's minimum is 15 minutes). A payment that lands after the hold ended is refunded (§5).
- **payment_session_id** is stored in `payments.provider_session_id`, so a repeated order request (double tap, retry after a network drop) returns the same open order and session with 200.
- `order_tags` carry the booking ID and reference; `order_note` is "Booking <reference>" (no personal or legal details). `notify_url` is set only when `CASHFREE_NOTIFY_URL` is configured; otherwise the dashboard webhook applies.

## 3. Payment statuses

```
CREATED ──▶ CAPTURED ──▶ REFUND_PENDING ──▶ REFUNDED
   │           ▲                │
   └─▶ FAILED ─┘                └──▶ CAPTURED (refund failed)
   (a late success after the order was closed)
```

| Status | Meaning |
|---|---|
| CREATED | Cashfree order created; checkout may be attempted, also again after a failed attempt |
| CAPTURED | Cashfree reported `payment_status = SUCCESS`; money received |
| FAILED | The order is closed: the booking hold ended with no success (`ORDER_ABANDONED`), or a historical Razorpay order was closed by the migration (`PROVIDER_CHANGED`) |
| REFUND_PENDING | A refund is in flight |
| REFUNDED | Refund(s) processed (`refunded_amount` > 0) |

`AUTHORIZED` exists only on historical Razorpay rows: Cashfree captures successful payments itself. Transitions are enforced by a database trigger and never move backwards on a late or repeated event.

How Cashfree's `payment_status` is applied:

| Cashfree | Effect |
|---|---|
| `SUCCESS` | CAPTURED with `cf_payment_id`, method (from `payment_group`) and time; booking confirmed (§5) |
| `FAILED`, `USER_DROPPED`, `CANCELLED`, `VOID` | The attempt is recorded **once** (its `cf_payment_id` is added to `failed_attempt_ids`, `failed_attempts` incremented, failure code kept); the order stays CREATED so the client can retry while the hold lasts; the booking returns to PENDING |
| `PENDING`, `NOT_ATTEMPTED`, `FLAGGED` | Nothing changes; verify answers 202 and the webhook or reconciliation settles it |

A booking has **at most one open order** (unique index `ux_payments_booking_open`).

## 4. Endpoints

| Method | Path | Auth | Behaviour |
|---|---|---|---|
| POST | `/payments/orders` | client (booking owner) | `{booking_id}` only. Reuses the open order (200) or creates one (201). Returns `checkout {provider, order_id, payment_session_id, environment, amount, currency}`. Cashfree unreachable or refusing → 503 `PAYMENT_PROVIDER_UNAVAILABLE` (retry is safe). |
| POST | `/payments/verify` | client (payer) | `{order_id}`. Fetches the order's payments from Cashfree and applies them. 200 with the resulting status; 202 when the latest attempt is pending or Cashfree is unreachable. |
| GET | `/payments/{id}` | client (payer) | Status, amount, refunded amount, method, failed attempts. 404 for anyone else. |
| POST | `/webhooks/cashfree` | Cashfree signature | See §6. |

When `PAYMENTS_PROVIDER=none` (local default), all four return 503.

## 5. Applying a successful payment

Under the payment row lock (`FOR UPDATE`), then the booking row lock:

1. Already CAPTURED, REFUND_PENDING or REFUNDED:
   - the same `cf_payment_id` → no-op (duplicate or delayed report);
   - a **different successful payment on the same order** → recorded in `payment_extra_captures` with status `REFUND_FAILED` and a reason telling staff to refund it from the Cashfree dashboard, audited (`payment.extra_capture`) and logged as an error. Cashfree accepts one successful payment per order, so this is not expected; it is never kept silently. The booking, the original payment and the ledger are untouched.
2. Mark CAPTURED.
3. **Amount or currency differs** from the order → refund in full (`AMOUNT_MISMATCH`); the booking is not confirmed.
4. **Another payment already captured** for the booking (two orders) → refund this one in full (`DUPLICATE_PAYMENT`). The booking hook also detects this under the booking lock, which covers two captures at the same moment.
5. Otherwise `bookings.PaymentCaptured`:
   - PENDING or PAYMENT_PENDING → **CONFIRMED**;
   - CANCELLED or REJECTED (the hold expired during checkout) → the booking records the payment and moves to REFUND_PENDING for a full refund; it is never revived.

`PAYMENT_CHARGES_WEBHOOK` records Cashfree's fee and tax (`gateway_fee_amount`, `gateway_tax_amount`) on the payment.

## 6. Webhook processing

Configure in the Cashfree dashboard with webhook version **2025-01-01 or later** (it adds `x-idempotency-key`).

1. Read the raw body (max 256 KB, otherwise 413). Nothing is parsed before verification.
2. Verify `x-webhook-signature` = Base64(HMAC-SHA256(`x-webhook-timestamp` + raw body, key)) in constant time over the exact bytes received. The key is the Cashfree **secret key** (Cashfree signs webhooks with it); `CASHFREE_WEBHOOK_SECRET` can add one more accepted key, e.g. the previous secret during a rotation. On failure: 400 `INVALID_WEBHOOK_SIGNATURE`, a warning log (no body, no signature), an audit row `payment.webhook_rejected` (DENIED), and **nothing stored**.
3. Parse JSON; the `type` must look like a Cashfree event type (400 `MALFORMED_JSON` otherwise).
4. In **one transaction**:
   - insert into `payment_events` (`provider = 'CASHFREE'`, `event_type = cashfree.<type lowercased>`) keyed by `x-idempotency-key` (or `sha256_<body hash>` when absent), `ON CONFLICT DO NOTHING`. A conflict means a duplicate delivery: respond 200 `duplicate` and do nothing else;
   - apply the event: `PAYMENT_SUCCESS_WEBHOOK`, `PAYMENT_FAILED_WEBHOOK`, `PAYMENT_USER_DROPPED_WEBHOOK` (payment state), `PAYMENT_CHARGES_WEBHOOK` (fees), `REFUND_STATUS_WEBHOOK`, `AUTO_REFUND_STATUS_WEBHOOK` (refund state); other types are stored and ignored;
   - mark the event processed.
5. If applying fails transiently, the whole transaction, including the stored event, rolls back and the response is 500, so Cashfree redelivers (delivery is at least once). An event about an order this platform never created is stored with `processing_error = 'unknown order'` and acknowledged.
6. After commit, refunds decided by the event are sent; if that fails, reconciliation retries.

A replayed old delivery is harmless: it has the same idempotency key (duplicate) or, without one, the same body hash, and statuses never move backwards.

**Stored payloads are sanitised.** Only whitelisted fields are kept (order and payment IDs, amounts, currency, status, `payment_group`, messages, error codes, refund IDs and status, fees, timestamps, type). Customer details, card data, UPI IDs, bank references, auth IDs and gateway details are removed before the event is written.

## 7. Reconciliation

`payments.Reconcile` runs every 60 s in each API process (several instances are safe: every item is handled in its own transaction under row locks):

| Step | What it does |
|---|---|
| Open orders | CASHFREE orders in CREATED not updated for 2 minutes: `GET /pg/orders/{order_id}/payments` and apply every attempt (success first). Pending ones are left for the next run. If the booking can no longer be paid and nothing succeeded, the order becomes FAILED (`ORDER_ABANDONED`). |
| Booking refunds | Bookings in REFUND_PENDING with no refund in flight get a `BOOKING_REFUND` against the payment that confirmed them (at most 3 failed attempts). |
| Unsent refunds | REQUESTED refunds are sent (§8). |
| Unconfirmed refunds | INITIATED refunds older than 2 minutes are checked with `GET /pg/orders/{order_id}/refunds/{refund_id}`. |

This recovers lost, delayed or failed webhooks, Cashfree outages during order creation, verify or refund, network interruptions, and abandoned checkouts.

## 8. Refunds

```
REQUESTED ──send──▶ INITIATED ──SUCCESS──────────────▶ PROCESSED
    │                   └──CANCELLED / REJECTED──────▶ FAILED
    └─ API rejection ─────────────────────────────────▶ FAILED
```

1. **Record first.** A refund row (REQUESTED) is inserted in the same transaction as the decision, and the payment moves to REFUND_PENDING.
2. **Send.** `refund_id` is `RF` + the refund row's UUID in hex (Cashfree allows 3–40 characters). The server first looks the refund up by that ID and **adopts** it if an earlier, interrupted attempt created it; otherwise it calls `POST /pg/orders/{order_id}/refunds` (a 409 also adopts). A retry after a timeout therefore never refunds twice. Network failures and 5xx leave it REQUESTED for the next run; a 4xx marks it FAILED. `refund_note` is generic (for example "Legal Advisory refund: duplicate payment").
3. **Settle.** `REFUND_STATUS_WEBHOOK` or reconciliation: `SUCCESS` marks it PROCESSED, adds to `refunded_amount`, moves the payment to REFUNDED once nothing is in flight and, for booking refunds, the booking REFUND_PENDING → REFUNDED. `CANCELLED`/`REJECTED` fail it (the payment returns to CAPTURED; booking refunds are retried). `PENDING`, `PENDING_APPROVAL` and `ONHOLD` wait.

The database guarantees that refunds never exceed the captured amount (`check_refund_total`).

## 9. Failure handling

| Situation | Behaviour | Test (`backend/tests/payments_test.go` unless noted) |
|---|---|---|
| Successful payment | Webhook or verify confirms the booking once; ledger posted once | `TestPaymentFlowConfirmsBookingByWebhook`, `TestVerifyAsksCashfreeAndIgnoresTheAppsWord` |
| App reports success that Cashfree does not | Nothing changes; the server only believes Cashfree | `TestVerifyAsksCashfreeAndIgnoresTheAppsWord` |
| Failed payment / user dropped | Attempt recorded once; booking back to PENDING; retry on the same order | `TestFailedAndDroppedPayments` |
| Pending payment | Verify answers 202; nothing changes until Cashfree reports success or failure | `TestPendingPayment` |
| Duplicate webhook (sequential and concurrent) | Stored once; 200 `duplicate`; no second transition | `TestDuplicateWebhooks`, `TestE2EDuplicatePaymentWebhook` |
| Invalid, missing, stale or re-encoded signature | 400, nothing stored or changed, warning log and audit | `TestWebhookSignatureAndInputs`, `pkg/cashfree TestWebhookSignature` |
| Payment API timeout | Create order: 503, retry adopts the order Cashfree did create; verify: 202 | `TestPaymentAPITimeouts`, `pkg/cashfree TestClientOutagesAndTimeouts` |
| Network interruption | Order creation 503 and nothing written; verify 202; refunds stay REQUESTED and are sent once later | `TestPaymentAPITimeouts`, `TestRefunds` |
| Missed webhook | Reconciliation fetches the order and confirms | `TestReconciliationRecoversMissedWebhooks` |
| Refund (success, pending, timed-out create adopted, rejected) | See §8 | `TestRefunds` |
| Captured amount differs | Not confirmed; refunded `AMOUNT_MISMATCH` | `TestAmountMismatchIsRefunded` |
| Booking paid twice (two orders) | Second payment refunded `DUPLICATE_PAYMENT`, also when both captures race | `TestDuplicatePaymentIsRefunded`, `TestConcurrentCapturesOfTwoOrders` |
| Duplicate order requests, webhook and verify at the same time | One open order; serialised on the payment row; confirmed once | `TestConcurrentPaymentRequestsAndWebhooks` |
| Payer has no Indian mobile number | 422 `PAYMENT_CONTACT_REQUIRED`, no order | `TestPaymentContactRequired` |
| Historical Razorpay payment | Kept and listed; a refund owed on it is failed with a reason for staff | `TestHistoricalRazorpayPayments` |

All tests run against an in-memory Cashfree server (`pkg/cashfree/cashfreetest`) that enforces Cashfree's validation rules, signs webhooks exactly like Cashfree, and can simulate outages and slow responses. The Flutter flows are tested in `frontend/test/features/client/booking_flow_test.dart`, `frontend/test/features/payments/checkout_gateway_test.dart` and `frontend/integration_test/app_flows_test.dart`.

## 10. Historical Razorpay payments

- No payment, event, refund or ledger row is deleted or rewritten; `provider` stays `RAZORPAY` and relationships are unchanged.
- The migration closes Razorpay orders that were still open (`CREATED`/`AUTHORIZED`) as FAILED with `failure_code = 'PROVIDER_CHANGED'`; nothing can complete them any more. Their bookings follow the normal hold expiry.
- A refund owed on a Razorpay payment (for example a cancellation after the switch) is created as usual and immediately marked FAILED with "refund it from the Razorpay dashboard"; staff see it in the admin console. Razorpay credentials are no longer configured.

## 11. Flutter checkout

`CashfreeCheckoutGateway` (`frontend/lib/features/payments/application/checkout_gateway.dart`) uses the official `flutter_cashfree_pg_sdk`:

1. `CFSessionBuilder().setEnvironment(...)` with the environment the server returned (`SANDBOX`/`PRODUCTION`; anything else refuses to open), `.setOrderId(order_id).setPaymentSessionId(payment_session_id).build()`.
2. `CFWebCheckoutPaymentBuilder().setSession(session).build()`, `CFPaymentGatewayService().setCallback(verifyPayment, onError)`, `doPayment(...)`.
3. Whatever the callback (success, failure, cancellation with code `action_cancelled`), the app calls `POST /payments/verify {order_id}` and then shows the result screen, which reads the booking from the server and polls while the payment is being confirmed. A success callback shows "Confirming your payment", never "paid", until the server says so.

Platform setup: iOS deployment target 13.0 and the UPI app schemes in `LSApplicationQueriesSchemes`; Android `<queries>` for `upi://pay` intents.

## 12. Security

- **No card data.** Card and UPI details are entered in Cashfree's UI and never reach the app or the API. Stored events are sanitised; only the method category (CARD, UPI, NETBANKING, WALLET, EMI, OTHER) is kept.
- **Secrets stay on the server.** The secret key is used only by the backend. Flutter receives a per-order `payment_session_id` (useless without the order) and the environment name; the admin console receives neither.
- **No secrets in logs.** Logs and audit rows never contain the secret key, signatures, session IDs, request bodies or payer contact details; the logger redacts `x-client-secret`, `x-webhook-signature`, `client_secret`, `secret_key` and `payment_session_id`.
- **Configuration from the environment only:**

  | Variable | Notes |
  |---|---|
  | `PAYMENTS_PROVIDER` | `none` (default, payments disabled) or `cashfree`; deployed environments require `cashfree` |
  | `CASHFREE_APP_ID` | App ID (client ID) from the Cashfree dashboard |
  | `CASHFREE_SECRET_KEY` | Secret; a file (`CASHFREE_SECRET_KEY_FILE`) in deployed environments |
  | `CASHFREE_ENVIRONMENT` | `sandbox` (default) everywhere except production, where it must be `production` |
  | `CASHFREE_API_VERSION` | Default `2026-01-01` (`x-api-version`) |
  | `CASHFREE_WEBHOOK_SECRET` | Optional extra webhook key (at least 16 characters), e.g. the previous secret key during rotation; the secret key is always accepted |
  | `CASHFREE_NOTIFY_URL` | Optional per-order webhook URL (https) |
  | `CASHFREE_TIMEOUT` | Per-request timeout, default `10s` (1s–1m) |
  | `CASHFREE_BASE_URL` | Tests only (points at the fake); refused in production |

- **Access control.** Only CLIENT accounts can create orders or verify; a client can act only on their own bookings and payments (404 otherwise). The webhook is public but authenticated by its signature and rate-limited per IP.
- **Audit:** `payment.order_created`, `payment.captured`, `payment.failed`, `payment.extra_capture`, `payment.webhook_rejected`, `refund.requested`, `refund.processed`, `refund.failed`; each entry records the provider.

## 13. Cashfree dashboard setup

1. **Sandbox:** in the Cashfree merchant dashboard (test mode) create API keys; set `CASHFREE_APP_ID`, `CASHFREE_SECRET_KEY`, `CASHFREE_ENVIRONMENT=sandbox`.
2. **Webhook:** Developers → Webhooks → Payment Gateway: add `https://<api host>/api/v1/webhooks/cashfree`, webhook version `2025-01-01` or later, events: payment success, failed, user dropped, charges, refund status and auto refund status. The endpoint must be reachable over HTTPS from Cashfree.
3. **Production:** production App ID and secret key (`secrets/cashfree_secret_key`), `CASHFREE_ENVIRONMENT=production`, the same webhook on the production account, and the app's package/bundle and domain whitelisted as Cashfree requires for production checkout.
