# Booking engine

Status: **Implemented in Phase 11.** Code: `backend/internal/bookings`. Database: migration `000020_booking_engine`. Slot computation and double-booking prevention are described in [AVAILABILITY.md](AVAILABILITY.md).

## 1. Flow

```
Client → Lawyer → Service → Date → Slot ─► POST /bookings ─────► PENDING (slot held 15 min)
                                           payment started ────► PAYMENT_PENDING
                                           payment captured ───► CONFIRMED (lawyer must accept by accept_by)
                                           lawyer accepts ─────► ACCEPTED
                                           lawyer starts ──────► IN_PROGRESS ─► COMPLETED
```

The client chooses the lawyer, service, date and slot from the public endpoints. The server prices the booking, and the client only sends `lawyer_service_id`, `start_at` and an idempotency key. The payments module connects Cashfree to the payment hooks (§5).

## 2. State machine

| From | Allowed next statuses |
|---|---|
| PENDING | PAYMENT_PENDING, CONFIRMED, CANCELLED, REJECTED |
| PAYMENT_PENDING | CONFIRMED, PENDING (payment failed), CANCELLED, REJECTED |
| CONFIRMED | ACCEPTED, REJECTED, CANCELLED, RESCHEDULE_REQUESTED |
| ACCEPTED | IN_PROGRESS, CANCELLED, RESCHEDULE_REQUESTED, NO_SHOW |
| RESCHEDULE_REQUESTED | CONFIRMED or ACCEPTED (declined or withdrawn: back to the previous status; accepted: ACCEPTED at the new time), CANCELLED |
| IN_PROGRESS | COMPLETED, NO_SHOW |
| REJECTED, CANCELLED, NO_SHOW | REFUND_PENDING (when money is owed back) |
| REFUND_PENDING | REFUNDED |
| COMPLETED, REFUNDED | (final) |

The machine is enforced twice, and the two definitions are kept identical:
- **Application:** `bookings.Transitions`. Every handler checks the current status before acting. All changes go through one function, `apply`, which re-checks the transition and updates only `WHERE status = <the status read>`.
- **Database:** the `trg_bookings_transition` trigger calls `booking_transition_allowed`, which rejects any other change from any code path.

`TestBookingStateMachineMatchesDatabase` compares the two definitions for all 144 status pairs. Invalid requests return `409 INVALID_BOOKING_TRANSITION` with `details.status` and `details.requested`.

Database checks also guard what each status implies:
- a paid status requires `paid_at`;
- CANCELLED requires `cancelled_at` and who cancelled;
- REFUND_PENDING and REFUNDED require a refund amount above zero, and REFUNDED requires `refunded_at`;
- a reschedule request requires its proposal, and the proposal exists only in RESCHEDULE_REQUESTED;
- money and parties never change, and the time changes only when a reschedule is accepted, keeping the same length.

## 3. Actions

| Endpoint | Who | From | To | Rules |
|---|---|---|---|---|
| `POST /bookings` | client | — | PENDING | Exact slot re-checked under the lawyer's calendar lock; server price; 15-minute hold; idempotency key |
| `POST /bookings/{id}/cancel` | client or lawyer | PENDING … RESCHEDULE_REQUESTED | CANCELLED (then REFUND_PENDING if a refund is due) | Before the start time only. Client refund follows the policy snapshot; a lawyer must give a reason and refunds in full. |
| `POST /bookings/{id}/reschedule` `{start_at}` | client or lawyer | CONFIRMED, ACCEPTED | RESCHEDULE_REQUESTED | More than 2 h before the start; at most 2 accepted reschedules; the new time must be an offered slot (the booking's own time is ignored). The old slot stays held. |
| `POST /bookings/{id}/reschedule` `{response}` | the other party (accept, decline) or the requester (withdraw) | RESCHEDULE_REQUESTED | ACCEPTED at the new time, or the previous status | On accept the new slot is re-checked under the calendar lock. If it was taken meanwhile, the response is `409 BOOKING_SLOT_UNAVAILABLE` and the request stays open. |
| `POST /bookings/{id}/accept` | lawyer | CONFIRMED | ACCEPTED | Before the start |
| `POST /bookings/{id}/reject` | lawyer | PENDING, PAYMENT_PENDING, CONFIRMED | REJECTED (then REFUND_PENDING in full if paid) | Reason required |
| `POST /bookings/{id}/start` | lawyer | ACCEPTED | IN_PROGRESS | From 10 minutes before the start until the end (`409 BOOKING_TIME_WINDOW` otherwise) |
| `POST /bookings/{id}/complete` | lawyer | IN_PROGRESS | COMPLETED | |
| `GET /bookings`, `GET /bookings/{id}` | client or lawyer | | | Own bookings only |

Each booking response includes `allowed_actions` for the caller, so the app never has to work out the rules itself.

### Authorization

- A client reaches only bookings they made. A lawyer reaches only bookings with their own profile.
- Anyone else gets `404`, so booking IDs cannot be probed.
- Lawyer-only actions return `403` to clients.
- Staff have no booking endpoints yet; they come with the admin console.
- Lawyers see the client's name; clients see the lawyer's name. Neither sees the platform commission.

### Refunds

- **Client cancellation:** the refund follows the cancellation policy snapshotted into the booking when it was created. The first tier, in order of required notice, that the notice satisfies applies. The default policy is a full refund at least 24 h before, half at least 2 h before, and nothing after (placeholder pending D-04). Amounts round half-up to whole paise.
- **Full refund:** lawyer cancellation, lawyer rejection and automatic rejection.
- **Settlement:** REFUND_PENDING records the amount owed. The payments module pays it and calls `RefundCompleted`, which moves the booking to REFUNDED.

## 4. Expiry (time-based transitions)

`Sweep` runs every 30 seconds in the API process (`module.Background`). It also runs on demand in tests.

| Condition | Result |
|---|---|
| PENDING or PAYMENT_PENDING past `hold_expires_at` | CANCELLED by SYSTEM |
| CONFIRMED past `accept_by` (24 h after payment, and at least 30 minutes before the start) | REJECTED by SYSTEM, then REFUND_PENDING in full |
| RESCHEDULE_REQUESTED unanswered for 24 h, or within 1 h of the current start | Back to the previous status |

Expired holds that overlap a new request are also cancelled inside the booking transaction, so a slot never waits for the next sweep. Rows are claimed with `FOR UPDATE SKIP LOCKED`, and each booking changes in its own transaction under its row lock, so several API instances can sweep at once.

## 5. Payment hooks (for the payments module)

These are Go functions, not HTTP endpoints. The payments module ([PAYMENTS.md](PAYMENTS.md)) calls them after verifying the provider's signature and fetching the payment. Each one locks the booking row and is idempotent.

| Hook | Effect |
|---|---|
| `StartPayment(id, reference)` | PENDING → PAYMENT_PENDING while the hold lasts |
| `PaymentFailed(id)` | PAYMENT_PENDING → PENDING (the client can retry within the hold) |
| `PaymentCaptured(id, amount, currency, reference)` | The amount must equal the booking total exactly (`ErrPaymentMismatch` otherwise; nothing changes). → CONFIRMED with `paid_at` and `accept_by`. A capture after the booking was cancelled or rejected is recorded and refunded in full; it never revives the booking. Repeats of the same payment are no-ops; a different payment for an already-paid booking returns `ErrAlreadyPaid` and the payments module refunds it. |
| `RefundCompleted(id)` | REFUND_PENDING → REFUNDED |

## 6. Transactions, locking and idempotency

Every state change runs in **one transaction**:
1. lock the booking row (`SELECT … FOR UPDATE`);
2. check the caller's ownership and role;
3. check the transition and its time rules;
4. update the row, guarded by `WHERE status = <the status read>`;
5. write a `booking_status_history` row and an audit row.

Several transitions can happen in one transaction, such as cancel and then refund. History rows use `clock_timestamp()` and time-ordered IDs so they stay in order.

Lock order is always the same, so actions cannot deadlock:
1. the lawyer's calendar advisory lock, but only for operations that change time (creating a booking, reschedule requests and answers, and availability changes);
2. the booking row.

| Race | Outcome (each one covered by `TestConcurrentBookingActions` or `TestConcurrentBookingOfTheSameSlot`) |
|---|---|
| Two clients book the same slot | One `201`; the others `409 BOOKING_SLOT_UNAVAILABLE` |
| Client cancels while the lawyer rejects | Exactly one wins; the other gets `409 INVALID_BOOKING_TRANSITION`; one refund |
| Lawyer accepts and rejects at once | Exactly one wins |
| Client cancels while the lawyer accepts | Serialised; both may succeed only in the legal order (accept, then cancel) |
| Two cancel requests | One succeeds; the refund is recorded once |
| Two reschedules accepted into the same new time | One wins; the other gets `409 BOOKING_SLOT_UNAVAILABLE` |
| A reschedule into a time a new client is booking | One wins |
| A payment capture racing hold expiry | Either CONFIRMED, or CANCELLED then REFUND_PENDING in full; never paid without a refund |

The `ex_bookings_no_overlap` exclusion constraint still guarantees that no two bookings holding time overlap, even if a code path skipped the lock.

**Idempotency.** `POST /bookings` takes an `idempotency_key`, unique per client in the database:
- a retry with the same key returns the original booking with `200`, including retries that race the original;
- the same key with a different service or time returns `422 IDEMPOTENCY_KEY_REUSED`.

Actions are naturally idempotent: repeating one returns `409 INVALID_BOOKING_TRANSITION` without changing anything. Payment hooks ignore repeated events.

## 7. Audit and history

- **History:** every transition writes `booking_status_history` with the previous status, new status, actor type (CLIENT, LAWYER, ADMIN or SYSTEM), the actor, a reason and metadata such as the refund amount or the proposed time.
- **Audit:** each transition also writes an audit row named `booking.<new status>`, for example `booking.accepted` or `booking.refund_pending`. Creating a booking writes `booking.created`.

## 8. Not yet implemented

- **No-shows:** deciding them and their refunds (the NO_SHOW transitions exist). Consultations with an absent party are flagged automatically (CONSULTATIONS.md §6).
- **Staff:** admin booking endpoints and the admin console.
- **Other:** a cap on unpaid holds per client and reminders.

## 9. Lawyer earnings

Earnings come from the ledger since Phase 22: see [EARNINGS.md](EARNINGS.md). The earlier report computed from bookings has been removed.
