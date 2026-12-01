# Support and disputes

Clients and lawyers ask for help through support requests (tickets) in the app, and staff answer them in the admin console. A client who is unhappy with a booking can open a dispute about it; staff then decide whether the client gets a refund. Phase 26 built both.

| | |
|---|---|
| Backend | `backend/internal/support` (tickets, timeline, disputes), migration `000029_support_disputes` |
| API | OpenAPI tag **Support**: `/support/tickets/*`, `/bookings/{id}/dispute/*`, `/admin/support/*`, `/admin/disputes/*` |
| Admin console | **Support** (queue and ticket page) and **Disputes** |
| App | Help & support, then Your requests / Send us a request; on a booking page, the dispute card |

## 1. Tickets

**Categories:** BOOKING, PAYMENT, REFUND, LAWYER, TECHNICAL, OTHER. Older tickets were mapped when the migration ran: ACCOUNT became OTHER, LAWYER_CONDUCT and VERIFICATION became LAWYER, DISPUTE became BOOKING.

**Statuses**

| Status | Meaning | Set by |
|---|---|---|
| OPEN | New, or the requester wrote again | creation; a requester reply to WAITING_FOR_USER or RESOLVED |
| IN_PROGRESS | Staff are working on it | staff; a staff reply to an OPEN ticket; starting a dispute review |
| WAITING_FOR_USER | Staff need an answer | staff (notifies the requester) |
| RESOLVED | Done; reopens if the requester replies | staff (notifies the requester); a dispute decision or withdrawal |
| CLOSED | Final, cannot change or take replies (409 `TICKET_CLOSED`) | staff; the requester; automatically after 7 days RESOLVED with no activity |

A ticket with an open dispute cannot be resolved or closed until the dispute is decided (409 `DISPUTE_EXISTS`).

**Priority and SLA.** Each priority sets the time allowed for a first reply:

| Priority | First reply due within |
|---|---|
| URGENT | 2 hours |
| HIGH | 8 hours |
| NORMAL | 24 hours |
| LOW | 72 hours |

Tickets start NORMAL; disputes start HIGH. Changing the priority before the first staff reply moves the deadline. The queue sorts by priority by default and flags overdue tickets.

## 2. Who can do what

| Action | Who | Endpoint |
|---|---|---|
| Open, read, reply, close their own tickets | client, lawyer | `/support/tickets/*` (404 for anyone else's) |
| Read the queue and tickets | staff with `support.read` (SUPPORT, ADMIN, SUPER_ADMIN) | `GET /admin/support/tickets*`, `/admin/disputes` |
| Assign, respond, internal note, status, priority, attach files | `support.manage` | `/admin/support/tickets/{id}/...` |
| Start reviewing a dispute | `support.manage` | `POST /admin/disputes/{id}/review` |
| Decide a dispute | `booking.manage` (ADMIN, SUPER_ADMIN) | `POST /admin/disputes/{id}/resolve` |

**Assignment.** Tickets can be assigned only to active staff whose role includes `support.manage` (`GET /admin/support/agents`).

**Dispute refunds** need a refund permission as well as `booking.manage`:
- up to ₹10,000: `refund.create`;
- above ₹10,000: `refund.create.unlimited`.

**What the requester sees.** The requester's view leaves out internal notes and internal events (assignment, priority, notes), and shows staff as "Support team". Staff see everything, with names.

## 3. Files

Both the requester and staff can attach files to a message. A message can be text, files, or both. The rules:
- **Types and size:** PDF, JPEG or PNG, up to 10 MB each.
- **Limits:** at most 5 files per message and 30 per ticket.
- **Upload flow:** the API issues a presigned upload; the file is sent straight to private storage; the API then checks the file type and runs a virus scan.
- **Ownership:** a file can only be attached by the person who uploaded it, and only once (422 `ATTACHMENT_INVALID`).
- **Opening:** files open through 5-minute links. Every link issued is written to `document_access_logs`; staff entries record the ticket as the reason.
- **Internal notes:** a requester cannot open files attached to internal notes.

The admin console uploads from its own server inside a server action, so the browser never needs access to storage. `serverActions.bodySizeLimit` is set to 52 MB to allow five 10 MB files.

## 4. Booking disputes

**Raising one.** The client disputes a booking from its page in the app. A dispute is only possible when the booking:
- has ended: completed, no-show, or cancelled or rejected;
- has had nothing refunded yet;
- ended no more than 7 days ago (`bookings.DisputeWindow`, the same length as the earnings release delay).

There is one dispute per booking (409 `DISPUTE_EXISTS`). Otherwise the app explains why it cannot be disputed (409 `BOOKING_NOT_DISPUTABLE`).

The client gives:
- **a reason:** LAWYER_NO_SHOW, CONSULTATION_NOT_DELIVERED, QUALITY, TECHNICAL_PROBLEM, BILLING, CONDUCT or OTHER;
- **a description:** 20 to 5,000 characters;
- **what they want:** a full refund, a partial refund, or something else.

**Statuses:** OPEN → UNDER_REVIEW → RESOLVED, or WITHDRAWN by the client while open. A database trigger enforces these transitions, and once a dispute is closed it cannot change.

**The workflow:**
1. **Opened.** A HIGH priority BOOKING ticket is created, with the client's description as its first message. The lawyer gets a push notification ("There is an update on a dispute about one of your bookings").
2. **Earnings held.** `payouts.ReleaseEarnings` skips the booking for as long as the dispute is open, using the support module's `HeldBookings`.
3. **The lawyer answers.** Once, in the app (409 `DISPUTE_ALREADY_ANSWERED`). Staff see the answer; the client does not.
4. **Review.** Staff start a review: the ticket is assigned to them if nobody has it, and moves to IN_PROGRESS.
5. **Decision.** Staff with `booking.manage` choose REFUND_FULL (the booking total), REFUND_PARTIAL (more than zero, less than the total, entered in rupees) or NO_REFUND, and write a resolution of 10 to 2,000 characters.
   - A refund moves the booking from COMPLETED (newly allowed), NO_SHOW, CANCELLED or REJECTED to REFUND_PENDING with that amount. The payments module pays it like any booking refund. The ledger takes it from the lawyer's earnings and the platform's fee in proportion, and the rest of the earnings is released as usual.
   - The resolution is posted as a reply on the client's ticket and shown to the lawyer. The ticket becomes RESOLVED, and both are notified.
6. **Withdrawn instead.** The ticket is resolved, the hold ends, and the lawyer is notified.

The two sides see different things:

| | Client | Lawyer |
|---|---|---|
| Their own claim or statement | Yes | Yes |
| The other side's statement | No (the lawyer's statement is for staff) | Yes (the client's description) |
| The support ticket | Yes | No |
| The decision and resolution | Yes | Yes |

## 5. Audit

Every action writes two records:
- **The timeline:** a row in `support_ticket_events`, append-only by trigger, with the actor type and ID, the action, from and to values, and whether it is internal.
- **The audit log:** an entry named `support.ticket.<action>` (for example `support.ticket.assigned`, `support.ticket.dispute_resolved`), with the same details.

What the records hold:
- **No message text.** Neither record contains what people wrote; the conversation itself is the record of that.
- **Recorded actions:** `CREATED`, `REPLIED`, `NOTE_ADDED`, `FILE_ATTACHED`, `STATUS_CHANGED` (including automatic closing, by SYSTEM), `ASSIGNED`, `PRIORITY_CHANGED`, `DISPUTE_OPENED`, `DISPUTE_LAWYER_RESPONDED`, `DISPUTE_REVIEW_STARTED`, `DISPUTE_RESOLVED`, `DISPUTE_WITHDRAWN`.
- **Dispute refunds** also write the booking's own audit entry (`booking.refund_pending`, actor ADMIN) and booking status history.
- **File access** is logged in `document_access_logs`.

The admin ticket page shows the whole timeline. The app shows the events that are not internal, under "Activity".

## 6. Notifications

| Type | To | When | Opens |
|---|---|---|---|
| `SUPPORT_UPDATE` | requester | staff reply; status set to WAITING_FOR_USER or RESOLVED | the ticket (`ticket_id`) |
| `DISPUTE_UPDATE` | lawyer | dispute opened, decided or withdrawn | the booking's dispute (`booking_id`) |
| `DISPUTE_UPDATE` | client | dispute decided | the booking's dispute |

The text is fixed and generic; the push carries only the IDs. Both types are in the ACCOUNT preference category.

## 7. Tests

- **`backend/tests/support_test.go`**:
  - **The ticket lifecycle:** validation, privacy between requesters, attachments (upload, reuse refused, internal-note files hidden from the requester, staff download logged), assignment only to agents, priority, internal notes, waiting and reopening, closing, the exact timeline, the audit entries without message text, and that the timeline cannot be deleted.
  - **The dispute workflow:** not disputable before it ends or after the window, permissions, the earnings hold, the lawyer's single statement hidden from the client, SUPPORT refused the decision, a partial refund carried through to the payment refund and the ledger release, and the notifications.
  - **Withdrawal and no refund:** both paths, and that the database refuses changes to a decided dispute.
- **`admin/src/lib/__tests__/support.test.ts`**: timeline wording, rupee parsing and file checks.
- **`frontend/test/features/support/support_test.dart`**:
  - models tolerate unknown values; deep links are safe;
  - a request with a file (the upload flow and request bodies);
  - replies, the closed state, the client's dispute form and decision, and the lawyer's response.

## 8. Not done

- **Disputes on partly refunded bookings.** These go through an ordinary support request: a dispute needs a booking with nothing refunded, because the refund amount on a booking is a single cumulative figure.
- **Push for cancellations, chat messages and shared documents**, staff decisions on flagged no-shows outside disputes, and reason-gated access for staff to booking conversations: Phase 28.
- **Device and browser testing.** The screens have not been run on a device or in a browser; they are covered by widget and unit tests.
