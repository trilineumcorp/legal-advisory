package bookings

import (
	"context"
	"errors"
	"net/http"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/pkg/listing"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// Admin console: bookings (booking.read). Read-only here; disputes and staff
// actions on bookings come with the disputes phase.

// AdminBooking is a booking as staff see it in a list.
type AdminBooking struct {
	ID           uuid.UUID `json:"id"`
	Reference    string    `json:"reference"`
	Status       string    `json:"status"`
	Mode         string    `json:"mode"`
	ServiceTitle string    `json:"service_title"`
	StartAt      time.Time `json:"start_at"`
	EndAt        time.Time `json:"end_at"`
	Total        int64     `json:"total"`
	RefundAmount int64     `json:"refund_amount"`
	Currency     string    `json:"currency"`
	ClientID     uuid.UUID `json:"client_id"`
	ClientName   string    `json:"client_name"`
	LawyerID     uuid.UUID `json:"lawyer_id"`
	LawyerName   string    `json:"lawyer_name"`
	CreatedAt    time.Time `json:"created_at"`
}

const adminBookingCols = `id, reference, status, mode, coalesce(service_snapshot->>'title', ''), lower(scheduled_period), upper(scheduled_period),
	total_amount, refund_amount, currency, client_id, '', lawyer_id, '', created_at`

var adminBookingSorts = listing.Sorts{
	"-created": "created_at DESC, id DESC",
	"created":  "created_at, id",
	"-start":   "lower(scheduled_period) DESC, id DESC",
	"start":    "lower(scheduled_period), id",
	"-total":   "total_amount DESC, id DESC",
}

var allStatuses = []string{StatusPending, StatusPaymentPending, StatusConfirmed, StatusAccepted, StatusRejected, StatusRescheduleRequested,
	StatusInProgress, StatusCompleted, StatusCancelled, StatusNoShow, StatusRefundPending, StatusRefunded}

func (m *Module) named(ctx context.Context, list []AdminBooking) error {
	clients, lawyers := make([]uuid.UUID, 0, len(list)), make([]uuid.UUID, 0, len(list))
	for _, b := range list {
		clients, lawyers = append(clients, b.ClientID), append(lawyers, b.LawyerID)
	}
	cn, err := m.people.DisplayNames(ctx, clients)
	if err != nil {
		return err
	}
	ln, err := m.lawyers.DisplayNames(ctx, lawyers)
	if err != nil {
		return err
	}
	for i := range list {
		list[i].ClientName, list[i].LawyerName = cn[list[i].ClientID], ln[list[i].LawyerID]
	}
	return nil
}

// dateParam reads a ?name=YYYY-MM-DD as the start of that day in IST.
func dateParam(r *http.Request, name string) (*time.Time, error) {
	raw := r.URL.Query().Get(name)
	if raw == "" {
		return nil, nil
	}
	t, err := time.ParseInLocation(time.DateOnly, raw, ist)
	if err != nil {
		return nil, response.Validation([]response.FieldError{{Field: name, Code: "date", Message: "must be a date (YYYY-MM-DD)"}})
	}
	return &t, nil
}

var ist = time.FixedZone("IST", 5*60*60+30*60)

func (m *Module) adminListBookings(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	q, err := listing.Parse(r, adminBookingSorts, "-created")
	if err != nil {
		return err
	}
	status, err := validator.QueryEnum(r, "status", allStatuses...)
	if err != nil {
		return err
	}
	from, err := dateParam(r, "from")
	if err != nil {
		return err
	}
	to, err := dateParam(r, "to")
	if err != nil {
		return err
	}
	var where listing.Where
	if status != "" {
		where.Add("status = ?", status)
	}
	if from != nil {
		where.Add("lower(scheduled_period) >= ?", *from)
	}
	if to != nil {
		where.Add("lower(scheduled_period) < ?", to.AddDate(0, 0, 1))
	}
	if q.Search != "" {
		where.Add("reference ILIKE ?", q.Like())
	}
	for _, f := range []string{"lawyer_id", "client_id"} {
		if raw := r.URL.Query().Get(f); raw != "" {
			id, err := uuid.Parse(raw)
			if err != nil {
				return response.Validation([]response.FieldError{{Field: f, Code: "uuid", Message: "must be a UUID"}})
			}
			where.Add(f+" = ?", id)
		}
	}
	db := m.deps.Tx.Conn(ctx)
	var total int
	if err := db.QueryRow(ctx, `SELECT count(*) FROM bookings`+where.SQL(), where.Args...).Scan(&total); err != nil {
		return err
	}
	rows, err := db.Query(ctx, `SELECT `+adminBookingCols+` FROM bookings`+where.SQL()+` ORDER BY `+q.OrderBy+where.Limit(q), where.Args...)
	if err != nil {
		return err
	}
	items, err := pgx.CollectRows(rows, pgx.RowToStructByPos[AdminBooking])
	if err != nil {
		return err
	}
	if err := m.named(ctx, items); err != nil {
		return err
	}
	response.OK(w, listing.NewPage(q, items, total), "")
	return nil
}

// HistoryEntry is one status change of a booking.
type HistoryEntry struct {
	From      *string    `json:"from"`
	To        string     `json:"to"`
	ActorType string     `json:"actor_type"`
	ActorID   *uuid.UUID `json:"actor_id"`
	Reason    *string    `json:"reason"`
	At        time.Time  `json:"at"`
}

func (m *Module) adminGetBooking(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	id, err := validator.PathUUID(r, "bookingID")
	if err != nil {
		return err
	}
	db := m.deps.Tx.Conn(ctx)
	rows, err := db.Query(ctx, `SELECT `+adminBookingCols+` FROM bookings WHERE id = $1`, id)
	if err != nil {
		return err
	}
	b, err := pgx.CollectOneRow(rows, pgx.RowToStructByPos[AdminBooking])
	if errors.Is(err, pgx.ErrNoRows) {
		return response.NotFound()
	}
	if err != nil {
		return err
	}
	list := []AdminBooking{b}
	if err := m.named(ctx, list); err != nil {
		return err
	}
	rows, err = db.Query(ctx, `SELECT from_status, to_status, actor_type, actor_id, reason, created_at FROM booking_status_history
		WHERE booking_id = $1 ORDER BY created_at, id`, id)
	if err != nil {
		return err
	}
	history, err := pgx.CollectRows(rows, pgx.RowToStructByPos[HistoryEntry])
	if err != nil {
		return err
	}
	response.OK(w, map[string]any{"booking": list[0], "history": history}, "")
	return nil
}

// paidStatuses are bookings paid and not cancelled.
var paidStatuses = []string{StatusConfirmed, StatusAccepted, StatusRescheduleRequested, StatusInProgress, StatusCompleted}

// BookingsStarting counts paid, not cancelled bookings starting in [from, to).
func (m *Module) BookingsStarting(ctx context.Context, from, to time.Time) (int, error) {
	var n int
	err := m.deps.Tx.Conn(ctx).QueryRow(ctx, `SELECT count(*) FROM bookings
		WHERE status = ANY ($1) AND lower(scheduled_period) >= $2 AND lower(scheduled_period) < $3`, paidStatuses, from, to).Scan(&n)
	return n, err
}

// BookingsByStatus counts bookings by status, optionally only those created
// in [from, to).
func (m *Module) BookingsByStatus(ctx context.Context, from, to *time.Time) (map[string]int, error) {
	q := `SELECT status, count(*) FROM bookings`
	args := []any{}
	if from != nil {
		q += ` WHERE created_at >= $1 AND created_at < $2`
		args = append(args, *from, *to)
	}
	rows, err := m.deps.Tx.Conn(ctx).Query(ctx, q+` GROUP BY status`, args...)
	if err != nil {
		return nil, err
	}
	out := map[string]int{}
	var status string
	var n int
	_, err = pgx.ForEachRow(rows, []any{&status, &n}, func() error { out[status] = n; return nil })
	return out, err
}
