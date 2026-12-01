package notifications

import (
	"net/http"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/pkg/listing"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// Admin console: push delivery logs (notification.manage). Device tokens are
// never shown; deliveries carry only codes for errors.

// AdminDelivery is one push delivery.
type AdminDelivery struct {
	ID        uuid.UUID  `json:"id"`
	Type      *string    `json:"type"`
	Channel   string     `json:"channel"`
	Status    string     `json:"status"`
	Attempts  int        `json:"attempts"`
	Error     *string    `json:"error"`
	UserID    *uuid.UUID `json:"user_id"`
	CreatedAt time.Time  `json:"created_at"`
	UpdatedAt time.Time  `json:"updated_at"`
}

var adminDeliverySorts = listing.Sorts{
	"-created": "created_at DESC, id DESC",
	"created":  "created_at, id",
}

func (m *Module) adminListDeliveries(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	q, err := listing.Parse(r, adminDeliverySorts, "-created")
	if err != nil {
		return err
	}
	status, err := validator.QueryEnum(r, "status", "QUEUED", "SENT", "DELIVERED", "FAILED")
	if err != nil {
		return err
	}
	types := make([]string, 0, len(templates))
	for t := range templates {
		types = append(types, string(t))
	}
	typ, err := validator.QueryEnum(r, "type", types...)
	if err != nil {
		return err
	}
	var where listing.Where
	if status != "" {
		where.Add("status = ?", status)
	}
	if typ != "" {
		where.Add("template_code = ?", typ)
	}
	db := m.deps.Tx.Conn(ctx)
	var total int
	if err := db.QueryRow(ctx, `SELECT count(*) FROM notification_deliveries`+where.SQL(), where.Args...).Scan(&total); err != nil {
		return err
	}
	rows, err := db.Query(ctx, `SELECT id, template_code, channel, status, attempts, error, user_id, created_at, updated_at
		FROM notification_deliveries`+where.SQL()+` ORDER BY `+q.OrderBy+where.Limit(q), where.Args...)
	if err != nil {
		return err
	}
	items, err := pgx.CollectRows(rows, pgx.RowToStructByPos[AdminDelivery])
	if err != nil {
		return err
	}
	// Totals for the last 24 hours, for the page's summary.
	rows, err = db.Query(ctx, `SELECT status, count(*) FROM notification_deliveries WHERE created_at > now() - interval '24 hours' GROUP BY status`)
	if err != nil {
		return err
	}
	last24h := map[string]int{"QUEUED": 0, "SENT": 0, "DELIVERED": 0, "FAILED": 0}
	var s string
	var n int
	if _, err := pgx.ForEachRow(rows, []any{&s, &n}, func() error { last24h[s] = n; return nil }); err != nil {
		return err
	}
	response.OK(w, map[string]any{"page": listing.NewPage(q, items, total), "last_24h": last24h, "push_configured": m.sender != nil}, "")
	return nil
}
