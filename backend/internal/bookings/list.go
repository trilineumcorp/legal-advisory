package bookings

import (
	"context"
	"encoding/base64"
	"net/http"
	"slices"
	"strconv"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// render turns records into views with the other party's name.
func (m *Module) render(ctx context.Context, p Party, rs ...*record) ([]*Booking, error) {
	lawyerIDs, clientIDs := make([]uuid.UUID, 0, len(rs)), make([]uuid.UUID, 0, len(rs))
	for _, r := range rs {
		lawyerIDs = append(lawyerIDs, r.LawyerID)
		clientIDs = append(clientIDs, r.ClientID)
	}
	lawyerNames, err := m.lawyers.DisplayNames(ctx, lawyerIDs)
	if err != nil {
		return nil, err
	}
	clientNames := map[uuid.UUID]string{}
	if p == PartyLawyer && m.people != nil {
		if clientNames, err = m.people.DisplayNames(ctx, clientIDs); err != nil {
			return nil, err
		}
	}
	now := m.now()
	out := make([]*Booking, 0, len(rs))
	for _, r := range rs {
		var cn *string
		if n, ok := clientNames[r.ClientID]; ok {
			cn = &n
		}
		out = append(out, r.view(p, now, lawyerNames[r.LawyerID], cn))
	}
	return out, nil
}

func (m *Module) get(w http.ResponseWriter, r *http.Request) error {
	id, err := validator.PathUUID(r, "bookingID")
	if err != nil {
		return err
	}
	v, err := m.viewerOf(r.Context())
	if err != nil {
		return err
	}
	b, err := m.load(r.Context(), id, false)
	if err != nil {
		return err
	}
	if b == nil || !v.owns(b) {
		return response.NotFound()
	}
	views, err := m.render(r.Context(), v.party, b)
	if err != nil {
		return err
	}
	response.OK(w, views[0], "")
	return nil
}

// list is GET /bookings: the caller's own bookings (as client or as lawyer),
// filtered by status and start time, ordered by start time with a keyset cursor.
func (m *Module) list(w http.ResponseWriter, r *http.Request) error {
	v, err := m.viewerOf(r.Context())
	if err != nil {
		return err
	}
	page, err := validator.ParsePage(r)
	if err != nil {
		return err
	}
	order, err := validator.QueryEnum(r, "order", "asc", "desc")
	if err != nil {
		return err
	}
	desc := order != "asc"
	q := r.URL.Query()
	args := []any{}
	arg := func(x any) string { args = append(args, x); return "$" + strconv.Itoa(len(args)) }
	where := []string{}
	if v.party == PartyClient {
		where = append(where, "client_id = "+arg(v.p.UserID))
	} else {
		where = append(where, "lawyer_id = "+arg(v.profileID))
	}
	if s := q.Get("status"); s != "" {
		statuses := strings.Split(s, ",")
		for _, st := range statuses {
			if !slices.Contains(Statuses, st) {
				return response.Validation([]response.FieldError{{Field: "status", Code: "oneof", Message: "must be booking statuses separated by commas"}})
			}
		}
		where = append(where, "status = ANY ("+arg(statuses)+")")
	}
	for _, f := range []struct{ name, op string }{{"from", ">="}, {"to", "<"}} {
		if raw := q.Get(f.name); raw != "" {
			t, err := time.Parse(time.RFC3339, raw)
			if err != nil {
				return response.Validation([]response.FieldError{{Field: f.name, Code: "datetime", Message: "must be an RFC 3339 time"}})
			}
			where = append(where, "lower(scheduled_period) "+f.op+" "+arg(t))
		}
	}
	if page.Cursor != "" {
		t, id, err := decodeCursor(page.Cursor)
		if err != nil {
			return err
		}
		if desc {
			where = append(where, "(lower(scheduled_period), id) < ("+arg(t)+", "+arg(id)+")")
		} else {
			where = append(where, "(lower(scheduled_period), id) > ("+arg(t)+", "+arg(id)+")")
		}
	}
	dir := "ASC"
	if desc {
		dir = "DESC"
	}
	rows, err := m.deps.Tx.Conn(r.Context()).Query(r.Context(), `SELECT `+recordCols+` FROM bookings
		 WHERE `+strings.Join(where, " AND ")+`
		 ORDER BY lower(scheduled_period) `+dir+`, id `+dir+` LIMIT `+arg(page.Limit+1), args...)
	if err != nil {
		return err
	}
	recs, err := pgx.CollectRows(rows, func(row pgx.CollectableRow) (*record, error) { return scanRecord(row) })
	if err != nil {
		return err
	}
	var next *string
	if len(recs) > page.Limit {
		recs = recs[:page.Limit]
		last := recs[len(recs)-1]
		c := encodeCursor(last.Start, last.ID)
		next = &c
	}
	views, err := m.render(r.Context(), v.party, recs...)
	if err != nil {
		return err
	}
	response.OK(w, map[string]any{"items": views, "next_cursor": next}, "")
	return nil
}

func encodeCursor(t time.Time, id uuid.UUID) string {
	return base64.RawURLEncoding.EncodeToString([]byte(t.UTC().Format(time.RFC3339Nano) + "|" + id.String()))
}

func decodeCursor(c string) (time.Time, uuid.UUID, error) {
	bad := response.Validation([]response.FieldError{{Field: "cursor", Code: "invalid", Message: "is not a valid cursor"}})
	raw, err := base64.RawURLEncoding.DecodeString(c)
	if err != nil {
		return time.Time{}, uuid.Nil, bad
	}
	ts, idPart, ok := strings.Cut(string(raw), "|")
	if !ok {
		return time.Time{}, uuid.Nil, bad
	}
	t, err := time.Parse(time.RFC3339Nano, ts)
	if err != nil {
		return time.Time{}, uuid.Nil, bad
	}
	id, err := uuid.Parse(idPart)
	if err != nil {
		return time.Time{}, uuid.Nil, bad
	}
	return t, id, nil
}
