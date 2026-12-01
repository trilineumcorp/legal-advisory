package analytics

import (
	"errors"
	"net/http/httptest"
	"strings"
	"testing"
	"time"

	"github.com/trilineum/legaladvisory/backend/pkg/response"
)

func parse(t *testing.T, query string, now time.Time) (Period, error) {
	t.Helper()
	return ParsePeriod(httptest.NewRequest("GET", "/admin/analytics?"+query, nil), now)
}

func TestParsePeriodDefaults(t *testing.T) {
	// 23:30 UTC on 17 Nov is already 18 Nov in India.
	now := time.Date(2026, 11, 17, 23, 30, 0, 0, time.UTC)
	p, err := parse(t, "", now)
	if err != nil {
		t.Fatal(err)
	}
	if got := p.From.Format(time.DateOnly); got != "2026-10-20" {
		t.Fatalf("from = %s", got)
	}
	if got := p.End.Format(time.DateOnly); got != "2026-11-19" {
		t.Fatalf("end = %s", got)
	}
	if p.Days() != 30 || p.Interval != IntervalDay || len(p.Buckets()) != 30 {
		t.Fatalf("days = %d, interval = %s, buckets = %d", p.Days(), p.Interval, len(p.Buckets()))
	}
	if p.From.Location().String() != ist.String() {
		t.Fatalf("location = %s", p.From.Location())
	}
}

func TestParsePeriodIntervals(t *testing.T) {
	now := time.Date(2026, 11, 18, 12, 0, 0, 0, ist)
	for query, want := range map[string]string{
		"from=2026-11-01&to=2026-11-30":                IntervalDay,
		"from=2026-06-01&to=2026-11-18":                IntervalWeek,
		"from=2025-11-18&to=2026-11-18":                IntervalMonth,
		"from=2025-11-18&to=2026-11-18&interval=day":   IntervalDay,
		"from=2026-11-01&to=2026-11-30&interval=month": IntervalMonth,
	} {
		p, err := parse(t, query, now)
		if err != nil || p.Interval != want {
			t.Fatalf("%s: interval = %q, %v; want %s", query, p.Interval, err, want)
		}
	}
}

func TestParsePeriodRejects(t *testing.T) {
	now := time.Date(2026, 11, 18, 12, 0, 0, 0, ist)
	for _, query := range []string{
		"from=2026-11-19&to=2026-11-18",
		"from=2025-01-01&to=2026-11-18",
		"from=yesterday",
		"to=2026-13-01",
		"interval=hour",
		"interval=DAY",
	} {
		_, err := parse(t, query, now)
		var re *response.Error
		if !errors.As(err, &re) || re.Code != response.CodeValidationFailed {
			t.Fatalf("%s: err = %v", query, err)
		}
	}
	// 366 days inclusive is allowed.
	if _, err := parse(t, "from=2025-11-18&to=2026-11-18", now); err != nil {
		t.Fatalf("366 days: %v", err)
	}
}

func TestBuckets(t *testing.T) {
	d := func(s string) time.Time {
		v, _ := time.ParseInLocation(time.DateOnly, s, ist)
		return v
	}
	// Weeks start on Monday (like date_trunc); 2026-11-18 is a Wednesday.
	p := Period{From: d("2026-11-18"), End: d("2026-12-03"), Interval: IntervalWeek}
	if got := strings.Join(p.Buckets(), ","); got != "2026-11-16,2026-11-23,2026-11-30" {
		t.Fatalf("weeks = %s", got)
	}
	p = Period{From: d("2026-01-31"), End: d("2026-04-01"), Interval: IntervalMonth}
	if got := strings.Join(p.Buckets(), ","); got != "2026-01-01,2026-02-01,2026-03-01" {
		t.Fatalf("months = %s", got)
	}
	p = Period{From: d("2026-11-17"), End: d("2026-11-19"), Interval: IntervalDay}
	if got := strings.Join(p.Buckets(), ","); got != "2026-11-17,2026-11-18" {
		t.Fatalf("days = %s", got)
	}
}
