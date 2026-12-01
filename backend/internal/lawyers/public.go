package lawyers

import (
	"context"
	"errors"
	"net/http"
	"strconv"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/internal/availability"
	"github.com/trilineum/legaladvisory/backend/internal/categories"
	"github.com/trilineum/legaladvisory/backend/internal/reviews"
	"github.com/trilineum/legaladvisory/backend/internal/services"
	"github.com/trilineum/legaladvisory/backend/pkg/pricing"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// publicPredicate is the single definition of "publicly discoverable" for
// one profile (alias lp). Only APPROVED profiles of active accounts that
// accept bookings and offer at least one active service are visible. DRAFT,
// SUBMITTED, UNDER_REVIEW, MORE_INFORMATION_REQUIRED, REJECTED and SUSPENDED
// are never visible. buildSearch applies the same rules for lists.
const publicPredicate = `lp.verification_status = 'APPROVED'
	AND lp.deleted_at IS NULL
	AND lp.is_accepting_bookings
	AND EXISTS (SELECT 1 FROM discovery_active_users u WHERE u.id = lp.user_id)
	AND EXISTS (SELECT 1 FROM discovery_active_services s WHERE s.lawyer_id = lp.id)`

// PublicLawyer is a directory entry. It never includes the enrolment number,
// office street address or coordinates, documents, contact or bank details,
// booking settings or anything from verification review.
type PublicLawyer struct {
	ID                uuid.UUID            `json:"id"`
	Slug              string               `json:"slug"`
	DisplayName       string               `json:"display_name"`
	Headline          *string              `json:"headline"`
	City              *string              `json:"city"`
	State             *string              `json:"state"`
	ExperienceYears   int                  `json:"experience_years"`
	ConsultationModes []string             `json:"consultation_modes"`
	PracticeAreas     []PracticeArea       `json:"practice_areas"`
	Languages         []Language           `json:"languages"`
	Rating            *Rating              `json:"rating"`
	PriceFrom         *pricing.ClientPrice `json:"price_from"`
	DistanceKm        *float64             `json:"distance_km"`
	Verified          bool                 `json:"verified"`
}

// Rating is shown only once enough reviews exist.
type Rating struct {
	Average float64 `json:"average"`
	Count   int     `json:"count"`
}

// PublicProfile is the full public profile.
type PublicProfile struct {
	PublicLawyer
	Bio             *string                  `json:"bio"`
	BarCouncilState *string                  `json:"bar_council_state"`
	Courts          []string                 `json:"courts"`
	VerifiedSince   *time.Time               `json:"verified_since"`
	Services        []services.PublicService `json:"services"`
	Reviews         reviews.Summary          `json:"reviews"`
}

const (
	minReviewsForRating = 3
	// Availability filtering checks candidates in batches and stops after
	// maxAvailabilityScan of them; next_cursor then continues the scan.
	availabilityBatch   = 50
	maxAvailabilityScan = 500
)

// ---------------------------------------------------------------------------
// GET /lawyers
// ---------------------------------------------------------------------------

func (m *Module) publicList(w http.ResponseWriter, r *http.Request) error {
	p, err := m.parseSearch(r.Context(), r)
	if errors.Is(err, errNoMatch) {
		response.OK(w, map[string]any{"items": []PublicLawyer{}, "next_cursor": nil}, "")
		return nil
	}
	if err != nil {
		return err
	}
	cands, next, err := m.search(r.Context(), p)
	if err != nil {
		return err
	}
	items, err := m.directoryItems(r.Context(), cands)
	if err != nil {
		return err
	}
	response.OK(w, map[string]any{"items": items, "next_cursor": next, "sort": p.Sort}, "")
	return nil
}

// search returns one page of ranked candidates and the next cursor.
func (m *Module) search(ctx context.Context, p *searchParams) ([]candidate, *string, error) {
	if p.AvailableOn == nil && p.WithinDays == 0 {
		cands, err := m.runSearch(ctx, p, p.After, p.Limit+1)
		if err != nil {
			return nil, nil, err
		}
		if len(cands) <= p.Limit {
			return cands, nil, nil
		}
		cands = cands[:p.Limit]
		last := cands[len(cands)-1]
		c := encodeSearchCursor(p.Sort, last.Key, last.ID)
		return cands, &c, nil
	}
	return m.searchAvailable(ctx, p)
}

// searchAvailable keeps only lawyers with a free slot. Candidates are read in
// ranked batches and checked against their real calendars (weekly rules,
// overrides, bookings, notice and horizon), so the page is exact.
func (m *Module) searchAvailable(ctx context.Context, p *searchParams) ([]candidate, *string, error) {
	batch := max(p.Limit+1, availabilityBatch)
	after := p.After
	var matched []candidate
	scanned, exhausted := 0, false
	for len(matched) <= p.Limit && scanned < maxAvailabilityScan {
		cands, err := m.runSearch(ctx, p, after, batch)
		if err != nil {
			return nil, nil, err
		}
		free, err := m.withFreeSlot(ctx, p, cands)
		if err != nil {
			return nil, nil, err
		}
		for _, c := range cands {
			scanned++
			after = &cursorPos{Key: c.Key, ID: c.ID}
			if free[c.ID] {
				matched = append(matched, c)
				if len(matched) > p.Limit {
					break
				}
			}
		}
		if len(cands) < batch {
			exhausted = true
			break
		}
	}
	var next *string
	switch {
	case len(matched) > p.Limit:
		matched = matched[:p.Limit]
		last := matched[len(matched)-1]
		c := encodeSearchCursor(p.Sort, last.Key, last.ID)
		next = &c
	case !exhausted && after != nil:
		// Scan limit reached: continue after the last lawyer checked.
		c := encodeSearchCursor(p.Sort, after.Key, after.ID)
		next = &c
	}
	if matched == nil {
		matched = []candidate{}
	}
	return matched, next, nil
}

func (m *Module) runSearch(ctx context.Context, p *searchParams, after *cursorPos, limit int) ([]candidate, error) {
	sql, args := buildSearch(p, after, limit)
	rows, err := m.store.db(ctx).Query(ctx, sql, args...)
	if err != nil {
		return nil, err
	}
	return pgx.CollectRows(rows, func(row pgx.CollectableRow) (candidate, error) {
		var c candidate
		err := row.Scan(&c.ID, &c.Key, &c.MinFee, &c.MinDuration, &c.DistanceM)
		return c, err
	})
}

// withFreeSlot reports which candidates have at least one bookable slot of
// their shortest matching service in the requested window.
func (m *Module) withFreeSlot(ctx context.Context, p *searchParams, cands []candidate) (map[uuid.UUID]bool, error) {
	out := map[uuid.UUID]bool{}
	if len(cands) == 0 || m.availability == nil {
		return out, nil
	}
	ids := make([]uuid.UUID, len(cands))
	for i, c := range cands {
		ids[i] = c.ID
	}
	profiles, err := m.store.profilesByIDs(ctx, ids)
	if err != nil {
		return nil, err
	}
	settings := make(map[uuid.UUID]availability.BookingSettings, len(profiles))
	for id, pr := range profiles {
		settings[id] = bookingSettings(pr)
	}
	now := m.now()
	from, to := now, now.Add(time.Duration(p.WithinDays)*24*time.Hour)
	if p.AvailableOn != nil {
		from, to = p.AvailableOn.Add(-24*time.Hour), p.AvailableOn.Add(48*time.Hour)
	}
	cals, err := m.availability.Calendars(ctx, settings, from, to)
	if err != nil {
		return nil, err
	}
	for _, c := range cands {
		cal, ok := cals[c.ID]
		if !ok {
			continue
		}
		lo, hi := from, to
		if p.AvailableOn != nil {
			d := *p.AvailableOn
			lo = time.Date(d.Year(), d.Month(), d.Day(), 0, 0, 0, 0, cal.Location)
			hi = lo.AddDate(0, 0, 1)
		}
		out[c.ID] = cal.HasSlot(lo, hi, time.Duration(c.MinDuration)*time.Minute)
	}
	return out, nil
}

func bookingSettings(p *profileRecord) availability.BookingSettings {
	return availability.BookingSettings{Timezone: p.Timezone, MinNoticeMinutes: p.MinNoticeMinutes,
		BookingHorizonDays: p.BookingHorizonDays, BufferMinutes: p.BufferMinutes, SlotIntervalMinutes: p.SlotInterval,
		ObservePublicHolidays: p.ObserveHolidays, PracticeStates: p.PracticeStates}
}

// directoryItems turns ranked candidates into public entries with a fixed
// number of queries (profiles, practice areas, languages, category names).
func (m *Module) directoryItems(ctx context.Context, cands []candidate) ([]PublicLawyer, error) {
	items := make([]PublicLawyer, 0, len(cands))
	if len(cands) == 0 {
		return items, nil
	}
	ids := make([]uuid.UUID, len(cands))
	fees := make([]int64, len(cands))
	for i, c := range cands {
		ids[i], fees[i] = c.ID, c.MinFee
	}
	profiles, err := m.store.profilesByIDs(ctx, ids)
	if err != nil {
		return nil, err
	}
	areas, err := m.store.practiceAreasOf(ctx, ids)
	if err != nil {
		return nil, err
	}
	langs, err := m.store.languagesOf(ctx, ids)
	if err != nil {
		return nil, err
	}
	refs, err := m.categoryRefs(ctx, areas)
	if err != nil {
		return nil, err
	}
	var prices []pricing.ClientPrice
	if m.services != nil {
		if prices, err = m.services.ClientPrices(ctx, fees); err != nil {
			return nil, err
		}
	}
	for i, c := range cands {
		pr, ok := profiles[c.ID]
		if !ok {
			continue
		}
		item := publicEntry(pr, areaViews(areas[c.ID], refs), langs[c.ID])
		if prices != nil {
			price := prices[i]
			item.PriceFrom = &price
		}
		if c.DistanceM != nil {
			km := float64(int(*c.DistanceM/100+0.5)) / 10 // 0.1 km precision
			item.DistanceKm = &km
		}
		items = append(items, item)
	}
	return items, nil
}

func (m *Module) categoryRefs(ctx context.Context, areas map[uuid.UUID][]practiceArea) (map[uuid.UUID]categories.Ref, error) {
	var ids []uuid.UUID
	for _, list := range areas {
		for _, a := range list {
			ids = append(ids, a.CategoryID)
		}
	}
	if m.categories == nil || len(ids) == 0 {
		return map[uuid.UUID]categories.Ref{}, nil
	}
	return m.categories.Refs(ctx, ids)
}

func areaViews(list []practiceArea, refs map[uuid.UUID]categories.Ref) []PracticeArea {
	out := make([]PracticeArea, 0, len(list))
	for _, a := range list {
		ref, ok := refs[a.CategoryID]
		if !ok {
			ref = categories.Ref{ID: a.CategoryID}
		}
		out = append(out, PracticeArea{Category: ref, IsPrimary: a.IsPrimary, YearsExperience: a.YearsExperience})
	}
	return out
}

func publicEntry(p *profileRecord, areas []PracticeArea, langs []Language) PublicLawyer {
	if langs == nil {
		langs = []Language{}
	}
	out := PublicLawyer{ID: p.ID, Slug: p.Slug, DisplayName: p.DisplayName, Headline: p.Headline, City: p.City,
		State: p.State, ExperienceYears: p.ExperienceYears, ConsultationModes: nonNil(p.Modes), PracticeAreas: areas,
		Languages: langs, Verified: true}
	if p.RatingAvg != nil && p.RatingCount >= minReviewsForRating {
		out.Rating = &Rating{Average: *p.RatingAvg, Count: p.RatingCount}
	}
	return out
}

// ---------------------------------------------------------------------------
// GET /lawyers/{idOrSlug} and its sub-resources
// ---------------------------------------------------------------------------

// discoverable loads a publicly visible profile by ID or slug. Unknown and
// hidden lawyers are indistinguishable (404).
func (m *Module) discoverable(r *http.Request) (*profileRecord, error) {
	key := chi.URLParam(r, "idOrSlug")
	cond := "lp.slug = $1"
	var arg any = key
	if id, err := uuid.Parse(key); err == nil {
		cond, arg = "lp.id = $1", id
	} else if !validator.IsSlug(key) {
		return nil, response.NotFound()
	}
	prof, err := scanProfile(m.store.db(r.Context()).QueryRow(r.Context(),
		`SELECT `+profileCols+` FROM lawyer_profiles lp WHERE `+cond+` AND `+publicPredicate, arg))
	if err != nil {
		return nil, err
	}
	if prof == nil {
		return nil, response.NotFound()
	}
	return prof, nil
}

func (m *Module) publicProfile(w http.ResponseWriter, r *http.Request) error {
	prof, err := m.discoverable(r)
	if err != nil {
		return err
	}
	svcs := []services.PublicService{}
	if m.services != nil {
		if svcs, err = m.services.PublicServices(r.Context(), prof.ID); err != nil {
			return err
		}
	}
	cand := candidate{ID: prof.ID}
	for i, s := range svcs {
		if i == 0 || s.Price.Amount < cand.MinFee {
			cand.MinFee = s.Price.Amount
		}
	}
	items, err := m.directoryItems(r.Context(), []candidate{cand})
	if err != nil {
		return err
	}
	if len(items) == 0 {
		return response.NotFound()
	}
	out := PublicProfile{PublicLawyer: items[0], Bio: prof.Bio, BarCouncilState: prof.BarCouncil, Courts: nonNil(prof.Courts),
		VerifiedSince: prof.VerifiedAt, Services: svcs,
		Reviews: reviews.Summary{Distribution: map[string]int{"1": 0, "2": 0, "3": 0, "4": 0, "5": 0}}}
	if m.reviews != nil {
		if out.Reviews, err = m.reviews.PublicSummary(r.Context(), prof.ID); err != nil {
			return err
		}
	}
	w.Header().Set("Cache-Control", "public, max-age=60")
	response.OK(w, out, "")
	return nil
}

func (m *Module) publicServices(w http.ResponseWriter, r *http.Request) error {
	prof, err := m.discoverable(r)
	if err != nil {
		return err
	}
	svcs := []services.PublicService{}
	if m.services != nil {
		if svcs, err = m.services.PublicServices(r.Context(), prof.ID); err != nil {
			return err
		}
	}
	w.Header().Set("Cache-Control", "public, max-age=60")
	response.OK(w, map[string]any{"items": svcs}, "")
	return nil
}

func (m *Module) publicReviews(w http.ResponseWriter, r *http.Request) error {
	prof, err := m.discoverable(r)
	if err != nil {
		return err
	}
	page, err := validator.ParsePage(r)
	if err != nil {
		return err
	}
	var afterTime *time.Time
	afterID := uuid.Nil
	if page.Cursor != "" {
		t, id, err := decodeTimeCursor(page.Cursor)
		if err != nil {
			return err
		}
		afterTime, afterID = &t, id
	}
	out := map[string]any{"items": []reviews.PublicReview{}, "next_cursor": nil,
		"summary": reviews.Summary{Distribution: map[string]int{"1": 0, "2": 0, "3": 0, "4": 0, "5": 0}}}
	if m.reviews != nil {
		items, err := m.reviews.PublicReviews(r.Context(), prof.ID, afterTime, afterID, page.Limit)
		if err != nil {
			return err
		}
		if len(items) > page.Limit {
			items = items[:page.Limit]
			last := items[len(items)-1]
			out["next_cursor"] = encodeTimeCursor(last.CreatedAt, last.ID)
		}
		out["items"] = items
		if out["summary"], err = m.reviews.PublicSummary(r.Context(), prof.ID); err != nil {
			return err
		}
	}
	response.OK(w, out, "")
	return nil
}

// AvailabilityDay groups a day's slots in the lawyer's time zone.
type AvailabilityDay struct {
	Date  string                `json:"date"`
	Slots []availability.Period `json:"slots"`
}

const (
	defaultAvailabilityDays = 7
	maxAvailabilityRange    = 14
)

func (m *Module) publicAvailability(w http.ResponseWriter, r *http.Request) error {
	prof, err := m.discoverable(r)
	if err != nil {
		return err
	}
	if m.availability == nil || m.services == nil {
		return response.Unavailable("Availability is not available right now.")
	}
	svcs, err := m.services.PublicServices(r.Context(), prof.ID)
	if err != nil {
		return err
	}
	duration, err := slotDuration(r, svcs)
	if err != nil {
		return err
	}
	loc, err := time.LoadLocation(prof.Timezone)
	if err != nil {
		loc = time.UTC
	}
	q := r.URL.Query()
	days := defaultAvailabilityDays
	if raw := q.Get("days"); raw != "" {
		n, err := strconv.Atoi(raw)
		if err != nil || n < 1 || n > maxAvailabilityRange {
			return badParam("days", "range", "must be 1 to 14")
		}
		days = n
	}
	today := m.now().In(loc)
	start := time.Date(today.Year(), today.Month(), today.Day(), 0, 0, 0, 0, loc)
	if raw := q.Get("from"); raw != "" {
		d, err := time.ParseInLocation("2006-01-02", raw, loc)
		if err != nil {
			return badParam("from", "date", "must be a date (YYYY-MM-DD)")
		}
		if d.Before(start) || d.After(start.AddDate(1, 0, 0)) {
			return badParam("from", "range", "must be between today and one year ahead")
		}
		start = d
	}
	end := start.AddDate(0, 0, days)
	cals, err := m.availability.Calendars(r.Context(), map[uuid.UUID]availability.BookingSettings{prof.ID: bookingSettings(prof)}, start, end)
	if err != nil {
		return err
	}
	cal := cals[prof.ID]
	slots := cal.Slots(start, end, time.Duration(duration)*time.Minute)
	out := make([]AvailabilityDay, 0, days)
	byDate := map[string]int{}
	for d := start; d.Before(end); d = d.AddDate(0, 0, 1) {
		key := d.Format("2006-01-02")
		byDate[key] = len(out)
		out = append(out, AvailabilityDay{Date: key, Slots: []availability.Period{}})
	}
	for _, s := range slots {
		if i, ok := byDate[s.Start.In(loc).Format("2006-01-02")]; ok {
			out[i].Slots = append(out[i].Slots, availability.Period{Start: s.Start.UTC(), End: s.End.UTC()})
		}
	}
	response.OK(w, map[string]any{"timezone": loc.String(), "duration_minutes": duration, "days": out}, "")
	return nil
}

// slotDuration picks the slot length: the chosen service's duration, an
// explicit duration offered by the lawyer, or the shortest active service.
func slotDuration(r *http.Request, svcs []services.PublicService) (int, error) {
	q := r.URL.Query()
	if raw := q.Get("service_id"); raw != "" {
		id, err := uuid.Parse(raw)
		if err != nil {
			return 0, badParam("service_id", "uuid", "must be a valid ID")
		}
		for _, s := range svcs {
			if s.ID == id {
				return int(s.DurationMinutes), nil
			}
		}
		return 0, badParam("service_id", "not_found", "is not an active service of this lawyer")
	}
	if raw := q.Get("duration_minutes"); raw != "" {
		d, err := strconv.Atoi(raw)
		if err != nil {
			return 0, badParam("duration_minutes", "oneof", "must be a duration this lawyer offers")
		}
		for _, s := range svcs {
			if int(s.DurationMinutes) == d {
				return d, nil
			}
		}
		return 0, badParam("duration_minutes", "oneof", "must be a duration this lawyer offers")
	}
	shortest := 0
	for _, s := range svcs {
		if shortest == 0 || int(s.DurationMinutes) < shortest {
			shortest = int(s.DurationMinutes)
		}
	}
	if shortest == 0 {
		return 0, response.NotFound()
	}
	return shortest, nil
}
