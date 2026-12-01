package lawyers

import (
	"os"
	"strings"
	"testing"
	"time"

	"github.com/google/uuid"
)

func TestPrefixTSQueryIsSafe(t *testing.T) {
	for in, want := range map[string]string{
		"Meera Iyer":               "meera:* & iyer:*",
		"o'brien & | ! :* (x)":     "o:* & brien:* & x:*",
		"हिंदी advocate":           "हिंदी:* & advocate:*",
		"a b c d e f g h i j":      "a:* & b:* & c:* & d:* & e:* & f:* & g:* & h:*",
		"   ":                      "",
		"'); DROP TABLE users; --": "drop:* & table:* & users:*",
	} {
		if got := prefixTSQuery(in); got != want {
			t.Errorf("prefixTSQuery(%q) = %q, want %q", in, got, want)
		}
	}
}

func TestBuildSearchBindsEveryInput(t *testing.T) {
	evil := "x'); DROP TABLE lawyer_profiles; --"
	minExp, maxExp, minFee, maxFee, rating := 2, 30, int64(100), int64(900000), 4.5
	svc := uuid.New()
	day := time.Date(2026, 10, 12, 0, 0, 0, 0, time.UTC)
	p := &searchParams{
		Text: evil, TSQuery: prefixTSQuery(evil), TextCats: []uuid.UUID{uuid.New()}, CategoryIDs: []uuid.UUID{uuid.New()},
		ServiceID: &svc, City: evil, State: "IN-KA", Near: &geoFilter{Lat: 12.9, Lng: 77.6, RadiusM: 5000},
		Language: "hi", MinExp: &minExp, MaxExp: &maxExp, Mode: "VIDEO", MinFee: &minFee, MaxFee: &maxFee,
		MinRating: &rating, AvailableOn: &day, Sort: SortRelevance,
	}
	for _, sort := range sorts {
		p.Sort = sort
		for _, after := range []*cursorPos{nil, {Key: 1.5, ID: uuid.New()}} {
			sql, args := buildSearch(p, after, 21)
			if strings.Contains(sql, "DROP TABLE") || strings.Contains(sql, "IN-KA") || strings.Contains(sql, "VIDEO") {
				t.Fatalf("%s: user input concatenated into SQL:\n%s", sort, sql)
			}
			if n := strings.Count(sql, "$"); n < len(args) {
				t.Fatalf("%s: %d placeholders for %d args", sort, n, len(args))
			}
			for _, must := range []string{"lp.verification_status = 'APPROVED'", "lp.deleted_at IS NULL", "lp.is_accepting_bookings",
				"discovery_active_users", "discovery_active_services", "ORDER BY d.sort_key"} {
				if !strings.Contains(sql, must) {
					t.Fatalf("%s: SQL lacks %q", sort, must)
				}
			}
			if os.Getenv("PRINT_SEARCH_SQL") != "" && after == nil {
				t.Logf("-- sort=%s\n%s\n-- args: %v", sort, sql, args)
			}
		}
	}
}

func TestSearchCursorRoundTrip(t *testing.T) {
	id := uuid.New()
	for _, key := range []float64{0, -1, 1.0 / 3, 490040, 1.7600832e9, 135.004} {
		c := encodeSearchCursor(SortRating, key, id)
		got, err := decodeSearchCursor(c, SortRating)
		if err != nil || got.Key != key || got.ID != id {
			t.Fatalf("round trip of %v: %+v %v", key, got, err)
		}
		if _, err := decodeSearchCursor(c, SortNewest); err == nil {
			t.Fatal("a cursor must not be accepted for another sort")
		}
	}
	for _, bad := range []string{"", "!!", encodeIDCursor(id), "cmF0aW5nfE5hTnw" + "x"} {
		if _, err := decodeSearchCursor(bad, SortRating); err == nil {
			t.Errorf("cursor %q accepted", bad)
		}
	}
}
