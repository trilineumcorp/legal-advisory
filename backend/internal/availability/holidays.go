package availability

import (
	"context"
	"net/http"
	"regexp"
	"strconv"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/database"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// HolidayView is a public holiday. StateCode nil = national.
type HolidayView struct {
	ID        uuid.UUID `json:"id"`
	Date      string    `json:"date"`
	Name      string    `json:"name"`
	StateCode *string   `json:"state_code"`
}

var stateCodePattern = regexp.MustCompile(`^IN-[A-Z]{2}$`)

// publicHolidays lists holidays of a year (?year=, default this year),
// optionally national plus one state (?state=IN-XX).
func (m *Module) publicHolidays(w http.ResponseWriter, r *http.Request) error {
	q := r.URL.Query()
	year := m.now().Year()
	if v := q.Get("year"); v != "" {
		y, err := strconv.Atoi(v)
		if err != nil || y < 2000 || y > 2100 {
			return fieldErr("year", "range", "must be a year between 2000 and 2100")
		}
		year = y
	}
	var states []string
	if v := strings.ToUpper(q.Get("state")); v != "" {
		if !stateCodePattern.MatchString(v) {
			return fieldErr("state", "iso3166", "must be an ISO 3166-2:IN code such as IN-KA")
		}
		states = []string{v}
	}
	from := time.Date(year, 1, 1, 0, 0, 0, 0, time.UTC)
	to := time.Date(year, 12, 31, 0, 0, 0, 0, time.UTC)
	var list []HolidayView
	var err error
	if states == nil {
		list, err = m.queryHolidays(r.Context(), `TRUE`, from, to)
	} else {
		list, err = m.holidaysFor(r.Context(), states, from, to)
	}
	if err != nil {
		return err
	}
	w.Header().Set("Cache-Control", "public, max-age=3600")
	response.OK(w, map[string]any{"items": list}, "")
	return nil
}

// holidaysFor returns national holidays and those of the given states.
func (m *Module) holidaysFor(ctx context.Context, states []string, from, to time.Time) ([]HolidayView, error) {
	if states == nil {
		states = []string{}
	}
	return m.queryHolidays(ctx, `(state_code IS NULL OR state_code = ANY ($3))`, from, to, states)
}

func (m *Module) queryHolidays(ctx context.Context, cond string, from, to time.Time, extra ...any) ([]HolidayView, error) {
	args := append([]any{from.Format("2006-01-02"), to.Format("2006-01-02")}, extra...)
	rows, err := m.db(ctx).Query(ctx, `
		SELECT id, date, name, state_code FROM public_holidays
		 WHERE date BETWEEN $1::date AND $2::date AND `+cond+` ORDER BY date, state_code NULLS FIRST`, args...)
	if err != nil {
		return nil, err
	}
	out, err := pgx.CollectRows(rows, func(r pgx.CollectableRow) (HolidayView, error) {
		var h HolidayView
		var d time.Time
		err := r.Scan(&h.ID, &d, &h.Name, &h.StateCode)
		h.Date = d.Format("2006-01-02")
		return h, err
	})
	if out == nil {
		out = []HolidayView{}
	}
	return out, err
}

type holidayRequest struct {
	Date      string  `json:"date" validate:"required,datetime=2006-01-02"`
	Name      string  `json:"name" validate:"required,max=100"`
	StateCode *string `json:"state_code"`
}

func (m *Module) createHoliday(w http.ResponseWriter, r *http.Request) error {
	var in holidayRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	name := strings.Join(strings.Fields(in.Name), " ")
	if name == "" {
		return fieldErr("name", "required", "is required")
	}
	if in.StateCode != nil {
		s := strings.ToUpper(*in.StateCode)
		if !stateCodePattern.MatchString(s) {
			return fieldErr("state_code", "iso3166", "must be an ISO 3166-2:IN code such as IN-KA, or null for national")
		}
		in.StateCode = &s
	}
	var out HolidayView
	err := m.deps.Tx.WithTx(r.Context(), func(ctx context.Context) error {
		p, err := authz.MustPrincipal(ctx)
		if err != nil {
			return err
		}
		id, err := uuid.NewV7()
		if err != nil {
			return err
		}
		_, err = m.db(ctx).Exec(ctx, `INSERT INTO public_holidays (id, date, name, state_code, created_by) VALUES ($1, $2::date, $3, $4, $5)`,
			id, in.Date, name, in.StateCode, p.UserID)
		if database.IsSQLState(err, database.SQLStateUniqueViolation) {
			return response.Conflict(CodeHolidayExists, "A holiday already exists on this date for this region.")
		}
		if err != nil {
			return err
		}
		out = HolidayView{ID: id, Date: in.Date, Name: name, StateCode: in.StateCode}
		return m.audit.Record(ctx, auditlog.Entry{Action: "availability.holiday.created", ActorID: auditlog.ID(p.UserID),
			ActorRoles: p.RoleNames(), ResourceType: "public_holiday", ResourceID: auditlog.ID(id),
			Changes: map[string]any{"date": in.Date, "name": name, "state_code": in.StateCode}})
	})
	if err != nil {
		return err
	}
	response.Created(w, out, "Holiday added. Lawyers who observe public holidays are unavailable that day.")
	return nil
}

func (m *Module) deleteHoliday(w http.ResponseWriter, r *http.Request) error {
	id, err := validator.PathUUID(r, "holidayID")
	if err != nil {
		return err
	}
	err = m.deps.Tx.WithTx(r.Context(), func(ctx context.Context) error {
		p, err := authz.MustPrincipal(ctx)
		if err != nil {
			return err
		}
		tag, err := m.db(ctx).Exec(ctx, `DELETE FROM public_holidays WHERE id = $1`, id)
		if err != nil {
			return err
		}
		if tag.RowsAffected() == 0 {
			return response.NotFound()
		}
		return m.audit.Record(ctx, auditlog.Entry{Action: "availability.holiday.deleted", ActorID: auditlog.ID(p.UserID),
			ActorRoles: p.RoleNames(), ResourceType: "public_holiday", ResourceID: auditlog.ID(id)})
	})
	if err != nil {
		return err
	}
	response.OK(w, nil, "Holiday removed.")
	return nil
}
