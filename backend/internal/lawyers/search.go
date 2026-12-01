package lawyers

import (
	"context"
	"encoding/base64"
	"errors"
	"net/http"
	"net/url"
	"regexp"
	"slices"
	"strconv"
	"strings"
	"time"

	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// Sort orders of GET /lawyers.
const (
	SortRelevance   = "relevance"   // text search score (default with q)
	SortRecommended = "recommended" // featured, then rating (default without q)
	SortRating      = "rating"
	SortExperience  = "experience"
	SortFeeLow      = "fee_low"
	SortFeeHigh     = "fee_high"
	SortDistance    = "distance" // requires lat and lng
	SortNewest      = "newest"   // most recently verified
)

var sorts = []string{SortRelevance, SortRecommended, SortRating, SortExperience, SortFeeLow, SortFeeHigh, SortDistance, SortNewest}

const (
	maxSearchWords      = 8
	defaultRadiusKm     = 25
	maxRadiusKm         = 500
	maxAvailabilityDays = 14
	maxFeeFilter        = 100_000_000 // ₹10,00,000 in paise
)

// searchParams is a validated GET /lawyers query.
type searchParams struct {
	Text        string
	TSQuery     string      // prefix tsquery built from Text
	TextCats    []uuid.UUID // categories whose name matches Text
	CategoryIDs []uuid.UUID // nil = no filter
	ServiceID   *uuid.UUID
	City, State string
	Near        *geoFilter
	Language    string
	MinExp      *int
	MaxExp      *int
	Mode        string
	MinFee      *int64
	MaxFee      *int64
	MinRating   *float64
	AvailableOn *time.Time // a calendar date (UTC midnight), checked in each lawyer's zone
	WithinDays  int        // or: a slot within N days from now
	Sort        string
	Limit       int
	After       *cursorPos
}

type geoFilter struct {
	Lat, Lng float64
	RadiusM  float64
}

type cursorPos struct {
	Key float64
	ID  uuid.UUID
}

// errNoMatch signals a filter that can match nothing (e.g. unknown category).
var errNoMatch = errors.New("no match")

func badParam(field, code, msg string) *response.Error {
	return response.Validation([]response.FieldError{{Field: field, Code: code, Message: msg}})
}

func intParam(q url.Values, name string, lo, hi int) (*int, error) {
	raw := q.Get(name)
	if raw == "" {
		return nil, nil
	}
	v, err := strconv.Atoi(raw)
	if err != nil || v < lo || v > hi {
		return nil, badParam(name, "range", "must be a whole number from "+strconv.Itoa(lo)+" to "+strconv.Itoa(hi))
	}
	return &v, nil
}

func floatParam(q url.Values, name string, lo, hi float64) (*float64, error) {
	raw := q.Get(name)
	if raw == "" {
		return nil, nil
	}
	v, err := strconv.ParseFloat(raw, 64)
	if err != nil || v < lo || v > hi || v != v {
		return nil, badParam(name, "range", "must be a number from "+strconv.FormatFloat(lo, 'f', -1, 64)+" to "+strconv.FormatFloat(hi, 'f', -1, 64))
	}
	return &v, nil
}

var (
	searchWord = regexp.MustCompile(`[\p{L}\p{M}\p{N}]+`) // letters with their combining marks (e.g. Devanagari vowel signs)
	stateCode2 = regexp.MustCompile(`^IN-[A-Z]{2}$`)
)

// prefixTSQuery turns free text into a safe prefix tsquery ("meera:* & iyer:*").
// Only letters, combining marks and digits survive, so no tsquery syntax can
// be injected.
func prefixTSQuery(text string) string {
	words := searchWord.FindAllString(strings.ToLower(text), maxSearchWords)
	for i, w := range words {
		words[i] = w + ":*"
	}
	return strings.Join(words, " & ")
}

// parseSearch validates the query string. Category and service slugs are
// resolved through their modules; an unknown one yields errNoMatch.
func (m *Module) parseSearch(ctx context.Context, r *http.Request) (*searchParams, error) {
	q := r.URL.Query()
	page, err := validator.ParsePage(r)
	if err != nil {
		return nil, err
	}
	p := &searchParams{Limit: page.Limit}
	if err := m.parseText(ctx, q, p); err != nil {
		return nil, err
	}
	if err := m.parseCatalogFilters(ctx, q, p); err != nil {
		return nil, err
	}
	if err := parseLocation(q, p); err != nil {
		return nil, err
	}
	if err := parseProfileFilters(r, q, p); err != nil {
		return nil, err
	}
	if err := parseAvailability(q, p); err != nil {
		return nil, err
	}
	if err := parseSort(q, p); err != nil {
		return nil, err
	}
	if page.Cursor != "" {
		after, err := decodeSearchCursor(page.Cursor, p.Sort)
		if err != nil {
			return nil, err
		}
		p.After = after
	}
	return p, nil
}

func (m *Module) parseText(ctx context.Context, q url.Values, p *searchParams) error {
	text := strings.Join(strings.Fields(q.Get("q")), " ")
	if text == "" {
		return nil
	}
	if len([]rune(text)) < 2 || len(text) > 100 {
		return badParam("q", "length", "must be 2 to 100 characters")
	}
	p.Text, p.TSQuery = text, prefixTSQuery(text)
	if m.categories != nil {
		ids, err := m.categories.SearchIDs(ctx, text)
		if err != nil {
			return err
		}
		p.TextCats = ids
	}
	return nil
}

func (m *Module) parseCatalogFilters(ctx context.Context, q url.Values, p *searchParams) error {
	catID, err := m.resolveCategory(ctx, q)
	if err != nil {
		return err
	}
	if catID != nil {
		ids := []uuid.UUID{*catID}
		if m.categories != nil {
			if ids, err = m.categories.ActiveSubtree(ctx, *catID); err != nil {
				return err
			}
		}
		if len(ids) == 0 {
			return errNoMatch
		}
		p.CategoryIDs = ids
	}
	switch {
	case q.Get("service_id") != "" && q.Get("service") != "":
		return badParam("service", "exclusive", "use either service or service_id")
	case q.Get("service_id") != "":
		id, err := uuid.Parse(q.Get("service_id"))
		if err != nil {
			return badParam("service_id", "uuid", "must be a valid ID")
		}
		p.ServiceID = &id
	case q.Get("service") != "":
		slug := q.Get("service")
		if !validator.IsSlug(slug) {
			return badParam("service", "slug", "must be a service slug")
		}
		if m.services == nil {
			return errNoMatch
		}
		id, err := m.services.TemplateIDBySlug(ctx, slug)
		if err != nil {
			return err
		}
		if id == nil {
			return errNoMatch
		}
		p.ServiceID = id
	}
	return nil
}

func (m *Module) resolveCategory(ctx context.Context, q url.Values) (*uuid.UUID, error) {
	switch {
	case q.Get("category_id") != "" && q.Get("category") != "":
		return nil, badParam("category", "exclusive", "use either category or category_id")
	case q.Get("category_id") != "":
		id, err := uuid.Parse(q.Get("category_id"))
		if err != nil {
			return nil, badParam("category_id", "uuid", "must be a valid ID")
		}
		return &id, nil
	case q.Get("category") != "":
		slug := q.Get("category")
		if !validator.IsSlug(slug) {
			return nil, badParam("category", "slug", "must be a category slug")
		}
		if m.categories == nil {
			return nil, errNoMatch
		}
		id, err := m.categories.IDBySlug(ctx, slug)
		if err != nil {
			return nil, err
		}
		if id == nil {
			return nil, errNoMatch
		}
		return id, nil
	}
	return nil, nil
}

func parseLocation(q url.Values, p *searchParams) error {
	if city := strings.Join(strings.Fields(q.Get("city")), " "); city != "" {
		if len(city) > 100 {
			return badParam("city", "max", "is too long")
		}
		p.City = city
	}
	if st := strings.ToUpper(q.Get("state")); st != "" {
		if !stateCode2.MatchString(st) {
			return badParam("state", "iso3166", "must be an ISO 3166-2:IN code such as IN-KA")
		}
		p.State = st
	}
	lat, err := floatParam(q, "lat", -90, 90)
	if err != nil {
		return err
	}
	lng, err := floatParam(q, "lng", -180, 180)
	if err != nil {
		return err
	}
	radius, err := floatParam(q, "radius_km", 0.5, maxRadiusKm)
	if err != nil {
		return err
	}
	if (lat == nil) != (lng == nil) {
		return badParam("lat", "pair", "lat and lng must be sent together")
	}
	if lat == nil {
		if radius != nil {
			return badParam("radius_km", "requires", "needs lat and lng")
		}
		return nil
	}
	km := float64(defaultRadiusKm)
	if radius != nil {
		km = *radius
	}
	p.Near = &geoFilter{Lat: *lat, Lng: *lng, RadiusM: km * 1000}
	return nil
}

func parseProfileFilters(r *http.Request, q url.Values, p *searchParams) error {
	if lang := q.Get("language"); lang != "" {
		if !languageCode.MatchString(lang) {
			return badParam("language", "iso639", "must be an ISO 639 code such as hi")
		}
		p.Language = lang
	}
	var err error
	if p.MinExp, err = intParam(q, "min_experience", 0, 80); err != nil {
		return err
	}
	if p.MaxExp, err = intParam(q, "max_experience", 0, 80); err != nil {
		return err
	}
	if p.MinExp != nil && p.MaxExp != nil && *p.MinExp > *p.MaxExp {
		return badParam("max_experience", "range", "must not be below min_experience")
	}
	if p.Mode, err = validator.QueryEnum(r, "mode", "VIDEO", "AUDIO", "CHAT", "IN_PERSON"); err != nil {
		return err
	}
	minFee, err := intParam(q, "min_fee", 0, maxFeeFilter)
	if err != nil {
		return err
	}
	maxFee, err := intParam(q, "max_fee", 0, maxFeeFilter)
	if err != nil {
		return err
	}
	if minFee != nil && maxFee != nil && *minFee > *maxFee {
		return badParam("max_fee", "range", "must not be below min_fee")
	}
	if minFee != nil {
		v := int64(*minFee)
		p.MinFee = &v
	}
	if maxFee != nil {
		v := int64(*maxFee)
		p.MaxFee = &v
	}
	p.MinRating, err = floatParam(q, "min_rating", 1, 5)
	return err
}

func parseAvailability(q url.Values, p *searchParams) error {
	on, within := q.Get("available_on"), q.Get("available_within_days")
	if on != "" && within != "" {
		return badParam("available_on", "exclusive", "use either available_on or available_within_days")
	}
	if on != "" {
		d, err := time.Parse("2006-01-02", on)
		if err != nil {
			return badParam("available_on", "date", "must be a date (YYYY-MM-DD)")
		}
		today := time.Now().UTC().Truncate(24 * time.Hour)
		if d.Before(today.AddDate(0, 0, -1)) || d.After(today.AddDate(0, 0, 366)) {
			return badParam("available_on", "range", "must be within the next year")
		}
		p.AvailableOn = &d
	}
	n, err := intParam(q, "available_within_days", 1, maxAvailabilityDays)
	if err != nil {
		return err
	}
	if n != nil {
		p.WithinDays = *n
	}
	return nil
}

func parseSort(q url.Values, p *searchParams) error {
	p.Sort = q.Get("sort")
	switch {
	case p.Sort == "" && p.Text != "":
		p.Sort = SortRelevance
	case p.Sort == "":
		p.Sort = SortRecommended
	case !slices.Contains(sorts, p.Sort):
		return badParam("sort", "oneof", "must be one of: "+strings.Join(sorts, ", "))
	}
	if p.Sort == SortRelevance && p.Text == "" {
		return badParam("sort", "requires", "relevance needs q")
	}
	if p.Sort == SortDistance && p.Near == nil {
		return badParam("sort", "requires", "distance needs lat and lng")
	}
	return nil
}

// Cursors carry the sort, the sort key and the ID of the last item; a cursor
// from a different sort is rejected.
func encodeSearchCursor(sort string, key float64, id uuid.UUID) string {
	return base64.RawURLEncoding.EncodeToString([]byte(sort + "|" + strconv.FormatFloat(key, 'g', -1, 64) + "|" + id.String()))
}

func decodeSearchCursor(c, sort string) (*cursorPos, error) {
	raw, err := base64.RawURLEncoding.DecodeString(c)
	if err != nil {
		return nil, errBadCursor()
	}
	parts := strings.Split(string(raw), "|")
	if len(parts) != 3 || parts[0] != sort {
		return nil, errBadCursor()
	}
	key, err := strconv.ParseFloat(parts[1], 64)
	if err != nil || key != key {
		return nil, errBadCursor()
	}
	id, err := uuid.Parse(parts[2])
	if err != nil {
		return nil, errBadCursor()
	}
	return &cursorPos{Key: key, ID: id}, nil
}

// ---------------------------------------------------------------------------
// SQL
// ---------------------------------------------------------------------------

// candidate is one ranked row of the directory query.
type candidate struct {
	ID          uuid.UUID
	Key         float64
	MinFee      int64
	MinDuration int16
	DistanceM   *float64
}

// buildSearch builds the directory query. All user input is bound as a
// parameter; only fixed SQL fragments are concatenated.
//
// Shape: one row per discoverable lawyer, with a LATERAL aggregate over the
// lawyer's active services that match the service, consultation type and fee
// filters (a lawyer without a matching service drops out). Keyset pagination
// on (sort_key, id) is applied outside, so the planner can push it down.
func buildSearch(p *searchParams, after *cursorPos, limit int) (string, []any) {
	q := &query{}
	svc := []string{"s.lawyer_id = lp.id"}
	if p.ServiceID != nil {
		svc = append(svc, "s.legal_service_id = "+q.arg(*p.ServiceID))
	}
	if p.Mode != "" {
		svc = append(svc, "s.mode = "+q.arg(p.Mode))
	}
	if p.MinFee != nil {
		svc = append(svc, "s.price_amount >= "+q.arg(*p.MinFee))
	}
	if p.MaxFee != nil {
		svc = append(svc, "s.price_amount <= "+q.arg(*p.MaxFee))
	}

	where := []string{
		"svc.min_fee IS NOT NULL",
		"lp.verification_status = 'APPROVED'", "lp.deleted_at IS NULL", "lp.is_accepting_bookings",
		"EXISTS (SELECT 1 FROM discovery_active_users u WHERE u.id = lp.user_id)",
	}
	if p.CategoryIDs != nil {
		where = append(where, "EXISTS (SELECT 1 FROM lawyer_practice_areas pa WHERE pa.lawyer_id = lp.id AND pa.category_id = ANY ("+q.arg(p.CategoryIDs)+"))")
	}
	if p.City != "" {
		where = append(where, "lower(lp.city) = lower("+q.arg(p.City)+")")
	}
	if p.State != "" {
		where = append(where, "lp.practice_states @> ARRAY["+q.arg(p.State)+"]::text[]")
	}
	if p.Language != "" {
		where = append(where, "EXISTS (SELECT 1 FROM lawyer_languages ll WHERE ll.lawyer_id = lp.id AND ll.language_code = "+q.arg(p.Language)+")")
	}
	if p.MinExp != nil {
		where = append(where, "lp.experience_years >= "+q.arg(*p.MinExp))
	}
	if p.MaxExp != nil {
		where = append(where, "lp.experience_years <= "+q.arg(*p.MaxExp))
	}
	if p.MinRating != nil {
		where = append(where, "lp.rating_avg >= "+q.arg(*p.MinRating))
	}
	distance := "NULL::float8"
	if p.Near != nil {
		point := "ST_SetSRID(ST_MakePoint(" + q.arg(p.Near.Lng) + "::float8, " + q.arg(p.Near.Lat) + "::float8), 4326)::geography"
		where = append(where, "ST_DWithin(lp.office_location, "+point+", "+q.arg(p.Near.RadiusM)+"::float8)")
		distance = "ST_Distance(lp.office_location, " + point + ")::float8"
	}
	score := "0::float8"
	if p.Text != "" {
		text := q.arg(p.Text)
		catMatch := "false"
		if len(p.TextCats) > 0 {
			catMatch = "EXISTS (SELECT 1 FROM lawyer_practice_areas pt WHERE pt.lawyer_id = lp.id AND pt.category_id = ANY (" + q.arg(p.TextCats) + "))"
		}
		tsq := "to_tsquery('simple', " + q.arg(p.TSQuery) + ")"
		if p.TSQuery == "" {
			tsq = "''::tsquery"
		}
		where = append(where, "(lp.search_vector @@ "+tsq+" OR "+text+" <% lp.display_name OR "+catMatch+")")
		score = "(ts_rank_cd(lp.search_vector, " + tsq + ")::float8 + word_similarity(" + text + ", lp.display_name)::float8" +
			" + CASE WHEN " + catMatch + " THEN 0.5 ELSE 0 END)"
	}

	key, desc := sortKey(p.Sort, score, distance)
	inner := `SELECT lp.id, ` + key + ` AS sort_key, svc.min_fee, svc.min_duration, ` + distance + ` AS distance_m
		FROM lawyer_profiles lp
		CROSS JOIN LATERAL (
			SELECT min(s.price_amount) AS min_fee, max(s.price_amount) AS max_fee, min(s.duration_minutes) AS min_duration
			  FROM discovery_active_services s WHERE ` + strings.Join(svc, " AND ") + `
		) svc
		WHERE ` + strings.Join(where, " AND ")

	outer := ""
	order := "d.sort_key, d.id"
	if desc {
		order = "d.sort_key DESC, d.id"
	}
	if after != nil {
		k, id := q.arg(after.Key), q.arg(after.ID)
		if desc {
			outer = " WHERE (d.sort_key < " + k + "::float8 OR (d.sort_key = " + k + "::float8 AND d.id > " + id + "))"
		} else {
			outer = " WHERE (d.sort_key, d.id) > (" + k + "::float8, " + id + ")"
		}
	}
	sql := `SELECT d.id, d.sort_key, d.min_fee, d.min_duration, d.distance_m FROM (` + inner + `) d` + outer +
		` ORDER BY ` + order + ` LIMIT ` + q.arg(limit)
	return sql, q.args
}

// sortKey returns the key expression and whether it sorts descending.
func sortKey(sort, score, distance string) (string, bool) {
	switch sort {
	case SortRelevance:
		return score, true
	case SortRating:
		return "(coalesce(lp.rating_avg, 0) * 100000 + least(lp.rating_count, 99999))::float8", true
	case SortExperience:
		return "lp.experience_years::float8", true
	case SortFeeLow:
		return "svc.min_fee::float8", false
	case SortFeeHigh:
		return "svc.max_fee::float8", true
	case SortDistance:
		return distance, false
	case SortNewest:
		return "extract(epoch FROM lp.verified_at)::float8", true
	default: // recommended
		return "(lp.is_featured::int * 100 + coalesce(lp.rating_avg, 0) * 10 + least(lp.rating_count, 1000) / 1000.0)::float8", true
	}
}

// query accumulates bound parameters.
type query struct {
	args []any
}

func (q *query) arg(v any) string {
	q.args = append(q.args, v)
	return "$" + strconv.Itoa(len(q.args))
}
