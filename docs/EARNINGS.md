# Lawyer earnings and payouts

Status: **Implemented in Phase 22.** Code: `backend/internal/payouts` (ledger, release, payouts, reconciliation), hooks in `backend/internal/payments`, migration `000025_lawyer_earnings`, `frontend/lib/features/lawyer/presentation/earnings_screens.dart`. Endpoints are in `backend/api/openapi.yaml` (tag Earnings).

## The ledger

Money is never kept as a balance that is updated. Every movement is a **journal**: a set of `ledger_entries` whose debits equal their credits. Every balance is a sum of entries.

- **Append-only:** a trigger refuses UPDATE and DELETE, even from SQL. Mistakes are corrected with new entries (adjustments), never by editing.
- **Balanced:** a deferred trigger refuses, at commit, any journal whose debits and credits differ.
- **Once only:** each journal has an idempotency key (`capture:<payment>`, `refund:<refund>`, `release:<booking>`, `payout:<payout>` and so on), so webhook replays and overlapping jobs post nothing twice.
- **In the same transaction** as the change it records: a captured payment and its journal commit together, or neither does.
- **Server-side:** every amount is computed by the server from the booking's price, fixed when it was booked. The app shows what the API returns and calculates nothing.

### Accounts

| Account | Meaning |
|---|---|
| `LAWYER_PENDING` | Earned, not yet released |
| `LAWYER_AVAILABLE` | Can be paid out (may be below zero after a refund of released earnings) |
| `LAWYER_IN_PAYOUT` | Held for a payout under way |
| `PLATFORM_CASH` | Money held from the payment provider |
| `PLATFORM_COMMISSION` | Platform commission and the client's platform fee |
| `PLATFORM_TAX_PAYABLE` | GST collected |
| `PLATFORM_REFUNDS` | Money owed back that belongs to no booking (duplicate or wrong payments) |
| `PLATFORM_ADJUSTMENTS` | The other side of manual adjustments |

Lawyer accounts are what the platform owes the lawyer: their balance is credits minus debits.

### What each event posts

| Event | Journal |
|---|---|
| **Payment captured** | DEBIT cash (total); CREDIT lawyer pending (consultation fee, *booking amount*); DEBIT lawyer pending (commission, *platform fee*); CREDIT commission (commission + client platform fee); CREDIT tax (GST) |
| **Refund** | CREDIT cash (refund); each part of the total reverses in proportion: GST and platform fee by their share of the total, the rest from the consultation fee, and the commission on that part back to the lawyer. From pending, or from available once released. A full refund reverses the payment exactly. |
| **Release** | DEBIT lawyer pending; CREDIT lawyer available. 7 days after the booking settles: completed, or ended with any refund paid. |
| **Payout created** (PENDING) | DEBIT lawyer available; CREDIT lawyer in payout |
| **Payout completed** | DEBIT lawyer in payout; CREDIT cash |
| **Payout failed** | DEBIT lawyer in payout; CREDIT lawyer available |
| **Payout reversed** (bank returned a completed payout) | DEBIT cash; CREDIT lawyer available |
| **Adjustment** | ± lawyer available against platform adjustments, with a required reason and the staff member's ID |
| **Duplicate or wrong payment** | DEBIT cash, CREDIT refunds owed; reversed when refunded |

Gateway fees are not posted yet; they are recorded on the payment.

## Payouts

`PENDING → PROCESSING → COMPLETED → REVERSED`, or `FAILED` from PENDING or PROCESSING. Staff with `payout.manage` (SUPER_ADMIN today):

1. **Create** (`POST /admin/payouts`): holds the amount (default: the whole available balance). The server checks it under a per-lawyer lock; the database checks again at commit that no payout takes the available balance below zero. A retry with the same `idempotency_key` returns the same payout.
2. **Processing:** someone *other than the creator* records that the money was sent (four eyes, enforced in code and by a database check).
3. **Complete** with the bank's UTR, **fail** with a reason (the money becomes available again), or **reverse** a completed payout the bank returned (owed again).

The database refuses other status changes and any change to a payout's lawyer, amount or creator. The lawyer is notified when a payout completes, fails or is reversed (`PAYOUT_UPDATE`, fixed text only).

**Not done:** sending money. Staff transfer it outside the system and record the result. Bank accounts (with penny-drop checks) and automated payouts wait on decision D-06; `lawyer_payout_accounts` exists but is not used yet, so payouts have no bank account attached.

## Lawyer views

- `GET /lawyer/earnings`: available, pending, in payout and paid-out totals; a period breakdown (consultation fees, platform fees, refunds, adjustments, net) for dates in the lawyer's time zone; lifetime totals.
- `GET /lawyer/transactions`: the statement, newest first, filterable by kind. Moving money between the lawyer's own balances (release, holding for a payout, a failed payout returning it) changes nothing they are owed and is not listed.
- `GET /lawyer/payouts`: each payout with its status, the bank reference once paid, and the reason if it failed.

The app shows these on the Earnings tab, with full Transactions and Payouts screens; the dashboard shows the available and pending balances.

## Reconciliation

Every 6 hours, and on demand (`POST /admin/ledger/reconciliation`, `payout.manage`), the ledger is compared with what happened elsewhere and with itself. Each run and its issues are stored (`ledger_reconciliation_runs`, append-only); `GET /admin/ledger/reconciliation` lists recent runs (`payout.read`). Logs carry only the number of issues.

| Check | Issue |
|---|---|
| Every captured payment is in the ledger, for the same amount | `PAYMENT_NOT_IN_LEDGER`, `PAYMENT_AMOUNT_DIFFERS` |
| Every processed refund is in the ledger, for the same amount | `REFUND_NOT_IN_LEDGER`, `REFUND_AMOUNT_DIFFERS` |
| The ledger has no money for payments or refunds that do not exist | `LEDGER_PAYMENT_UNKNOWN`, `LEDGER_REFUND_UNKNOWN` |
| Each payout's entries match its status | `PAYOUT_LEDGER_MISMATCH` |
| Every journal balances | `JOURNAL_UNBALANCED` |
| No available balance is below zero | `LAWYER_NEGATIVE_BALANCE` (a lawyer owes money after a refund) |

Comparing payments with Cashfree itself is the payments module's reconciliation (PAYMENTS.md). Payments captured before this phase have no journal and appear as `PAYMENT_NOT_IN_LEDGER`; production has none.

## Decisions to confirm

- **Refund split:** refunds reduce each part of the price in proportion, so after a 50% late-cancellation refund the lawyer keeps half their net fee. The cancellation policy itself is still a placeholder (D-04).
- **Release after 7 days** (`payouts.ReleaseAfter`), to leave time for disputes.
- **Negative balances** after refunding released earnings are recovered from later earnings; nothing is clawed back from the bank.
- **No payout schedule:** staff create payouts; a schedule is decision D-06.
