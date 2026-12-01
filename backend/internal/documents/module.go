// Package documents is the documents module: private files shared on a
// booking (BOOKING context) and sent in chat (MESSAGE context)
// (docs/DOCUMENTS.md).
//
// Owned tables: documents, document_access_logs.
//
// Files live only in the private object store; the database keeps metadata
// (owner, booking, context, type, size, SHA-256, scan result, status).
// Uploads and downloads use short-lived presigned URLs, so file bytes never
// pass through the API and nothing is ever public. Every URL issued, every
// deletion and every quarantine is written to document_access_logs.
//
// Lifecycle: PENDING_UPLOAD → (content checks, malware scan) → AVAILABLE,
// or SCANNING while the scanner is unreachable (retried in the background),
// or QUARANTINED when a threat is found (the object is deleted). Owners can
// delete (DELETED). Uploads never completed are removed after a day.
package documents

import (
	"context"
	"log/slog"
	"net/http"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/internal/bookings"
	"github.com/trilineum/legaladvisory/backend/internal/module"
	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/middleware"
	"github.com/trilineum/legaladvisory/backend/pkg/ratelimit"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
)

// Name is the module's stable identifier.
const Name = "documents"

// Limits.
const (
	// MaxBytes is the largest file accepted (also enforced by the presigned upload).
	MaxBytes = 10 << 20
	// MaxPerBooking caps the documents shared on one booking (both parties).
	MaxPerBooking = 50
	// MaxPerTicket caps the files attached to one support ticket.
	MaxPerTicket = 30
	// UploadTTL is how long a presigned upload URL is valid.
	UploadTTL = 15 * time.Minute
	// DownloadTTL is how long a presigned download URL is valid.
	DownloadTTL = 5 * time.Minute
	// abandonAfter is when an upload that was never completed is removed.
	abandonAfter = 24 * time.Hour
)

// Contexts a document can belong to.
const (
	ContextMessage = "MESSAGE"
	ContextBooking = "BOOKING"
	ContextSupport = "SUPPORT_TICKET"
)

// Statuses.
const (
	StatusPendingUpload = "PENDING_UPLOAD"
	StatusScanning      = "SCANNING"
	StatusAvailable     = "AVAILABLE"
	StatusQuarantined   = "QUARANTINED"
	StatusDeleted       = "DELETED"
)

// Error codes owned by the documents module.
const (
	// CodeInvalidDocument is returned for an upload that is missing, too
	// large or does not match its declared type.
	CodeInvalidDocument = "INVALID_DOCUMENT"
	// CodeDocumentBlocked is returned when the malware scan finds a threat.
	CodeDocumentBlocked = "DOCUMENT_BLOCKED"
	// CodeDocumentScanning is returned when a file is still being checked.
	CodeDocumentScanning = "DOCUMENT_SCANNING"
	// CodeDocumentsNotAvailable is returned for bookings that were never paid.
	CodeDocumentsNotAvailable = "DOCUMENTS_NOT_AVAILABLE"
	// CodeDocumentsReadOnly is returned for uploads after sharing closed.
	CodeDocumentsReadOnly = "DOCUMENTS_READ_ONLY"
	// CodeDocumentLimit is returned when a booking has too many documents.
	CodeDocumentLimit = "DOCUMENT_LIMIT_REACHED"
)

// Codes lists the module's error codes.
var Codes = []string{CodeInvalidDocument, CodeDocumentBlocked, CodeDocumentScanning,
	CodeDocumentsNotAvailable, CodeDocumentsReadOnly, CodeDocumentLimit}

func errInvalid(msg string) *response.Error {
	return response.NewError(http.StatusUnprocessableEntity, CodeInvalidDocument, msg)
}

// Bookings provides booking facts (bookings module).
type Bookings interface {
	FactsFor(ctx context.Context, ids []uuid.UUID) (map[uuid.UUID]*bookings.Facts, error)
}

// Lawyers maps lawyer profiles to users and names (lawyers module).
type Lawyers interface {
	ProfileIDForUser(ctx context.Context, userID uuid.UUID) (*uuid.UUID, error)
	DisplayNames(ctx context.Context, profileIDs []uuid.UUID) (map[uuid.UUID]string, error)
}

// People provides client names (users module).
type People interface {
	DisplayNames(ctx context.Context, userIDs []uuid.UUID) (map[uuid.UUID]string, error)
}

// Options are the module's collaborators. Without Bookings the booking
// document routes are not registered (the chat attachment API still works).
type Options struct {
	Bookings Bookings
	Lawyers  Lawyers
	People   People
}

// Module is the documents module.
type Module struct {
	deps   module.Deps
	opts   Options
	audit  auditlog.Recorder
	log    *slog.Logger
	window time.Duration
	now    func() time.Time
}

// New constructs the module.
func New(deps module.Deps, opts Options) *Module {
	rec := deps.Audit
	if rec == nil {
		rec = auditlog.Discard{}
	}
	log := deps.Logger
	if log == nil {
		log = slog.New(slog.DiscardHandler)
	}
	window := deps.Config.Chat.Window
	if window <= 0 {
		window = 7 * 24 * time.Hour
	}
	return &Module{deps: deps, opts: opts, audit: rec, log: log, window: window, now: time.Now}
}

// Name implements module.Module.
func (m *Module) Name() string { return Name }

var limitUploadPerUser = ratelimit.Limit{Rate: 30, Burst: 30, Period: time.Hour}

// RegisterRoutes implements module.Module: the booking documents API.
func (m *Module) RegisterRoutes(r chi.Router) {
	if m.deps.Authenticate == nil || m.opts.Bookings == nil {
		return
	}
	w := response.Wrap
	r.Group(func(r chi.Router) {
		r.Use(m.deps.Authenticate, authz.RequireRoles(authz.RoleClient, authz.RoleLawyer))
		upload := r.With()
		if m.deps.Limiter != nil {
			upload = r.With(middleware.RateLimit(m.deps.Limiter, middleware.ByUser("documents-upload", limitUploadPerUser),
				middleware.RateLimitOptions{FailOpen: false}))
		}
		upload.Post("/documents/upload-url", w(m.startBookingUpload))
		r.Post("/documents/{documentID}/complete", w(m.completeBookingUpload))
		r.Get("/bookings/{bookingID}/documents", w(m.listBookingDocuments))
		r.Get("/documents/{documentID}/download-url", w(m.bookingDocumentURL))
		r.Delete("/documents/{documentID}", w(m.deleteBookingDocument))
	})
	r.With(m.deps.Authenticate, authz.RequirePermission("document.read_private")).Get("/admin/documents", w(m.adminListDocuments))
}

// Background intervals.
var (
	cleanupInterval = time.Hour
	rescanInterval  = time.Minute
)

// RunBackground implements module.Background: removes uploads never
// completed, and scans files whose scan could not run at upload time.
func (m *Module) RunBackground(ctx context.Context) {
	cleanup := time.NewTicker(cleanupInterval)
	defer cleanup.Stop()
	rescan := time.NewTicker(rescanInterval)
	defer rescan.Stop()
	for {
		select {
		case <-ctx.Done():
			return
		case <-cleanup.C:
			n, err := m.RemoveAbandoned(ctx)
			switch {
			case err != nil && ctx.Err() == nil:
				m.log.ErrorContext(ctx, "document cleanup failed", "error", err)
			case n > 0:
				m.log.InfoContext(ctx, "abandoned uploads removed", "count", n)
			}
		case <-rescan.C:
			res, err := m.ScanPending(ctx)
			switch {
			case err != nil && ctx.Err() == nil:
				m.log.ErrorContext(ctx, "pending document scan failed", "error", err)
			case res.Clean+res.Blocked > 0:
				m.log.InfoContext(ctx, "pending documents scanned", "clean", res.Clean, "blocked", res.Blocked)
			}
		}
	}
}

// SetNow replaces the module's clock (tests only).
func (m *Module) SetNow(now func() time.Time) { m.now = now }

var (
	_ module.Module     = (*Module)(nil)
	_ module.Background = (*Module)(nil)
)
