// Package analytics serves platform analytics to the admin console: users,
// lawyers, bookings, money, consultations and ratings for a period, with
// time series, popular categories and lawyer activity.
//
// It is read-only and the one module that queries other modules' tables
// directly: the figures are joins and aggregates across bookings, the ledger,
// reviews and the catalogue, which would otherwise mean moving rows through
// module interfaces. Every query aggregates in Postgres over an indexed time
// range (migration 000028) and returns bounded results (one row per bucket,
// or a top 10). All queries of a report run in one read-only, repeatable-read
// transaction, so the figures agree with each other, under a statement
// timeout. Reports are cached in Redis for a minute.
package analytics

import (
	"context"
	"log/slog"
	"net/http"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/internal/module"
	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/cache"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
)

// Name is the module's stable identifier.
const Name = "analytics"

const (
	topN             = 10
	cacheTTL         = time.Minute
	statementTimeout = "10s"
	cacheVersion     = "v1"
)

// Module is the analytics module.
type Module struct {
	deps  module.Deps
	cache *cache.Cache
	now   func() time.Time
}

// New constructs the module.
func New(deps module.Deps) *Module {
	m := &Module{deps: deps, now: time.Now}
	if deps.Redis != nil {
		m.cache = cache.New(deps.Redis, "la")
	}
	return m
}

// SetNow replaces the clock (tests).
func (m *Module) SetNow(now func() time.Time) { m.now = now }

// Name implements module.Module.
func (m *Module) Name() string { return Name }

// RegisterRoutes implements module.Module.
func (m *Module) RegisterRoutes(r chi.Router) {
	if m.deps.Authenticate == nil {
		return
	}
	r.Group(func(r chi.Router) {
		r.Use(m.deps.Authenticate, authz.RequirePermission("report.read"))
		r.Get("/admin/analytics", response.Wrap(m.get))
	})
}

// Report is the analytics for one period.
type Report struct {
	Period        PeriodView       `json:"period"`
	Metrics       Metrics          `json:"metrics"`
	Series        []Point          `json:"series"`
	Categories    []Category       `json:"categories"`
	Lawyers       LawyerSummary    `json:"lawyer_activity"`
	Cancellations CancellationView `json:"cancellations"`
	GeneratedAt   time.Time        `json:"generated_at"`
}

// PeriodView describes the period of a report.
type PeriodView struct {
	From     string `json:"from"`
	To       string `json:"to"`
	Days     int    `json:"days"`
	Interval string `json:"interval"`
	Timezone string `json:"timezone"`
}

// Metrics are the period's totals. Money is in paise.
type Metrics struct {
	Users struct {
		Total  int64 `json:"total"`
		New    int64 `json:"new"`
		Active int64 `json:"active"`
	} `json:"users"`
	Lawyers  Lawyers `json:"lawyers"`
	Bookings struct {
		Total            int64    `json:"total"`
		Completed        int64    `json:"completed"`
		Cancelled        int64    `json:"cancelled"`
		CancellationRate *float64 `json:"cancellation_rate"`
	} `json:"bookings"`
	Money struct {
		Revenue      int64 `json:"revenue"`
		PlatformFees int64 `json:"platform_fees"`
		Refunds      int64 `json:"refunds"`
		RefundCount  int64 `json:"refund_count"`
	} `json:"money"`
	Consultations struct {
		Total          int64    `json:"total"`
		Video          int64    `json:"video"`
		Audio          int64    `json:"audio"`
		Chat           int64    `json:"chat"`
		InPerson       int64    `json:"in_person"`
		AverageMinutes *float64 `json:"average_minutes"`
	} `json:"consultations"`
	Rating Rating `json:"rating"`
}

// Point is one bucket of the time series.
type Point struct {
	Bucket           string   `json:"bucket"`
	NewUsers         int64    `json:"new_users"`
	ActiveUsers      int64    `json:"active_users"`
	Bookings         int64    `json:"bookings"`
	Completed        int64    `json:"completed"`
	Cancelled        int64    `json:"cancelled"`
	CancellationRate *float64 `json:"cancellation_rate"`
	Consultations    int64    `json:"consultations"`
	ActiveLawyers    int64    `json:"active_lawyers"`
	Revenue          int64    `json:"revenue"`
	PlatformFees     int64    `json:"platform_fees"`
	Refunds          int64    `json:"refunds"`
}

// LawyerSummary is lawyer activity in the period.
type LawyerSummary struct {
	// Active lawyers completed at least one consultation in the period.
	Active int64            `json:"active"`
	Top    []LawyerActivity `json:"top"`
}

// CancellationView splits cancellations by who made them.
type CancellationView struct {
	Client int64 `json:"client"`
	Lawyer int64 `json:"lawyer"`
	Admin  int64 `json:"admin"`
	System int64 `json:"system"`
}

// rate is cancelled ÷ (completed + cancelled): of the paid bookings that
// ended in the period, the share that ended without a consultation.
func rate(cancelled, completed int64) *float64 {
	if cancelled+completed == 0 {
		return nil
	}
	r := float64(cancelled) / float64(cancelled+completed)
	return &r
}

func (m *Module) get(w http.ResponseWriter, r *http.Request) error {
	p, err := ParsePeriod(r, m.now())
	if err != nil {
		return err
	}
	ctx := r.Context()
	key := "analytics:" + cacheVersion + ":" + p.From.Format(time.DateOnly) + ":" + p.End.Format(time.DateOnly) + ":" + p.Interval
	var rep *Report
	if m.cache != nil {
		var cached Report
		if err := m.cache.GetJSON(ctx, key, &cached); err == nil {
			rep = &cached
		}
	}
	if rep == nil {
		if rep, err = m.Build(ctx, p); err != nil {
			return err
		}
		if m.cache != nil {
			if err := m.cache.SetJSON(ctx, key, rep, cacheTTL); err != nil && m.deps.Logger != nil {
				m.deps.Logger.WarnContext(ctx, "analytics: cache write failed", slog.String("error", err.Error()))
			}
		}
	}
	w.Header().Set("Cache-Control", "private, no-store")
	response.OK(w, rep, "")
	return nil
}

// Build computes a report from the database (no cache).
func (m *Module) Build(ctx context.Context, p Period) (*Report, error) {
	tx, err := m.deps.DB.BeginTx(ctx, pgx.TxOptions{IsoLevel: pgx.RepeatableRead, AccessMode: pgx.ReadOnly})
	if err != nil {
		return nil, err
	}
	defer func() { _ = tx.Rollback(context.WithoutCancel(ctx)) }()
	if _, err := tx.Exec(ctx, `SET LOCAL statement_timeout = '`+statementTimeout+`'`); err != nil {
		return nil, err
	}
	rep := &Report{
		Period: PeriodView{From: p.From.Format(time.DateOnly), To: p.End.AddDate(0, 0, -1).Format(time.DateOnly),
			Days: p.Days(), Interval: p.Interval, Timezone: "Asia/Kolkata"},
		GeneratedAt: m.now().UTC(),
	}
	if err := m.fill(ctx, tx, p, rep); err != nil {
		return nil, err
	}
	return rep, nil
}

// fill runs the queries and assembles the report.
func (m *Module) fill(ctx context.Context, q db, p Period, rep *Report) error {
	var err error
	var s struct {
		users     series[userRow]
		active    series[activeRow]
		paid      series[paidRow]
		completed series[completedRow]
		cancelled series[cancelledRow]
		consults  series[consultationRow]
		money     series[moneyRow]
		refunds   series[refundRow]
	}
	mt := &rep.Metrics
	if mt.Users.Total, s.users, err = m.users(ctx, q, p); err != nil {
		return err
	}
	steps := []func() error{
		func() (e error) { s.active, e = m.activeUsers(ctx, q, p); return },
		func() (e error) { mt.Lawyers, e = m.lawyers(ctx, q, p); return },
		func() (e error) { s.paid, e = m.paidBookings(ctx, q, p); return },
		func() (e error) { s.completed, e = m.completedBookings(ctx, q, p); return },
		func() (e error) { s.cancelled, e = m.cancelledBookings(ctx, q, p); return },
		func() (e error) { s.consults, e = m.consultations(ctx, q, p); return },
		func() (e error) { mt.Consultations.AverageMinutes, e = m.averageCallMinutes(ctx, q, p); return },
		func() (e error) { s.money, e = m.money(ctx, q, p); return },
		func() (e error) { s.refunds, e = m.refunds(ctx, q, p); return },
		func() (e error) { mt.Rating, e = m.rating(ctx, q, p); return },
		func() (e error) { rep.Categories, e = m.categories(ctx, q, p); return },
		func() (e error) { rep.Lawyers.Top, e = m.topLawyers(ctx, q, p); return },
	}
	for _, step := range steps {
		if err := step(); err != nil {
			return err
		}
	}

	mt.Users.New, mt.Users.Active = s.users.total.New, s.active.total.Active
	mt.Bookings.Total = s.paid.total.Bookings
	mt.Bookings.Completed, mt.Bookings.Cancelled = s.completed.total.Completed, s.cancelled.total.Cancelled
	mt.Bookings.CancellationRate = rate(mt.Bookings.Cancelled, mt.Bookings.Completed)
	mt.Money.Revenue, mt.Money.PlatformFees = s.money.total.Revenue, s.money.total.PlatformFees
	mt.Money.Refunds, mt.Money.RefundCount = s.refunds.total.Amount, s.refunds.total.Count
	c := s.consults.total
	mt.Consultations.Total, mt.Consultations.Video, mt.Consultations.Audio = c.Started, c.Video, c.Audio
	mt.Consultations.Chat, mt.Consultations.InPerson = c.Chat, c.InPerson
	rep.Lawyers.Active = s.completed.total.ActiveLawyers
	x := s.cancelled.total
	rep.Cancellations = CancellationView{Client: x.Client, Lawyer: x.Lawyer, Admin: x.Admin, System: x.Sys}

	buckets := p.Buckets()
	rep.Series = make([]Point, 0, len(buckets))
	for _, b := range buckets {
		done, cancelled := s.completed.byBucket[b], s.cancelled.byBucket[b]
		rep.Series = append(rep.Series, Point{
			Bucket: b, NewUsers: s.users.byBucket[b].New, ActiveUsers: s.active.byBucket[b].Active,
			Bookings: s.paid.byBucket[b].Bookings, Completed: done.Completed, Cancelled: cancelled.Cancelled,
			CancellationRate: rate(cancelled.Cancelled, done.Completed), Consultations: s.consults.byBucket[b].Started,
			ActiveLawyers: done.ActiveLawyers, Revenue: s.money.byBucket[b].Revenue,
			PlatformFees: s.money.byBucket[b].PlatformFees, Refunds: s.refunds.byBucket[b].Amount,
		})
	}
	if rep.Categories == nil {
		rep.Categories = []Category{}
	}
	if rep.Lawyers.Top == nil {
		rep.Lawyers.Top = []LawyerActivity{}
	}
	return nil
}

var _ module.Module = (*Module)(nil)
