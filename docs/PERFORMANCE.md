# Performance

Results of the performance pass (November 2026): what was measured, what was slow, what was changed and why, and how to run the benchmarks again. The rule throughout was to measure first and change only what the numbers showed.

## 1. How it is measured

**Dataset.** `go run ./cmd/perfseed` fills a dedicated `*_perf` database with synthetic data:

| Table | Rows |
|---|---|
| users | 120,000 (20,000 lawyers, 100,000 clients) |
| lawyer_services | 40,000 |
| bookings | 300,000 over 11 months, plus the next week |
| payments | 286,000 |
| ledger_entries | 1.6 million |
| reviews | 119,000 |
| notifications | 500,000 |
| support_tickets | 20,000 (60,000 messages) |
| audit_logs | 1,000,000 |

The tool refuses any database not named `*_perf` and any `APP_ENV` other than development or test.

**API benchmarks.** `backend/perf/`, build tag `perf`, runs the real router (all modules and middleware) against that database and Redis:

| Test | What it measures |
|---|---|
| `TestEndpointLatency` | 41 endpoints called as anonymous users, clients, lawyers and an admin, 30 times each over different users and records. It reports p50, p95, max, SQL statements per request and response size, and fails over budget: p95 100 ms for app endpoints, 250 ms for console lists, 1.5 s for reports. |
| `TestNoNPlusOne` | Each list at page size 5 and 50. More statements for 50 rows means per-row queries. |
| `TestConcurrentLoad` | 64 workers for 10 s on a production-sized pool (20 connections): throughput, latency, pool waits, heap growth, and that every goroutine started by the requests has finished. |

**Micro-benchmarks** (`go test -bench`):
- `BenchmarkParseAccess` (every request);
- `BenchmarkSlotsTwoWeeks` (calendar);
- `BenchmarkCalculate` (pricing);
- `BenchmarkVerifyConcurrent` (sign-in memory).

**Flutter.**
- `test/perf/`: a 200-message chat builds only the visible bubbles; previews decode at screen size.
- `flutter run --profile --trace-startup` measures startup.

**Admin.** `src/lib/__tests__/client-bundle.test.ts` fails if a client component pulls zod (or anything marked server-only) into the browser bundle. `next build` output measures chunk sizes.

All numbers below are from one development machine (28 cores), with PostgreSQL 16 and Redis in Docker on the same host. Treat them as relative, not as production capacity.

## 2. Results

### Endpoints (p95, 300,000 bookings)

| Endpoint | Before | After | Statements |
|---|---|---|---|
| Admin: booking reference search | 321 ms | **15 ms** | 4 |
| Admin: audit log filtered by action | 174 ms | **14 ms** | 2 |
| Admin: dashboard | 157 ms | **1 ms** (cached, see §3.4) | 0 (8 when rebuilt) |
| Admin: user search | 140 ms | **7 ms** | 2 |
| Admin: reviews moderation queue | 53 ms | **1.5 ms** | 1 |
| Lawyer search, text | 80 ms | 80 ms (within budget) | 7 |
| Lawyer search, default / city / nearby | 13–28 ms | unchanged | 6 |
| Lawyer profile, services, reviews, 7-day availability | 2–5 ms | unchanged | 3–10 |
| Client: me, bookings, booking, notifications, unread, tickets | 1–2 ms | unchanged | 1–2 |
| Lawyer: bookings, earnings, transactions, onboarding, slots | 3–5 ms | unchanged | 3–7 |
| Admin lists: users, lawyers, bookings, payments, support, audit log | 5–29 ms | unchanged | 2–4 |
| Admin: analytics for a year, not cached | 961 ms | unchanged (see §4) | 18 |

**No N+1 queries:** every list costs the same number of statements for 5 rows as for 50.

### Under load (64 workers, 20 connections)

- **Throughput and latency:** 2,079 requests per second, p50 21 ms, p95 85 ms, p99 113 ms, no failures.
- **Leaks:** goroutines were back at the baseline afterwards; the heap went from 7 MB to 17 MB.

**Pool size**, same machine:

| Workers | Pool | Requests/s | p95 |
|---|---|---|---|
| 16 | 20 | 1,980 | 30 ms |
| 64 | 10 | 1,338 | 119 ms |
| 64 | 20 | 2,139 | 82 ms |
| 64 | 40 | 2,147 | 79 ms |

Above 20 connections the database, not the pool, is the limit. The default `DATABASE_MAX_CONNS=20` stays. Across API instances, keep instances × 20 below the database's `max_connections` (100 by default on Railway's PostGIS database).

### Micro-benchmarks

| Benchmark | Time | Allocations |
|---|---|---|
| Access token check | 34 µs | 67 |
| Two weeks of slots with 40 bookings | 81 µs | 61 |
| Pricing one service | 68 ns | 0 |
| 56 sign-ins at once (Argon2id, 64 MiB each) | 15 ms per sign-in; Go heap 6.0 GB → **0.65 GB** (§3.5) | |

### Flutter

- **Startup**, profile build on an Android emulator: first frame built at 294 ms, on screen at 820 ms; framework start-up takes 244 ms. `main()` only reads preferences and initialises push before `runApp`; nothing to change.
- **Lists:** a 200-message chat builds 7 bubbles. Long lists (search, bookings, notifications, transactions) use the paged, lazily built `PagedListView`.

### Admin console

- **Client JavaScript:** 792 KB → 684 KB uncompressed. The analytics and review pages no longer ship zod (about 30 KB gzipped each).
- **Server-side work:** every page renders on the server and fetches through the API with server-side pagination (page size capped at 100). Pages that need several requests run them in parallel, and the session lookup is memoised per request.

## 3. Changes

1. **Booking reference search** (`reference ILIKE '%…%'`) scanned all 300,000 bookings. Fix: a trigram index, `ix_bookings_reference_trgm` (migration 000032).
2. **User search** matches name, email or phone. Only the name had a trigram index, so the `OR` scanned every user. Fix: trigram indexes on email and phone; the planner now combines all three.
3. **Audit log action filter** (`action LIKE 'prefix%'`). A btree in the database's `en_US` collation cannot serve a prefix `LIKE`.
   - The fix: `ix_audit_logs_action` is rebuilt on `action COLLATE "C"`, and the query compares in the same collation.
   - Nothing else compares `audit_logs.action` for equality, so the old index was replaced, not kept alongside.
4. **Admin dashboard.** It summed the whole ledger and counted every booking on every page load, and both grow without limit.
   - The fix: it is now built at most once a minute and shared by all staff through Redis, like analytics.
   - The page already says "Figures as of …", so the minute is visible. The cache is keyed `la:dashboard:v1`.
5. **Password hashing memory.** Each Argon2id derivation takes 64 MiB and nothing limited how many ran at once. 50 people signing in together (or an attacker spread over many IPs, below the per-IP limits) needed over 3 GB, enough to kill a small container.
   - The fix: derivations now wait for one of `min(cores, 4)` slots. The work is CPU-bound, so throughput is unchanged; peak memory is bounded at 4 × 64 MiB plus garbage.
6. **Reviews moderation queue.** The default view (`held for review OR has an open report`, newest first) walked every review checking for reports, so it slowed as reviews grew even with nothing to moderate. Fix: the candidates now come from the two small partial indexes (`id IN (… UNION …)`); same results.
7. **Image previews (Flutter).** Chat and document previews decoded photos at full size (12 MP is about 48 MB), and each preview link is new, so the image cache kept pixels it would never reuse. Fix: `PreviewImage` decodes at twice the screen width (enough to zoom), about 14 MB, and evicts the image when the preview closes.
8. **zod in the browser (admin).**
   - **The cause:** the analytics line chart and the review moderation form imported helpers from modules that also define zod schemas.
   - **The fix:** chart formatting moved to `lib/console/chart-format.ts`; the form uses `lib/reviews/reason.ts` and `lib/api/error-message.ts`. None of these import zod.
   - **The guard:** a test now follows every client component's imports and fails if zod is reached.

## 4. Checked and left alone

| Area | Finding | Why unchanged |
|---|---|---|
| Analytics for a year, not cached (961 ms) | 18 aggregate queries over about 300,000 bookings and 520,000 platform ledger lines, in one read-only snapshot. A covering index made the money query index-only (0 heap reads) but still 276 ms: the time is spent bucketing and summing rows, not reading them. | Within the 1.5 s budget, and cached for a minute. The real fix (daily rollup tables) is not needed at this size. The covering index was reverted. |
| Lawyer text search (80 ms) | Full-text ranking plus name similarity over 20,000 lawyers. | Within budget (see API_DESIGN). |
| Audit log count (25–75 ms) | An exact count of 30 days of entries, about 670,000 rows here. | Grows with log volume. Capping it would change the API and the console's pagination; revisit if the log reaches several million entries a month. |
| Deep pages of admin lists | Page 100,000 of the audit log takes 500 ms (OFFSET). | Staff filter rather than page that far; the page size is capped. |
| 29 foreign keys without an index | All point at users (actors, creators) or are covered by another index; they only matter when a referenced row is hard-deleted. | Nothing hard-deletes users or those rows (accounts are soft-deleted). Extra indexes would slow every insert. |
| Database calls in loops (12) | All bounded (a request's few attachments, availability windows, price items or ledger lines) or batched jobs (100 rows per query). | No N+1 on a read path (confirmed by `TestNoNPlusOne`). |
| Redis | Every key has an expiry; rate limiting is one script call; the principal cache is one GET per request. The chat hub pattern-subscribes to all user channels, so each API instance receives every chat event. | Fine at this scale. With many instances, subscribe per connected user instead. |
| Chat list (Flutter) | `ListView(children: …)` already lays out only visible bubbles: 7 of 200, the same as with `ListView.builder`. | No measurable gain; the change was reverted after measuring. The benchmark stays as a guard. |
| Avatars (Flutter) | Stored at most 512 px, shown one at a time. | Decoding smaller could blur non-square photos for no real saving. |
| Booking summary timer | Rebuilds the summary once a second for at most 15 minutes. | A rebuild costs well under a millisecond. |
| Catalogue requests (Flutter) | Categories are cached for the app session; lawyer profiles and availability refetch to stay fresh. | Intended. |

## 5. Running the benchmarks

```bash
docker compose up -d postgres redis
# create an empty perf database, then seed it (about 75 s)
docker compose exec postgres psql -U legaladvisory -c "CREATE DATABASE legaladvisory_perf"
cd backend
PERF_DATABASE_URL=postgres://legaladvisory:<local password>@localhost:55432/legaladvisory_perf?sslmode=disable \
  go run ./cmd/perfseed

# API latency, N+1 and load (also: PERF_WORKERS, PERF_POOL)
PERF_DATABASE_URL=… TEST_REDIS_URL=redis://… go test -tags perf -v ./perf/
# Query plans for search
PERF_DATABASE_URL=… go test -tags perf -run TestExplainSearch -v ./internal/lawyers/
# Micro-benchmarks
go test -run XXX -bench . -benchmem ./internal/auth/ ./internal/availability/ ./pkg/pricing/ ./pkg/password/

cd ../frontend && flutter test test/perf/
cd ../admin && npx vitest run src/lib/__tests__/client-bundle.test.ts && npx next build
```

The perf tests skip themselves without `PERF_DATABASE_URL`, so they never run in CI by accident. They are meant to be run before a release and after changes to queries or indexes.
