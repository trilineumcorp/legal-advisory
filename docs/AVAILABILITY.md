# Availability engine and double-booking prevention

Status: **Implemented in Phase 10.** Code: `backend/internal/availability` (slot engine, lawyer and admin endpoints) and `backend/internal/bookings` (booking holds). Tests: `backend/internal/availability/slots_test.go` (algorithm) and `backend/tests/availability_test.go` (API, database and concurrency).

This document explains how bookable slots are computed and why two clients can never book the same time.

## 1. Inputs

Each lawyer has the following inputs. Times are stored so that a change of time zone or a DST transition cannot corrupt them.

| Input | Table | Stored as | Meaning |
|---|---|---|---|
| Weekly hours | `lawyer_availability` | weekday 1–7 plus minutes since local midnight `[start, end)` | Several ranges per day are allowed. Ranges on the same weekday cannot overlap (`ex_lawyer_availability_no_overlap`). |
| Custom dates | `lawyer_date_overrides` (`kind = CUSTOM`) | a local **date** with minute ranges | Replace the weekly hours for that date, including on a day with no weekly hours. |
| Blocked dates | `lawyer_date_overrides` (`kind = BLOCKED`) | a local **date** | No hours at all that date (leave, court day). |
| Public holidays | `public_holidays` | a **date**, national or for one state (`IN-XX`) | Apply only to lawyers who set `observe_public_holidays`: national holidays plus those of their states of practice. Admins manage them. |
| Blocked slots | `lawyer_time_slots` (`kind = BLOCKED`) | an absolute `tstzrange` (UTC) | Remove a specific period, such as a client meeting. Blocks cannot overlap each other. |
| Extra time | `lawyer_time_slots` (`kind = EXTRA`) | an absolute `tstzrange` | Add time outside the usual hours. |
| Bookings | `bookings.blocking_period` | an absolute `tstzrange` = consultation + buffer | Confirmed and in-progress bookings, and holds whose payment window has not expired. |
| Settings | `lawyer_profiles` | time zone, minimum notice, booking horizon, buffer, slot interval (15, 30 or 60 minutes) | |

Recurring rules and dates are local to the lawyer, because "every Monday 10:00" and "on 15 August" are wall-clock ideas. Blocks and bookings are absolute instants, because a meeting at a moment in time stays at that moment.

## 2. Computing slots

Slots are **never stored**. `availability.Calendar` computes them on demand from the inputs above. Every consumer uses the same code:
- the public `GET /lawyers/{id}/availability`;
- the lawyer's `GET /lawyer/availability/slots`;
- the directory's availability filter;
- the booking check.

For a requested range `[from, to)` and a consultation length `d`:

1. **Working hours per local date.** Each local date touching the range, with one day of margin, takes the first of these that applies:
   1. custom hours for that date;
   2. no hours, if the date is blocked or an observed public holiday;
   3. otherwise, the weekly ranges for that weekday that are effective on that date.

   Each range becomes an instant with `time.Date(year, month, day, h, m, 0, 0, lawyerZone)`.
2. **Add EXTRA periods.** Then sort and merge overlapping or touching windows.
3. **Generate start times.** In each window, start at the first point on the slot interval of the **local clock** (for example :00/:15/:30/:45) and step by the interval while `start + d ≤ window end`.
4. **Keep a start `s` only if all of these hold:**
   - `[s, s + d + buffer)` overlaps no blocked slot and no booking's blocking period;
   - `s ≥ now + minimum notice`;
   - `s < now + booking horizon`;
   - `s` lies in `[from, to)`.

```
hours(date) = custom(date)                       if set
            = ∅                                  if blocked(date) or observed_holiday(date)
            = ⋃ weekly(weekday(date), date)      otherwise
windows     = merge( ⋃ hours(date) over local dates  ∪  EXTRA )
slots       = { s ∈ windows on the local interval grid :
                [s, s+d] ⊆ window,
                [s, s+d+buffer) ∩ (BLOCKED ∪ bookings) = ∅,
                now+notice ≤ s < now+horizon }
```

The buffer protects both sides of an existing booking. Each booking's blocking period already ends `buffer` minutes after the consultation, and each candidate slot must keep its own buffer free before the next booking. Responses are UTC instants grouped by the lawyer's local date.

### Time zones and DST

- All local-to-instant conversions use Go's `time.Date` with the lawyer's IANA zone, loaded from the bundled `time/tzdata`.
- India has no DST, but lawyers may use any zone, so DST is handled and tested.
- **Autumn (fall back):** a 09:00 rule stays 09:00 local, so the UTC instant shifts by an hour (`TestSlotsAcrossDST`).
- **Spring forward:** a local time that does not exist is normalised forward. A 01:00–04:00 rule on the change day gives two real hours, and no slot starts in the missing hour (`TestSpringForwardGap`).
- Dates such as custom dates, blocked dates and holidays are compared as local calendar dates, never as UTC midnights.
- If a lawyer changes time zone, weekly rules keep their wall-clock meaning in the new zone. Blocks and bookings keep their instants.

## 3. Booking a slot: why double booking cannot happen

`POST /bookings` takes a service, a start instant and an idempotency key. The server decides everything else: duration, price, buffer and hold expiry. Flutter or any other client has no part in the guarantee.

Inside **one database transaction**:

1. **Resolve the service** and check that the lawyer is publicly bookable: APPROVED, active and accepting bookings.
2. **Lock the lawyer's calendar.** `pg_advisory_xact_lock(hash('lawyer-calendar:' || lawyer_id))` makes every booking attempt for this lawyer run one at a time, as do changes that could hide a booking (blocking a date or slot, custom hours). Other lawyers are unaffected. The lock is released automatically at commit or rollback.
3. **Replay retries.** If this client already has a booking with the same idempotency key, return it. Under the lock, a retry that raced its original sees it here.
4. **Expire stale holds.** Unpaid holds whose 15-minute window has run out and that overlap the requested time are marked EXPIRED, with history. Otherwise they would keep blocking the slot until the expiry job runs.
5. **Re-check the exact time** with the slot engine, reading the bookings committed so far. The start must be exactly a slot the public list would offer: on the grid, inside working hours, clear of blocks, other bookings and buffers, and within notice and horizon. If not, return `409 BOOKING_SLOT_UNAVAILABLE`.
6. **Price it on the server** (`services.Quote`, `pkg/pricing`), snapshot the service and the default cancellation policy, and insert the booking as `PENDING_PAYMENT`. Its blocking period is `[start, end + buffer)` and the hold lasts 15 minutes.
7. **Final guarantee.** The exclusion constraint `ex_bookings_no_overlap` (GiST on `lawyer_id`, `blocking_period` for PENDING_PAYMENT, CONFIRMED and IN_PROGRESS) makes an overlapping insert fail with SQLSTATE `23P01`, whatever code path wrote it. The API maps it to `409 BOOKING_SLOT_UNAVAILABLE`.

With two concurrent requests for the same time:
- request A takes the lock and inserts;
- request B waits on the lock;
- A commits;
- B re-checks, sees A's booking and gets a clean 409.

The lock makes the failure clean and keeps the rules (grid, hours, buffer) consistent. The constraint holds even if the lock were removed. A mutation check removed the lock: the concurrency tests still saw exactly one winner, because the database refused the rest.

### Failure modes

| Situation | Result |
|---|---|
| Two or more clients request the same or overlapping times at the same moment | Exactly one `201`; every other request gets `409 BOOKING_SLOT_UNAVAILABLE`, and nothing partial is written |
| The same client double-submits with one idempotency key | One booking; the original returns `201`, retries return `200` with it |
| The same idempotency key is reused for a different time or service | `422 IDEMPOTENCY_KEY_REUSED` |
| The time is not an offered slot (off-grid, outside hours, inside a buffer, past the horizon) | `409 BOOKING_SLOT_UNAVAILABLE` |
| An expired unpaid hold covers the time | Hold marked EXPIRED; the new booking succeeds |
| A lawyer blocks a date or slot, or sets custom hours, while bookings exist there | `409 BOOKINGS_IN_PERIOD` (checked under the same lock) |
| The client sends prices | Rejected (`422`, unknown field); prices come only from the server |

## 4. Tests

- **Algorithm unit tests** (`slots_test.go`) cover:
  - weekly ranges, busy periods with buffers, blocked and extra periods;
  - custom hours, blocked dates and holidays, including custom hours winning over a holiday;
  - slot intervals, notice, horizon and effective dates;
  - exact bookability, and DST in both directions.
- **API tests** (`TestAvailabilityWeeklyHoursAndSettings`, `TestAvailabilityDatesBlocksAndHolidays`) cover:
  - create, update and delete of rules, with overlap and ownership checks;
  - custom, blocked and cleared dates, and blocked slots;
  - refusals when bookings exist;
  - holiday administration and permissions, and opting in to holidays.
- **Booking tests:**
  - `TestBookingHoldUsesServerRules` checks the server price, the buffer in the blocking period, idempotency, every refusal reason and read access;
  - `TestExpiredHoldFreesTheSlot` checks that an expired hold stops blocking.
- **Concurrency** (`TestConcurrentBookingOfTheSameSlot`):
  - two clients race for one slot, then 12 clients race in each of five rounds;
  - overlapping requests of different lengths race;
  - all requests are released together from a barrier, and exactly one wins each time;
  - afterwards, a database check confirms that no two active bookings of the lawyer overlap;
  - three concurrent submissions with the same key produce one booking.

  `TestDatabaseRejectsOverlapWithoutTheAppLock` shows the constraint alone refusing concurrent overlapping inserts.
