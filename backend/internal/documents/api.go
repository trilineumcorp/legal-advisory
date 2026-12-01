package documents

import (
	"bytes"
	"context"
	"crypto/sha256"
	"errors"
	"net/netip"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/storage"
)

// Allowed types and the leading bytes each file must start with.
var magic = map[string][]byte{
	"application/pdf": []byte("%PDF-"),
	"image/jpeg":      {0xFF, 0xD8, 0xFF},
	"image/png":       {0x89, 'P', 'N', 'G', '\r', '\n', 0x1A, '\n'},
}

// IsAllowedType reports whether a content type may be uploaded.
func IsAllowedType(contentType string) bool { _, ok := magic[contentType]; return ok }

// IsImage reports whether a content type is shown inline as an image.
func IsImage(contentType string) bool {
	return contentType == "image/jpeg" || contentType == "image/png"
}

// Document is a document's metadata. The object key never leaves this module.
type Document struct {
	ID        uuid.UUID `json:"id"`
	OwnerID   uuid.UUID `json:"-"`
	BookingID uuid.UUID `json:"-"`
	TicketID  uuid.UUID `json:"-"`
	Context   string    `json:"-"`
	Filename  string    `json:"filename"`
	MimeType  string    `json:"content_type"`
	SizeBytes int64     `json:"size_bytes"`
	Status    string    `json:"status"`
	CreatedAt time.Time `json:"created_at"`
	objectKey string
}

// Available reports whether the file was uploaded, checked and scanned.
func (d *Document) Available() bool { return d.Status == StatusAvailable }

// Actor identifies who acted (written to the access log). A zero UserID is
// the system. IP and UserAgent are optional.
type Actor struct {
	UserID    uuid.UUID
	Role      string // CLIENT, LAWYER or SYSTEM
	IP        string
	UserAgent string
}

var systemActor = Actor{Role: "SYSTEM"}

// UploadRequest starts an upload for a booking (MESSAGE, BOOKING) or a
// support ticket (SUPPORT_TICKET).
type UploadRequest struct {
	Actor     Actor
	Context   string // MESSAGE, BOOKING or SUPPORT_TICKET
	BookingID uuid.UUID
	TicketID  uuid.UUID
	// Reason is logged with the access; staff must give one.
	Reason      string
	ContentType string
	SizeBytes   int64
	Filename    string
}

// Upload is a started upload: the document ID and the presigned PUT.
type Upload struct {
	DocumentID uuid.UUID                `json:"document_id"`
	Upload     storage.PresignedRequest `json:"upload"`
}

// objectKey is opaque: IDs only, never anything the user typed.
func objectKey(in UploadRequest, id uuid.UUID) string {
	if in.Context == ContextSupport {
		return "support/" + in.TicketID.String() + "/" + id.String()
	}
	return "bookings/" + in.BookingID.String() + "/" + strings.ToLower(in.Context) + "/" + id.String()
}

// StartUpload records a pending document and returns a presigned PUT URL
// for it. The caller has already checked that the actor may add files to
// the booking.
func (m *Module) StartUpload(ctx context.Context, in UploadRequest) (*Upload, error) {
	if !m.deps.Storage.Available() {
		return nil, response.Unavailable("File uploads are not available right now.")
	}
	var fields []response.FieldError
	if !IsAllowedType(in.ContentType) {
		fields = append(fields, response.FieldError{Field: "content_type", Code: "oneof", Message: "must be application/pdf, image/jpeg or image/png"})
	}
	if in.SizeBytes < 1 || in.SizeBytes > MaxBytes {
		fields = append(fields, response.FieldError{Field: "size_bytes", Code: "range", Message: "must be between 1 byte and 10 MB"})
	}
	name, ok := SafeFilename(in.Filename, in.ContentType)
	if !ok {
		fields = append(fields, response.FieldError{Field: "filename", Code: "filename", Message: "is not a valid file name"})
	}
	if len(fields) > 0 {
		return nil, response.Validation(fields)
	}
	switch {
	case in.Context == ContextSupport && in.TicketID != uuid.Nil:
	case (in.Context == ContextMessage || in.Context == ContextBooking) && in.BookingID != uuid.Nil:
	default:
		return nil, errors.New("documents: unsupported context " + in.Context)
	}
	id, err := uuid.NewV7()
	if err != nil {
		return nil, err
	}
	key := objectKey(in, id)
	req, err := m.deps.Storage.PresignUpload(ctx, storage.UploadInput{
		Key: key, ContentType: in.ContentType, SizeBytes: in.SizeBytes, TTL: UploadTTL, MaxBytes: MaxBytes,
	})
	if err != nil {
		return nil, err
	}
	err = m.deps.Tx.WithTx(ctx, func(ctx context.Context) error {
		if in.Context == ContextBooking {
			// Serialise uploads per booking so the limit holds.
			if _, err := m.deps.Tx.Conn(ctx).Exec(ctx, `SELECT pg_advisory_xact_lock(hashtext('documents:' || $1::text))`, in.BookingID); err != nil {
				return err
			}
			var n int
			if err := m.deps.Tx.Conn(ctx).QueryRow(ctx, `SELECT count(*) FROM documents
				 WHERE booking_id = $1 AND context = 'BOOKING' AND status IN ('PENDING_UPLOAD', 'SCANNING', 'AVAILABLE')`,
				in.BookingID).Scan(&n); err != nil {
				return err
			}
			if n >= MaxPerBooking {
				return response.Conflict(CodeDocumentLimit, "This booking already has the maximum of 50 documents. Remove one to add another.")
			}
		}
		var booking, ticket *uuid.UUID
		if in.Context == ContextSupport {
			ticket = &in.TicketID
			if _, err := m.deps.Tx.Conn(ctx).Exec(ctx, `SELECT pg_advisory_xact_lock(hashtext('documents:' || $1::text))`, in.TicketID); err != nil {
				return err
			}
			var n int
			if err := m.deps.Tx.Conn(ctx).QueryRow(ctx, `SELECT count(*) FROM documents
				 WHERE support_ticket_id = $1 AND status IN ('PENDING_UPLOAD', 'SCANNING', 'AVAILABLE')`, in.TicketID).Scan(&n); err != nil {
				return err
			}
			if n >= MaxPerTicket {
				return response.Conflict(CodeDocumentLimit, "This ticket already has the maximum of 30 files.")
			}
		} else {
			booking = &in.BookingID
		}
		if _, err := m.deps.Tx.Conn(ctx).Exec(ctx, `
			INSERT INTO documents (id, owner_id, context, booking_id, support_ticket_id, object_key, original_filename, mime_type, size_bytes, status)
			VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, 'PENDING_UPLOAD')`,
			id, in.Actor.UserID, in.Context, booking, ticket, key, name, in.ContentType, in.SizeBytes); err != nil {
			return err
		}
		return m.logAccess(ctx, id, in.Actor, "UPLOAD_URL_ISSUED", in.Reason)
	})
	if err != nil {
		return nil, err
	}
	return &Upload{DocumentID: id, Upload: req}, nil
}

const docCols = `id, owner_id, coalesce(booking_id, '00000000-0000-0000-0000-000000000000'),
	coalesce(support_ticket_id, '00000000-0000-0000-0000-000000000000'), context, original_filename,
	mime_type, size_bytes, status, created_at, object_key`

func scanDoc(row pgx.Row) (*Document, error) {
	var d Document
	err := row.Scan(&d.ID, &d.OwnerID, &d.BookingID, &d.TicketID, &d.Context, &d.Filename, &d.MimeType, &d.SizeBytes, &d.Status, &d.CreatedAt, &d.objectKey)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, nil
	}
	return &d, err
}

// Complete checks an uploaded file, scans it for malware and records it.
// Only the owner can complete an upload, and only for the booking and
// context it was started for (404 otherwise). The file must exist, fit the
// declared size and start with the bytes of its declared type; otherwise it
// is deleted and 422 INVALID_DOCUMENT is returned. A threat found by the
// scanner quarantines it (422 DOCUMENT_BLOCKED). If the scanner cannot be
// reached the document is returned with status SCANNING and scanned again
// in the background; it cannot be downloaded until it is AVAILABLE.
// Completing a document again returns its current state.
func (m *Module) Complete(ctx context.Context, id, ownerID, bookingID uuid.UUID, ctxName string) (*Document, error) {
	d, err := m.document(ctx, id)
	if err != nil {
		return nil, err
	}
	if d == nil || d.OwnerID != ownerID || d.BookingID != bookingID || d.Context != ctxName || d.Status == StatusDeleted {
		return nil, response.NotFound()
	}
	switch d.Status {
	case StatusAvailable, StatusScanning:
		return d, nil
	case StatusQuarantined:
		return nil, errBlocked()
	case StatusPendingUpload:
	default:
		return nil, errInvalid("This file cannot be used.")
	}
	data, info, err := m.deps.Storage.Get(ctx, d.objectKey, d.SizeBytes)
	switch {
	case errors.Is(err, storage.ErrNotFound):
		return nil, errInvalid("No uploaded file was found. Upload the file, then try again.")
	case errors.Is(err, storage.ErrTooLarge):
		return nil, m.reject(ctx, d, "The file is larger than declared.")
	case err != nil:
		return nil, err
	}
	if !bytes.HasPrefix(data, magic[d.MimeType]) {
		return nil, m.reject(ctx, d, "The file content does not match its type (PDF, JPEG or PNG).")
	}
	sum := sha256.Sum256(data)
	outcome := m.scan(ctx, d, data)
	if outcome.blocked {
		if err := m.quarantine(ctx, d, outcome.result); err != nil {
			return nil, err
		}
		return nil, errBlocked()
	}
	tag, err := m.deps.Tx.Conn(ctx).Exec(ctx, `
		UPDATE documents SET status = $2, size_bytes = $3, sha256 = $4, scan_result = $5
		 WHERE id = $1 AND status = 'PENDING_UPLOAD'`, d.ID, outcome.status, info.SizeBytes, sum[:], outcome.result)
	if err != nil {
		return nil, err
	}
	if tag.RowsAffected() == 0 {
		// Completed concurrently: return the current state.
		return m.document(ctx, d.ID)
	}
	if err := m.audit.Record(ctx, auditlog.Entry{Action: "document.uploaded", ActorID: auditlog.ID(ownerID),
		ResourceType: "document", ResourceID: auditlog.ID(d.ID),
		Changes: map[string]any{"context": d.Context, "booking_id": d.BookingID, "content_type": d.MimeType,
			"size_bytes": info.SizeBytes, "status": outcome.status}}); err != nil {
		return nil, err
	}
	d.Status, d.SizeBytes = outcome.status, info.SizeBytes
	return d, nil
}

// reject deletes an invalid upload and returns the error to report.
func (m *Module) reject(ctx context.Context, d *Document, msg string) error {
	_ = m.deps.Storage.Delete(context.WithoutCancel(ctx), d.objectKey)
	if _, err := m.deps.Tx.Conn(ctx).Exec(ctx, `
		UPDATE documents SET status = 'DELETED', deleted_at = now() WHERE id = $1 AND status = 'PENDING_UPLOAD'`, d.ID); err != nil {
		return err
	}
	return errInvalid(msg)
}

func (m *Module) document(ctx context.Context, id uuid.UUID) (*Document, error) {
	return scanDoc(m.deps.Tx.Conn(ctx).QueryRow(ctx, `SELECT `+docCols+` FROM documents WHERE id = $1`, id))
}

// Documents returns metadata for the given IDs (unknown IDs are left out).
func (m *Module) Documents(ctx context.Context, ids []uuid.UUID) (map[uuid.UUID]*Document, error) {
	out := make(map[uuid.UUID]*Document, len(ids))
	if len(ids) == 0 {
		return out, nil
	}
	rows, err := m.deps.Tx.Conn(ctx).Query(ctx, `SELECT `+docCols+` FROM documents WHERE id = ANY ($1)`, ids)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	for rows.Next() {
		d, err := scanDoc(rows)
		if err != nil {
			return nil, err
		}
		out[d.ID] = d
	}
	return out, rows.Err()
}

// DownloadURL issues a short-lived link to an available document of the
// booking and logs it. Images are served inline, other files as
// attachments, always with the content type the server verified. The
// caller has already checked that the actor may see the booking's files.
func (m *Module) DownloadURL(ctx context.Context, id, bookingID uuid.UUID, actor Actor) (storage.PresignedRequest, error) {
	d, err := m.document(ctx, id)
	if err != nil {
		return storage.PresignedRequest{}, err
	}
	if d == nil || d.BookingID != bookingID || d.Status == StatusDeleted || d.Status == StatusPendingUpload {
		return storage.PresignedRequest{}, response.NotFound()
	}
	return m.presignDownload(ctx, d, actor)
}

func (m *Module) presignDownload(ctx context.Context, d *Document, actor Actor) (storage.PresignedRequest, error) {
	switch d.Status {
	case StatusScanning:
		return storage.PresignedRequest{}, errScanning()
	case StatusQuarantined:
		return storage.PresignedRequest{}, errBlocked()
	case StatusAvailable:
	default:
		return storage.PresignedRequest{}, response.NotFound()
	}
	if !m.deps.Storage.Available() {
		return storage.PresignedRequest{}, response.Unavailable("Files are not available right now.")
	}
	req, err := m.deps.Storage.PresignDownload(ctx, storage.DownloadInput{
		Key: d.objectKey, Filename: d.Filename, Inline: IsImage(d.MimeType), ContentType: d.MimeType, TTL: DownloadTTL,
	})
	if err != nil {
		return storage.PresignedRequest{}, err
	}
	if err := m.logAccess(ctx, d.ID, actor, "DOWNLOAD_URL_ISSUED", ""); err != nil {
		return storage.PresignedRequest{}, err
	}
	return req, nil
}

func errBlocked() *response.Error {
	return response.NewError(422, CodeDocumentBlocked, "This file was blocked by the virus scan and cannot be used.")
}

func errScanning() *response.Error {
	return response.Conflict(CodeDocumentScanning, "This file is still being checked. Try again in a minute.")
}

// logAccess appends to document_access_logs (append-only by trigger).
func (m *Module) logAccess(ctx context.Context, docID uuid.UUID, a Actor, action, reason string) error {
	var ip *netip.Addr
	if addr, err := netip.ParseAddr(a.IP); err == nil {
		ip = &addr
	}
	ua := a.UserAgent
	if len(ua) > 512 {
		ua = ua[:512]
	}
	var actorID *uuid.UUID
	if a.UserID != uuid.Nil {
		actorID = &a.UserID
	}
	id, err := uuid.NewV7()
	if err != nil {
		return err
	}
	_, err = m.deps.Tx.Conn(ctx).Exec(ctx, `
		INSERT INTO document_access_logs (id, document_id, actor_id, actor_role, action, reason, ip, user_agent)
		VALUES ($1, $2, $3, $4, $5, nullif($6, ''), $7, nullif($8, ''))`, id, docID, actorID, a.Role, action, reason, ip, ua)
	return err
}

// RemoveAbandoned deletes uploads started more than a day ago and never
// completed. It returns how many were removed.
func (m *Module) RemoveAbandoned(ctx context.Context) (int, error) {
	removed := 0
	for {
		var keys []string
		err := m.deps.Tx.WithTx(ctx, func(ctx context.Context) error {
			rows, err := m.deps.Tx.Conn(ctx).Query(ctx, `
				UPDATE documents SET status = 'DELETED', deleted_at = now()
				 WHERE id IN (SELECT id FROM documents WHERE status = 'PENDING_UPLOAD' AND created_at < $1
				              ORDER BY created_at LIMIT 100 FOR UPDATE SKIP LOCKED)
				RETURNING object_key`, m.now().Add(-abandonAfter))
			if err != nil {
				return err
			}
			keys, err = pgx.CollectRows(rows, pgx.RowTo[string])
			return err
		})
		if err != nil {
			return removed, err
		}
		for _, k := range keys {
			_ = m.deps.Storage.Delete(ctx, k)
		}
		removed += len(keys)
		if len(keys) < 100 {
			return removed, nil
		}
	}
}

// CompleteTicketUpload is Complete for a support ticket's file: only the
// uploader can complete it, and only for that ticket.
func (m *Module) CompleteTicketUpload(ctx context.Context, id, ownerID, ticketID uuid.UUID) (*Document, error) {
	d, err := m.document(ctx, id)
	if err != nil {
		return nil, err
	}
	if d == nil || d.Context != ContextSupport || d.TicketID != ticketID || d.OwnerID != ownerID {
		return nil, response.NotFound()
	}
	return m.Complete(ctx, id, ownerID, uuid.Nil, ContextSupport)
}

// TicketDownloadURL issues a short-lived link to a support ticket's file and
// logs it (staff must give a reason). The caller has already checked that
// the actor may see the file.
func (m *Module) TicketDownloadURL(ctx context.Context, id, ticketID uuid.UUID, actor Actor, reason string) (storage.PresignedRequest, error) {
	d, err := m.document(ctx, id)
	if err != nil {
		return storage.PresignedRequest{}, err
	}
	if d == nil || d.Context != ContextSupport || d.TicketID != ticketID || d.Status == StatusDeleted || d.Status == StatusPendingUpload {
		return storage.PresignedRequest{}, response.NotFound()
	}
	switch d.Status {
	case StatusScanning:
		return storage.PresignedRequest{}, errScanning()
	case StatusQuarantined:
		return storage.PresignedRequest{}, errBlocked()
	}
	if !m.deps.Storage.Available() {
		return storage.PresignedRequest{}, response.Unavailable("Files are not available right now.")
	}
	req, err := m.deps.Storage.PresignDownload(ctx, storage.DownloadInput{
		Key: d.objectKey, Filename: d.Filename, Inline: IsImage(d.MimeType), ContentType: d.MimeType, TTL: DownloadTTL,
	})
	if err != nil {
		return storage.PresignedRequest{}, err
	}
	if err := m.logAccess(ctx, d.ID, actor, "DOWNLOAD_URL_ISSUED", reason); err != nil {
		return storage.PresignedRequest{}, err
	}
	return req, nil
}
