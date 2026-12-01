package availability

import (
	"context"
	"encoding/json"
	"slices"
	"time"

	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/internal/bookings"
)

// BookingCalendar is what this module needs from the bookings module.
type BookingCalendar interface {
	// BusyPeriods returns blocking periods (with buffer) of bookings holding time.
	BusyPeriods(ctx context.Context, lawyerIDs []uuid.UUID, from, to time.Time, except uuid.UUID) (map[uuid.UUID][]bookings.Period, error)
	// ScheduledPeriods returns the consultation times of bookings holding time.
	ScheduledPeriods(ctx context.Context, lawyerID uuid.UUID, from, to time.Time) ([]bookings.Period, error)
}

// SetBookings attaches the bookings module.
func (m *Module) SetBookings(b BookingCalendar) { m.bookings = b }

// defaultLocation is used if a stored time zone cannot be loaded.
var defaultLocation = mustLocation("Asia/Kolkata")

func mustLocation(name string) *time.Location {
	l, err := time.LoadLocation(name)
	if err != nil {
		return time.UTC
	}
	return l
}

// Calendars loads everything needed to compute slots in [from, to) for many
// lawyers with three queries (rules, overrides, busy periods). settings
// carries each lawyer's time zone and booking rules.
func (m *Module) Calendars(ctx context.Context, settings map[uuid.UUID]BookingSettings, from, to time.Time) (map[uuid.UUID]Calendar, error) {
	return m.calendars(ctx, settings, from, to, uuid.Nil)
}

// calendars is Calendars ignoring one booking's own time (rescheduling).
func (m *Module) calendars(ctx context.Context, settings map[uuid.UUID]BookingSettings, from, to time.Time, except uuid.UUID) (map[uuid.UUID]Calendar, error) {
	ids := make([]uuid.UUID, 0, len(settings))
	out := make(map[uuid.UUID]Calendar, len(settings))
	now := m.now()
	for id, s := range settings {
		loc, err := time.LoadLocation(s.Timezone)
		if err != nil {
			loc = defaultLocation
		}
		ids = append(ids, id)
		out[id] = Calendar{Location: loc, Now: now, MinNotice: time.Duration(s.MinNoticeMinutes) * time.Minute,
			Horizon: time.Duration(s.BookingHorizonDays) * 24 * time.Hour, Buffer: time.Duration(s.BufferMinutes) * time.Minute,
			Step: time.Duration(s.SlotIntervalMinutes) * time.Minute, Dates: map[string]DayOverride{}, Holidays: map[string]string{}}
	}
	if len(ids) == 0 {
		return out, nil
	}
	if err := m.loadRules(ctx, ids, out); err != nil {
		return nil, err
	}
	lo, hi := from.Add(-24*time.Hour), to.Add(24*time.Hour)
	if err := m.loadOverrides(ctx, ids, lo, hi, out); err != nil {
		return nil, err
	}
	// Local dates: two days of margin cover every zone offset.
	dLo, dHi := from.AddDate(0, 0, -2), to.AddDate(0, 0, 2)
	if err := m.loadDates(ctx, ids, dLo, dHi, out); err != nil {
		return nil, err
	}
	if err := m.loadHolidays(ctx, settings, dLo, dHi, out); err != nil {
		return nil, err
	}
	if m.bookings != nil {
		busy, err := m.bookings.BusyPeriods(ctx, ids, lo, hi, except)
		if err != nil {
			return nil, err
		}
		for id, ps := range busy {
			c := out[id]
			for _, p := range ps {
				c.Busy = append(c.Busy, Period{Start: p.Start, End: p.End})
			}
			out[id] = c
		}
	}
	return out, nil
}

func (m *Module) loadRules(ctx context.Context, ids []uuid.UUID, out map[uuid.UUID]Calendar) error {
	rows, err := m.db(ctx).Query(ctx, `
		SELECT lawyer_id, weekday, start_minute, end_minute, effective_from, effective_to
		  FROM lawyer_availability WHERE lawyer_id = ANY ($1)`, ids)
	if err != nil {
		return err
	}
	defer rows.Close()
	for rows.Next() {
		var id uuid.UUID
		var r WeeklyRule
		var day, start, end int16
		if err := rows.Scan(&id, &day, &start, &end, &r.EffectiveFrom, &r.EffectiveTo); err != nil {
			return err
		}
		r.Weekday, r.StartMinute, r.EndMinute = int(day), int(start), int(end)
		c := out[id]
		c.Rules = append(c.Rules, r)
		out[id] = c
	}
	return rows.Err()
}

func (m *Module) loadOverrides(ctx context.Context, ids []uuid.UUID, from, to time.Time, out map[uuid.UUID]Calendar) error {
	rows, err := m.db(ctx).Query(ctx, `
		SELECT lawyer_id, kind, lower(period), upper(period) FROM lawyer_time_slots
		 WHERE lawyer_id = ANY ($1) AND period && tstzrange($2, $3, '[)')`, ids, from, to)
	if err != nil {
		return err
	}
	defer rows.Close()
	for rows.Next() {
		var id uuid.UUID
		var kind string
		var p Period
		if err := rows.Scan(&id, &kind, &p.Start, &p.End); err != nil {
			return err
		}
		c := out[id]
		if kind == "EXTRA" {
			c.Extra = append(c.Extra, p)
		} else {
			c.Blocked = append(c.Blocked, p)
		}
		out[id] = c
	}
	return rows.Err()
}

func (m *Module) loadDates(ctx context.Context, ids []uuid.UUID, from, to time.Time, out map[uuid.UUID]Calendar) error {
	rows, err := m.db(ctx).Query(ctx, `
		SELECT lawyer_id, date, kind, hours FROM lawyer_date_overrides
		 WHERE lawyer_id = ANY ($1) AND date BETWEEN $2::date AND $3::date`,
		ids, from.UTC().Format("2006-01-02"), to.UTC().Format("2006-01-02"))
	if err != nil {
		return err
	}
	defer rows.Close()
	for rows.Next() {
		var id uuid.UUID
		var d time.Time
		var kind string
		var raw []byte
		if err := rows.Scan(&id, &d, &kind, &raw); err != nil {
			return err
		}
		ov := DayOverride{Blocked: kind == "BLOCKED"}
		if !ov.Blocked {
			if err := json.Unmarshal(raw, &ov.Hours); err != nil {
				return err
			}
		}
		out[id].Dates[d.Format("2006-01-02")] = ov
	}
	return rows.Err()
}

// loadHolidays adds observed public holidays (national and states of
// practice) for lawyers who opted in.
func (m *Module) loadHolidays(ctx context.Context, settings map[uuid.UUID]BookingSettings, from, to time.Time, out map[uuid.UUID]Calendar) error {
	observing := false
	for _, s := range settings {
		observing = observing || s.ObservePublicHolidays
	}
	if !observing {
		return nil
	}
	all, err := m.queryHolidays(ctx, `TRUE`, from.UTC(), to.UTC())
	if err != nil {
		return err
	}
	for id, s := range settings {
		if !s.ObservePublicHolidays {
			continue
		}
		for _, h := range all {
			if h.StateCode == nil || slices.Contains(s.PracticeStates, *h.StateCode) {
				out[id].Holidays[h.Date] = h.Name
			}
		}
	}
	return nil
}

// CheckSlot reports whether a consultation of duration may start at start
// for a lawyer, using the same rules as the public slot list, and the buffer
// to keep after it. The bookings module calls it inside its transaction,
// after taking the lawyer's calendar lock, so the answer cannot change
// before the booking is written.
func (m *Module) CheckSlot(ctx context.Context, lawyerID uuid.UUID, start time.Time, duration time.Duration, except uuid.UUID) (bookings.SlotDecision, error) {
	s, err := m.lawyers.GetBookingSettings(ctx, lawyerID)
	if err != nil {
		return bookings.SlotDecision{}, err
	}
	cals, err := m.calendars(ctx, map[uuid.UUID]BookingSettings{lawyerID: s}, start, start.Add(duration), except)
	if err != nil {
		return bookings.SlotDecision{}, err
	}
	return bookings.SlotDecision{Bookable: cals[lawyerID].IsBookable(start, duration),
		Buffer: time.Duration(s.BufferMinutes) * time.Minute}, nil
}
