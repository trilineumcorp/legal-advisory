package analytics

import (
	"context"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
)

// The queries. Each one filters an indexed time column by the period
// (migration 000028; the index each relies on is named beside it and checked
// by queries_test.go), aggregates in Postgres and returns at most one row per
// bucket plus a total row (GROUPING SETS), or a top-N list. Nothing reads
// whole tables into memory.
//
// Series queries take $1 = bucket size, $2/$3 = the period [from, end).
// The others take $1/$2 = the period (and $3 = a limit).

// bucket is the bucket key of a timestamp column: the start date of its day,
// ISO week or month in India time, as YYYY-MM-DD.
func bucket(col string) string {
	return `to_char(date_trunc($1, ` + col + ` AT TIME ZONE 'Asia/Kolkata'), 'YYYY-MM-DD')`
}

const perBucketAndTotal = ` GROUP BY GROUPING SETS ((1), ())`

// Clients and lawyers (staff are not marketplace users); deleted accounts are
// left out.
const userFilter = `deleted_at IS NULL AND account_type IN ('CLIENT', 'LAWYER')`

// endedEarly matches paid bookings cancelled or rejected in [from, to); it
// repeats ix_bookings_ended_early's predicate and expression so the index is
// used.
func endedEarly(from, to string) string {
	return `paid_at IS NOT NULL AND (cancelled_at IS NOT NULL OR rejected_at IS NOT NULL)
	AND COALESCE(cancelled_at, rejected_at) >= ` + from + ` AND COALESCE(cancelled_at, rejected_at) < ` + to
}

// cancelledBy is who ended a booking early; a rejection is the lawyer's.
const cancelledBy = `COALESCE(cancelled_by_role, 'LAWYER')`

var (
	// ix_users_created
	sqlUsersTotal = `SELECT count(*) FROM users WHERE ` + userFilter + ` AND created_at < $1`
	// ix_users_created
	sqlNewUsers = `SELECT ` + bucket("created_at") + `, count(*) FROM users
		WHERE ` + userFilter + ` AND created_at >= $2 AND created_at < $3` + perBucketAndTotal
	// ix_refresh_tokens_issued: a token is issued at sign-in and at every refresh.
	sqlActiveUsers = `SELECT ` + bucket("t.issued_at") + `, count(DISTINCT t.user_id)
		FROM refresh_tokens t JOIN users u ON u.id = t.user_id
		WHERE t.issued_at >= $2 AND t.issued_at < $3 AND u.account_type IN ('CLIENT', 'LAWYER')` + perBucketAndTotal
	// Status counts are as of now, for the lawyers who existed by the end of
	// the period (all lawyers for a period ending today).
	sqlLawyers = `SELECT
			count(*) FILTER (WHERE created_at < $2),
			count(*) FILTER (WHERE created_at < $2 AND verification_status = 'APPROVED'),
			count(*) FILTER (WHERE created_at < $2 AND verification_status IN ('SUBMITTED', 'UNDER_REVIEW')),
			count(*) FILTER (WHERE created_at < $2 AND verification_status = 'SUSPENDED'),
			count(*) FILTER (WHERE created_at >= $1 AND created_at < $2)
		FROM lawyer_profiles WHERE deleted_at IS NULL`
	// ix_lawyer_status_events_action
	sqlApprovedInPeriod = `SELECT count(DISTINCT lawyer_id) FROM lawyer_status_events
		WHERE action = 'APPROVED' AND occurred_at >= $1 AND occurred_at < $2`
	// ix_bookings_paid_at: bookings are counted when paid (unpaid holds are not bookings).
	sqlPaid = `SELECT ` + bucket("paid_at") + `, count(*), coalesce(sum(total_amount), 0)::bigint
		FROM bookings WHERE paid_at >= $2 AND paid_at < $3` + perBucketAndTotal
	// ix_bookings_completed_at
	sqlCompleted = `SELECT ` + bucket("completed_at") + `, count(*), count(DISTINCT lawyer_id)
		FROM bookings WHERE completed_at >= $2 AND completed_at < $3` + perBucketAndTotal
	// ix_bookings_ended_early
	sqlCancelled = `SELECT ` + bucket("COALESCE(cancelled_at, rejected_at)") + `, count(*),
			count(*) FILTER (WHERE ` + cancelledBy + ` = 'CLIENT'),
			count(*) FILTER (WHERE ` + cancelledBy + ` = 'LAWYER'),
			count(*) FILTER (WHERE ` + cancelledBy + ` = 'ADMIN'),
			count(*) FILTER (WHERE ` + cancelledBy + ` = 'SYSTEM')
		FROM bookings WHERE ` + endedEarly("$2", "$3") + perBucketAndTotal
	// ix_bookings_started_at
	sqlConsultations = `SELECT ` + bucket("started_at") + `, count(*),
			count(*) FILTER (WHERE mode = 'VIDEO'), count(*) FILTER (WHERE mode = 'AUDIO'),
			count(*) FILTER (WHERE mode = 'CHAT'), count(*) FILTER (WHERE mode = 'IN_PERSON')
		FROM bookings WHERE started_at >= $2 AND started_at < $3` + perBucketAndTotal
	// ix_consultation_sessions_ended: time both parties were connected.
	sqlCallMinutes = `SELECT avg(LEAST(total_client_seconds, total_lawyer_seconds)) / 60.0
		FROM consultation_sessions
		WHERE ended_at IS NOT NULL AND client_joined_at IS NOT NULL AND lawyer_joined_at IS NOT NULL
		  AND ended_at >= $1 AND ended_at < $2`
	// ix_ledger_entries_platform_account. Same definitions as the reports
	// page (payouts.PlatformMoney): revenue is captured client payments for
	// bookings; platform fees are commission and fees net of refund adjustments.
	sqlMoney = `SELECT ` + bucket("created_at") + `,
			coalesce(sum(amount) FILTER (WHERE account = 'PLATFORM_CASH' AND direction = 'DEBIT'
			                             AND event_type = 'PAYMENT_CAPTURED' AND booking_id IS NOT NULL), 0)::bigint,
			coalesce(sum(CASE direction WHEN 'CREDIT' THEN amount ELSE -amount END)
			         FILTER (WHERE account = 'PLATFORM_COMMISSION'), 0)::bigint
		FROM ledger_entries
		WHERE lawyer_id IS NULL AND account IN ('PLATFORM_CASH', 'PLATFORM_COMMISSION')
		  AND created_at >= $2 AND created_at < $3` + perBucketAndTotal
	// ix_refunds_processed
	sqlRefunds = `SELECT ` + bucket("processed_at") + `, coalesce(sum(amount), 0)::bigint, count(*)
		FROM refunds WHERE status = 'PROCESSED' AND processed_at >= $2 AND processed_at < $3` + perBucketAndTotal
	// ix_reviews_visible_created
	sqlRating = `SELECT avg(rating)::float8, count(*) FROM reviews
		WHERE status = 'VISIBLE' AND created_at >= $1 AND created_at < $2`
	// All time, from the per-lawyer aggregates kept by trg_reviews_refresh_lawyer_rating.
	sqlRatingAllTime = `SELECT (sum(rating_avg * rating_count) / NULLIF(sum(rating_count), 0))::float8,
			coalesce(sum(rating_count), 0)
		FROM lawyer_profiles WHERE rating_count > 0`
	// ix_bookings_paid_at, then primary keys.
	sqlCategories = `SELECT c.id, c.name, parent.name, count(*), count(b.completed_at), coalesce(sum(b.total_amount), 0)::bigint
		FROM bookings b
		JOIN lawyer_services ls ON ls.id = b.lawyer_service_id
		JOIN legal_services s ON s.id = ls.legal_service_id
		JOIN legal_categories c ON c.id = s.category_id
		LEFT JOIN legal_categories parent ON parent.id = c.parent_id
		WHERE b.paid_at >= $1 AND b.paid_at < $2
		GROUP BY c.id, c.name, parent.name
		ORDER BY count(*) DESC, 6 DESC, c.name
		LIMIT $3`
	// ix_bookings_paid_at, ix_bookings_completed_at, ix_bookings_ended_early.
	// Each part aggregates per lawyer first; only the top rows are joined.
	sqlTopLawyers = `
		WITH paid AS (
			SELECT lawyer_id, count(*) AS n, sum(total_amount) AS value FROM bookings
			 WHERE paid_at >= $1 AND paid_at < $2 GROUP BY lawyer_id),
		done AS (
			SELECT lawyer_id, count(*) AS n FROM bookings
			 WHERE completed_at >= $1 AND completed_at < $2 GROUP BY lawyer_id),
		early AS (
			SELECT lawyer_id, count(*) AS n FROM bookings WHERE ` + endedEarly("$1", "$2") + ` GROUP BY lawyer_id),
		ranked AS (
			SELECT l.lawyer_id, coalesce(paid.n, 0) AS bookings, coalesce(paid.value, 0) AS value,
			       coalesce(done.n, 0) AS completed, coalesce(early.n, 0) AS cancelled
			  FROM (SELECT lawyer_id FROM paid UNION SELECT lawyer_id FROM done UNION SELECT lawyer_id FROM early) l
			  LEFT JOIN paid USING (lawyer_id) LEFT JOIN done USING (lawyer_id) LEFT JOIN early USING (lawyer_id)
			 ORDER BY completed DESC, bookings DESC, l.lawyer_id
			 LIMIT $3)
		SELECT r.lawyer_id, lp.display_name, lp.rating_avg::float8, lp.rating_count, r.bookings, r.completed,
		       r.cancelled, r.value::bigint
		  FROM ranked r JOIN lawyer_profiles lp ON lp.id = r.lawyer_id
		 ORDER BY r.completed DESC, r.bookings DESC, lp.display_name`
)

// db is the read-only snapshot all queries of one report run in.
type db interface {
	Query(ctx context.Context, sql string, args ...any) (pgx.Rows, error)
	QueryRow(ctx context.Context, sql string, args ...any) pgx.Row
}

// series holds values per bucket and in total (the row whose bucket is NULL).
type series[T any] struct {
	byBucket map[string]T
	total    T
}

// collect runs a series query; scan names the values after the bucket.
func collect[T any](ctx context.Context, q db, sql string, p Period, scan func(v *T) []any) (series[T], error) {
	out := series[T]{byBucket: map[string]T{}}
	rows, err := q.Query(ctx, sql, p.Interval, p.From, p.End)
	if err != nil {
		return out, err
	}
	defer rows.Close()
	for rows.Next() {
		var b *string
		var v T
		if err := rows.Scan(append([]any{&b}, scan(&v)...)...); err != nil {
			return out, err
		}
		if b == nil {
			out.total = v
		} else {
			out.byBucket[*b] = v
		}
	}
	return out, rows.Err()
}

type (
	userRow         struct{ New int64 }
	activeRow       struct{ Active int64 }
	paidRow         struct{ Bookings, Value int64 }
	completedRow    struct{ Completed, ActiveLawyers int64 }
	cancelledRow    struct{ Cancelled, Client, Lawyer, Admin, Sys int64 }
	consultationRow struct{ Started, Video, Audio, Chat, InPerson int64 }
	moneyRow        struct{ Revenue, PlatformFees int64 }
	refundRow       struct{ Amount, Count int64 }
)

func (m *Module) users(ctx context.Context, q db, p Period) (int64, series[userRow], error) {
	var total int64
	if err := q.QueryRow(ctx, sqlUsersTotal, p.End).Scan(&total); err != nil {
		return 0, series[userRow]{}, err
	}
	s, err := collect(ctx, q, sqlNewUsers, p, func(v *userRow) []any { return []any{&v.New} })
	return total, s, err
}

func (m *Module) activeUsers(ctx context.Context, q db, p Period) (series[activeRow], error) {
	return collect(ctx, q, sqlActiveUsers, p, func(v *activeRow) []any { return []any{&v.Active} })
}

func (m *Module) lawyers(ctx context.Context, q db, p Period) (Lawyers, error) {
	var l Lawyers
	if err := q.QueryRow(ctx, sqlLawyers, p.From, p.End).Scan(&l.Total, &l.Approved, &l.Pending, &l.Suspended, &l.New); err != nil {
		return l, err
	}
	err := q.QueryRow(ctx, sqlApprovedInPeriod, p.From, p.End).Scan(&l.ApprovedInPeriod)
	return l, err
}

func (m *Module) paidBookings(ctx context.Context, q db, p Period) (series[paidRow], error) {
	return collect(ctx, q, sqlPaid, p, func(v *paidRow) []any { return []any{&v.Bookings, &v.Value} })
}

func (m *Module) completedBookings(ctx context.Context, q db, p Period) (series[completedRow], error) {
	return collect(ctx, q, sqlCompleted, p, func(v *completedRow) []any { return []any{&v.Completed, &v.ActiveLawyers} })
}

func (m *Module) cancelledBookings(ctx context.Context, q db, p Period) (series[cancelledRow], error) {
	return collect(ctx, q, sqlCancelled, p, func(v *cancelledRow) []any {
		return []any{&v.Cancelled, &v.Client, &v.Lawyer, &v.Admin, &v.Sys}
	})
}

func (m *Module) consultations(ctx context.Context, q db, p Period) (series[consultationRow], error) {
	return collect(ctx, q, sqlConsultations, p, func(v *consultationRow) []any {
		return []any{&v.Started, &v.Video, &v.Audio, &v.Chat, &v.InPerson}
	})
}

func (m *Module) averageCallMinutes(ctx context.Context, q db, p Period) (*float64, error) {
	var avg *float64
	err := q.QueryRow(ctx, sqlCallMinutes, p.From, p.End).Scan(&avg)
	return avg, err
}

func (m *Module) money(ctx context.Context, q db, p Period) (series[moneyRow], error) {
	return collect(ctx, q, sqlMoney, p, func(v *moneyRow) []any { return []any{&v.Revenue, &v.PlatformFees} })
}

func (m *Module) refunds(ctx context.Context, q db, p Period) (series[refundRow], error) {
	return collect(ctx, q, sqlRefunds, p, func(v *refundRow) []any { return []any{&v.Amount, &v.Count} })
}

func (m *Module) rating(ctx context.Context, q db, p Period) (Rating, error) {
	var r Rating
	if err := q.QueryRow(ctx, sqlRating, p.From, p.End).Scan(&r.Average, &r.Reviews); err != nil {
		return r, err
	}
	err := q.QueryRow(ctx, sqlRatingAllTime).Scan(&r.AllTimeAverage, &r.AllTimeReviews)
	return r, err
}

func (m *Module) categories(ctx context.Context, q db, p Period) ([]Category, error) {
	rows, err := q.Query(ctx, sqlCategories, p.From, p.End, topN)
	if err != nil {
		return nil, err
	}
	return pgx.CollectRows(rows, func(r pgx.CollectableRow) (Category, error) {
		var c Category
		err := r.Scan(&c.ID, &c.Name, &c.Parent, &c.Bookings, &c.Completed, &c.Value)
		return c, err
	})
}

// topLawyers ranks lawyers by consultations completed in the period, then by
// bookings.
func (m *Module) topLawyers(ctx context.Context, q db, p Period) ([]LawyerActivity, error) {
	rows, err := q.Query(ctx, sqlTopLawyers, p.From, p.End, topN)
	if err != nil {
		return nil, err
	}
	return pgx.CollectRows(rows, func(r pgx.CollectableRow) (LawyerActivity, error) {
		var l LawyerActivity
		err := r.Scan(&l.ID, &l.Name, &l.Rating, &l.Reviews, &l.Bookings, &l.Completed, &l.Cancelled, &l.Value)
		return l, err
	})
}

// Lawyers counts lawyer profiles. The status counts are as of now, for the
// lawyers who existed by the end of the period.
type Lawyers struct {
	Total            int64 `json:"total"`
	Approved         int64 `json:"approved"`
	Pending          int64 `json:"pending"`
	Suspended        int64 `json:"suspended"`
	New              int64 `json:"new"`
	ApprovedInPeriod int64 `json:"approved_in_period"`
}

// Rating is the average review rating.
type Rating struct {
	Average        *float64 `json:"average"`
	Reviews        int64    `json:"reviews"`
	AllTimeAverage *float64 `json:"all_time_average"`
	AllTimeReviews int64    `json:"all_time_reviews"`
}

// Category is a legal category's bookings in the period.
type Category struct {
	ID        uuid.UUID `json:"id"`
	Name      string    `json:"name"`
	Parent    *string   `json:"parent"`
	Bookings  int64     `json:"bookings"`
	Completed int64     `json:"completed"`
	Value     int64     `json:"value"`
}

// LawyerActivity is one lawyer's activity in the period.
type LawyerActivity struct {
	ID        uuid.UUID `json:"id"`
	Name      string    `json:"name"`
	Rating    *float64  `json:"rating"`
	Reviews   int64     `json:"reviews"`
	Bookings  int64     `json:"bookings"`
	Completed int64     `json:"completed"`
	Cancelled int64     `json:"cancelled"`
	Value     int64     `json:"value"`
}

// Query is an analytics query and the index it is written for. Tests use the
// list to check that the planner can answer each one from its index.
type Query struct {
	Name  string
	SQL   string
	Index string
	Args  func(p Period) []any
}

// Queries lists the queries that filter by an indexed time range.
func Queries() []Query {
	series := func(p Period) []any { return []any{p.Interval, p.From, p.End} }
	period := func(p Period) []any { return []any{p.From, p.End} }
	limited := func(p Period) []any { return []any{p.From, p.End, topN} }
	return []Query{
		{"new users", sqlNewUsers, "ix_users_created", series},
		{"active users", sqlActiveUsers, "ix_refresh_tokens_issued", series},
		{"lawyers approved", sqlApprovedInPeriod, "ix_lawyer_status_events_action", period},
		{"bookings paid", sqlPaid, "ix_bookings_paid_at", series},
		{"bookings completed", sqlCompleted, "ix_bookings_completed_at", series},
		{"bookings cancelled", sqlCancelled, "ix_bookings_ended_early", series},
		{"consultations", sqlConsultations, "ix_bookings_started_at", series},
		{"call length", sqlCallMinutes, "ix_consultation_sessions_ended", period},
		{"money", sqlMoney, "ix_ledger_entries_platform_account", series},
		{"refunds", sqlRefunds, "ix_refunds_processed", series},
		{"rating", sqlRating, "ix_reviews_visible_created", period},
		{"categories", sqlCategories, "ix_bookings_paid_at", limited},
		{"top lawyers", sqlTopLawyers, "ix_bookings_ended_early", limited},
	}
}
