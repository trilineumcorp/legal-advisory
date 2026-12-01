# Analytics

The **Analytics** page of the admin console shows how the marketplace is doing over a chosen period: users, lawyers, bookings, money, consultations and ratings, with charts over time. This document covers what each figure means, how the queries are kept fast, and how the page works. Phase 25 added it.

| | |
|---|---|
| Endpoint | `GET /api/v1/admin/analytics?from=&to=&interval=` |
| Permission | `report.read` (ADMIN and SUPER_ADMIN by default) |
| Backend | `backend/internal/analytics` |
| Console | `admin/src/app/(console)/analytics` |
| Indexes | migration `000028_analytics_indexes` |

## 1. Period

- **Dates:** `from` and `to` are dates in India time, both inclusive. The default is the last 30 days ending today.
- **Length:** a period can be at most 366 days long.
- **Buckets:** `interval` sets the bucket size for the time series: `day`, `week` (starting Monday) or `month`. When it is left out, it follows the period's length:
  - up to 31 days: day;
  - up to 183 days: week;
  - longer: month.
- **Partial buckets:** the first and last bucket can reach outside the period, but only data inside the period is counted.

In the console, a single row of filters above the page applies to every figure on it. It offers:
- presets: last 7, 30 or 90 days, last 12 months, month to date;
- a custom date range and the bucket size.

While a new period loads, the current figures stay on screen, dimmed.

## 2. What each figure means

Money is in paise in the API and shown in rupees in the console.

| Figure | Definition | Source |
|---|---|---|
| Users | Client and lawyer accounts that exist (not deleted) and were created before the period ends. Staff are not counted. | `users` |
| New users | Of those, created in the period. | `users.created_at` |
| Active users | Clients and lawyers who signed in or used the app in the period: a session token was issued or refreshed. | `refresh_tokens.issued_at` |
| Lawyers | Lawyer profiles created before the period ends. | `lawyer_profiles` |
| Approved, pending, suspended lawyers | The current status of those profiles. Pending means SUBMITTED or UNDER_REVIEW. | `lawyer_profiles.verification_status` |
| Approved in period | Lawyers approved during the period. | `lawyer_status_events` |
| Bookings | Bookings **paid** in the period. Unpaid holds are not bookings. | `bookings.paid_at` |
| Completed bookings | Consultations completed in the period. | `bookings.completed_at` |
| Cancelled bookings | Paid bookings cancelled or rejected in the period. A rejection counts as the lawyer's cancellation. | `bookings.cancelled_at`, `rejected_at` |
| Cancellation rate | cancelled ÷ (completed + cancelled): of the paid bookings that ended in the period, the share that ended without a consultation. | as above |
| Revenue | Client payments for bookings captured in the period. | ledger: `PLATFORM_CASH` debits on `PAYMENT_CAPTURED` |
| Platform fees | Commission and client fees, net of refund adjustments. | ledger: `PLATFORM_COMMISSION` |
| Refunds | Refunds processed in the period, and how many. | `refunds.processed_at` |
| Consultations | Consultations that started in the period, by mode. | `bookings.started_at` |
| Average call | For video and audio consultations that ended in the period: the average time both parties were connected. | `consultation_sessions` |
| Average rating | The average of visible reviews written in the period. The all-time figure comes from the per-lawyer averages. | `reviews` |

Revenue and platform fees use the same definitions as the Reports page and its CSV export, so the two pages agree.

**Charts**
- **Bookings over time:** paid, completed and cancelled bookings in each bucket.
- **Revenue over time:** revenue, platform fees and refunds in each bucket.
- **Popular legal categories:** the 10 categories with the most bookings paid in the period, by the category of the booked service, with completed bookings and booked value.
- **Lawyer activity:**
  - lawyers who completed at least one consultation, per bucket and for the whole period;
  - the 10 lawyers with the most completed consultations (ties go to the one with more bookings), with their bookings, cancellations, booked value and rating.
- **Cancellation rate:** the rate per bucket, and who cancelled (client, lawyer, staff or system).

## 3. Queries

All aggregation happens in Postgres, and no table is ever loaded into the application:
- every query filters one indexed timestamp column by the period;
- series queries return one row per bucket plus a total row, using `GROUP BY GROUPING SETS ((bucket), ())`, so a year by day is at most 367 rows;
- the category and lawyer lists stop at 10 rows, and the lawyer query aggregates per lawyer before joining profiles for those 10 only;
- buckets use `date_trunc(interval, ts AT TIME ZONE 'Asia/Kolkata')`.

All the queries for one report run in a single **read-only, repeatable-read transaction**, so the figures agree with each other, and each query has a **10-second statement timeout**. Reports are cached in Redis for 60 seconds per period and bucket size. The HTTP response itself is `Cache-Control: private, no-store`.

**Indexes (migration 000028).** Each is partial (it covers only rows that can match) and most include the aggregated columns, so the queries can run as index-only scans:

| Index | Used by |
|---|---|
| `ix_bookings_paid_at (paid_at) INCLUDE (lawyer_id, lawyer_service_id, total_amount, completed_at) WHERE paid_at IS NOT NULL` | bookings, categories, lawyer activity |
| `ix_bookings_completed_at (completed_at) INCLUDE (lawyer_id) WHERE completed_at IS NOT NULL` | completions, active lawyers |
| `ix_bookings_ended_early (COALESCE(cancelled_at, rejected_at)) INCLUDE (lawyer_id, cancelled_by_role) WHERE paid_at IS NOT NULL AND (cancelled_at IS NOT NULL OR rejected_at IS NOT NULL)` | cancellations |
| `ix_bookings_started_at (started_at) INCLUDE (mode) WHERE started_at IS NOT NULL` | consultations |
| `ix_consultation_sessions_ended (ended_at) INCLUDE (seconds) WHERE both joined` | average call |
| `ix_refunds_processed (processed_at) INCLUDE (amount) WHERE status = 'PROCESSED'` | refunds |
| `ix_refresh_tokens_issued (issued_at) INCLUDE (user_id)` | active users |
| `ix_lawyer_status_events_action (action, occurred_at) INCLUDE (lawyer_id)` | approved in period |
| `ix_reviews_visible_created (created_at) INCLUDE (rating) WHERE status = 'VISIBLE'` | rating |

Two existing indexes cover the rest: `ix_users_created` for users, and `ix_ledger_entries_platform_account` for revenue and fees.

`analytics.Queries()` lists each query with the index it was written for. `TestAnalyticsQueriesUseTheirIndexes` runs `EXPLAIN` on each one with sequential scans disabled and fails if the plan doesn't use that index. This catches a query whose condition has drifted away from its partial index.

On a large production database, create these indexes with `CREATE INDEX CONCURRENTLY` before deploying (one at a time, outside a transaction). The migration uses `IF NOT EXISTS`, so it then finds them already in place.

**Module boundaries.** Analytics is the one module that reads other modules' tables directly. Its figures are joins and aggregates across bookings, the ledger, reviews and the catalogue, and going through module interfaces would mean moving rows. It never writes.

## 4. The page

**Metric tiles:** users, lawyers, bookings, revenue, consultations, rating.

**Charts** are drawn as SVG by the console itself, with no chart library:
- **Line charts:** one axis, 2px lines, an end dot and end value per series (dropped where two would collide), and a crosshair with one tooltip listing every series. The left and right arrow keys step through the buckets.
- **Popular categories:** ranked horizontal bars, with the value at the end of each bar and details on hover or keyboard focus.
- **Who cancelled:** a segmented bar with each part's share printed inside when it fits, and a legend with the counts.
- **Fallbacks:** every chart has a "Show as table" view with every value, and the most active lawyers are a table.

**Colours** are four categorical slots in a fixed order, checked for colour-vision deficiency against the white card surface (`--viz-series-*` in `globals.css`). Two slots are below 3:1 contrast, which is why every chart has visible labels and a table. Text never uses the series colours.

**Tests:** `charts.test.ts` renders the charts with empty, single-point, gappy and large series and checks:
- the geometry is valid;
- axis labels are thinned when they would crowd;
- the table view is complete;
- colliding end labels are dropped;
- shares are printed only where they fit.

## 5. Tests

- **`backend/tests/analytics_test.go`**:
  - builds a report, creates users, lawyers, three paid bookings (two completed and reviewed, one cancelled) through the API and the fake payment provider, and checks that every figure, the series sums, the category and the lawyer ranking change by exactly that much;
  - checks the endpoint: permissions, default period, monthly buckets, caching, validation and `no-store`;
  - checks the index plans.
- **`backend/internal/analytics/period_test.go`**: date parsing, defaults, limits and bucket edges (weeks start Monday; months).
- **`admin/src/lib/__tests__/analytics.test.ts`**: the date presets, the filter, axis ticks and number formats.

## 6. Limits

- **Active users** is an approximation. A sign-in or a token refresh counts as activity, and there is no screen-level event tracking.
- **Lawyer status counts** are current statuses, not the status on the period's end date. The status history (`lawyer_status_events`) records every change, so a point-in-time count could be added later.
- **Not run in a browser.** The page has not been viewed in a browser yet. The charts are unit-tested for geometry and formatting, and the queries have integration tests.
