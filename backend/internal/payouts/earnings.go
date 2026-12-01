package payouts

import (
	"context"
	"encoding/base64"
	"net/http"
	"strconv"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// Totals sums a lawyer's earnings by kind. Moving money between the lawyer's
// own accounts (release, holding for a payout) is not earning anything, and
// payouts are reported separately.
type Totals struct {
	BookingAmount int64 `json:"booking_amount"`
	PlatformFees  int64 `json:"platform_fees"` // negative: what the platform kept
	Refunds       int64 `json:"refunds"`       // negative
	Adjustments   int64 `json:"adjustments"`
	Net           int64 `json:"net"`
}

// PeriodTotals is Totals for days in the lawyer's time zone.
type PeriodTotals struct {
	Totals
	From     string `json:"from"`
	To       string `json:"to"`
	Timezone string `json:"timezone"`
}

// EarningsSummary is GET /lawyer/earnings.
type EarningsSummary struct {
	Currency         string       `json:"currency"`
	Balances         Balances     `json:"balances"`
	PaidOut          int64        `json:"paid_out"`
	Period           PeriodTotals `json:"period"`
	Lifetime         Totals       `json:"lifetime"`
	ReleaseAfterDays int          `json:"release_after_days"`
}

func (m *Module) totals(ctx context.Context, lawyerID uuid.UUID, from, to *time.Time) (Totals, error) {
	q := `SELECT event_type, sum(CASE direction WHEN 'CREDIT' THEN amount ELSE -amount END) FROM ledger_entries
		 WHERE lawyer_id = $1 AND event_type IN ('BOOKING_AMOUNT', 'PLATFORM_FEE', 'REFUND', 'ADJUSTMENT')`
	args := []any{lawyerID}
	if from != nil {
		q += ` AND created_at >= $2 AND created_at < $3`
		args = append(args, *from, *to)
	}
	rows, err := m.deps.Tx.Conn(ctx).Query(ctx, q+` GROUP BY event_type`, args...)
	if err != nil {
		return Totals{}, err
	}
	var t Totals
	var event string
	var sum int64
	_, err = pgx.ForEachRow(rows, []any{&event, &sum}, func() error {
		switch event {
		case EventBookingAmount:
			t.BookingAmount = sum
		case EventPlatformFee:
			t.PlatformFees = sum
		case EventRefund:
			t.Refunds = sum
		case EventAdjustment:
			t.Adjustments = sum
		}
		return nil
	})
	t.Net = t.BookingAmount + t.PlatformFees + t.Refunds + t.Adjustments
	return t, err
}

func (m *Module) summary(ctx context.Context, lawyerID uuid.UUID) (EarningsSummary, error) {
	out := EarningsSummary{Currency: "INR", ReleaseAfterDays: int(ReleaseAfter / (24 * time.Hour))}
	var err error
	if out.Balances, err = m.balances(ctx, lawyerID); err != nil {
		return out, err
	}
	if out.Lifetime, err = m.totals(ctx, lawyerID, nil, nil); err != nil {
		return out, err
	}
	err = m.deps.Tx.Conn(ctx).QueryRow(ctx, `SELECT coalesce(sum(amount), 0) FROM payouts WHERE lawyer_id = $1 AND status = 'COMPLETED'`,
		lawyerID).Scan(&out.PaidOut)
	return out, err
}

// ownProfile returns the caller's lawyer profile.
func (m *Module) ownProfile(r *http.Request) (uuid.UUID, error) {
	p, err := m.principal(r)
	if err != nil {
		return uuid.Nil, err
	}
	id, err := m.lawyers.ProfileIDForUser(r.Context(), p.UserID)
	if err != nil {
		return uuid.Nil, err
	}
	if id == nil {
		return uuid.Nil, response.Forbidden()
	}
	return *id, nil
}

// lawyerEarnings is the earnings dashboard: balances, what has been paid
// out, and earnings for a period (?from=&to=, dates in the lawyer's time
// zone; default the last 30 days) and since the start. Every figure is a sum
// of ledger entries computed here.
func (m *Module) lawyerEarnings(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	lawyerID, err := m.ownProfile(r)
	if err != nil {
		return err
	}
	tz, err := m.lawyers.Timezone(ctx, lawyerID)
	if err != nil {
		return err
	}
	loc, err := time.LoadLocation(tz)
	if err != nil {
		loc = time.UTC
	}
	now := m.now().In(loc)
	today := time.Date(now.Year(), now.Month(), now.Day(), 0, 0, 0, 0, loc)
	from, to, err := period(r, today)
	if err != nil {
		return err
	}
	out, err := m.summary(ctx, lawyerID)
	if err != nil {
		return err
	}
	end := to.AddDate(0, 0, 1)
	totals, err := m.totals(ctx, lawyerID, &from, &end)
	if err != nil {
		return err
	}
	out.Period = PeriodTotals{Totals: totals, From: from.Format(time.DateOnly), To: to.Format(time.DateOnly), Timezone: loc.String()}
	response.OK(w, out, "")
	return nil
}

// period reads from/to (dates in the lawyer's zone, inclusive).
func period(r *http.Request, today time.Time) (time.Time, time.Time, error) {
	q := r.URL.Query()
	parse := func(name string, def time.Time) (time.Time, error) {
		raw := q.Get(name)
		if raw == "" {
			return def, nil
		}
		d, err := time.ParseInLocation(time.DateOnly, raw, today.Location())
		if err != nil {
			return time.Time{}, response.Validation([]response.FieldError{{Field: name, Code: "date", Message: "must be a date (YYYY-MM-DD)"}})
		}
		return d, nil
	}
	to, err := parse("to", today)
	if err != nil {
		return to, to, err
	}
	from, err := parse("from", to.AddDate(0, 0, -29))
	if err != nil {
		return from, to, err
	}
	if from.After(to) {
		return from, to, response.Validation([]response.FieldError{{Field: "from", Code: "range", Message: "must not be after to"}})
	}
	if to.Sub(from) > 366*24*time.Hour {
		return from, to, response.Validation([]response.FieldError{{Field: "to", Code: "range", Message: "must be at most 366 days after from"}})
	}
	return from, to, nil
}

// Transaction is one line of a lawyer's statement: the effect of one kind of
// entry in one journal on what the lawyer is owed.
type Transaction struct {
	ID               string     `json:"id"`
	Type             string     `json:"type"`
	Amount           int64      `json:"amount"` // positive adds to what the lawyer is owed
	BookingID        *uuid.UUID `json:"booking_id"`
	BookingReference *string    `json:"booking_reference"`
	PayoutID         *uuid.UUID `json:"payout_id"`
	Description      *string    `json:"description"`
	CreatedAt        time.Time  `json:"created_at"`
}

var transactionTypes = []string{EventBookingAmount, EventPlatformFee, EventRefund, EventAdjustment, EventPayout, EventPayoutReversed}

// lawyerTransactions is the lawyer's transaction history, newest first,
// keyset paginated, optionally one ?type=. Movements between the lawyer's own
// accounts (release, holding money for a payout, a failed payout returning
// it) change nothing the lawyer is owed and are not listed.
func (m *Module) lawyerTransactions(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	lawyerID, err := m.ownProfile(r)
	if err != nil {
		return err
	}
	page, err := validator.ParsePage(r)
	if err != nil {
		return err
	}
	typ, err := validator.QueryEnum(r, "type", transactionTypes...)
	if err != nil {
		return err
	}
	args := []any{lawyerID, page.Limit + 1}
	where := ""
	if typ != "" {
		args = append(args, typ)
		where += ` AND event_type = $3`
	}
	if page.Cursor != "" {
		t, journal, event, err := decodeTxCursor(page.Cursor)
		if err != nil {
			return err
		}
		n := len(args)
		args = append(args, t, journal, event)
		where += ` AND (created_at, journal_id, event_type) < ($` + strconv.Itoa(n+1) + `, $` + strconv.Itoa(n+2) + `, $` + strconv.Itoa(n+3) + `)`
	}
	rows, err := m.deps.Tx.Conn(ctx).Query(ctx, `
		SELECT journal_id, event_type, created_at, amount, booking_id, payout_id, description FROM (
			SELECT journal_id, event_type, min(created_at) AS created_at,
			       sum(CASE direction WHEN 'CREDIT' THEN amount ELSE -amount END) AS amount,
			       (array_agg(booking_id))[1] AS booking_id, (array_agg(payout_id))[1] AS payout_id,
			       (array_agg(description))[1] AS description
			  FROM ledger_entries WHERE lawyer_id = $1
			 GROUP BY journal_id, event_type) t
		 WHERE amount <> 0`+where+`
		 ORDER BY created_at DESC, journal_id DESC, event_type DESC LIMIT $2`, args...)
	if err != nil {
		return err
	}
	type row struct {
		Journal     uuid.UUID
		Event       string
		CreatedAt   time.Time
		Amount      int64
		Booking     *uuid.UUID
		Payout      *uuid.UUID
		Description *string
	}
	list, err := pgx.CollectRows(rows, pgx.RowToStructByPos[row])
	if err != nil {
		return err
	}
	var next *string
	if len(list) > page.Limit {
		list = list[:page.Limit]
		last := list[len(list)-1]
		c := encodeTxCursor(last.CreatedAt, last.Journal, last.Event)
		next = &c
	}
	var bookingIDs []uuid.UUID
	for _, x := range list {
		if x.Booking != nil {
			bookingIDs = append(bookingIDs, *x.Booking)
		}
	}
	facts, err := m.bookings.FactsFor(ctx, bookingIDs)
	if err != nil {
		return err
	}
	items := make([]Transaction, 0, len(list))
	for _, x := range list {
		t := Transaction{ID: x.Journal.String() + ":" + x.Event, Type: x.Event, Amount: x.Amount, BookingID: x.Booking, PayoutID: x.Payout,
			CreatedAt: x.CreatedAt}
		if x.Event == EventAdjustment {
			t.Description = x.Description
		}
		if x.Booking != nil {
			if f := facts[*x.Booking]; f != nil {
				ref := f.Reference
				t.BookingReference = &ref
			}
		}
		items = append(items, t)
	}
	response.OK(w, map[string]any{"items": items, "next_cursor": next}, "")
	return nil
}

// PayoutView is a payout as the lawyer sees it.
type PayoutView struct {
	ID            uuid.UUID  `json:"id"`
	Amount        int64      `json:"amount"`
	Currency      string     `json:"currency"`
	Status        string     `json:"status"`
	UTR           *string    `json:"utr"`
	FailureReason *string    `json:"failure_reason"`
	CreatedAt     time.Time  `json:"created_at"`
	ProcessingAt  *time.Time `json:"processing_at"`
	PaidAt        *time.Time `json:"paid_at"`
	FailedAt      *time.Time `json:"failed_at"`
	ReversedAt    *time.Time `json:"reversed_at"`
}

const payoutViewCols = `id, amount, currency, status, utr, failure_reason, created_at, processing_at, paid_at, failed_at, reversed_at`

// lawyerPayouts lists the caller's payouts and their status, newest first.
func (m *Module) lawyerPayouts(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	lawyerID, err := m.ownProfile(r)
	if err != nil {
		return err
	}
	page, err := validator.ParsePage(r)
	if err != nil {
		return err
	}
	args := []any{lawyerID, page.Limit + 1}
	where := ""
	if page.Cursor != "" {
		t, id, err := decodeCursor(page.Cursor)
		if err != nil {
			return err
		}
		args = append(args, t, id)
		where = ` AND (created_at, id) < ($3, $4)`
	}
	rows, err := m.deps.Tx.Conn(ctx).Query(ctx, `SELECT `+payoutViewCols+` FROM payouts WHERE lawyer_id = $1`+where+`
		 ORDER BY created_at DESC, id DESC LIMIT $2`, args...)
	if err != nil {
		return err
	}
	list, err := pgx.CollectRows(rows, pgx.RowToStructByPos[PayoutView])
	if err != nil {
		return err
	}
	var next *string
	if len(list) > page.Limit {
		list = list[:page.Limit]
		c := encodeCursor(list[len(list)-1].CreatedAt, list[len(list)-1].ID)
		next = &c
	}
	if list == nil {
		list = []PayoutView{}
	}
	response.OK(w, map[string]any{"items": list, "next_cursor": next}, "")
	return nil
}

func badCursor() error {
	return response.Validation([]response.FieldError{{Field: "cursor", Code: "invalid", Message: "is not a valid cursor"}})
}

func encodeCursor(t time.Time, id uuid.UUID) string {
	return base64.RawURLEncoding.EncodeToString([]byte(t.UTC().Format(time.RFC3339Nano) + "|" + id.String()))
}

func decodeCursor(c string) (time.Time, uuid.UUID, error) {
	raw, err := base64.RawURLEncoding.DecodeString(c)
	if err != nil {
		return time.Time{}, uuid.Nil, badCursor()
	}
	ts, idPart, ok := strings.Cut(string(raw), "|")
	if !ok {
		return time.Time{}, uuid.Nil, badCursor()
	}
	t, err1 := time.Parse(time.RFC3339Nano, ts)
	id, err2 := uuid.Parse(idPart)
	if err1 != nil || err2 != nil {
		return time.Time{}, uuid.Nil, badCursor()
	}
	return t, id, nil
}

func encodeTxCursor(t time.Time, journal uuid.UUID, event string) string {
	return base64.RawURLEncoding.EncodeToString([]byte(t.UTC().Format(time.RFC3339Nano) + "|" + journal.String() + "|" + event))
}

func decodeTxCursor(c string) (time.Time, uuid.UUID, string, error) {
	raw, err := base64.RawURLEncoding.DecodeString(c)
	if err != nil {
		return time.Time{}, uuid.Nil, "", badCursor()
	}
	parts := strings.Split(string(raw), "|")
	if len(parts) != 3 {
		return time.Time{}, uuid.Nil, "", badCursor()
	}
	t, err1 := time.Parse(time.RFC3339Nano, parts[0])
	id, err2 := uuid.Parse(parts[1])
	valid := false
	for _, e := range transactionTypes {
		valid = valid || e == parts[2]
	}
	if err1 != nil || err2 != nil || !valid {
		return time.Time{}, uuid.Nil, "", badCursor()
	}
	return t, id, parts[2], nil
}
