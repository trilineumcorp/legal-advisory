package availability

import (
	"testing"
	"time"
)

// BenchmarkSlotsTwoWeeks is the work behind a client opening a lawyer's
// calendar: 14 days of 09:00-18:00 rules with 40 existing bookings.
func BenchmarkSlotsTwoWeeks(b *testing.B) {
	c := baseCalendar()
	c.Rules = nil
	for d := 1; d <= 7; d++ {
		c.Rules = append(c.Rules, WeeklyRule{Weekday: d, StartMinute: 9 * 60, EndMinute: 18 * 60})
	}
	c.Buffer = 10 * time.Minute
	from := at(ist, 2026, 10, 12, 0, 0)
	for i := range 40 {
		s := from.Add(time.Duration(i/3)*24*time.Hour + time.Duration(10+i%3*2)*time.Hour)
		c.Busy = append(c.Busy, Period{Start: s, End: s.Add(40 * time.Minute)})
	}
	b.ReportAllocs()
	for b.Loop() {
		if len(c.Slots(from, from.AddDate(0, 0, 14), 30*time.Minute)) == 0 {
			b.Fatal("no slots")
		}
	}
}
