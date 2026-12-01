package availability

import (
	"context"
	"encoding/json"
	"net/http"
	"strconv"
	"strings"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/pkg/database"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// DateView is a date with custom hours or a blocked date.
type DateView struct {
	Date   string      `json:"date"`
	Kind   string      `json:"kind"` // CUSTOM or BLOCKED
	Hours  []HoursView `json:"hours"`
	Reason *string     `json:"reason"`
}

// HoursView is a time range on a local date.
type HoursView struct {
	Start string `json:"start"`
	End   string `json:"end"`
}

// BlockView is a blocked slot (an absolute period).
type BlockView struct {
	ID     uuid.UUID `json:"id"`
	Start  time.Time `json:"start_at"`
	End    time.Time `json:"end_at"`
	Reason *string   `json:"reason"`
}

const (
	maxDateRangeDays  = 366
	maxFutureYears    = 2
	maxBlockDuration  = 31 * 24 * time.Hour // also enforced by ck_lawyer_time_slots_period
	maxHoursPerDate   = 12
	maxPreviewDays    = 14
	defaultPreviewMin = 30
)

// ---------------------------------------------------------------------------
// Dates: custom hours, block, unblock
// ---------------------------------------------------------------------------

func (m *Module) listDates(w http.ResponseWriter, r *http.Request) error {
	c, err := m.lawyer(r.Context(), "")
	if err != nil {
		return err
	}
	from, to, err := dateRange(r, c.loc, m.now())
	if err != nil {
		return err
	}
	dates, err := m.dateViews(r.Context(), c.profileID, from, to)
	if err != nil {
		return err
	}
	response.OK(w, map[string]any{"items": dates}, "")
	return nil
}

// dateRange reads ?from=&to= (local dates, inclusive); default today..+90 days.
func dateRange(r *http.Request, loc *time.Location, now time.Time) (time.Time, time.Time, error) {
	from := localDate(now, loc)
	to := from.AddDate(0, 0, upcomingDays)
	q := r.URL.Query()
	var err error
	if v := q.Get("from"); v != "" {
		if from, err = time.ParseInLocation("2006-01-02", v, loc); err != nil {
			return from, to, fieldErr("from", "date", "must be a date (YYYY-MM-DD)")
		}
	}
	if v := q.Get("to"); v != "" {
		if to, err = time.ParseInLocation("2006-01-02", v, loc); err != nil {
			return from, to, fieldErr("to", "date", "must be a date (YYYY-MM-DD)")
		}
	}
	if to.Before(from) || to.Sub(from) > maxDateRangeDays*24*time.Hour {
		return from, to, fieldErr("to", "range", "must be on or after from and at most 366 days later")
	}
	return from, to, nil
}

func (m *Module) dateViews(ctx context.Context, profileID uuid.UUID, from, to time.Time) ([]DateView, error) {
	rows, err := m.db(ctx).Query(ctx, `
		SELECT date, kind, hours, reason FROM lawyer_date_overrides
		 WHERE lawyer_id = $1 AND date BETWEEN $2::date AND $3::date ORDER BY date`,
		profileID, from.Format("2006-01-02"), to.Format("2006-01-02"))
	if err != nil {
		return nil, err
	}
	out, err := pgx.CollectRows(rows, func(r pgx.CollectableRow) (DateView, error) {
		var v DateView
		var d time.Time
		var raw []byte
		if err := r.Scan(&d, &v.Kind, &raw, &v.Reason); err != nil {
			return v, err
		}
		v.Date = d.Format("2006-01-02")
		var hours [][2]int
		_ = json.Unmarshal(raw, &hours)
		v.Hours = hoursViews(hours)
		return v, nil
	})
	if out == nil {
		out = []DateView{}
	}
	return out, err
}

func hoursViews(hours [][2]int) []HoursView {
	out := make([]HoursView, 0, len(hours))
	for _, h := range hours {
		out = append(out, HoursView{Start: formatMinute(h[0]), End: formatMinute(h[1])})
	}
	return out
}

// pathDate parses {date} and requires it to be today or later (local) and
// within two years.
func pathDate(r *http.Request, loc *time.Location, now time.Time) (time.Time, error) {
	d, err := time.ParseInLocation("2006-01-02", chi.URLParam(r, "date"), loc)
	if err != nil {
		return d, fieldErr("date", "date", "must be a date (YYYY-MM-DD)")
	}
	today := localDate(now, loc)
	if d.Before(today) || d.After(today.AddDate(maxFutureYears, 0, 0)) {
		return d, fieldErr("date", "range", "must be between today and two years ahead")
	}
	return d, nil
}

type customHoursRequest struct {
	Hours  []HoursView `json:"hours" validate:"required,min=1,max=12,dive"`
	Reason *string     `json:"reason" validate:"omitempty,max=200"`
}

// setCustomHours replaces the weekly hours of one date. Refused if an
// existing booking on that date would fall outside the new hours.
func (m *Module) setCustomHours(w http.ResponseWriter, r *http.Request) error {
	var in customHoursRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	hours, err := parseHours(in.Hours)
	if err != nil {
		return err
	}
	return m.writeDate(w, r, "CUSTOM", hours, in.Reason, "lawyer.availability.date_custom_hours", "Custom hours saved for this date.")
}

type blockDateRequest struct {
	Reason *string `json:"reason" validate:"omitempty,max=200"`
}

// blockDate makes a whole date unavailable. Refused while it holds bookings.
func (m *Module) blockDate(w http.ResponseWriter, r *http.Request) error {
	var in blockDateRequest
	if r.ContentLength != 0 {
		if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
			return err
		}
	}
	return m.writeDate(w, r, "BLOCKED", nil, in.Reason, "lawyer.availability.date_blocked", "Date blocked.")
}

func (m *Module) writeDate(w http.ResponseWriter, r *http.Request, kind string, hours [][2]int, reason *string, action, message string) error {
	var out DateView
	err := m.deps.Tx.WithTx(r.Context(), func(ctx context.Context) error {
		c, err := m.lawyer(ctx, SectionAvailability)
		if err != nil {
			return err
		}
		d, err := pathDate(r, c.loc, m.now())
		if err != nil {
			return err
		}
		// Serialise with bookings of this lawyer, then check none is stranded.
		if err := database.LockLawyerCalendar(ctx, m.db(ctx), c.profileID); err != nil {
			return err
		}
		if err := m.checkDateBookings(ctx, c, d, hours); err != nil {
			return err
		}
		raw, _ := json.Marshal(nonNilHours(hours))
		reason = trimReason(reason)
		if _, err := m.db(ctx).Exec(ctx, `
			INSERT INTO lawyer_date_overrides (lawyer_id, date, kind, hours, reason) VALUES ($1, $2::date, $3, $4, $5)
			ON CONFLICT (lawyer_id, date) DO UPDATE SET kind = EXCLUDED.kind, hours = EXCLUDED.hours, reason = EXCLUDED.reason`,
			c.profileID, d.Format("2006-01-02"), kind, raw, reason); err != nil {
			return err
		}
		out = DateView{Date: d.Format("2006-01-02"), Kind: kind, Hours: hoursViews(hours), Reason: reason}
		return m.record(ctx, c, action, map[string]any{"date": out.Date, "hours": out.Hours})
	})
	if err != nil {
		return err
	}
	response.OK(w, out, message)
	return nil
}

// checkDateBookings refuses a date change that would leave a booking outside
// the date's hours (hours nil = blocked: any booking on the date conflicts).
func (m *Module) checkDateBookings(ctx context.Context, c *caller, d time.Time, hours [][2]int) error {
	if m.bookings == nil {
		return nil
	}
	dayStart, dayEnd := d, d.AddDate(0, 0, 1)
	held, err := m.bookings.ScheduledPeriods(ctx, c.profileID, dayStart, dayEnd)
	if err != nil {
		return err
	}
	conflicts := 0
	for _, b := range held {
		inside := false
		for _, h := range hours {
			win := Period{Start: localTime(d, h[0], c.loc), End: localTime(d, h[1], c.loc)}
			if !b.Start.Before(win.Start) && !b.End.After(win.End) {
				inside = true
			}
		}
		if !inside {
			conflicts++
		}
	}
	if conflicts > 0 {
		return errBookingsInPeriod(conflicts)
	}
	return nil
}

func errBookingsInPeriod(n int) *response.Error {
	e := response.Conflict(CodeBookingsInPeriod, "You have bookings in this period. Reschedule or cancel them first.")
	e.Details = map[string]any{"bookings": n}
	return e
}

func (m *Module) clearDate(w http.ResponseWriter, r *http.Request) error {
	err := m.deps.Tx.WithTx(r.Context(), func(ctx context.Context) error {
		c, err := m.lawyer(ctx, SectionAvailability)
		if err != nil {
			return err
		}
		d, err := time.ParseInLocation("2006-01-02", chi.URLParam(r, "date"), c.loc)
		if err != nil {
			return fieldErr("date", "date", "must be a date (YYYY-MM-DD)")
		}
		tag, err := m.db(ctx).Exec(ctx, `DELETE FROM lawyer_date_overrides WHERE lawyer_id = $1 AND date = $2::date`, c.profileID, d.Format("2006-01-02"))
		if err != nil {
			return err
		}
		if tag.RowsAffected() == 0 {
			return response.NotFound()
		}
		return m.record(ctx, c, "lawyer.availability.date_cleared", map[string]any{"date": d.Format("2006-01-02")})
	})
	if err != nil {
		return err
	}
	response.OK(w, nil, "The date follows your weekly hours again.")
	return nil
}

// parseHours validates HH:MM ranges for one date: 15-minute boundaries,
// start before end, no overlaps. It returns them sorted.
func parseHours(in []HoursView) ([][2]int, error) {
	if len(in) == 0 || len(in) > maxHoursPerDate {
		return nil, fieldErr("hours", "range", "must list 1 to 12 time ranges")
	}
	rules := make([]Rule, len(in))
	for i, h := range in {
		rules[i] = Rule{Weekday: 1, Start: h.Start, End: h.End}
	}
	wins, fields := parseRules(rules)
	for i := range fields {
		fields[i].Field = strings.Replace(strings.Replace(fields[i].Field, "rules", "hours", 1), "weekday 1", "this date", 1)
		fields[i].Message = strings.Replace(fields[i].Message, "on weekday 1", "on this date", 1)
	}
	if len(fields) > 0 {
		return nil, response.Validation(fields)
	}
	out := make([][2]int, len(wins))
	for i, w := range wins {
		out[i] = [2]int{w.start, w.end}
	}
	for i := 1; i < len(out); i++ {
		for j := i; j > 0 && out[j][0] < out[j-1][0]; j-- {
			out[j], out[j-1] = out[j-1], out[j]
		}
	}
	return out, nil
}

func nonNilHours(h [][2]int) [][2]int {
	if h == nil {
		return [][2]int{}
	}
	return h
}

func trimReason(s *string) *string {
	if s == nil {
		return nil
	}
	t := strings.TrimSpace(*s)
	if t == "" {
		return nil
	}
	return &t
}

// ---------------------------------------------------------------------------
// Blocked slots
// ---------------------------------------------------------------------------

func (m *Module) listBlocks(w http.ResponseWriter, r *http.Request) error {
	c, err := m.lawyer(r.Context(), "")
	if err != nil {
		return err
	}
	from, to, err := dateRange(r, c.loc, m.now())
	if err != nil {
		return err
	}
	blocks, err := m.blockViews(r.Context(), c.profileID, from, to.AddDate(0, 0, 1))
	if err != nil {
		return err
	}
	response.OK(w, map[string]any{"items": blocks}, "")
	return nil
}

func (m *Module) blockViews(ctx context.Context, profileID uuid.UUID, from, to time.Time) ([]BlockView, error) {
	rows, err := m.db(ctx).Query(ctx, `
		SELECT id, lower(period), upper(period), reason FROM lawyer_time_slots
		 WHERE lawyer_id = $1 AND kind = 'BLOCKED' AND period && tstzrange($2, $3, '[)')
		 ORDER BY lower(period)`, profileID, from, to)
	if err != nil {
		return nil, err
	}
	out, err := pgx.CollectRows(rows, func(r pgx.CollectableRow) (BlockView, error) {
		var b BlockView
		err := r.Scan(&b.ID, &b.Start, &b.End, &b.Reason)
		b.Start, b.End = b.Start.UTC(), b.End.UTC()
		return b, err
	})
	if out == nil {
		out = []BlockView{}
	}
	return out, err
}

// blockSlotRequest takes either absolute instants (start_at/end_at) or a
// local date with HH:MM times in the lawyer's zone.
type blockSlotRequest struct {
	StartAt *time.Time `json:"start_at"`
	EndAt   *time.Time `json:"end_at"`
	Date    *string    `json:"date"`
	Start   *string    `json:"start"`
	End     *string    `json:"end"`
	Reason  *string    `json:"reason" validate:"omitempty,max=500"`
}

func (in blockSlotRequest) period(loc *time.Location) (Period, error) {
	switch {
	case in.StartAt != nil && in.EndAt != nil && in.Date == nil && in.Start == nil && in.End == nil:
		return Period{Start: in.StartAt.UTC(), End: in.EndAt.UTC()}, nil
	case in.Date != nil && in.Start != nil && in.End != nil && in.StartAt == nil && in.EndAt == nil:
		d, err := time.ParseInLocation("2006-01-02", *in.Date, loc)
		if err != nil {
			return Period{}, fieldErr("date", "date", "must be a date (YYYY-MM-DD)")
		}
		hours, err := parseHours([]HoursView{{Start: *in.Start, End: *in.End}})
		if err != nil {
			return Period{}, err
		}
		return Period{Start: localTime(d, hours[0][0], loc).UTC(), End: localTime(d, hours[0][1], loc).UTC()}, nil
	}
	return Period{}, fieldErr("start_at", "required", "send start_at and end_at, or date, start and end")
}

func (m *Module) blockSlot(w http.ResponseWriter, r *http.Request) error {
	var in blockSlotRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	var out BlockView
	err := m.deps.Tx.WithTx(r.Context(), func(ctx context.Context) error {
		c, err := m.lawyer(ctx, SectionAvailability)
		if err != nil {
			return err
		}
		p, err := in.period(c.loc)
		if err != nil {
			return err
		}
		switch {
		case !p.End.After(p.Start):
			return fieldErr("end_at", "range", "must be after the start")
		case p.End.Sub(p.Start) > maxBlockDuration:
			return fieldErr("end_at", "range", "a block can last at most 31 days; block dates instead")
		case !p.End.After(m.now()):
			return fieldErr("end_at", "range", "must be in the future")
		}
		if err := database.LockLawyerCalendar(ctx, m.db(ctx), c.profileID); err != nil {
			return err
		}
		if m.bookings != nil {
			held, err := m.bookings.ScheduledPeriods(ctx, c.profileID, p.Start, p.End)
			if err != nil {
				return err
			}
			if len(held) > 0 {
				return errBookingsInPeriod(len(held))
			}
		}
		id, err := uuid.NewV7()
		if err != nil {
			return err
		}
		reason := trimReason(in.Reason)
		_, err = m.db(ctx).Exec(ctx, `INSERT INTO lawyer_time_slots (id, lawyer_id, kind, period, reason)
			VALUES ($1, $2, 'BLOCKED', tstzrange($3, $4, '[)'), $5)`, id, c.profileID, p.Start, p.End, reason)
		if database.IsSQLState(err, database.SQLStateExclusionViolation) {
			return response.Conflict(CodeBlockOverlaps, "This overlaps a block you already have.")
		}
		if err != nil {
			return err
		}
		out = BlockView{ID: id, Start: p.Start, End: p.End, Reason: reason}
		return m.record(ctx, c, "lawyer.availability.slot_blocked", map[string]any{"block_id": id, "start_at": p.Start, "end_at": p.End})
	})
	if err != nil {
		return err
	}
	response.Created(w, out, "Time blocked.")
	return nil
}

func (m *Module) unblockSlot(w http.ResponseWriter, r *http.Request) error {
	blockID, err := validator.PathUUID(r, "blockID")
	if err != nil {
		return err
	}
	err = m.deps.Tx.WithTx(r.Context(), func(ctx context.Context) error {
		c, err := m.lawyer(ctx, SectionAvailability)
		if err != nil {
			return err
		}
		tag, err := m.db(ctx).Exec(ctx, `DELETE FROM lawyer_time_slots WHERE id = $1 AND lawyer_id = $2 AND kind = 'BLOCKED'`, blockID, c.profileID)
		if err != nil {
			return err
		}
		if tag.RowsAffected() == 0 {
			return response.NotFound()
		}
		return m.record(ctx, c, "lawyer.availability.slot_unblocked", map[string]any{"block_id": blockID})
	})
	if err != nil {
		return err
	}
	response.OK(w, nil, "Block removed.")
	return nil
}

// ---------------------------------------------------------------------------
// Slot preview for the lawyer
// ---------------------------------------------------------------------------

// DaySlots groups a day's slots in the lawyer's time zone.
type DaySlots struct {
	Date  string   `json:"date"`
	Slots []Period `json:"slots"`
}

func (m *Module) previewSlots(w http.ResponseWriter, r *http.Request) error {
	c, err := m.lawyer(r.Context(), "")
	if err != nil {
		return err
	}
	q := r.URL.Query()
	duration := defaultPreviewMin
	if v := q.Get("duration_minutes"); v != "" {
		if duration, err = strconv.Atoi(v); err != nil || !validDuration(duration) {
			return fieldErr("duration_minutes", "oneof", "must be one of 15, 30, 45, 60, 90, 120")
		}
	}
	days := 7
	if v := q.Get("days"); v != "" {
		if days, err = strconv.Atoi(v); err != nil || days < 1 || days > maxPreviewDays {
			return fieldErr("days", "range", "must be 1 to 14")
		}
	}
	start := localDate(m.now(), c.loc)
	if v := q.Get("from"); v != "" {
		if start, err = time.ParseInLocation("2006-01-02", v, c.loc); err != nil {
			return fieldErr("from", "date", "must be a date (YYYY-MM-DD)")
		}
	}
	out, err := m.DaySlots(r.Context(), c.profileID, c.settings, start, days, duration)
	if err != nil {
		return err
	}
	response.OK(w, map[string]any{"timezone": c.loc.String(), "duration_minutes": duration, "days": out}, "")
	return nil
}

func validDuration(d int) bool {
	switch d {
	case 15, 30, 45, 60, 90, 120:
		return true
	}
	return false
}

// DaySlots computes slots for days local dates starting at start (local
// midnight), grouped per date. Used by the lawyer preview and the public
// availability endpoint.
func (m *Module) DaySlots(ctx context.Context, lawyerID uuid.UUID, s BookingSettings, start time.Time, days, durationMin int) ([]DaySlots, error) {
	end := start.AddDate(0, 0, days)
	cals, err := m.Calendars(ctx, map[uuid.UUID]BookingSettings{lawyerID: s}, start, end)
	if err != nil {
		return nil, err
	}
	cal := cals[lawyerID]
	out := make([]DaySlots, 0, days)
	index := map[string]int{}
	for d := start; d.Before(end); d = d.AddDate(0, 0, 1) {
		key := d.Format("2006-01-02")
		index[key] = len(out)
		out = append(out, DaySlots{Date: key, Slots: []Period{}})
	}
	for _, sl := range cal.Slots(start, end, time.Duration(durationMin)*time.Minute) {
		if i, ok := index[sl.Start.In(cal.Location).Format("2006-01-02")]; ok {
			out[i].Slots = append(out[i].Slots, Period{Start: sl.Start.UTC(), End: sl.End.UTC()})
		}
	}
	return out, nil
}
