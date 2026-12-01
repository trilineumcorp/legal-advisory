//go:build perf

package lawyers

// Query-plan check for the directory search, run against a database with
// realistic volume (never production data):
//
//	PERF_DATABASE_URL=postgres://... go test -tags perf -run TestExplainSearch -v ./internal/lawyers/
//
// It prints the execution time and plan of representative searches and fails
// if any takes longer than the budget.

import (
	"context"
	"fmt"
	"os"
	"strings"
	"testing"
	"time"

	"github.com/jackc/pgx/v5"
)

const searchBudget = 150 * time.Millisecond

func TestExplainSearch(t *testing.T) {
	url := os.Getenv("PERF_DATABASE_URL")
	if url == "" {
		t.Skip("PERF_DATABASE_URL not set")
	}
	ctx := context.Background()
	conn, err := pgx.Connect(ctx, strings.Replace(url, "pgx5://", "postgres://", 1))
	if err != nil {
		t.Fatal(err)
	}
	defer func() { _ = conn.Close(ctx) }()
	// Same session settings as the API pool (pkg/database disables JIT).
	if _, err := conn.Exec(ctx, "SET jit = off"); err != nil {
		t.Fatal(err)
	}

	minExp, maxFee := 10, int64(200000)
	cases := map[string]*searchParams{
		"default (recommended)": {Sort: SortRecommended},
		"city + experience":     {City: "Pune", MinExp: &minExp, Sort: SortExperience},
		"text search":           {Text: "family law", TSQuery: prefixTSQuery("family law"), Sort: SortRelevance},
		"name prefix":           {Text: "perf lawyer 123", TSQuery: prefixTSQuery("perf lawyer 123"), Sort: SortRelevance},
		"near + distance":       {Near: &geoFilter{Lat: 19.07, Lng: 72.88, RadiusM: 25000}, Sort: SortDistance},
		"mode + fee":            {Mode: "VIDEO", MaxFee: &maxFee, Sort: SortFeeLow},
		"language + rating":     {Language: "ta", Sort: SortRating},
		"state + newest":        {State: "IN-KA", Sort: SortNewest},
	}
	for name, p := range cases {
		sql, args := buildSearch(p, nil, 21)
		rows, err := conn.Query(ctx, "EXPLAIN (ANALYZE, BUFFERS, FORMAT TEXT) "+sql, args...)
		if err != nil {
			t.Fatalf("%s: %v", name, err)
		}
		var plan []string
		for rows.Next() {
			var line string
			if err := rows.Scan(&line); err != nil {
				t.Fatal(err)
			}
			plan = append(plan, line)
		}
		rows.Close()
		last := plan[len(plan)-1]
		t.Logf("== %s: %s\n%s", name, last, strings.Join(plan, "\n"))
		var ms float64
		if _, err := fmt.Sscanf(strings.TrimSpace(last), "Execution Time: %f ms", &ms); err == nil && time.Duration(ms*float64(time.Millisecond)) > searchBudget {
			t.Errorf("%s took %.1f ms (budget %v)", name, ms, searchBudget)
		}
	}
}
