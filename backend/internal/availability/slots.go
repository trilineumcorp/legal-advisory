package availability

import (
	"sort"
	"time"
)

// Slot computation (see docs/AVAILABILITY.md for the full algorithm).
//
// Slots are never stored. For each local date of the lawyer the working
// hours are, in order of precedence:
//
//  1. custom hours set for that date (CUSTOM override), else
//  2. nothing if the date is blocked (BLOCKED override) or an observed
//     public holiday, else
//  3. the weekly rules for that weekday (several ranges per day allowed).
//
// EXTRA periods are then added, and blocked periods (blocked slots) and busy
// periods (bookings holding time, including their buffer) are removed. A
// start time is offered when it lies on the slot interval of the local clock,
// the whole consultation plus the buffer after it is free, it is at least the
// minimum notice from now and before the booking horizon ends.
//
// Local times are built with time.Date in the lawyer's zone, so DST changes
// are handled by the Go time package: a 09:00 rule is 09:00 local on both
// sides of a change, and a nonexistent local time is normalised forward.

// SlotStep is the default granularity of slot start times.
const SlotStep = 15 * time.Minute

// Period is a half-open [Start, End) interval.
type Period struct {
	Start time.Time `json:"start_at"`
	End   time.Time `json:"end_at"`
}

func (p Period) overlaps(q Period) bool { return p.Start.Before(q.End) && q.Start.Before(p.End) }

// WeeklyRule is a rule as stored: minutes since local midnight on an ISO weekday.
type WeeklyRule struct {
	Weekday       int // 1 = Monday … 7 = Sunday
	StartMinute   int
	EndMinute     int // exclusive; 1440 = midnight
	EffectiveFrom *time.Time
	EffectiveTo   *time.Time // inclusive date
}

// DayOverride replaces the weekly hours of one local date. Blocked means no
// hours at all; otherwise Hours are [start, end) minute ranges.
type DayOverride struct {
	Blocked bool
	Hours   [][2]int
}

// Calendar is everything needed to compute one lawyer's slots.
type Calendar struct {
	Location  *time.Location
	Rules     []WeeklyRule
	Dates     map[string]DayOverride // key: local date "2006-01-02"
	Holidays  map[string]string      // observed public holidays: date -> name
	Extra     []Period
	Blocked   []Period
	Busy      []Period // bookings holding time, already including their buffer
	MinNotice time.Duration
	Horizon   time.Duration
	Buffer    time.Duration // kept free after each new booking
	Step      time.Duration // spacing of start times; 0 = SlotStep
	Now       time.Time
}

func (c Calendar) step() time.Duration {
	if c.Step <= 0 {
		return SlotStep
	}
	return c.Step
}

// Slots returns bookable [start, start+duration) periods starting within
// [from, to), in start order.
func (c Calendar) Slots(from, to time.Time, duration time.Duration) []Period {
	var out []Period
	c.each(from, to, duration, func(s time.Time) bool {
		out = append(out, Period{Start: s, End: s.Add(duration)})
		return true
	})
	return out
}

// HasSlot reports whether at least one slot starts within [from, to).
func (c Calendar) HasSlot(from, to time.Time, duration time.Duration) bool {
	found := false
	c.each(from, to, duration, func(time.Time) bool {
		found = true
		return false
	})
	return found
}

// IsBookable reports whether exactly this start time is an offered slot.
// The booking flow uses it, so a client can never book a time the public
// slot list would not show.
func (c Calendar) IsBookable(start time.Time, duration time.Duration) bool {
	ok := false
	c.each(start, start.Add(time.Nanosecond), duration, func(s time.Time) bool {
		ok = s.Equal(start)
		return false
	})
	return ok
}

// each calls fn for every bookable start in [from, to) until fn returns false.
func (c Calendar) each(from, to time.Time, duration time.Duration, fn func(time.Time) bool) {
	if duration <= 0 || !from.Before(to) || c.Location == nil {
		return
	}
	earliest := c.Now.Add(c.MinNotice)
	latest := c.Now.Add(c.Horizon)
	step := c.step()
	for _, w := range c.windows(from, to) {
		for s := c.alignUp(w.Start); !s.Add(duration).After(w.End); s = s.Add(step) {
			if s.Before(from) || !s.Before(to) || s.Before(earliest) || !s.Before(latest) {
				continue
			}
			if !c.clear(Period{Start: s, End: s.Add(duration + c.Buffer)}) {
				continue
			}
			if !fn(s) {
				return
			}
		}
	}
}

func (c Calendar) clear(p Period) bool {
	for _, b := range c.Blocked {
		if p.overlaps(b) {
			return false
		}
	}
	for _, b := range c.Busy {
		if p.overlaps(b) {
			return false
		}
	}
	return true
}

// windows returns the merged working windows touching [from, to).
func (c Calendar) windows(from, to time.Time) []Period {
	var ws []Period
	// One day of margin on each side covers windows that cross midnight
	// boundaries between zones.
	first := from.In(c.Location).AddDate(0, 0, -1)
	last := to.In(c.Location).AddDate(0, 0, 1)
	for d := time.Date(first.Year(), first.Month(), first.Day(), 0, 0, 0, 0, c.Location); !d.After(last); d = d.AddDate(0, 0, 1) {
		for _, h := range c.hoursOn(d) {
			ws = append(ws, Period{Start: localTime(d, h[0], c.Location), End: localTime(d, h[1], c.Location)})
		}
	}
	ws = append(ws, c.Extra...)
	return merge(ws, from, to)
}

// hoursOn returns the working minute ranges of local date d.
func (c Calendar) hoursOn(d time.Time) [][2]int {
	key := d.Format("2006-01-02")
	if ov, ok := c.Dates[key]; ok {
		if ov.Blocked {
			return nil
		}
		return ov.Hours
	}
	if _, holiday := c.Holidays[key]; holiday {
		return nil
	}
	weekday := int(d.Weekday())
	if weekday == 0 {
		weekday = 7
	}
	var out [][2]int
	for _, r := range c.Rules {
		if r.Weekday == weekday && r.effectiveOn(d) {
			out = append(out, [2]int{r.StartMinute, r.EndMinute})
		}
	}
	return out
}

func (r WeeklyRule) effectiveOn(d time.Time) bool {
	day := time.Date(d.Year(), d.Month(), d.Day(), 0, 0, 0, 0, time.UTC)
	if r.EffectiveFrom != nil && day.Before(dateOnly(*r.EffectiveFrom)) {
		return false
	}
	if r.EffectiveTo != nil && day.After(dateOnly(*r.EffectiveTo)) {
		return false
	}
	return true
}

func dateOnly(t time.Time) time.Time {
	return time.Date(t.Year(), t.Month(), t.Day(), 0, 0, 0, 0, time.UTC)
}

// localTime is minute m of local date d (m = 1440 is the next midnight).
func localTime(d time.Time, m int, loc *time.Location) time.Time {
	return time.Date(d.Year(), d.Month(), d.Day(), m/60, m%60, 0, 0, loc)
}

// alignUp rounds t up to the next step boundary of the lawyer's local clock
// (e.g. :00/:15/:30/:45 for 15 minutes, :00/:30 for 30 minutes).
func (c Calendar) alignUp(t time.Time) time.Time {
	local := t.In(c.Location)
	stepMin := int(c.step() / time.Minute)
	minuteOfDay := local.Hour()*60 + local.Minute()
	off := time.Duration(minuteOfDay%stepMin)*time.Minute + time.Duration(local.Second())*time.Second + time.Duration(local.Nanosecond())
	if off == 0 {
		return t
	}
	return t.Add(c.step() - off)
}

// merge sorts, clips to [from-1d, to+1d) and joins overlapping or touching windows.
func merge(ws []Period, from, to time.Time) []Period {
	lo, hi := from.Add(-24*time.Hour), to.Add(24*time.Hour)
	var kept []Period
	for _, w := range ws {
		if w.End.After(lo) && w.Start.Before(hi) && w.Start.Before(w.End) {
			kept = append(kept, w)
		}
	}
	sort.Slice(kept, func(i, j int) bool { return kept[i].Start.Before(kept[j].Start) })
	var out []Period
	for _, w := range kept {
		if n := len(out); n > 0 && !w.Start.After(out[n-1].End) {
			if w.End.After(out[n-1].End) {
				out[n-1].End = w.End
			}
			continue
		}
		out = append(out, w)
	}
	return out
}
