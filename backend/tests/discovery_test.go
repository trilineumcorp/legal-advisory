//go:build integration

package tests

import (
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"net/url"
	"slices"
	"sort"
	"strings"
	"testing"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5/pgxpool"
)

// ---------------------------------------------------------------------------
// Fixture: lawyers with controlled attributes, walked through the real
// verification transitions (the database trigger enforces them).
// ---------------------------------------------------------------------------

type serviceSpec struct {
	Template string
	Mode     string
	Duration int
	Price    int64
	Inactive bool
}

type lawyerSpec struct {
	Name, Headline, Bio string
	City, State         string // State: an IN-XX practice state
	Lat, Lng            float64
	Experience          int
	Categories          []string // slugs; the first is primary
	Languages           []string
	Services            []serviceSpec
	Rules               [][3]int // weekday, start minute, end minute; nil = every day 09:00-18:00
	NoRules             bool
	Status              string // default APPROVED
	VerifiedAgo         time.Duration
	Featured            bool
	Rating              float64
	RatingCount         int
	UserStatus          string
	NotAccepting        bool
	MinNotice           int
}

type fixtureLawyer struct {
	ID, UserID uuid.UUID
	Slug       string
	Services   []uuid.UUID
}

func defaultServices() []serviceSpec {
	return []serviceSpec{{Template: "family-law-consultation", Mode: "VIDEO", Duration: 30, Price: 100000}}
}

func makeLawyer(t *testing.T, db *pgxpool.Pool, s lawyerSpec) fixtureLawyer {
	t.Helper()
	if s.Services == nil {
		s.Services = defaultServices()
	}
	if s.Categories == nil {
		s.Categories = []string{"family-law"}
	}
	if s.Languages == nil {
		s.Languages = []string{"en"}
	}
	if s.Status == "" {
		s.Status = "APPROVED"
	}
	if s.Lat == 0 {
		s.Lat, s.Lng = 26.91, 75.79
	}
	f := fixtureLawyer{UserID: newUser(t, db, "LAWYER"), ID: uuid.New(), Slug: "adv-" + strings.ToLower(randomCode(10))}
	modes := []string{}
	for _, sv := range s.Services {
		if !slices.Contains(modes, sv.Mode) {
			modes = append(modes, sv.Mode)
		}
	}
	mustExec(t, db, `
		INSERT INTO lawyer_profiles (id, user_id, display_name, slug, headline, bio, city, state, experience_years,
		       practice_states, office_address, office_location, timezone, consultation_modes,
		       bar_council_state, enrolment_number, enrolment_date, min_notice_minutes, booking_horizon_days,
		       is_accepting_bookings, is_featured)
		VALUES ($1, $2, $3, $4, $5, $6, $7, 'Rajasthan', $8, $9, '{"line1":"1 Private Lane","postal_code":"302001"}',
		        ST_SetSRID(ST_MakePoint($10, $11), 4326)::geography, 'Asia/Kolkata', $12,
		        'RAJASTHAN', $13, DATE '2012-06-01', $14, 30, $15, $16)`,
		f.ID, f.UserID, s.Name, f.Slug, nilIfEmpty(s.Headline), nilIfEmpty(s.Bio), s.City, s.Experience,
		stateList(s.State), s.Lng, s.Lat, modes, "RAJ/"+randomCode(8), s.MinNotice, !s.NotAccepting, s.Featured)
	for i, c := range s.Categories {
		mustExec(t, db, `INSERT INTO lawyer_practice_areas (lawyer_id, category_id, is_primary)
			SELECT $1, id, $3 FROM legal_categories WHERE slug = $2`, f.ID, c, i == 0)
	}
	for _, l := range s.Languages {
		mustExec(t, db, `INSERT INTO lawyer_languages (lawyer_id, language_code) VALUES ($1, $2)`, f.ID, l)
	}
	for _, sv := range s.Services {
		id := uuid.New()
		mustExec(t, db, `
			INSERT INTO lawyer_services (id, lawyer_id, legal_service_id, title, mode, duration_minutes, price_amount, is_active)
			SELECT $1, $2, id, name, $4, $5, $6, $7 FROM legal_services WHERE slug = $3`,
			id, f.ID, sv.Template, sv.Mode, sv.Duration, sv.Price, !sv.Inactive)
		f.Services = append(f.Services, id)
	}
	rules := s.Rules
	if rules == nil && !s.NoRules {
		for d := 1; d <= 7; d++ {
			rules = append(rules, [3]int{d, 9 * 60, 18 * 60})
		}
	}
	for _, r := range rules {
		mustExec(t, db, `INSERT INTO lawyer_availability (lawyer_id, weekday, start_minute, end_minute, timezone)
			VALUES ($1, $2, $3, $4, 'Asia/Kolkata')`, f.ID, r[0], r[1], r[2])
	}
	walkStatus(t, db, f.ID, s.Status, s.VerifiedAgo)
	if s.RatingCount > 0 {
		mustExec(t, db, `UPDATE lawyer_profiles SET rating_avg = $2, rating_count = $3 WHERE id = $1`, f.ID, s.Rating, s.RatingCount)
	}
	if s.UserStatus != "" {
		mustExec(t, db, `UPDATE users SET status = $2,
			deletion_requested_at = CASE WHEN $2 = 'PENDING_DELETION' THEN now() END WHERE id = $1`, f.UserID, s.UserStatus)
	}
	return f
}

// walkStatus moves a DRAFT profile to the target status through legal transitions.
func walkStatus(t *testing.T, db *pgxpool.Pool, id uuid.UUID, status string, verifiedAgo time.Duration) {
	t.Helper()
	set := func(s string) {
		// A suspended lawyer records the status it returns to (here: APPROVED).
		mustExec(t, db, `UPDATE lawyer_profiles SET verification_status = $2,
			suspended_from = CASE WHEN $2 = 'SUSPENDED' THEN 'APPROVED' END WHERE id = $1`, id, s)
	}
	if status == "DRAFT" {
		return
	}
	set("SUBMITTED")
	if status == "SUBMITTED" {
		return
	}
	set("UNDER_REVIEW")
	switch status {
	case "UNDER_REVIEW":
	case "MORE_INFORMATION_REQUIRED", "REJECTED":
		set(status)
	default: // APPROVED, SUSPENDED
		mustExec(t, db, `UPDATE lawyer_profiles SET verification_status = 'APPROVED', verified_at = now() - $2::interval WHERE id = $1`,
			id, fmt.Sprintf("%d seconds", int(verifiedAgo.Seconds())))
		if status == "SUSPENDED" {
			set("SUSPENDED")
		}
	}
}

func nilIfEmpty(s string) any {
	if s == "" {
		return nil
	}
	return s
}

func stateList(code string) []string {
	if code == "" {
		return []string{"IN-RJ"}
	}
	return []string{code}
}

type directoryPage struct {
	Items []struct {
		ID         uuid.UUID `json:"id"`
		Name       string    `json:"display_name"`
		DistanceKm *float64  `json:"distance_km"`
		PriceFrom  *struct {
			ConsultationFee int64 `json:"consultation_fee"`
			Total           int64 `json:"total"`
		} `json:"price_from"`
	} `json:"items"`
	NextCursor *string `json:"next_cursor"`
	Sort       string  `json:"sort"`
}

func (e *authEnv) directory(query string) directoryPage {
	e.t.Helper()
	r := e.call(http.MethodGet, "/api/v1/lawyers?"+query, "", nil)
	expectStatus(e.t, r, http.StatusOK, "")
	var p directoryPage
	r.decode(e.t, &p)
	return p
}

// found returns the IDs on one page, sorted for set comparison.
func (p directoryPage) found() []string {
	out := make([]string, len(p.Items))
	for i, it := range p.Items {
		out[i] = it.ID.String()
	}
	sort.Strings(out)
	return out
}

func ids(ls ...fixtureLawyer) []string {
	out := make([]string, len(ls))
	for i, l := range ls {
		out[i] = l.ID.String()
	}
	sort.Strings(out)
	return out
}

func uniqueCity() string { return "Testnagar " + randomCode(8) }

// tomorrowIST is tomorrow's date in India.
func tomorrowIST() time.Time {
	loc, _ := time.LoadLocation("Asia/Kolkata")
	n := time.Now().In(loc).AddDate(0, 0, 1)
	return time.Date(n.Year(), n.Month(), n.Day(), 0, 0, 0, 0, loc)
}

// ---------------------------------------------------------------------------
// Visibility: only APPROVED, active, bookable lawyers with a live service
// ---------------------------------------------------------------------------

func TestDiscoveryShowsOnlyApprovedActiveLawyers(t *testing.T) {
	e := newAuthEnv(t, nil)
	db := requireDB(t)
	city := uniqueCity()
	visible := makeLawyer(t, db, lawyerSpec{Name: "Visible Advocate", City: city})
	hidden := map[string]fixtureLawyer{}
	for _, st := range []string{"DRAFT", "SUBMITTED", "UNDER_REVIEW", "MORE_INFORMATION_REQUIRED", "REJECTED", "SUSPENDED"} {
		hidden[st] = makeLawyer(t, db, lawyerSpec{Name: "Hidden " + st, City: city, Status: st})
	}
	hidden["user suspended"] = makeLawyer(t, db, lawyerSpec{Name: "Hidden Account", City: city, UserStatus: "SUSPENDED"})
	hidden["user pending deletion"] = makeLawyer(t, db, lawyerSpec{Name: "Hidden Leaving", City: city, UserStatus: "PENDING_DELETION"})
	hidden["not accepting"] = makeLawyer(t, db, lawyerSpec{Name: "Hidden Busy", City: city, NotAccepting: true})
	hidden["no active service"] = makeLawyer(t, db, lawyerSpec{Name: "Hidden Inactive", City: city,
		Services: []serviceSpec{{Template: "family-law-consultation", Mode: "VIDEO", Duration: 30, Price: 100000, Inactive: true}}})

	if got := e.directory("city=" + url.QueryEscape(city)).found(); !slices.Equal(got, ids(visible)) {
		t.Fatalf("directory = %v, want only %v", got, ids(visible))
	}
	for _, sub := range []string{"", "/services", "/reviews", "/availability"} {
		expectStatus(t, e.call(http.MethodGet, "/api/v1/lawyers/"+visible.ID.String()+sub, "", nil), http.StatusOK, "")
		expectStatus(t, e.call(http.MethodGet, "/api/v1/lawyers/"+visible.Slug+sub, "", nil), http.StatusOK, "")
		for why, l := range hidden {
			for _, key := range []string{l.ID.String(), l.Slug} {
				if r := e.call(http.MethodGet, "/api/v1/lawyers/"+key+sub, "", nil); r.Status != http.StatusNotFound {
					t.Fatalf("%s lawyer at /lawyers/%s%s = %d, want 404", why, key, sub, r.Status)
				}
			}
		}
	}
	expectStatus(t, e.call(http.MethodGet, "/api/v1/lawyers/"+uuid.NewString(), "", nil), http.StatusNotFound, "NOT_FOUND")
	expectStatus(t, e.call(http.MethodGet, "/api/v1/lawyers/Not%20A%20Slug", "", nil), http.StatusNotFound, "NOT_FOUND")
}

// ---------------------------------------------------------------------------
// Every filter
// ---------------------------------------------------------------------------

func TestDiscoveryFilters(t *testing.T) {
	e := newAuthEnv(t, nil)
	db := requireDB(t)
	city := uniqueCity()
	tomorrow := tomorrowIST()
	tomorrowDay := int(tomorrow.Weekday())
	if tomorrowDay == 0 {
		tomorrowDay = 7
	}
	otherDay := tomorrowDay%7 + 1 // the day after tomorrow

	family := makeLawyer(t, db, lawyerSpec{Name: "Ananya Kapoor", Headline: "Family and custody advocate", City: city, State: "IN-RJ",
		Lat: 26.91, Lng: 75.79, Experience: 4, Categories: []string{"divorce", "child-custody"}, Languages: []string{"en", "hi"},
		Services: []serviceSpec{
			{Template: "divorce-consultation", Mode: "VIDEO", Duration: 30, Price: 80000},
			{Template: "divorce-consultation", Mode: "IN_PERSON", Duration: 60, Price: 300000},
		}, Rating: 4.8, RatingCount: 12})
	criminal := makeLawyer(t, db, lawyerSpec{Name: "Rohit Verma", Headline: "Bail and criminal defence", City: city, State: "IN-DL",
		Lat: 26.95, Lng: 75.82, Experience: 15, Categories: []string{"criminal-law"}, Languages: []string{"hi"},
		Services: []serviceSpec{{Template: "bail-consultation", Mode: "AUDIO", Duration: 15, Price: 40000}},
		Rating:   3.9, RatingCount: 5, Rules: [][3]int{{otherDay, 600, 720}}})
	corporate := makeLawyer(t, db, lawyerSpec{Name: "Meera Iyer", Headline: "Commercial arbitration counsel",
		Bio: "Advises startups on shareholder agreements and arbitration clauses.", City: city, State: "IN-KA",
		Lat: 27.60, Lng: 76.60, Experience: 25, Categories: []string{"corporate-business"}, Languages: []string{"en", "ta"},
		Services: []serviceSpec{{Template: "contract-review", Mode: "CHAT", Duration: 60, Price: 1500000}}, NoRules: true})
	immigration := makeLawyer(t, db, lawyerSpec{Name: "Farah Khan", Headline: "Visa and OCI matters", City: city,
		Lat: 26.92, Lng: 75.80, Experience: 8, Categories: []string{"immigration"}, Languages: []string{"en", "ur"},
		Services: []serviceSpec{{Template: "immigration-consultation", Mode: "VIDEO", Duration: 30, Price: 250000}}})
	all := []fixtureLawyer{family, criminal, corporate, immigration}
	// Fully blocked tomorrow: excluded by available_on, still listed otherwise.
	blocked := tomorrow.Add(-24 * time.Hour)
	mustExec(t, db, `INSERT INTO lawyer_time_slots (lawyer_id, kind, period) VALUES ($1, 'BLOCKED', tstzrange($2, $3, '[)'))`,
		immigration.ID, blocked, tomorrow.Add(48*time.Hour))

	c := "city=" + url.QueryEscape(city)
	var familyCat, bailSvc string
	_ = db.QueryRow(context.Background(), `SELECT id::text FROM legal_categories WHERE slug = 'family-law'`).Scan(&familyCat)
	_ = db.QueryRow(context.Background(), `SELECT id::text FROM legal_services WHERE slug = 'bail-consultation'`).Scan(&bailSvc)

	cases := []struct {
		name, query string
		want        []fixtureLawyer
	}{
		{"no filter", "", all},
		{"category slug includes subcategories", "category=family-law", []fixtureLawyer{family}},
		{"category id", "category_id=" + familyCat, []fixtureLawyer{family}},
		{"subcategory", "category=child-custody", []fixtureLawyer{family}},
		{"other category", "category=corporate-business", []fixtureLawyer{corporate}},
		{"unknown category", "category=no-such-category", nil},
		{"service slug", "service=divorce-consultation", []fixtureLawyer{family}},
		{"service id", "service_id=" + bailSvc, []fixtureLawyer{criminal}},
		{"unknown service", "service=no-such-service", nil},
		{"city is case-insensitive", "", all},
		{"state of practice", "state=IN-KA", []fixtureLawyer{corporate}},
		{"near", "lat=26.91&lng=75.79&radius_km=10", []fixtureLawyer{family, criminal, immigration}},
		{"near tight radius", "lat=26.91&lng=75.79&radius_km=0.5", []fixtureLawyer{family}},
		{"language", "language=hi", []fixtureLawyer{family, criminal}},
		{"language ta", "language=ta", []fixtureLawyer{corporate}},
		{"min experience", "min_experience=10", []fixtureLawyer{criminal, corporate}},
		{"max experience", "max_experience=8", []fixtureLawyer{family, immigration}},
		{"experience range", "min_experience=5&max_experience=20", []fixtureLawyer{criminal, immigration}},
		{"consultation type", "mode=VIDEO", []fixtureLawyer{family, immigration}},
		{"in person", "mode=IN_PERSON", []fixtureLawyer{family}},
		{"min fee", "min_fee=1000000", []fixtureLawyer{corporate}},
		{"max fee", "max_fee=90000", []fixtureLawyer{family, criminal}},
		{"fee range", "min_fee=50000&max_fee=260000", []fixtureLawyer{family, immigration}},
		// The fee and type must match the same service: family's in-person service costs ₹3,000.
		{"fee and type on one service", "mode=IN_PERSON&max_fee=100000", nil},
		{"min rating", "min_rating=4.5", []fixtureLawyer{family}},
		{"available on", "available_on=" + tomorrow.Format("2006-01-02"), []fixtureLawyer{family}},
		{"available within days", "available_within_days=7", []fixtureLawyer{family, criminal, immigration}},
		{"text: name prefix", "q=kapo", []fixtureLawyer{family}},
		{"text: two words", "q=meera+iyer", []fixtureLawyer{corporate}},
		{"text: headline", "q=arbitration", []fixtureLawyer{corporate}},
		{"text: bio", "q=shareholder", []fixtureLawyer{corporate}},
		{"text: category name", "q=custody", []fixtureLawyer{family}},
		{"text: no match", "q=zzqx", nil},
		{"combined", "language=hi&mode=AUDIO&min_experience=10", []fixtureLawyer{criminal}},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			q := c
			if tc.name == "city is case-insensitive" {
				q = "city=" + url.QueryEscape(strings.ToUpper(city))
			}
			if tc.query != "" {
				q += "&" + tc.query
			}
			if got, want := e.directory(q).found(), ids(tc.want...); !slices.Equal(got, want) {
				t.Fatalf("GET /lawyers?%s = %v, want %v", q, got, want)
			}
		})
	}

	// Each entry carries the server-calculated price of the cheapest matching service.
	p := e.directory(c + "&mode=IN_PERSON")
	if len(p.Items) != 1 || p.Items[0].PriceFrom == nil || p.Items[0].PriceFrom.ConsultationFee != 300000 || p.Items[0].PriceFrom.Total != 300000 {
		t.Fatalf("price_from = %+v", p.Items)
	}
	p = e.directory(c + "&lat=26.91&lng=75.79&radius_km=10&sort=distance")
	if p.Items[0].ID != family.ID || p.Items[0].DistanceKm == nil || *p.Items[0].DistanceKm != 0 {
		t.Fatalf("distance = %+v", p.Items)
	}

	for _, bad := range []string{
		"q=a", "q=" + strings.Repeat("x", 101), "category=Bad%20Slug", "category=x&category_id=" + familyCat, "category_id=nope",
		"service_id=nope", "service=a&service_id=" + bailSvc, "state=Rajasthan", "lat=26.9", "lat=95&lng=10", "radius_km=5",
		"lat=26&lng=75&radius_km=1000", "language=Hindi", "min_experience=-1", "max_experience=99",
		"min_experience=10&max_experience=5", "mode=FAX", "min_fee=-5", "min_fee=500&max_fee=100", "max_fee=999999999999",
		"min_rating=6", "available_on=tomorrow", "available_on=2001-01-01", "available_within_days=0", "available_within_days=15",
		"available_on=" + tomorrow.Format("2006-01-02") + "&available_within_days=3", "sort=cheapest", "sort=relevance",
		"sort=distance", "limit=0", "limit=101",
	} {
		if r := e.call(http.MethodGet, "/api/v1/lawyers?"+c+"&"+bad, "", nil); r.Status != http.StatusUnprocessableEntity {
			t.Errorf("GET /lawyers?%s = %d, want 422: %s", bad, r.Status, r.Raw)
		}
	}
}

// ---------------------------------------------------------------------------
// Pagination and sorting
// ---------------------------------------------------------------------------

func TestDiscoveryPaginationAndSorting(t *testing.T) {
	e := newAuthEnv(t, nil)
	db := requireDB(t)
	city := uniqueCity()
	type attrs struct {
		exp      int
		fee      int64
		rating   float64
		count    int
		featured bool
		ago      time.Duration
		lat      float64
	}
	specs := []attrs{
		{exp: 3, fee: 50000, rating: 4.2, count: 10, ago: 10 * time.Hour, lat: 26.90},
		{exp: 12, fee: 90000, rating: 4.9, count: 40, ago: 2 * time.Hour, lat: 26.95},
		{exp: 7, fee: 120000, ago: 30 * time.Hour, lat: 27.00},
		{exp: 20, fee: 60000, rating: 3.5, count: 4, featured: true, ago: 5 * time.Hour, lat: 26.91},
		{exp: 12, fee: 75000, rating: 4.9, count: 40, ago: 1 * time.Hour, lat: 27.20},
		{exp: 1, fee: 30000, rating: 2.0, count: 3, ago: 50 * time.Hour, lat: 26.93},
		{exp: 30, fee: 200000, rating: 5.0, count: 1, ago: 20 * time.Hour, lat: 27.50},
	}
	type row struct {
		f fixtureLawyer
		a attrs
	}
	var rows []row
	for i, a := range specs {
		f := makeLawyer(t, db, lawyerSpec{Name: fmt.Sprintf("Sorted Advocate %d", i), City: city, Experience: a.exp,
			Lat: a.lat, Lng: 75.79, Featured: a.featured, Rating: a.rating, RatingCount: a.count, VerifiedAgo: a.ago,
			Services: []serviceSpec{{Template: "family-law-consultation", Mode: "VIDEO", Duration: 30, Price: a.fee}}})
		rows = append(rows, row{f, a})
	}
	byKey := func(key func(row) float64, desc bool) []string {
		s := slices.Clone(rows)
		sort.SliceStable(s, func(i, j int) bool {
			ki, kj := key(s[i]), key(s[j])
			if ki != kj {
				return (ki > kj) == desc
			}
			return s[i].f.ID.String() < s[j].f.ID.String()
		})
		out := make([]string, len(s))
		for i, r := range s {
			out[i] = r.f.ID.String()
		}
		return out
	}
	expect := map[string][]string{
		"experience": byKey(func(r row) float64 { return float64(r.a.exp) }, true),
		"fee_low":    byKey(func(r row) float64 { return float64(r.a.fee) }, false),
		"fee_high":   byKey(func(r row) float64 { return float64(r.a.fee) }, true),
		"rating":     byKey(func(r row) float64 { return r.a.rating*100000 + float64(r.a.count) }, true),
		"newest":     byKey(func(r row) float64 { return -r.a.ago.Seconds() }, true),
		"distance":   byKey(func(r row) float64 { return r.a.lat }, false), // all on one meridian, north of the origin
		"recommended": byKey(func(r row) float64 {
			f := 0.0
			if r.a.featured {
				f = 100
			}
			return f + r.a.rating*10 + float64(min(r.a.count, 1000))/1000
		}, true),
	}
	base := "city=" + url.QueryEscape(city) + "&lat=26.80&lng=75.79&radius_km=200"
	for sortName, want := range expect {
		t.Run(sortName, func(t *testing.T) {
			var got []string
			cursor := ""
			for page := 0; ; page++ {
				q := base + "&limit=2&sort=" + sortName
				if cursor != "" {
					q += "&cursor=" + cursor
				}
				p := e.directory(q)
				if p.Sort != sortName || len(p.Items) > 2 {
					t.Fatalf("page %d: sort %q, %d items", page, p.Sort, len(p.Items))
				}
				for _, it := range p.Items {
					got = append(got, it.ID.String())
				}
				if p.NextCursor == nil {
					break
				}
				if len(p.Items) != 2 || page > 10 {
					t.Fatalf("page %d has a cursor but %d items", page, len(p.Items))
				}
				cursor = *p.NextCursor
			}
			if !slices.Equal(got, want) {
				t.Fatalf("order = %v\nwant    %v", got, want)
			}
		})
	}

	// Default sort without q is "recommended"; a single page holds everything.
	p := e.directory("city=" + url.QueryEscape(city) + "&limit=100")
	if p.Sort != "recommended" || len(p.Items) != len(rows) || p.NextCursor != nil {
		t.Fatalf("default page: sort %q, %d items, cursor %v", p.Sort, len(p.Items), p.NextCursor)
	}
	// Exactly limit items left: no further cursor after the last full page.
	p = e.directory("city=" + url.QueryEscape(city) + "&limit=7&sort=experience")
	if len(p.Items) != 7 || p.NextCursor != nil {
		t.Fatalf("exact page: %d items, cursor %v", len(p.Items), p.NextCursor)
	}

	// Relevance with q pages the same way; cursors are bound to their sort.
	p = e.directory("city=" + url.QueryEscape(city) + "&q=sorted+advocate&limit=3")
	if p.Sort != "relevance" || len(p.Items) != 3 || p.NextCursor == nil {
		t.Fatalf("relevance page: %+v", p)
	}
	seen := map[uuid.UUID]bool{}
	for cursor := p.NextCursor; ; {
		for _, it := range p.Items {
			if seen[it.ID] {
				t.Fatalf("duplicate %s across pages", it.ID)
			}
			seen[it.ID] = true
		}
		if cursor == nil {
			break
		}
		p = e.directory("city=" + url.QueryEscape(city) + "&q=sorted+advocate&limit=3&cursor=" + *cursor)
		cursor = p.NextCursor
	}
	if len(seen) != len(rows) {
		t.Fatalf("relevance pages returned %d of %d lawyers", len(seen), len(rows))
	}
	first := e.directory("city=" + url.QueryEscape(city) + "&limit=2&sort=experience")
	for _, bad := range []string{*first.NextCursor + "x", "bm90LWEtY3Vyc29y", "%%%"} {
		r := e.call(http.MethodGet, "/api/v1/lawyers?city="+url.QueryEscape(city)+"&sort=experience&cursor="+url.QueryEscape(bad), "", nil)
		expectStatus(t, r, http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	}
	r := e.call(http.MethodGet, "/api/v1/lawyers?city="+url.QueryEscape(city)+"&sort=fee_low&cursor="+*first.NextCursor, "", nil)
	expectStatus(t, r, http.StatusUnprocessableEntity, "VALIDATION_FAILED")

	// Availability filtering pages correctly too (exact check per lawyer).
	var got []string
	cursor := ""
	for {
		q := "city=" + url.QueryEscape(city) + "&available_within_days=7&sort=experience&limit=3"
		if cursor != "" {
			q += "&cursor=" + cursor
		}
		p := e.directory(q)
		for _, it := range p.Items {
			got = append(got, it.ID.String())
		}
		if p.NextCursor == nil {
			break
		}
		cursor = *p.NextCursor
	}
	if !slices.Equal(got, expect["experience"]) {
		t.Fatalf("available pages = %v, want %v", got, expect["experience"])
	}
}

// ---------------------------------------------------------------------------
// Sub-resources: services, reviews, availability
// ---------------------------------------------------------------------------

func TestLawyerPublicServices(t *testing.T) {
	e := newAuthEnv(t, nil)
	db := requireDB(t)
	l := makeLawyer(t, db, lawyerSpec{Name: "Services Advocate", City: uniqueCity(), Services: []serviceSpec{
		{Template: "family-law-consultation", Mode: "VIDEO", Duration: 30, Price: 100000},
		{Template: "family-law-consultation", Mode: "CHAT", Duration: 15, Price: 49900},
		{Template: "family-law-consultation", Mode: "AUDIO", Duration: 45, Price: 70000, Inactive: true},
	}})
	r := e.call(http.MethodGet, "/api/v1/lawyers/"+l.ID.String()+"/services", "", nil)
	expectStatus(t, r, http.StatusOK, "")
	var out struct {
		Items []struct {
			ID      uuid.UUID `json:"id"`
			Mode    string    `json:"mode"`
			Pricing struct {
				ConsultationFee int64 `json:"consultation_fee"`
				Total           int64 `json:"total"`
			} `json:"pricing"`
		} `json:"items"`
	}
	r.decode(t, &out)
	if len(out.Items) != 2 || out.Items[0].Mode != "CHAT" || out.Items[0].Pricing.Total != 49900 || out.Items[1].Pricing.ConsultationFee != 100000 {
		t.Fatalf("services = %s", r.Raw)
	}
	for _, private := range []string{"commission", "lawyer_earnings", "is_active", "AUDIO"} {
		if strings.Contains(r.Raw, private) {
			t.Fatalf("public services expose %q: %s", private, r.Raw)
		}
	}
}

func TestLawyerPublicReviews(t *testing.T) {
	e := newAuthEnv(t, nil)
	db := requireDB(t)
	l := makeLawyer(t, db, lawyerSpec{Name: "Reviewed Advocate", City: uniqueCity()})
	client := newUser(t, db, "CLIENT")
	ratings := []int{5, 4, 5, 2, 3}
	var reviewIDs []uuid.UUID
	for i, rating := range ratings {
		b := newBooking(t, db, bookingInput{clientID: client, lawyerID: l.ID, serviceID: l.Services[0], start: slot(t)})
		completeBooking(t, db, b)
		id := uuid.New()
		mustExec(t, db, `INSERT INTO reviews (id, booking_id, client_id, lawyer_id, rating, professionalism_rating, communication_rating, timeliness_rating, comment, editable_until, created_at)
			VALUES ($1, $2, $3, $4, $5, $5, $5, $5, $6, now() + interval '7 days', now() - $7::interval)`,
			id, b, client, l.ID, rating, fmt.Sprintf("Review number %d", i), fmt.Sprintf("%d minutes", 10*(len(ratings)-i)))
		reviewIDs = append(reviewIDs, id)
	}
	// One review awaiting moderation is not public.
	mustExec(t, db, `UPDATE reviews SET status = 'HIDDEN_PENDING_REVIEW' WHERE id = $1`, reviewIDs[3])

	// The trigger keeps the profile's rating in line with visible reviews.
	var avg float64
	var count int
	_ = db.QueryRow(context.Background(), `SELECT rating_avg::float8, rating_count FROM lawyer_profiles WHERE id = $1`, l.ID).Scan(&avg, &count)
	if count != 4 || avg != 4.25 {
		t.Fatalf("profile rating = %v over %d", avg, count)
	}

	var got []string
	cursor := ""
	var summary struct {
		Average      float64        `json:"average"`
		Count        int            `json:"count"`
		Distribution map[string]int `json:"distribution"`
	}
	for page := 0; page < 5; page++ {
		q := "?limit=3"
		if cursor != "" {
			q += "&cursor=" + cursor
		}
		r := e.call(http.MethodGet, "/api/v1/lawyers/"+l.Slug+"/reviews"+q, "", nil)
		expectStatus(t, r, http.StatusOK, "")
		for _, private := range []string{client.String(), "client_id", "booking_id", "moderat", "HIDDEN"} {
			if strings.Contains(r.Raw, private) {
				t.Fatalf("reviews expose %q: %s", private, r.Raw)
			}
		}
		var out struct {
			Items []struct {
				ID     uuid.UUID `json:"id"`
				Author string    `json:"author"`
			} `json:"items"`
			NextCursor *string `json:"next_cursor"`
		}
		r.decode(t, &out)
		var s struct {
			Summary json.RawMessage `json:"summary"`
		}
		r.decode(t, &s)
		_ = json.Unmarshal(s.Summary, &summary)
		for _, it := range out.Items {
			if it.Author != "Verified client" {
				t.Fatalf("author = %q", it.Author)
			}
			got = append(got, it.ID.String())
		}
		if out.NextCursor == nil {
			break
		}
		cursor = *out.NextCursor
	}
	// Newest first: the last inserted review is the most recent.
	want := []string{reviewIDs[4].String(), reviewIDs[2].String(), reviewIDs[1].String(), reviewIDs[0].String()}
	if !slices.Equal(got, want) {
		t.Fatalf("reviews = %v, want %v", got, want)
	}
	if summary.Count != 4 || summary.Average != 4.25 || summary.Distribution["5"] != 2 || summary.Distribution["2"] != 0 {
		t.Fatalf("summary = %+v", summary)
	}
	// With 4 visible reviews the public rating is shown.
	r := e.call(http.MethodGet, "/api/v1/lawyers/"+l.ID.String(), "", nil)
	if !strings.Contains(r.Raw, `"rating":{"average":4.25,"count":4}`) {
		t.Fatalf("profile rating: %s", r.Raw)
	}
	expectStatus(t, e.call(http.MethodGet, "/api/v1/lawyers/"+l.Slug+"/reviews?cursor=garbage", "", nil), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
}

func TestLawyerPublicAvailability(t *testing.T) {
	e := newAuthEnv(t, nil)
	db := requireDB(t)
	tomorrow := tomorrowIST()
	day := int(tomorrow.Weekday())
	if day == 0 {
		day = 7
	}
	l := makeLawyer(t, db, lawyerSpec{Name: "Scheduled Advocate", City: uniqueCity(),
		Rules: [][3]int{{day, 10 * 60, 12 * 60}},
		Services: []serviceSpec{
			{Template: "family-law-consultation", Mode: "VIDEO", Duration: 30, Price: 100000},
			{Template: "family-law-consultation", Mode: "AUDIO", Duration: 60, Price: 150000},
		}})
	base := "/api/v1/lawyers/" + l.ID.String() + "/availability?from=" + tomorrow.Format("2006-01-02") + "&days=1"
	type availability struct {
		Timezone string `json:"timezone"`
		Duration int    `json:"duration_minutes"`
		Days     []struct {
			Date  string `json:"date"`
			Slots []struct {
				Start time.Time `json:"start_at"`
				End   time.Time `json:"end_at"`
			} `json:"slots"`
		} `json:"days"`
	}
	get := func(extra string) availability {
		t.Helper()
		r := e.call(http.MethodGet, base+extra, "", nil)
		expectStatus(t, r, http.StatusOK, "")
		var a availability
		r.decode(t, &a)
		return a
	}
	times := func(a availability) []string {
		var out []string
		for _, d := range a.Days {
			for _, s := range d.Slots {
				out = append(out, s.Start.In(tomorrow.Location()).Format("15:04"))
			}
		}
		return out
	}

	// Defaults to the shortest service (30 minutes).
	a := get("")
	if a.Timezone != "Asia/Kolkata" || a.Duration != 30 || len(a.Days) != 1 || a.Days[0].Date != tomorrow.Format("2006-01-02") {
		t.Fatalf("availability = %+v", a)
	}
	if got := times(a); !slices.Equal(got, []string{"10:00", "10:15", "10:30", "10:45", "11:00", "11:15", "11:30"}) {
		t.Fatalf("slots = %v", got)
	}
	// A pending booking with a live hold takes its time.
	client := newUser(t, db, "CLIENT")
	newBooking(t, db, bookingInput{clientID: client, lawyerID: l.ID, serviceID: l.Services[0], start: tomorrow.Add(10*time.Hour + 30*time.Minute)})
	if got := times(get("")); !slices.Equal(got, []string{"10:00", "11:00", "11:15", "11:30"}) {
		t.Fatalf("slots around a booking = %v", got)
	}
	// The 60-minute service only fits after the booking.
	if got := times(get("&service_id=" + l.Services[1].String())); !slices.Equal(got, []string{"11:00"}) {
		t.Fatalf("60 min slots = %v", got)
	}
	if got := get("&duration_minutes=60"); got.Duration != 60 {
		t.Fatalf("duration = %d", got.Duration)
	}
	// A blocked override removes time.
	mustExec(t, db, `INSERT INTO lawyer_time_slots (lawyer_id, kind, period) VALUES ($1, 'BLOCKED', tstzrange($2, $3, '[)'))`,
		l.ID, tomorrow.Add(11*time.Hour), tomorrow.Add(12*time.Hour))
	if got := times(get("")); !slices.Equal(got, []string{"10:00"}) {
		t.Fatalf("slots with a block = %v", got)
	}
	// A week returns one entry per day, empty when there is no rule.
	r := e.call(http.MethodGet, "/api/v1/lawyers/"+l.ID.String()+"/availability?from="+tomorrow.Format("2006-01-02")+"&days=7", "", nil)
	var week availability
	r.decode(t, &week)
	if len(week.Days) != 7 || len(week.Days[1].Slots) != 0 {
		t.Fatalf("week = %+v", week.Days)
	}

	other := makeLawyer(t, db, lawyerSpec{Name: "Other Advocate", City: uniqueCity()})
	root := "/api/v1/lawyers/" + l.ID.String() + "/availability?"
	for _, bad := range []string{"service_id=" + other.Services[0].String(), "service_id=nope", "duration_minutes=90",
		"duration_minutes=abc", "days=0", "days=15", "from=yesterday"} {
		expectStatus(t, e.call(http.MethodGet, root+bad, "", nil), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	}
	expectStatus(t, e.call(http.MethodGet, "/api/v1/lawyers/"+l.ID.String()+"/availability?from=2001-01-01", "", nil),
		http.StatusUnprocessableEntity, "VALIDATION_FAILED")
}

// ---------------------------------------------------------------------------
// Private data never leaves the directory
// ---------------------------------------------------------------------------

func TestDiscoveryHidesPrivateData(t *testing.T) {
	e := newAuthEnv(t, nil)
	db := requireDB(t)
	city := uniqueCity()
	l := makeLawyer(t, db, lawyerSpec{Name: "Private Advocate", City: city})
	var enrolment, phone string
	_ = db.QueryRow(context.Background(), `SELECT enrolment_number FROM lawyer_profiles WHERE id = $1`, l.ID).Scan(&enrolment)
	_ = db.QueryRow(context.Background(), `SELECT phone_e164 FROM users WHERE id = $1`, l.UserID).Scan(&phone)
	// Verification data and a document exist for this lawyer.
	vid := uuid.New()
	mustExec(t, db, `INSERT INTO lawyer_verifications (id, lawyer_id, attempt_no, status, submitted_snapshot, internal_notes, assigned_to,
		review_started_at, decided_at, decided_by) VALUES ($1, $2, 1, 'APPROVED', '{"secret":"snapshot"}', 'Internal reviewer note', $3, now(), now(), $3)`,
		vid, l.ID, newUser(t, db, "STAFF"))
	mustExec(t, db, `INSERT INTO lawyer_documents (lawyer_id, doc_type, object_key, mime_type, size_bytes, sha256, status, original_filename)
		VALUES ($1, 'GOVT_ID', $2, 'application/pdf', 10, decode(repeat('ab', 32), 'hex'), 'AVAILABLE', 'aadhaar.pdf')`,
		l.ID, "lawyer-documents/"+l.ID.String()+"/x")

	pages := []string{
		"/api/v1/lawyers?city=" + url.QueryEscape(city),
		"/api/v1/lawyers/" + l.ID.String(),
		"/api/v1/lawyers/" + l.ID.String() + "/services",
		"/api/v1/lawyers/" + l.ID.String() + "/reviews",
		"/api/v1/lawyers/" + l.ID.String() + "/availability",
	}
	for _, p := range pages {
		r := e.call(http.MethodGet, p, "", nil)
		expectStatus(t, r, http.StatusOK, "")
		for _, private := range []string{enrolment, "enrolment_number", "enrolment_date", phone, "phone", "email", l.UserID.String(),
			"Private Lane", "302001", "line1", "postal_code", "26.91", "office_location", "aadhaar", "lawyer-documents", "sha256",
			"documents", "GOVT_ID", "Internal reviewer note", "internal_notes", "snapshot", "verification_status", "checklist",
			"bank", "ifsc", "account_number", "payout", "kyc", "pan_number", "min_notice", "buffer", "commission", "lawyer_earnings"} {
			if strings.Contains(strings.ToLower(r.Raw), strings.ToLower(private)) {
				t.Fatalf("%s exposes %q: %s", p, private, r.Raw)
			}
		}
	}
}

// Names in Indian scripts are searchable, including by prefix.
func TestDiscoverySearchInIndianScripts(t *testing.T) {
	e := newAuthEnv(t, nil)
	db := requireDB(t)
	city := uniqueCity()
	hindi := makeLawyer(t, db, lawyerSpec{Name: "प्रिया शर्मा", Headline: "पारिवारिक मामलों की वकील", City: city})
	makeLawyer(t, db, lawyerSpec{Name: "Priya Sharma", City: city})
	for _, q := range []string{"प्रिया", "शर्मा", "प्रि", "पारिवारिक"} {
		if got := e.directory("city=" + url.QueryEscape(city) + "&q=" + url.QueryEscape(q)).found(); !slices.Equal(got, ids(hindi)) {
			t.Fatalf("q=%s: %v, want %v", q, got, ids(hindi))
		}
	}
}
