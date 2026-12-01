package availability

import (
	"context"
	"errors"
	"fmt"
	"net/http"
	"regexp"
	"sort"
	"strconv"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/pkg/database"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// Rule is a weekly availability window in the lawyer's time zone (input).
type Rule struct {
	Weekday int    `json:"weekday" validate:"required,min=1,max=7"` // ISO: 1 = Monday
	Start   string `json:"start" validate:"required"`               // "HH:MM"
	End     string `json:"end" validate:"required"`                 // "HH:MM", "24:00" allowed
}

// RuleView is a stored weekly rule.
type RuleView struct {
	ID uuid.UUID `json:"id"`
	Rule
}

// View is the response of GET/PUT /lawyer/availability.
type View struct {
	BookingSettings
	Rules    []RuleView    `json:"rules"`
	Dates    []DateView    `json:"dates"`    // custom or blocked dates in the next 90 days
	Blocks   []BlockView   `json:"blocks"`   // blocked slots that have not ended
	Holidays []HolidayView `json:"holidays"` // observed public holidays in the next 90 days
}

const upcomingDays = 90

func (m *Module) get(w http.ResponseWriter, r *http.Request) error {
	c, err := m.lawyer(r.Context(), "")
	if err != nil {
		return err
	}
	view, err := m.view(r.Context(), c.profileID)
	if err != nil {
		return err
	}
	response.OK(w, view, "")
	return nil
}

func (m *Module) view(ctx context.Context, profileID uuid.UUID) (*View, error) {
	settings, err := m.lawyers.GetBookingSettings(ctx, profileID)
	if err != nil {
		return nil, err
	}
	rules, err := m.ruleViews(ctx, profileID)
	if err != nil {
		return nil, err
	}
	loc, err := time.LoadLocation(settings.Timezone)
	if err != nil {
		loc = defaultLocation
	}
	today := localDate(m.now(), loc)
	until := today.AddDate(0, 0, upcomingDays)
	dates, err := m.dateViews(ctx, profileID, today, until)
	if err != nil {
		return nil, err
	}
	blocks, err := m.blockViews(ctx, profileID, m.now(), m.now().AddDate(1, 0, 0))
	if err != nil {
		return nil, err
	}
	holidays := []HolidayView{}
	if settings.ObservePublicHolidays {
		if holidays, err = m.holidaysFor(ctx, settings.PracticeStates, today, until); err != nil {
			return nil, err
		}
	}
	return &View{BookingSettings: settings, Rules: rules, Dates: dates, Blocks: blocks, Holidays: holidays}, nil
}

func (m *Module) ruleViews(ctx context.Context, profileID uuid.UUID) ([]RuleView, error) {
	rows, err := m.db(ctx).Query(ctx, `
		SELECT id, weekday, start_minute, end_minute FROM lawyer_availability
		 WHERE lawyer_id = $1 ORDER BY weekday, start_minute`, profileID)
	if err != nil {
		return nil, err
	}
	rules, err := pgx.CollectRows(rows, func(r pgx.CollectableRow) (RuleView, error) {
		var v RuleView
		var day, start, end int16
		if err := r.Scan(&v.ID, &day, &start, &end); err != nil {
			return v, err
		}
		v.Weekday, v.Start, v.End = int(day), formatMinute(int(start)), formatMinute(int(end))
		return v, nil
	})
	if rules == nil {
		rules = []RuleView{}
	}
	return rules, err
}

// ---------------------------------------------------------------------------
// Settings
// ---------------------------------------------------------------------------

type settingsRequest struct {
	Timezone              string `json:"timezone" validate:"required,max=64"`
	MinNoticeMinutes      int    `json:"min_notice_minutes" validate:"min=0,max=10080"`
	BookingHorizonDays    int    `json:"booking_horizon_days" validate:"required,min=1,max=365"`
	BufferMinutes         int    `json:"buffer_minutes" validate:"min=0,max=120"`
	SlotIntervalMinutes   int    `json:"slot_interval_minutes" validate:"required,oneof=15 30 60"`
	ObservePublicHolidays *bool  `json:"observe_public_holidays" validate:"required"`
}

func validTimezone(tz string) error {
	if _, err := time.LoadLocation(tz); err != nil || tz == "Local" || tz == "" {
		return fieldErr("timezone", "timezone", "must be an IANA time zone such as Asia/Kolkata")
	}
	return nil
}

func (m *Module) putSettings(w http.ResponseWriter, r *http.Request) error {
	var in settingsRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	if err := validTimezone(in.Timezone); err != nil {
		return err
	}
	var view *View
	err := m.deps.Tx.WithTx(r.Context(), func(ctx context.Context) error {
		c, err := m.lawyer(ctx, SectionAvailability)
		if err != nil {
			return err
		}
		s := c.settings
		s.Timezone, s.MinNoticeMinutes, s.BookingHorizonDays = in.Timezone, in.MinNoticeMinutes, in.BookingHorizonDays
		s.BufferMinutes, s.SlotIntervalMinutes, s.ObservePublicHolidays = in.BufferMinutes, in.SlotIntervalMinutes, *in.ObservePublicHolidays
		if err := m.saveSettings(ctx, c.profileID, s); err != nil {
			return err
		}
		if err := m.record(ctx, c, "lawyer.availability.settings_updated", map[string]any{
			"timezone": s.Timezone, "min_notice_minutes": s.MinNoticeMinutes, "booking_horizon_days": s.BookingHorizonDays,
			"buffer_minutes": s.BufferMinutes, "slot_interval_minutes": s.SlotIntervalMinutes,
			"observe_public_holidays": s.ObservePublicHolidays}); err != nil {
			return err
		}
		view, err = m.view(ctx, c.profileID)
		return err
	})
	if err != nil {
		return err
	}
	response.OK(w, view, "Availability settings saved.")
	return nil
}

// saveSettings stores the settings and keeps the rules' zone in step.
func (m *Module) saveSettings(ctx context.Context, profileID uuid.UUID, s BookingSettings) error {
	if err := m.lawyers.SetBookingSettings(ctx, profileID, s); err != nil {
		return err
	}
	_, err := m.db(ctx).Exec(ctx, `UPDATE lawyer_availability SET timezone = $2 WHERE lawyer_id = $1 AND timezone <> $2`, profileID, s.Timezone)
	return err
}

// ---------------------------------------------------------------------------
// Replace everything (onboarding step 11)
// ---------------------------------------------------------------------------

type putRequest struct {
	Timezone              string `json:"timezone" validate:"required,max=64"`
	Rules                 []Rule `json:"rules" validate:"required,max=50,dive"`
	MinNoticeMinutes      int    `json:"min_notice_minutes" validate:"min=0,max=10080"`
	BookingHorizonDays    int    `json:"booking_horizon_days" validate:"required,min=1,max=365"`
	BufferMinutes         int    `json:"buffer_minutes" validate:"min=0,max=120"`
	SlotIntervalMinutes   *int   `json:"slot_interval_minutes" validate:"omitempty,oneof=15 30 60"`
	ObservePublicHolidays *bool  `json:"observe_public_holidays"`
}

func (m *Module) put(w http.ResponseWriter, r *http.Request) error {
	var in putRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	windows, fields := parseRules(in.Rules)
	if err := validTimezone(in.Timezone); err != nil {
		fields = append(fields, response.FieldError{Field: "timezone", Code: "timezone", Message: "must be an IANA time zone such as Asia/Kolkata"})
	}
	if len(fields) > 0 {
		return response.Validation(fields)
	}
	var view *View
	err := m.deps.Tx.WithTx(r.Context(), func(ctx context.Context) error {
		c, err := m.lawyer(ctx, SectionAvailability)
		if err != nil {
			return err
		}
		if _, err := m.db(ctx).Exec(ctx, `DELETE FROM lawyer_availability WHERE lawyer_id = $1`, c.profileID); err != nil {
			return err
		}
		for _, win := range windows {
			if _, err := m.db(ctx).Exec(ctx, `
				INSERT INTO lawyer_availability (lawyer_id, weekday, start_minute, end_minute, timezone)
				VALUES ($1, $2, $3, $4, $5)`, c.profileID, win.day, win.start, win.end, in.Timezone); err != nil {
				return err
			}
		}
		s := c.settings
		s.Timezone, s.MinNoticeMinutes, s.BookingHorizonDays, s.BufferMinutes = in.Timezone, in.MinNoticeMinutes, in.BookingHorizonDays, in.BufferMinutes
		if in.SlotIntervalMinutes != nil {
			s.SlotIntervalMinutes = *in.SlotIntervalMinutes
		}
		if in.ObservePublicHolidays != nil {
			s.ObservePublicHolidays = *in.ObservePublicHolidays
		}
		if err := m.saveSettings(ctx, c.profileID, s); err != nil {
			return err
		}
		if err := m.record(ctx, c, "lawyer.availability.updated", map[string]any{"rules": len(windows)}); err != nil {
			return err
		}
		if view, err = m.view(ctx, c.profileID); err != nil {
			return err
		}
		return m.lawyers.OnboardingChanged(ctx, c.profileID)
	})
	if err != nil {
		return err
	}
	response.OK(w, view, "Availability updated.")
	return nil
}

// ---------------------------------------------------------------------------
// Single rules
// ---------------------------------------------------------------------------

func (m *Module) createRule(w http.ResponseWriter, r *http.Request) error {
	var in Rule
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	wins, fields := parseRules([]Rule{in})
	if len(fields) > 0 {
		return response.Validation(fields)
	}
	var out RuleView
	err := m.deps.Tx.WithTx(r.Context(), func(ctx context.Context) error {
		c, err := m.lawyer(ctx, SectionAvailability)
		if err != nil {
			return err
		}
		id, err := uuid.NewV7()
		if err != nil {
			return err
		}
		_, err = m.db(ctx).Exec(ctx, `
			INSERT INTO lawyer_availability (id, lawyer_id, weekday, start_minute, end_minute, timezone)
			VALUES ($1, $2, $3, $4, $5, $6)`, id, c.profileID, wins[0].day, wins[0].start, wins[0].end, c.settings.Timezone)
		if database.IsSQLState(err, database.SQLStateExclusionViolation) {
			return errOverlappingHours()
		}
		if err != nil {
			return err
		}
		out = RuleView{ID: id, Rule: Rule{Weekday: wins[0].day, Start: formatMinute(wins[0].start), End: formatMinute(wins[0].end)}}
		if err := m.record(ctx, c, "lawyer.availability.rule_created", map[string]any{"rule_id": id, "weekday": out.Weekday,
			"start": out.Start, "end": out.End}); err != nil {
			return err
		}
		return m.lawyers.OnboardingChanged(ctx, c.profileID)
	})
	if err != nil {
		return err
	}
	response.Created(w, out, "Hours added.")
	return nil
}

type ruleUpdate struct {
	Weekday *int    `json:"weekday" validate:"omitempty,min=1,max=7"`
	Start   *string `json:"start"`
	End     *string `json:"end"`
}

func (m *Module) updateRule(w http.ResponseWriter, r *http.Request) error {
	ruleID, err := validator.PathUUID(r, "ruleID")
	if err != nil {
		return err
	}
	var in ruleUpdate
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	if in.Weekday == nil && in.Start == nil && in.End == nil {
		return response.BadRequest(response.CodeBadRequest, "Send at least one field to change.")
	}
	var out RuleView
	err = m.deps.Tx.WithTx(r.Context(), func(ctx context.Context) error {
		c, err := m.lawyer(ctx, SectionAvailability)
		if err != nil {
			return err
		}
		cur, err := m.ownRule(ctx, c.profileID, ruleID)
		if err != nil {
			return err
		}
		next := cur.Rule
		if in.Weekday != nil {
			next.Weekday = *in.Weekday
		}
		if in.Start != nil {
			next.Start = *in.Start
		}
		if in.End != nil {
			next.End = *in.End
		}
		wins, fields := parseRules([]Rule{next})
		if len(fields) > 0 {
			return response.Validation(fields)
		}
		_, err = m.db(ctx).Exec(ctx, `UPDATE lawyer_availability SET weekday = $2, start_minute = $3, end_minute = $4 WHERE id = $1`,
			ruleID, wins[0].day, wins[0].start, wins[0].end)
		if database.IsSQLState(err, database.SQLStateExclusionViolation) {
			return errOverlappingHours()
		}
		if err != nil {
			return err
		}
		out = RuleView{ID: ruleID, Rule: Rule{Weekday: wins[0].day, Start: formatMinute(wins[0].start), End: formatMinute(wins[0].end)}}
		return m.record(ctx, c, "lawyer.availability.rule_updated", map[string]any{"rule_id": ruleID, "weekday": out.Weekday,
			"start": out.Start, "end": out.End})
	})
	if err != nil {
		return err
	}
	response.OK(w, out, "Hours updated.")
	return nil
}

func (m *Module) deleteRule(w http.ResponseWriter, r *http.Request) error {
	ruleID, err := validator.PathUUID(r, "ruleID")
	if err != nil {
		return err
	}
	err = m.deps.Tx.WithTx(r.Context(), func(ctx context.Context) error {
		c, err := m.lawyer(ctx, SectionAvailability)
		if err != nil {
			return err
		}
		if _, err := m.ownRule(ctx, c.profileID, ruleID); err != nil {
			return err
		}
		if _, err := m.db(ctx).Exec(ctx, `DELETE FROM lawyer_availability WHERE id = $1`, ruleID); err != nil {
			return err
		}
		if err := m.record(ctx, c, "lawyer.availability.rule_deleted", map[string]any{"rule_id": ruleID}); err != nil {
			return err
		}
		return m.lawyers.OnboardingChanged(ctx, c.profileID)
	})
	if err != nil {
		return err
	}
	response.OK(w, nil, "Hours removed. Existing bookings are not affected.")
	return nil
}

// ownRule loads one of the caller's rules; other lawyers' rules are not found.
func (m *Module) ownRule(ctx context.Context, profileID, ruleID uuid.UUID) (*RuleView, error) {
	var v RuleView
	var day, start, end int16
	err := m.db(ctx).QueryRow(ctx, `SELECT weekday, start_minute, end_minute FROM lawyer_availability WHERE id = $1 AND lawyer_id = $2 FOR UPDATE`,
		ruleID, profileID).Scan(&day, &start, &end)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, response.NotFound()
	}
	if err != nil {
		return nil, err
	}
	v.ID, v.Weekday, v.Start, v.End = ruleID, int(day), formatMinute(int(start)), formatMinute(int(end))
	return &v, nil
}

func errOverlappingHours() *response.Error {
	return response.Conflict(CodeOverlappingHours, "These hours overlap other hours on the same day.")
}

// ---------------------------------------------------------------------------
// Parsing
// ---------------------------------------------------------------------------

type window struct{ day, start, end int }

var hhmm = regexp.MustCompile(`^([01][0-9]|2[0-4]):([0-5][0-9])$`)

// parseRules converts and validates rules: HH:MM on 15-minute boundaries,
// start before end, and no overlaps on the same weekday.
func parseRules(rules []Rule) ([]window, []response.FieldError) {
	var fields []response.FieldError
	var out []window
	for i, rule := range rules {
		start, okS := parseMinute(rule.Start)
		end, okE := parseMinute(rule.End)
		prefix := fmt.Sprintf("rules[%d]", i)
		if len(rules) == 1 {
			prefix = ""
		}
		switch {
		case rule.Weekday < 1 || rule.Weekday > 7:
			fields = append(fields, response.FieldError{Field: join(prefix, "weekday"), Code: "range", Message: "must be 1 (Monday) to 7 (Sunday)"})
		case !okS:
			fields = append(fields, response.FieldError{Field: join(prefix, "start"), Code: "time", Message: "must be HH:MM on a 15-minute boundary"})
		case !okE:
			fields = append(fields, response.FieldError{Field: join(prefix, "end"), Code: "time", Message: "must be HH:MM on a 15-minute boundary"})
		case start >= end || start >= 1440:
			fields = append(fields, response.FieldError{Field: join(prefix, "end"), Code: "range", Message: "must be after start"})
		default:
			out = append(out, window{day: rule.Weekday, start: start, end: end})
		}
	}
	sorted := append([]window(nil), out...)
	sort.Slice(sorted, func(a, b int) bool {
		if sorted[a].day != sorted[b].day {
			return sorted[a].day < sorted[b].day
		}
		return sorted[a].start < sorted[b].start
	})
	for i := 1; i < len(sorted); i++ {
		if sorted[i].day == sorted[i-1].day && sorted[i].start < sorted[i-1].end {
			fields = append(fields, response.FieldError{Field: "rules", Code: "overlap",
				Message: fmt.Sprintf("windows overlap on weekday %d", sorted[i].day)})
		}
	}
	return out, fields
}

func join(prefix, field string) string {
	if prefix == "" {
		return field
	}
	return prefix + "." + field
}

func parseMinute(s string) (int, bool) {
	m := hhmm.FindStringSubmatch(s)
	if m == nil {
		return 0, false
	}
	h, _ := strconv.Atoi(m[1])
	mi, _ := strconv.Atoi(m[2])
	total := h*60 + mi
	if total > 1440 || mi%15 != 0 {
		return 0, false
	}
	return total, true
}

func formatMinute(total int) string { return fmt.Sprintf("%02d:%02d", total/60, total%60) }

// localDate is the calendar date of t in loc, as local midnight.
func localDate(t time.Time, loc *time.Location) time.Time {
	l := t.In(loc)
	return time.Date(l.Year(), l.Month(), l.Day(), 0, 0, 0, 0, loc)
}

// HasRules reports whether a lawyer has at least one weekly availability rule.
func (m *Module) HasRules(ctx context.Context, lawyerProfileID uuid.UUID) (bool, error) {
	var ok bool
	err := m.db(ctx).QueryRow(ctx, `SELECT EXISTS (SELECT 1 FROM lawyer_availability WHERE lawyer_id = $1)`, lawyerProfileID).Scan(&ok)
	return ok, err
}

// Rules returns a lawyer's weekly rules (for verification snapshots).
func (m *Module) Rules(ctx context.Context, lawyerProfileID uuid.UUID) ([]Rule, error) {
	views, err := m.ruleViews(ctx, lawyerProfileID)
	if err != nil {
		return nil, err
	}
	out := make([]Rule, len(views))
	for i, v := range views {
		out[i] = v.Rule
	}
	return out, nil
}
