// Package listing reads the paging, search and sort parameters of admin
// console lists and shapes their responses.
//
// Lists use page numbers, so staff can jump and see totals. Sorting is by
// named keys mapped to fixed SQL here, never by column names from the
// request.
package listing

import (
	"net/http"
	"strconv"
	"strings"

	"github.com/trilineum/legaladvisory/backend/pkg/response"
)

const (
	// DefaultPageSize is used when ?page_size= is absent.
	DefaultPageSize = 25
	// MaxPageSize bounds ?page_size=.
	MaxPageSize = 100
	// MaxSearch bounds ?q=.
	MaxSearch = 100
)

// Query is a parsed list request.
type Query struct {
	Page     int
	PageSize int
	// Search is the trimmed ?q= ("" when absent).
	Search string
	// Sort is the sort key as given (for echoing back), OrderBy its SQL.
	Sort    string
	OrderBy string
}

// Offset is the number of rows to skip.
func (q Query) Offset() int { return (q.Page - 1) * q.PageSize }

// Like returns the search as an ILIKE pattern with wildcards escaped.
func (q Query) Like() string {
	r := strings.NewReplacer(`\`, `\\`, `%`, `\%`, `_`, `\_`)
	return "%" + r.Replace(q.Search) + "%"
}

// Sorts maps sort keys to ORDER BY clauses. Each clause must end with a
// unique column so pages are stable. A leading "-" on a key in the request
// is part of the key: list "created" and "-created" separately.
type Sorts map[string]string

// Parse reads ?page=&page_size=&q=&sort=. defaultSort must be a key of sorts.
func Parse(r *http.Request, sorts Sorts, defaultSort string) (Query, error) {
	v := r.URL.Query()
	q := Query{Page: 1, PageSize: DefaultPageSize, Search: strings.TrimSpace(v.Get("q")), Sort: defaultSort}
	var errs []response.FieldError
	if raw := v.Get("page"); raw != "" {
		n, err := strconv.Atoi(raw)
		if err != nil || n < 1 || n > 100000 {
			errs = append(errs, response.FieldError{Field: "page", Code: "range", Message: "must be a positive number"})
		} else {
			q.Page = n
		}
	}
	if raw := v.Get("page_size"); raw != "" {
		n, err := strconv.Atoi(raw)
		if err != nil || n < 1 || n > MaxPageSize {
			errs = append(errs, response.FieldError{Field: "page_size", Code: "range", Message: "must be between 1 and 100"})
		} else {
			q.PageSize = n
		}
	}
	if len([]rune(q.Search)) > MaxSearch {
		errs = append(errs, response.FieldError{Field: "q", Code: "max", Message: "must be at most 100 characters"})
	}
	if raw := v.Get("sort"); raw != "" {
		if _, ok := sorts[raw]; !ok {
			keys := make([]string, 0, len(sorts))
			for k := range sorts {
				keys = append(keys, k)
			}
			errs = append(errs, response.FieldError{Field: "sort", Code: "oneof", Message: "must be one of: " + strings.Join(sortedKeys(keys), ", ")})
		} else {
			q.Sort = raw
		}
	}
	if len(errs) > 0 {
		return q, response.Validation(errs)
	}
	q.OrderBy = sorts[q.Sort]
	return q, nil
}

func sortedKeys(keys []string) []string {
	for i := 1; i < len(keys); i++ {
		for j := i; j > 0 && keys[j] < keys[j-1]; j-- {
			keys[j], keys[j-1] = keys[j-1], keys[j]
		}
	}
	return keys
}

// Page is a page of a list.
type Page[T any] struct {
	Items    []T    `json:"items"`
	Page     int    `json:"page"`
	PageSize int    `json:"page_size"`
	Total    int    `json:"total"`
	Sort     string `json:"sort"`
}

// NewPage builds a page, never with null items.
func NewPage[T any](q Query, items []T, total int) Page[T] {
	if items == nil {
		items = []T{}
	}
	return Page[T]{Items: items, Page: q.Page, PageSize: q.PageSize, Total: total, Sort: q.Sort}
}

// Where collects SQL conditions and their arguments.
type Where struct {
	conds []string
	Args  []any
}

// Add appends a condition; each "?" in it becomes the next $n.
func (w *Where) Add(cond string, args ...any) {
	for _, a := range args {
		w.Args = append(w.Args, a)
		cond = strings.Replace(cond, "?", "$"+strconv.Itoa(len(w.Args)), 1)
	}
	w.conds = append(w.conds, cond)
}

// SQL returns " WHERE ..." or "".
func (w *Where) SQL() string {
	if len(w.conds) == 0 {
		return ""
	}
	return " WHERE " + strings.Join(w.conds, " AND ")
}

// Limit appends LIMIT/OFFSET placeholders for q and returns them.
func (w *Where) Limit(q Query) string {
	w.Args = append(w.Args, q.PageSize, q.Offset())
	n := len(w.Args)
	return " LIMIT $" + strconv.Itoa(n-1) + " OFFSET $" + strconv.Itoa(n)
}
