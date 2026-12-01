package documents

import (
	"net/http"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/pkg/listing"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// Admin console: document metadata (document.read_private). File names can
// describe a legal matter and storage keys locate the file, so neither is
// shown; opening a document with a recorded reason comes with the disputes
// phase.

// AdminDocument is a document's metadata as staff see it.
type AdminDocument struct {
	ID          uuid.UUID  `json:"id"`
	Context     string     `json:"context"`
	BookingID   *uuid.UUID `json:"booking_id"`
	ContentType string     `json:"content_type"`
	SizeBytes   int64      `json:"size_bytes"`
	Status      string     `json:"status"`
	ScanResult  *string    `json:"scan_result"`
	CreatedAt   time.Time  `json:"created_at"`
}

var adminDocumentSorts = listing.Sorts{
	"-created": "created_at DESC, id DESC",
	"created":  "created_at, id",
	"-size":    "size_bytes DESC, id DESC",
}

func (m *Module) adminListDocuments(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	q, err := listing.Parse(r, adminDocumentSorts, "-created")
	if err != nil {
		return err
	}
	status, err := validator.QueryEnum(r, "status", "PENDING_UPLOAD", "UPLOADED", "SCANNING", "AVAILABLE", "QUARANTINED", "DELETED")
	if err != nil {
		return err
	}
	context, err := validator.QueryEnum(r, "context", "BOOKING", "MESSAGE", "SUPPORT_TICKET")
	if err != nil {
		return err
	}
	var where listing.Where
	if status != "" {
		where.Add("status = ?", status)
	}
	if context != "" {
		where.Add("context = ?", context)
	}
	if raw := r.URL.Query().Get("booking_id"); raw != "" {
		id, err := uuid.Parse(raw)
		if err != nil {
			return response.Validation([]response.FieldError{{Field: "booking_id", Code: "uuid", Message: "must be a UUID"}})
		}
		where.Add("booking_id = ?", id)
	}
	db := m.deps.Tx.Conn(ctx)
	var total int
	if err := db.QueryRow(ctx, `SELECT count(*) FROM documents`+where.SQL(), where.Args...).Scan(&total); err != nil {
		return err
	}
	rows, err := db.Query(ctx, `SELECT id, context, booking_id, mime_type, size_bytes, status, scan_result, created_at
		FROM documents`+where.SQL()+` ORDER BY `+q.OrderBy+where.Limit(q), where.Args...)
	if err != nil {
		return err
	}
	items, err := pgx.CollectRows(rows, pgx.RowToStructByPos[AdminDocument])
	if err != nil {
		return err
	}
	response.OK(w, listing.NewPage(q, items, total), "")
	return nil
}
