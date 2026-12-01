package admin

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"
	"regexp"
	"strconv"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
)

// Days are in India time, as the business reports them.
var ist = time.FixedZone("IST", 5*60*60+30*60)

// Dashboard is GET /admin/dashboard.
type Dashboard struct {
	TotalUsers           int       `json:"total_users"`
	TotalLawyers         int       `json:"total_lawyers"`
	PendingVerifications int       `json:"pending_verifications"`
	TodaysBookings       int       `json:"todays_bookings"`
	CompletedBookings    int       `json:"completed_bookings"`
	Revenue30Days        int64     `json:"revenue_30_days"`
	RevenueAllTime       int64     `json:"revenue_all_time"`
	GMV30Days            int64     `json:"gmv_30_days"`
	Refunds30Days        int64     `json:"refunds_30_days"`
	RefundCount30Days    int       `json:"refund_count_30_days"`
	OpenSupportTickets   int       `json:"open_support_tickets"`
	Currency             string    `json:"currency"`
	GeneratedAt          time.Time `json:"generated_at"`
}

func (m *Module) dashboard(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	if m.cache != nil {
		var cached Dashboard
		if err := m.cache.GetJSON(ctx, dashboardKey, &cached); err == nil {
			response.OK(w, cached, "")
			return nil
		}
	}
	out, err := m.buildDashboard(ctx)
	if err != nil {
		return err
	}
	if m.cache != nil {
		if err := m.cache.SetJSON(ctx, dashboardKey, out, DashboardCacheTTL); err != nil && m.deps.Logger != nil {
			m.deps.Logger.WarnContext(ctx, "dashboard: cache write failed", "error", err)
		}
	}
	response.OK(w, out, "")
	return nil
}

func (m *Module) buildDashboard(ctx context.Context) (*Dashboard, error) {
	s := m.sources
	now := m.now().In(ist)
	today := time.Date(now.Year(), now.Month(), now.Day(), 0, 0, 0, 0, ist)
	monthAgo, end := now.Add(-30*24*time.Hour), now.Add(time.Minute)
	out := &Dashboard{Currency: "INR", GeneratedAt: m.now()}
	var err error
	if out.TotalUsers, err = s.Users.CountUsers(ctx, nil, nil); err != nil {
		return nil, err
	}
	if out.TotalLawyers, out.PendingVerifications, err = s.Lawyers.LawyerCounts(ctx); err != nil {
		return nil, err
	}
	if out.TodaysBookings, err = s.Bookings.BookingsStarting(ctx, today, today.AddDate(0, 0, 1)); err != nil {
		return nil, err
	}
	byStatus, err := s.Bookings.BookingsByStatus(ctx, nil, nil)
	if err != nil {
		return nil, err
	}
	out.CompletedBookings = byStatus["COMPLETED"]
	if out.GMV30Days, out.Revenue30Days, _, err = s.Ledger.PlatformMoney(ctx, &monthAgo, &end); err != nil {
		return nil, err
	}
	if _, out.RevenueAllTime, _, err = s.Ledger.PlatformMoney(ctx, nil, nil); err != nil {
		return nil, err
	}
	if out.Refunds30Days, out.RefundCount30Days, err = s.Refunds.RefundTotals(ctx, &monthAgo, &end); err != nil {
		return nil, err
	}
	if out.OpenSupportTickets, err = s.Support.OpenTickets(ctx); err != nil {
		return nil, err
	}
	return out, nil
}

// Report is GET /admin/reports/summary.
type Report struct {
	From             string         `json:"from"`
	To               string         `json:"to"`
	Timezone         string         `json:"timezone"`
	NewUsers         int            `json:"new_users"`
	BookingsByStatus map[string]int `json:"bookings_by_status"`
	GMV              int64          `json:"gmv"`
	Revenue          int64          `json:"revenue"`
	Refunds          int64          `json:"refunds"`
	RefundCount      int            `json:"refund_count"`
	PaidOut          int64          `json:"paid_out"`
	Currency         string         `json:"currency"`
}

// report sums a period (?from=&to=, dates in India time, inclusive; default
// the last 30 days, at most 366): new accounts, bookings created by status,
// and money from the ledger.
func (m *Module) report(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	now := m.now().In(ist)
	today := time.Date(now.Year(), now.Month(), now.Day(), 0, 0, 0, 0, ist)
	var errs []response.FieldError
	day := func(name string, def time.Time) time.Time {
		raw := r.URL.Query().Get(name)
		if raw == "" {
			return def
		}
		d, err := time.ParseInLocation(time.DateOnly, raw, ist)
		if err != nil {
			errs = append(errs, response.FieldError{Field: name, Code: "date", Message: "must be a date (YYYY-MM-DD)"})
			return def
		}
		return d
	}
	to := day("to", today)
	from := day("from", to.AddDate(0, 0, -29))
	if from.After(to) || to.Sub(from) > 366*24*time.Hour {
		errs = append(errs, response.FieldError{Field: "from", Code: "range", Message: "must not be after to, at most 366 days before it"})
	}
	if len(errs) > 0 {
		return response.Validation(errs)
	}
	end := to.AddDate(0, 0, 1)
	s := m.sources
	out := Report{From: from.Format(time.DateOnly), To: to.Format(time.DateOnly), Timezone: "Asia/Kolkata", Currency: "INR"}
	var err error
	if out.NewUsers, err = s.Users.CountUsers(ctx, &from, &end); err != nil {
		return err
	}
	if out.BookingsByStatus, err = s.Bookings.BookingsByStatus(ctx, &from, &end); err != nil {
		return err
	}
	if out.GMV, out.Revenue, out.PaidOut, err = s.Ledger.PlatformMoney(ctx, &from, &end); err != nil {
		return err
	}
	if out.Refunds, out.RefundCount, err = s.Refunds.RefundTotals(ctx, &from, &end); err != nil {
		return err
	}
	response.OK(w, out, "")
	return nil
}

// ---------------------------------------------------------------------------
// Settings
// ---------------------------------------------------------------------------

// Setting is a platform setting.
type Setting struct {
	Key         string          `json:"key"`
	Value       json.RawMessage `json:"value"`
	Description *string         `json:"description"`
	Financial   bool            `json:"financial"`
	Version     int             `json:"version"`
	UpdatedBy   *uuid.UUID      `json:"updated_by"`
	UpdatedAt   time.Time       `json:"updated_at"`
	// Editable is false for settings the console does not know how to check.
	Editable bool `json:"editable"`
}

// rule checks a new value of a known setting.
type rule func(json.RawMessage) error

// bps accepts whole basis points in [min, max].
func bps(lo, hi int) rule {
	return func(raw json.RawMessage) error {
		var v int
		if err := json.Unmarshal(raw, &v); err != nil || v < lo || v > hi {
			return response.Validation([]response.FieldError{{Field: "value", Code: "range",
				Message: "must be a whole number of basis points between " + strconv.Itoa(lo) + " and " + strconv.Itoa(hi)}})
		}
		return nil
	}
}

// rules are the settings the console can change, with their checks.
var rules = map[string]rule{
	settingCommission: bps(0, 5000),
	settingClientFee:  bps(0, 2000),
	settingTax:        bps(0, 5000),
}

func (m *Module) settings(ctx context.Context, key string) ([]Setting, error) {
	q := `SELECT key, value, description, is_financial, version, updated_by, updated_at, false FROM platform_settings`
	args := []any{}
	if key != "" {
		q += ` WHERE key = $1`
		args = append(args, key)
	}
	rows, err := m.deps.Tx.Conn(ctx).Query(ctx, q+` ORDER BY key`, args...)
	if err != nil {
		return nil, err
	}
	list, err := pgx.CollectRows(rows, pgx.RowToStructByPos[Setting])
	for i := range list {
		_, list[i].Editable = rules[list[i].Key]
	}
	if list == nil {
		list = []Setting{}
	}
	return list, err
}

func (m *Module) listSettings(w http.ResponseWriter, r *http.Request) error {
	list, err := m.settings(r.Context(), "")
	if err != nil {
		return err
	}
	response.OK(w, map[string]any{"items": list}, "")
	return nil
}

type updateSettingRequest struct {
	Value   json.RawMessage `json:"value" validate:"required"`
	Version int             `json:"version" validate:"required,min=1"`
}

var keyPattern = regexp.MustCompile(`^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)*$`)

// updateSetting changes a setting the console knows how to check. Financial
// settings need settings.financial.update, others settings.update. The
// version must match (two people editing at once cannot overwrite each
// other). New prices use it; existing bookings keep theirs.
func (m *Module) updateSetting(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	p, err := authz.MustPrincipal(ctx)
	if err != nil {
		return err
	}
	key := chi.URLParam(r, "key")
	if !keyPattern.MatchString(key) {
		return response.NotFound()
	}
	var in updateSettingRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	var out *Setting
	err = m.deps.Tx.WithTx(ctx, func(ctx context.Context) error {
		var current Setting
		err := m.deps.Tx.Conn(ctx).QueryRow(ctx, `SELECT key, value, is_financial, version FROM platform_settings WHERE key = $1 FOR UPDATE`, key).
			Scan(&current.Key, &current.Value, &current.Financial, &current.Version)
		if errors.Is(err, pgx.ErrNoRows) {
			return response.NotFound()
		}
		if err != nil {
			return err
		}
		need := "settings.update"
		if current.Financial {
			need = "settings.financial.update"
		}
		if !p.Can(need) {
			return response.Forbidden()
		}
		check, ok := rules[key]
		if !ok {
			return response.Conflict("SETTING_NOT_EDITABLE", "This setting cannot be changed in the console.")
		}
		if err := check(in.Value); err != nil {
			return err
		}
		if current.Version != in.Version {
			return response.Conflict("SETTING_CHANGED", "Someone changed this setting. Reload and try again.").WithDetails("version", current.Version)
		}
		if _, err := m.deps.Tx.Conn(ctx).Exec(ctx, `UPDATE platform_settings SET value = $2, version = version + 1, updated_by = $3 WHERE key = $1`,
			key, in.Value, p.UserID); err != nil {
			return err
		}
		if err := m.audit.Record(ctx, auditlog.Entry{Action: "settings.updated", ActorID: auditlog.ID(p.UserID), ActorRoles: p.RoleNames(),
			ResourceType: "platform_setting", Changes: map[string]any{"key": key, "from": current.Value, "to": in.Value}}); err != nil {
			return err
		}
		list, err := m.settings(ctx, key)
		if err != nil {
			return err
		}
		out = &list[0]
		return nil
	})
	if err != nil {
		return err
	}
	response.OK(w, out, "Setting updated.")
	return nil
}
