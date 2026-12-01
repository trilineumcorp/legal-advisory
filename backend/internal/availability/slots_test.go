package availability

import (
	"testing"
	"time"
)

var ist = mustLoad("Asia/Kolkata")

func mustLoad(name string) *time.Location {
	l, err := time.LoadLocation(name)
	if err != nil {
		panic(err)
	}
	return l
}

func at(loc *time.Location, y int, m time.Month, d, h, mi int) time.Time {
	return time.Date(y, m, d, h, mi, 0, 0, loc)
}

// Monday 2026-10-12 is the reference day.
func baseCalendar() Calendar {
	return Calendar{
		Location: ist,
		Rules:    []WeeklyRule{{Weekday: 1, StartMinute: 10 * 60, EndMinute: 12 * 60}},
		Horizon:  30 * 24 * time.Hour,
		Now:      at(ist, 2026, 10, 1, 9, 0),
	}
}

func starts(ps []Period, loc *time.Location) []string {
	out := make([]string, len(ps))
	for i, p := range ps {
		out[i] = p.Start.In(loc).Format("01-02 15:04")
	}
	return out
}

func equal(a, b []string) bool {
	if len(a) != len(b) {
		return false
	}
	for i := range a {
		if a[i] != b[i] {
			return false
		}
	}
	return true
}

func TestSlotsFromWeeklyRule(t *testing.T) {
	c := baseCalendar()
	from, to := at(ist, 2026, 10, 12, 0, 0), at(ist, 2026, 10, 13, 0, 0)
	got := starts(c.Slots(from, to, 30*time.Minute), ist)
	want := []string{"10-12 10:00", "10-12 10:15", "10-12 10:30", "10-12 10:45", "10-12 11:00", "10-12 11:15", "10-12 11:30"}
	if !equal(got, want) {
		t.Fatalf("got %v, want %v", got, want)
	}
	if got := c.Slots(from, to, 3*time.Hour); len(got) != 0 {
		t.Fatalf("a 3 h slot does not fit a 2 h window: %v", starts(got, ist))
	}
	// Tuesday has no rule.
	if got := c.Slots(at(ist, 2026, 10, 13, 0, 0), at(ist, 2026, 10, 14, 0, 0), 30*time.Minute); len(got) != 0 {
		t.Fatalf("tuesday: %v", starts(got, ist))
	}
}

func TestSlotsRespectBusyBlockedAndBuffer(t *testing.T) {
	c := baseCalendar()
	c.Buffer = 15 * time.Minute
	c.Busy = []Period{{Start: at(ist, 2026, 10, 12, 11, 0), End: at(ist, 2026, 10, 12, 11, 45)}} // booking 11:00-11:30 + 15 min buffer
	from, to := at(ist, 2026, 10, 12, 0, 0), at(ist, 2026, 10, 13, 0, 0)
	got := starts(c.Slots(from, to, 30*time.Minute), ist)
	// 10:30 would end 11:00 + 15 min buffer = 11:15: overlaps the booking.
	want := []string{"10-12 10:00", "10-12 10:15"}
	if !equal(got, want) {
		t.Fatalf("got %v, want %v", got, want)
	}
	c.Busy = nil
	c.Buffer = 0
	c.Blocked = []Period{{Start: at(ist, 2026, 10, 12, 10, 0), End: at(ist, 2026, 10, 12, 11, 30)}}
	if got := starts(c.Slots(from, to, 30*time.Minute), ist); !equal(got, []string{"10-12 11:30"}) {
		t.Fatalf("blocked: %v", got)
	}
}

func TestSlotsExtraOverrideAndMerging(t *testing.T) {
	c := baseCalendar()
	// EXTRA on a Tuesday, and one adjoining Monday's window (merged into 10:00-13:00).
	c.Extra = []Period{
		{Start: at(ist, 2026, 10, 13, 18, 0), End: at(ist, 2026, 10, 13, 19, 0)},
		{Start: at(ist, 2026, 10, 12, 12, 0), End: at(ist, 2026, 10, 12, 13, 0)},
	}
	got := c.Slots(at(ist, 2026, 10, 12, 0, 0), at(ist, 2026, 10, 14, 0, 0), 60*time.Minute)
	want := []string{"10-12 10:00", "10-12 10:15", "10-12 10:30", "10-12 10:45", "10-12 11:00", "10-12 11:15", "10-12 11:30", "10-12 11:45", "10-12 12:00", "10-13 18:00"}
	if !equal(starts(got, ist), want) {
		t.Fatalf("got %v", starts(got, ist))
	}
}

func TestSlotsNoticeHorizonAndEffectiveDates(t *testing.T) {
	c := baseCalendar()
	c.Now = at(ist, 2026, 10, 12, 9, 50)
	c.MinNotice = time.Hour // earliest 10:50 -> first aligned start 11:00
	from, to := at(ist, 2026, 10, 12, 0, 0), at(ist, 2026, 10, 13, 0, 0)
	if got := starts(c.Slots(from, to, 30*time.Minute), ist); !equal(got, []string{"10-12 11:00", "10-12 11:15", "10-12 11:30"}) {
		t.Fatalf("notice: %v", got)
	}
	c.Horizon = time.Hour + 20*time.Minute // latest start before 11:10
	if got := starts(c.Slots(from, to, 30*time.Minute), ist); !equal(got, []string{"10-12 11:00"}) {
		t.Fatalf("horizon: %v", got)
	}
	c = baseCalendar()
	until := time.Date(2026, 10, 5, 0, 0, 0, 0, time.UTC)
	c.Rules[0].EffectiveTo = &until
	if got := c.Slots(from, to, 30*time.Minute); len(got) != 0 {
		t.Fatalf("expired rule produced slots: %v", starts(got, ist))
	}
	if !c.HasSlot(at(ist, 2026, 10, 5, 0, 0), at(ist, 2026, 10, 6, 0, 0), 30*time.Minute) {
		t.Fatal("rule should still apply on its last effective day")
	}
}

func TestSlotsAcrossDST(t *testing.T) {
	ny := mustLoad("America/New_York")
	// DST ends on Sunday 2026-11-01; a Sunday 09:00-10:00 rule stays 09:00 local.
	c := Calendar{Location: ny, Rules: []WeeklyRule{{Weekday: 7, StartMinute: 9 * 60, EndMinute: 10 * 60}},
		Horizon: 60 * 24 * time.Hour, Now: at(ny, 2026, 10, 20, 0, 0)}
	got := c.Slots(at(ny, 2026, 10, 25, 0, 0), at(ny, 2026, 11, 2, 0, 0), 60*time.Minute)
	if len(got) != 2 {
		t.Fatalf("got %d slots: %v", len(got), got)
	}
	for _, s := range got {
		if s.Start.In(ny).Hour() != 9 {
			t.Fatalf("slot at %v, want 09:00 local", s.Start.In(ny))
		}
	}
	if got[0].Start.UTC().Hour() == got[1].Start.UTC().Hour() {
		t.Fatal("UTC hour should differ across the DST change")
	}
}

func TestHasSlotMatchesSlots(t *testing.T) {
	c := baseCalendar()
	from, to := at(ist, 2026, 10, 12, 0, 0), at(ist, 2026, 10, 19, 0, 0)
	for _, busy := range [][]Period{nil, {{Start: at(ist, 2026, 10, 12, 10, 0), End: at(ist, 2026, 10, 12, 12, 0)}}} {
		c.Busy = busy
		if c.HasSlot(from, to, 30*time.Minute) != (len(c.Slots(from, to, 30*time.Minute)) > 0) {
			t.Fatalf("HasSlot disagrees with Slots for busy=%v", busy)
		}
	}
	if c.HasSlot(from, to, 0) || len(c.Slots(to, from, time.Hour)) != 0 {
		t.Fatal("invalid input should produce nothing")
	}
}

func TestDateOverridesAndHolidays(t *testing.T) {
	c := baseCalendar() // Mondays 10:00-12:00
	day := func(d int) (time.Time, time.Time) { return at(ist, 2026, 10, d, 0, 0), at(ist, 2026, 10, d+1, 0, 0) }

	// Custom hours replace the weekly hours, with several ranges in one day.
	c.Dates = map[string]DayOverride{"2026-10-12": {Hours: [][2]int{{9 * 60, 10 * 60}, {15 * 60, 16 * 60}}}}
	from, to := day(12)
	if got := starts(c.Slots(from, to, time.Hour), ist); !equal(got, []string{"10-12 09:00", "10-12 15:00"}) {
		t.Fatalf("custom hours: %v", got)
	}
	// Custom hours also open a day with no weekly rule (Tuesday).
	c.Dates["2026-10-13"] = DayOverride{Hours: [][2]int{{18 * 60, 19 * 60}}}
	from, to = day(13)
	if got := starts(c.Slots(from, to, time.Hour), ist); !equal(got, []string{"10-13 18:00"}) {
		t.Fatalf("custom tuesday: %v", got)
	}
	// A blocked date has no slots.
	c.Dates["2026-10-19"] = DayOverride{Blocked: true}
	from, to = day(19)
	if c.HasSlot(from, to, 30*time.Minute) {
		t.Fatal("blocked date has slots")
	}
	// An observed holiday has no slots, unless custom hours are set for it.
	c.Holidays = map[string]string{"2026-10-26": "Test Holiday", "2026-10-12": "Test Holiday"}
	from, to = day(26)
	if c.HasSlot(from, to, 30*time.Minute) {
		t.Fatal("holiday has slots")
	}
	from, to = day(12)
	if !c.HasSlot(from, to, 30*time.Minute) {
		t.Fatal("custom hours must win over a holiday")
	}
}

func TestSlotInterval(t *testing.T) {
	c := baseCalendar()
	c.Step = 30 * time.Minute
	from, to := at(ist, 2026, 10, 12, 0, 0), at(ist, 2026, 10, 13, 0, 0)
	if got := starts(c.Slots(from, to, 30*time.Minute), ist); !equal(got, []string{"10-12 10:00", "10-12 10:30", "10-12 11:00", "10-12 11:30"}) {
		t.Fatalf("30 min interval: %v", got)
	}
	// A window starting off-grid is aligned up to the interval on the local clock.
	c.Dates = map[string]DayOverride{"2026-10-12": {Hours: [][2]int{{10*60 + 10, 12 * 60}}}}
	if got := starts(c.Slots(from, to, 30*time.Minute), ist); !equal(got, []string{"10-12 10:30", "10-12 11:00", "10-12 11:30"}) {
		t.Fatalf("aligned: %v", got)
	}
}

func TestIsBookable(t *testing.T) {
	c := baseCalendar()
	c.Buffer = 15 * time.Minute
	c.Busy = []Period{{Start: at(ist, 2026, 10, 12, 11, 0), End: at(ist, 2026, 10, 12, 11, 45)}}
	for when, want := range map[time.Time]bool{
		at(ist, 2026, 10, 12, 10, 0):  true,
		at(ist, 2026, 10, 12, 10, 15): true,
		at(ist, 2026, 10, 12, 10, 30): false, // its buffer runs into the booking
		at(ist, 2026, 10, 12, 10, 5):  false, // off the 15-minute grid
		at(ist, 2026, 10, 12, 11, 0):  false, // busy
		at(ist, 2026, 10, 12, 11, 45): false, // would end after working hours (12:00)
		at(ist, 2026, 10, 12, 9, 30):  false, // before working hours
		at(ist, 2026, 10, 13, 10, 0):  false, // Tuesday: no hours
	} {
		if got := c.IsBookable(when, 30*time.Minute); got != want {
			t.Errorf("IsBookable(%s) = %v, want %v", when.Format("01-02 15:04"), got, want)
		}
	}
	// The same instant expressed in UTC is the same slot.
	if !c.IsBookable(at(ist, 2026, 10, 12, 10, 0).UTC(), 30*time.Minute) {
		t.Fatal("UTC instant not recognised")
	}
}

func TestSpringForwardGap(t *testing.T) {
	ny := mustLoad("America/New_York")
	// 2027-03-14: clocks jump from 02:00 to 03:00. A 01:00-04:00 Sunday rule
	// spans 2 real hours; no slot may start in the missing hour.
	c := Calendar{Location: ny, Rules: []WeeklyRule{{Weekday: 7, StartMinute: 60, EndMinute: 240}},
		Horizon: 365 * 24 * time.Hour, Now: at(ny, 2027, 3, 1, 0, 0), Step: time.Hour}
	got := c.Slots(at(ny, 2027, 3, 14, 0, 0), at(ny, 2027, 3, 15, 0, 0), time.Hour)
	var hours []int
	for _, s := range got {
		hours = append(hours, s.Start.In(ny).Hour())
	}
	if len(hours) != 2 || hours[0] != 1 || hours[1] != 3 {
		t.Fatalf("spring-forward slots start at local hours %v, want [1 3]", hours)
	}
	if got[1].Start.Sub(got[0].Start) != time.Hour {
		t.Fatal("slots must be one real hour apart")
	}
}
