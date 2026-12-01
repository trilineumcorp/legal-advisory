package listing

import (
	"net/http/httptest"
	"strings"
	"testing"
)

var sorts = Sorts{"-created": "created_at DESC, id DESC", "name": "full_name, id"}

func TestParse(t *testing.T) {
	r := httptest.NewRequest("GET", "/x?page=3&page_size=10&q=%20Asha%20&sort=name", nil)
	q, err := Parse(r, sorts, "-created")
	if err != nil {
		t.Fatal(err)
	}
	if q.Page != 3 || q.PageSize != 10 || q.Offset() != 20 || q.Search != "Asha" || q.OrderBy != "full_name, id" {
		t.Fatalf("%+v", q)
	}
	q, err = Parse(httptest.NewRequest("GET", "/x", nil), sorts, "-created")
	if err != nil || q.Page != 1 || q.PageSize != DefaultPageSize || q.OrderBy != "created_at DESC, id DESC" {
		t.Fatalf("defaults: %+v %v", q, err)
	}
	for _, bad := range []string{"page=0", "page=x", "page_size=101", "sort=password_hash", "sort=created_at", "q=" + strings.Repeat("a", 101)} {
		if _, err := Parse(httptest.NewRequest("GET", "/x?"+bad, nil), sorts, "-created"); err == nil {
			t.Errorf("%s accepted", bad)
		}
	}
}

func TestLikeEscapesWildcards(t *testing.T) {
	if got := (Query{Search: `50%_off\`}).Like(); got != `%50\%\_off\\%` {
		t.Fatalf("%s", got)
	}
}

func TestWhere(t *testing.T) {
	var w Where
	if w.SQL() != "" {
		t.Fatal("empty where")
	}
	w.Add("status = ?", "OPEN")
	w.Add("(name ILIKE ? OR email ILIKE ?)", "%a%", "%a%")
	limit := w.Limit(Query{Page: 2, PageSize: 10})
	if w.SQL() != " WHERE status = $1 AND (name ILIKE $2 OR email ILIKE $3)" || limit != " LIMIT $4 OFFSET $5" || len(w.Args) != 5 || w.Args[4] != 10 {
		t.Fatalf("%q %q %v", w.SQL(), limit, w.Args)
	}
}
