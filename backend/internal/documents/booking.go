package documents

import (
	"context"
	"net/http"
	"strconv"
	"time"

	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/internal/bookings"
	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/middleware"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// Booking documents: files the client and lawyer of a booking share with
// each other (docs/DOCUMENTS.md). Only the two parties can reach them;
// everyone else gets 404.

// Party roles.
const (
	roleClient = "CLIENT"
	roleLawyer = "LAWYER"
)

// party is an authorized booking party.
type party struct {
	p       *authz.Principal
	role    string
	booking *bookings.Facts
	sharing bookings.Sharing
}

func (pt *party) actor(r *http.Request) Actor {
	return Actor{UserID: pt.p.UserID, Role: pt.role, IP: middleware.ClientIPFromContext(r.Context()), UserAgent: r.UserAgent()}
}

// partyOf authorizes the caller for a booking. Non-parties get 404, like an
// unknown booking, so IDs cannot be probed.
func (m *Module) partyOf(ctx context.Context, bookingID uuid.UUID) (*party, error) {
	p, err := authz.MustPrincipal(ctx)
	if err != nil {
		return nil, err
	}
	fs, err := m.opts.Bookings.FactsFor(ctx, []uuid.UUID{bookingID})
	if err != nil {
		return nil, err
	}
	b := fs[bookingID]
	if b == nil {
		return nil, response.NotFound()
	}
	role := ""
	switch {
	case p.HasRole(authz.RoleClient) && b.ClientID == p.UserID:
		role = roleClient
	case p.HasRole(authz.RoleLawyer):
		id, err := m.opts.Lawyers.ProfileIDForUser(ctx, p.UserID)
		if err != nil {
			return nil, err
		}
		if id != nil && *id == b.LawyerID {
			role = roleLawyer
		}
	}
	if role == "" {
		return nil, response.NotFound()
	}
	sh := bookings.SharingFor(b, m.now(), m.window)
	if !sh.Exists {
		return nil, response.Conflict(CodeDocumentsNotAvailable, "Documents can be shared once the booking is paid.")
	}
	return &party{p: p, role: role, booking: b, sharing: sh}, nil
}

// readOnlyReason explains why no new documents can be added.
func readOnlyReason(sh bookings.Sharing, window time.Duration) string {
	if sh.Why == bookings.ClosedWindowPassed {
		return "Documents could be added until " + windowDays(window) + " after the consultation."
	}
	return "This booking has ended, so no new documents can be added."
}

func windowDays(d time.Duration) string {
	days := int(d / (24 * time.Hour))
	if days == 1 {
		return "1 day"
	}
	if days > 1 && d%(24*time.Hour) == 0 {
		return strconv.Itoa(days) + " days"
	}
	return d.String()
}

// documentParty loads a BOOKING document and authorizes the caller for its
// booking. Chat attachments (MESSAGE) are reachable only through chat.
func (m *Module) documentParty(ctx context.Context, id uuid.UUID) (*Document, *party, error) {
	d, err := m.document(ctx, id)
	if err != nil {
		return nil, nil, err
	}
	if d == nil || d.Context != ContextBooking || d.Status == StatusDeleted {
		return nil, nil, response.NotFound()
	}
	pt, err := m.partyOf(ctx, d.BookingID)
	if err != nil {
		return nil, nil, err
	}
	// Files still being uploaded or checked, and blocked files, are visible
	// to their owner only.
	if d.Status != StatusAvailable && d.OwnerID != pt.p.UserID {
		return nil, nil, response.NotFound()
	}
	return d, pt, nil
}

// ---------------------------------------------------------------------------
// Views
// ---------------------------------------------------------------------------

// Uploader says who shared a document.
type Uploader struct {
	Role string `json:"role"`
	Name string `json:"name"`
	IsMe bool   `json:"is_me"`
}

// BookingDocument is a shared document as one party sees it.
type BookingDocument struct {
	ID          uuid.UUID `json:"id"`
	BookingID   uuid.UUID `json:"booking_id"`
	Filename    string    `json:"filename"`
	ContentType string    `json:"content_type"`
	SizeBytes   int64     `json:"size_bytes"`
	IsImage     bool      `json:"is_image"`
	// Status is AVAILABLE, SCANNING (being checked) or QUARANTINED (blocked
	// by the virus scan; shown to its owner only).
	Status     string    `json:"status"`
	UploadedBy Uploader  `json:"uploaded_by"`
	CanDelete  bool      `json:"can_delete"`
	CreatedAt  time.Time `json:"created_at"`
}

// Limits tells the app what it may upload.
type Limits struct {
	MaxBytes     int64    `json:"max_bytes"`
	MaxDocuments int      `json:"max_documents"`
	ContentTypes []string `json:"content_types"`
}

var limits = Limits{MaxBytes: MaxBytes, MaxDocuments: MaxPerBooking,
	ContentTypes: []string{"application/pdf", "image/jpeg", "image/png"}}

// DocumentList is GET /bookings/{id}/documents.
type DocumentList struct {
	Items          []*BookingDocument `json:"items"`
	CanUpload      bool               `json:"can_upload"`
	ReadOnlyReason *string            `json:"read_only_reason"`
	Limits         Limits             `json:"limits"`
}

func (m *Module) views(ctx context.Context, pt *party, docs []*Document) ([]*BookingDocument, error) {
	clients, err := m.opts.People.DisplayNames(ctx, []uuid.UUID{pt.booking.ClientID})
	if err != nil {
		return nil, err
	}
	lawyers, err := m.opts.Lawyers.DisplayNames(ctx, []uuid.UUID{pt.booking.LawyerID})
	if err != nil {
		return nil, err
	}
	names := map[string]string{roleClient: clients[pt.booking.ClientID], roleLawyer: lawyers[pt.booking.LawyerID]}
	out := make([]*BookingDocument, 0, len(docs))
	for _, d := range docs {
		mine := d.OwnerID == pt.p.UserID
		role := roleLawyer
		if d.OwnerID == pt.booking.ClientID {
			role = roleClient
		}
		out = append(out, &BookingDocument{
			ID: d.ID, BookingID: d.BookingID, Filename: d.Filename, ContentType: d.MimeType, SizeBytes: d.SizeBytes,
			IsImage: IsImage(d.MimeType), Status: d.Status, CreatedAt: d.CreatedAt, CanDelete: mine,
			UploadedBy: Uploader{Role: role, Name: names[role], IsMe: mine},
		})
	}
	return out, nil
}

// ---------------------------------------------------------------------------
// Handlers
// ---------------------------------------------------------------------------

func (m *Module) listBookingDocuments(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	bookingID, err := validator.PathUUID(r, "bookingID")
	if err != nil {
		return err
	}
	pt, err := m.partyOf(ctx, bookingID)
	if err != nil {
		return err
	}
	rows, err := m.deps.Tx.Conn(ctx).Query(ctx, `SELECT `+docCols+` FROM documents
		 WHERE booking_id = $1 AND context = 'BOOKING'
		   AND (status = 'AVAILABLE' OR (owner_id = $2 AND status IN ('SCANNING', 'QUARANTINED')))
		 ORDER BY created_at DESC, id DESC`, bookingID, pt.p.UserID)
	if err != nil {
		return err
	}
	var docs []*Document
	for rows.Next() {
		d, err := scanDoc(rows)
		if err != nil {
			rows.Close()
			return err
		}
		docs = append(docs, d)
	}
	rows.Close()
	if err := rows.Err(); err != nil {
		return err
	}
	items, err := m.views(ctx, pt, docs)
	if err != nil {
		return err
	}
	out := DocumentList{Items: items, CanUpload: pt.sharing.Open, Limits: limits}
	if !pt.sharing.Open {
		reason := readOnlyReason(pt.sharing, m.window)
		out.ReadOnlyReason = &reason
	}
	response.OK(w, out, "")
	return nil
}

type uploadRequest struct {
	BookingID   string `json:"booking_id" validate:"required,uuid"`
	ContentType string `json:"content_type" validate:"required"`
	SizeBytes   int64  `json:"size_bytes" validate:"required"`
	Filename    string `json:"filename" validate:"required,max=1024"`
}

// startBookingUpload authorizes an upload and returns a presigned PUT.
func (m *Module) startBookingUpload(w http.ResponseWriter, r *http.Request) error {
	var in uploadRequest
	if err := m.deps.Validator.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	bookingID, _ := uuid.Parse(in.BookingID)
	pt, err := m.partyOf(r.Context(), bookingID)
	if err != nil {
		return err
	}
	if !pt.sharing.Open {
		return response.Conflict(CodeDocumentsReadOnly, readOnlyReason(pt.sharing, m.window))
	}
	up, err := m.StartUpload(r.Context(), UploadRequest{
		Actor: pt.actor(r), Context: ContextBooking, BookingID: bookingID,
		ContentType: in.ContentType, SizeBytes: in.SizeBytes, Filename: in.Filename,
	})
	if err != nil {
		return err
	}
	response.Created(w, up, "Upload the file with the returned URL, then call /documents/{id}/complete.")
	return nil
}

// completeBookingUpload checks, scans and records an uploaded file.
func (m *Module) completeBookingUpload(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	id, err := validator.PathUUID(r, "documentID")
	if err != nil {
		return err
	}
	d, pt, err := m.documentParty(ctx, id)
	if err != nil {
		return err
	}
	if d.OwnerID != pt.p.UserID {
		return response.NotFound()
	}
	if d.Status == StatusPendingUpload && !pt.sharing.Open {
		return response.Conflict(CodeDocumentsReadOnly, readOnlyReason(pt.sharing, m.window))
	}
	done, err := m.Complete(ctx, d.ID, pt.p.UserID, d.BookingID, ContextBooking)
	if err != nil {
		return err
	}
	views, err := m.views(ctx, pt, []*Document{done})
	if err != nil {
		return err
	}
	msg := "Document shared."
	if done.Status == StatusScanning {
		msg = "Document received. It is being checked and will be available shortly."
	}
	response.OK(w, views[0], msg)
	return nil
}

func (m *Module) bookingDocumentURL(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	id, err := validator.PathUUID(r, "documentID")
	if err != nil {
		return err
	}
	d, pt, err := m.documentParty(ctx, id)
	if err != nil {
		return err
	}
	if d.Status == StatusPendingUpload {
		return response.NotFound()
	}
	req, err := m.presignDownload(ctx, d, pt.actor(r))
	if err != nil {
		return err
	}
	response.OK(w, req, "")
	return nil
}

// deleteBookingDocument lets the uploader remove their document, even
// after the booking ended. The object is deleted from storage; the row is
// kept (DELETED) with its access history.
func (m *Module) deleteBookingDocument(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	id, err := validator.PathUUID(r, "documentID")
	if err != nil {
		return err
	}
	d, pt, err := m.documentParty(ctx, id)
	if err != nil {
		return err
	}
	if d.OwnerID != pt.p.UserID {
		return response.NewError(http.StatusForbidden, response.CodeForbidden, "Only the person who shared a document can remove it.")
	}
	err = m.deps.Tx.WithTx(ctx, func(ctx context.Context) error {
		tag, err := m.deps.Tx.Conn(ctx).Exec(ctx, `UPDATE documents SET status = 'DELETED', deleted_at = now()
			 WHERE id = $1 AND status <> 'DELETED'`, d.ID)
		if err != nil {
			return err
		}
		if tag.RowsAffected() == 0 {
			return response.NotFound()
		}
		if err := m.logAccess(ctx, d.ID, pt.actor(r), "DELETED", ""); err != nil {
			return err
		}
		return m.audit.Record(ctx, auditlog.Entry{Action: "document.deleted", ActorID: auditlog.ID(pt.p.UserID),
			ActorRoles: pt.p.RoleNames(), ResourceType: "document", ResourceID: auditlog.ID(d.ID),
			Changes: map[string]any{"booking_id": d.BookingID}})
	})
	if err != nil {
		return err
	}
	_ = m.deps.Storage.Delete(context.WithoutCancel(ctx), d.objectKey)
	response.OK(w, nil, "Document removed.")
	return nil
}
