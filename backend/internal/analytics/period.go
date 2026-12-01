package analytics

import (
	"net/http"
	"time"

	"github.com/trilineum/legaladvisory/backend/pkg/response"
)

// Bucket sizes of the time series.
const (
	IntervalDay   = "day"
	IntervalWeek  = "week"
	IntervalMonth = "month"

	// maxDays bounds a period, so every query covers at most a year.
	maxDays = 366
	// defaultDays is the period when none is given: the last 30 days.
	defaultDays = 30
)

// ist is the business time zone: days, weeks and months start at midnight
// India time, like the rest of the console.
var ist = func() *time.Location {
	if loc, err := time.LoadLocation("Asia/Kolkata"); err == nil {
		return loc
	}
	return time.FixedZone("IST", 5*3600+1800)
}()

// Period is a validated date range: [From, End) in India time, both at
// midnight, with the bucket size of the series.
type Period struct {
	From     time.Time // first day, 00:00 IST
	End      time.Time // the day after the last day, 00:00 IST
	Interval string
}

// Days is the number of days in the period.
func (p Period) Days() int {
	return int(p.End.Sub(p.From).Hours()/24 + 0.5)
}

// ParsePeriod reads ?from=&to= (dates, inclusive; default the last 30 days
// up to today) and ?interval=day|week|month (default chosen by length).
func ParsePeriod(r *http.Request, now time.Time) (Period, error) {
	q := r.URL.Query()
	today := midnight(now)
	var fields []response.FieldError
	day := func(name string, def time.Time) time.Time {
		raw := q.Get(name)
		if raw == "" {
			return def
		}
		d, err := time.ParseInLocation(time.DateOnly, raw, ist)
		if err != nil {
			fields = append(fields, response.FieldError{Field: name, Code: "date", Message: "must be a date (YYYY-MM-DD)"})
			return def
		}
		return d
	}
	last := day("to", today)
	first := day("from", last.AddDate(0, 0, -(defaultDays-1)))
	p := Period{From: first, End: last.AddDate(0, 0, 1)}
	switch {
	case first.After(last):
		fields = append(fields, response.FieldError{Field: "from", Code: "range", Message: "must not be after to"})
	case p.Days() > maxDays:
		fields = append(fields, response.FieldError{Field: "from", Code: "range", Message: "must be at most 366 days before to"})
	}
	switch iv := q.Get("interval"); iv {
	case "":
		p.Interval = defaultInterval(p.Days())
	case IntervalDay, IntervalWeek, IntervalMonth:
		p.Interval = iv
	default:
		fields = append(fields, response.FieldError{Field: "interval", Code: "oneof", Message: "must be day, week or month"})
	}
	if len(fields) > 0 {
		return Period{}, response.Validation(fields)
	}
	return p, nil
}

// defaultInterval keeps a series between about 4 and 60 points.
func defaultInterval(days int) string {
	switch {
	case days <= 31:
		return IntervalDay
	case days <= 183:
		return IntervalWeek
	default:
		return IntervalMonth
	}
}

func midnight(t time.Time) time.Time {
	t = t.In(ist)
	return time.Date(t.Year(), t.Month(), t.Day(), 0, 0, 0, 0, ist)
}

// bucketStart truncates a day to its bucket, as Postgres date_trunc does
// (weeks start on Monday).
func bucketStart(d time.Time, interval string) time.Time {
	d = midnight(d)
	switch interval {
	case IntervalWeek:
		return d.AddDate(0, 0, -((int(d.Weekday()) + 6) % 7))
	case IntervalMonth:
		return time.Date(d.Year(), d.Month(), 1, 0, 0, 0, 0, ist)
	default:
		return d
	}
}

func nextBucket(d time.Time, interval string) time.Time {
	switch interval {
	case IntervalWeek:
		return d.AddDate(0, 0, 7)
	case IntervalMonth:
		return d.AddDate(0, 1, 0)
	default:
		return d.AddDate(0, 0, 1)
	}
}

// Buckets lists the bucket keys (start dates, YYYY-MM-DD) covering the
// period. The first and last buckets may extend beyond it; only data inside
// the period is counted.
func (p Period) Buckets() []string {
	var out []string
	for d := bucketStart(p.From, p.Interval); d.Before(p.End); d = nextBucket(d, p.Interval) {
		out = append(out, d.Format(time.DateOnly))
	}
	return out
}
