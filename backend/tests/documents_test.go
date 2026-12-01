//go:build integration

package tests

import (
	"bytes"
	"context"
	"fmt"
	"io"
	"net/http"
	"strings"
	"sync/atomic"
	"testing"
	"time"

	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/internal/config"
	"github.com/trilineum/legaladvisory/backend/internal/documents"
	"github.com/trilineum/legaladvisory/backend/internal/module"
	"github.com/trilineum/legaladvisory/backend/pkg/antivirus"
	"github.com/trilineum/legaladvisory/backend/pkg/storage"
)

// ---------------------------------------------------------------------------
// helpers
// ---------------------------------------------------------------------------

// eicarPDF is a "PDF" carrying the EICAR antivirus test string (harmless).
func eicarPDF() []byte {
	return []byte("%PDF-1.7\n" + `X5O!P%@AP[4\PZX54(P^)7CC)7}$EICAR-STANDARD-ANTIVIRUS-TEST-FILE!$H+H*`)
}

// switchScanner is a scanner the test can take down and bring back.
type switchScanner struct {
	inner antivirus.Scanner
	down  atomic.Bool
}

func (s *switchScanner) Name() string { return s.inner.Name() }

func (s *switchScanner) Scan(ctx context.Context, data []byte) (antivirus.Verdict, error) {
	if s.down.Load() {
		return antivirus.Verdict{}, fmt.Errorf("%w: test scanner is down", antivirus.ErrUnavailable)
	}
	return s.inner.Scan(ctx, data)
}

// docEnv is an environment with MinIO and a fake clamd behind a switch.
func docEnv(t *testing.T) (*authEnv, *switchScanner, *antivirus.FakeClamd) {
	t.Helper()
	st := minioStorage(t)
	clamd := antivirus.StartFakeClamd(t)
	sc := &switchScanner{inner: antivirus.NewClamAV(clamd.Addr(), 5*time.Second)}
	e := buildEnvWith(t, nil, st, func(_ *config.Config, d *module.Deps) { d.Scanner = sc })
	return e, sc, clamd
}

func (e *authEnv) documentsModule() *documents.Module {
	e.t.Helper()
	for _, m := range e.modules {
		if d, ok := m.(*documents.Module); ok {
			return d
		}
	}
	e.t.Fatal("documents module not found")
	return nil
}

type sharedDoc struct {
	ID          uuid.UUID `json:"id"`
	Filename    string    `json:"filename"`
	ContentType string    `json:"content_type"`
	SizeBytes   int64     `json:"size_bytes"`
	Status      string    `json:"status"`
	CanDelete   bool      `json:"can_delete"`
	UploadedBy  struct {
		Role string `json:"role"`
		Name string `json:"name"`
		IsMe bool   `json:"is_me"`
	} `json:"uploaded_by"`
}

type docList struct {
	Items          []sharedDoc `json:"items"`
	CanUpload      bool        `json:"can_upload"`
	ReadOnlyReason *string     `json:"read_only_reason"`
	Limits         struct {
		MaxBytes     int64 `json:"max_bytes"`
		MaxDocuments int   `json:"max_documents"`
	} `json:"limits"`
}

func (e *authEnv) startDoc(token string, booking uuid.UUID, contentType string, size int, name string) apiResponse {
	e.t.Helper()
	return e.call(http.MethodPost, "/api/v1/documents/upload-url", token, map[string]any{
		"booking_id": booking, "content_type": contentType, "size_bytes": size, "filename": name,
	})
}

// shareDoc runs start → direct upload → complete and returns the complete response.
func (e *authEnv) shareDoc(token string, booking uuid.UUID, contentType, name string, body []byte) (uuid.UUID, apiResponse) {
	e.t.Helper()
	r := e.startDoc(token, booking, contentType, len(body), name)
	expectStatus(e.t, r, http.StatusCreated, "")
	var up attachmentUpload
	r.decode(e.t, &up)
	if code := uploadTo(e.t, avatarUpload{UploadID: up.DocumentID, Upload: up.Upload}, body); code != http.StatusOK {
		e.t.Fatalf("direct upload status %d", code)
	}
	return up.DocumentID, e.call(http.MethodPost, "/api/v1/documents/"+up.DocumentID.String()+"/complete", token, nil)
}

func (e *authEnv) docs(token string, booking uuid.UUID) docList {
	e.t.Helper()
	r := e.call(http.MethodGet, "/api/v1/bookings/"+booking.String()+"/documents", token, nil)
	expectStatus(e.t, r, http.StatusOK, "")
	var l docList
	r.decode(e.t, &l)
	return l
}

func docRow(t *testing.T, id uuid.UUID) (status string, scan *string, name, key string) {
	t.Helper()
	if err := requireDB(t).QueryRow(context.Background(),
		`SELECT status, scan_result, original_filename, object_key FROM documents WHERE id = $1`, id).Scan(&status, &scan, &name, &key); err != nil {
		t.Fatal(err)
	}
	return status, scan, name, key
}

func accessActions(t *testing.T, id uuid.UUID) string {
	t.Helper()
	rows, err := requireDB(t).Query(context.Background(), `SELECT action FROM document_access_logs WHERE document_id = $1 ORDER BY created_at, id`, id)
	if err != nil {
		t.Fatal(err)
	}
	defer rows.Close()
	var out []string
	for rows.Next() {
		var a string
		_ = rows.Scan(&a)
		out = append(out, a)
	}
	return strings.Join(out, ",")
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

func TestBookingDocumentsLifecycle(t *testing.T) {
	e, _, clamd := docEnv(t)
	p := e.parties()
	st := minioStorage(t)

	// No payment, no documents.
	unpaid := e.book(p.clientTok, p.lawyer.Services[0], at10(p.slotDay, 9, 0))
	expectStatus(t, e.call(http.MethodGet, "/api/v1/bookings/"+unpaid.ID.String()+"/documents", p.clientTok, nil),
		http.StatusConflict, documents.CodeDocumentsNotAvailable)
	expectStatus(t, e.startDoc(p.clientTok, unpaid.ID, "application/pdf", 10, "a.pdf"), http.StatusConflict, documents.CodeDocumentsNotAvailable)

	b := e.paidBooking(p, 10)
	if l := e.docs(p.clientTok, b.ID); !l.CanUpload || len(l.Items) != 0 || l.Limits.MaxBytes != 10<<20 || l.Limits.MaxDocuments != 50 {
		t.Fatalf("empty list = %+v", l)
	}

	// Upload: a hostile file name is cleaned; the key never contains it.
	pdf := pdfBytes("lease agreement")
	id, r := e.shareDoc(p.clientTok, b.ID, "application/pdf", "../../Lease\u202Etxt.exe", pdf)
	expectStatus(t, r, http.StatusOK, "")
	var d sharedDoc
	r.decode(t, &d)
	if d.Status != "AVAILABLE" || d.Filename != "Leasetxt.pdf" || !d.CanDelete || !d.UploadedBy.IsMe || d.UploadedBy.Role != "CLIENT" {
		t.Fatalf("completed = %+v", d)
	}
	status, scan, name, key := docRow(t, id)
	if status != "AVAILABLE" || scan == nil || *scan != "CLEAN:clamav" || name != "Leasetxt.pdf" {
		t.Fatalf("row = %s %v %s", status, scan, name)
	}
	if key != "bookings/"+b.ID.String()+"/booking/"+id.String() || strings.Contains(key, "..") || strings.Contains(strings.ToLower(key), "lease") {
		t.Fatalf("object key %q", key)
	}
	if clamd.Scans() != 1 || !bytes.Equal(clamd.Received(), pdf) {
		t.Fatalf("scanner saw %d scans", clamd.Scans())
	}
	var sha []byte
	_ = requireDB(t).QueryRow(context.Background(), `SELECT sha256 FROM documents WHERE id = $1`, id).Scan(&sha)
	if len(sha) != 32 {
		t.Fatal("SHA-256 not recorded")
	}
	// Completing again returns the same document.
	expectStatus(t, e.call(http.MethodPost, "/api/v1/documents/"+id.String()+"/complete", p.clientTok, nil), http.StatusOK, "")

	// The lawyer sees it, downloads it, but cannot delete it.
	l := e.docs(p.lawyerTok, b.ID)
	if len(l.Items) != 1 || l.Items[0].CanDelete || l.Items[0].UploadedBy.IsMe || l.Items[0].UploadedBy.Role != "CLIENT" || l.Items[0].UploadedBy.Name == "" {
		t.Fatalf("lawyer list = %+v", l.Items)
	}
	r = e.call(http.MethodGet, "/api/v1/documents/"+id.String()+"/download-url", p.lawyerTok, nil)
	expectStatus(t, r, http.StatusOK, "")
	var link struct {
		URL       string    `json:"url"`
		ExpiresAt time.Time `json:"expires_at"`
	}
	r.decode(t, &link)
	if until := time.Until(link.ExpiresAt); until <= 0 || until > 5*time.Minute+5*time.Second {
		t.Fatalf("download link lifetime %v", until)
	}
	resp, err := http.Get(link.URL)
	if err != nil {
		t.Fatal(err)
	}
	got, _ := io.ReadAll(resp.Body)
	_ = resp.Body.Close()
	if resp.StatusCode != 200 || !bytes.Equal(got, pdf) || resp.Header.Get("Content-Type") != "application/pdf" ||
		!strings.HasPrefix(resp.Header.Get("Content-Disposition"), "attachment") {
		t.Fatalf("download %d %q %q", resp.StatusCode, resp.Header.Get("Content-Type"), resp.Header.Get("Content-Disposition"))
	}
	// The bucket itself is private: the object is not readable without a signature.
	plain := strings.SplitN(link.URL, "?", 2)[0]
	if pr, err := http.Get(plain); err == nil {
		_ = pr.Body.Close()
		if pr.StatusCode == 200 {
			t.Fatal("the object is publicly readable")
		}
	}
	expectStatus(t, e.call(http.MethodDelete, "/api/v1/documents/"+id.String(), p.lawyerTok, nil), http.StatusForbidden, "FORBIDDEN")

	// Strangers and staff cannot reach it at all.
	staffTok, _ := e.staffToken("SUPPORT")
	for _, tok := range []string{p.otherTok, p.otherLawyer} {
		expectStatus(t, e.call(http.MethodGet, "/api/v1/bookings/"+b.ID.String()+"/documents", tok, nil), http.StatusNotFound, "NOT_FOUND")
		expectStatus(t, e.call(http.MethodGet, "/api/v1/documents/"+id.String()+"/download-url", tok, nil), http.StatusNotFound, "NOT_FOUND")
		expectStatus(t, e.call(http.MethodPost, "/api/v1/documents/"+id.String()+"/complete", tok, nil), http.StatusNotFound, "NOT_FOUND")
		expectStatus(t, e.call(http.MethodDelete, "/api/v1/documents/"+id.String(), tok, nil), http.StatusNotFound, "NOT_FOUND")
		expectStatus(t, e.startDoc(tok, b.ID, "application/pdf", 10, "x.pdf"), http.StatusNotFound, "NOT_FOUND")
	}
	expectStatus(t, e.call(http.MethodGet, "/api/v1/documents/"+id.String()+"/download-url", staffTok, nil), http.StatusForbidden, "FORBIDDEN")
	expectStatus(t, e.call(http.MethodGet, "/api/v1/documents/"+id.String()+"/download-url", "", nil), http.StatusUnauthorized, "UNAUTHENTICATED")

	// A chat attachment is not reachable through the documents API.
	c := e.conversationFor(p.clientTok, b.ID)
	att := e.uploadAttachment(p.clientTok, c.ID, "application/pdf", "chat.pdf", pdfBytes("chat"))
	expectStatus(t, e.call(http.MethodGet, "/api/v1/documents/"+att.String()+"/download-url", p.clientTok, nil), http.StatusNotFound, "NOT_FOUND")

	// The uploader deletes it: gone from storage and the list; history kept.
	expectStatus(t, e.call(http.MethodDelete, "/api/v1/documents/"+id.String(), p.clientTok, nil), http.StatusOK, "")
	if _, err := st.Head(context.Background(), key); err == nil {
		t.Fatal("the object is still in storage")
	}
	if l := e.docs(p.lawyerTok, b.ID); len(l.Items) != 0 {
		t.Fatalf("deleted document still listed: %+v", l.Items)
	}
	expectStatus(t, e.call(http.MethodGet, "/api/v1/documents/"+id.String()+"/download-url", p.clientTok, nil), http.StatusNotFound, "NOT_FOUND")
	if got := accessActions(t, id); got != "UPLOAD_URL_ISSUED,DOWNLOAD_URL_ISSUED,DELETED" {
		t.Fatalf("access log = %s", got)
	}
	if auditCount(t, "document.uploaded", id) != 1 || auditCount(t, "document.deleted", id) != 1 {
		t.Fatal("upload and deletion are not audited")
	}
}

func TestBookingDocumentValidation(t *testing.T) {
	e, _, _ := docEnv(t)
	p := e.parties()
	b := e.paidBooking(p, 10)

	for name, r := range map[string]apiResponse{
		"executable": e.startDoc(p.clientTok, b.ID, "application/x-msdownload", 100, "setup.exe"),
		"word":       e.startDoc(p.clientTok, b.ID, "application/vnd.openxmlformats-officedocument.wordprocessingml.document", 100, "a.docx"),
		"html":       e.startDoc(p.clientTok, b.ID, "text/html", 100, "a.html"),
		"too large":  e.startDoc(p.clientTok, b.ID, "application/pdf", 10<<20+1, "a.pdf"),
		"empty":      e.startDoc(p.clientTok, b.ID, "application/pdf", 0, "a.pdf"),
		"bad name":   e.startDoc(p.clientTok, b.ID, "application/pdf", 100, "../.."),
		"bad id":     e.call(http.MethodPost, "/api/v1/documents/upload-url", p.clientTok, map[string]any{"booking_id": "x", "content_type": "application/pdf", "size_bytes": 1, "filename": "a.pdf"}),
	} {
		if r.Status != http.StatusUnprocessableEntity {
			t.Errorf("%s: status %d %s", name, r.Status, r.Raw)
		}
	}

	// The content must match the declared type; a mismatch is deleted.
	fake, r := e.shareDoc(p.clientTok, b.ID, "image/png", "photo.png", pdfBytes("not an image"))
	expectStatus(t, r, http.StatusUnprocessableEntity, documents.CodeInvalidDocument)
	if status, _, _, _ := docRow(t, fake); status != "DELETED" {
		t.Fatalf("mismatched upload status %s", status)
	}
	// Completing before uploading.
	r = e.startDoc(p.clientTok, b.ID, "application/pdf", 50, "later.pdf")
	var up attachmentUpload
	r.decode(t, &up)
	expectStatus(t, e.call(http.MethodPost, "/api/v1/documents/"+up.DocumentID.String()+"/complete", p.clientTok, nil),
		http.StatusUnprocessableEntity, documents.CodeInvalidDocument)
	// Only the uploader can complete an upload, and it is invisible to the other party.
	expectStatus(t, e.call(http.MethodPost, "/api/v1/documents/"+up.DocumentID.String()+"/complete", p.lawyerTok, nil), http.StatusNotFound, "NOT_FOUND")
	if l := e.docs(p.lawyerTok, b.ID); len(l.Items) != 0 {
		t.Fatalf("pending upload visible: %+v", l.Items)
	}
	// The presigned upload is signed for the declared length.
	r = e.startDoc(p.clientTok, b.ID, "application/pdf", 20, "short.pdf")
	r.decode(t, &up)
	if code := uploadTo(t, avatarUpload{UploadID: up.DocumentID, Upload: up.Upload}, pdfBytes(strings.Repeat("x", 200))); code == http.StatusOK {
		t.Fatal("a larger body than declared was accepted by storage")
	}

	// At most 50 documents per booking.
	db := requireDB(t)
	for i := range documents.MaxPerBooking {
		mustExec(t, db, `INSERT INTO documents (owner_id, context, booking_id, object_key, original_filename, mime_type, size_bytes, status)
			VALUES ($1, 'BOOKING', $2, $3, 'x.pdf', 'application/pdf', 10, 'AVAILABLE')`,
			p.clientID, b.ID, fmt.Sprintf("bookings/%s/booking/fill-%02d-%s", b.ID, i, uuid.NewString()))
	}
	expectStatus(t, e.startDoc(p.lawyerTok, b.ID, "application/pdf", 10, "one-more.pdf"), http.StatusConflict, documents.CodeDocumentLimit)
}

func TestBookingDocumentMalwareScanning(t *testing.T) {
	e, sc, _ := docEnv(t)
	p := e.parties()
	b := e.paidBooking(p, 10)
	st := minioStorage(t)

	// A threat is quarantined: blocked, object deleted, logged and audited.
	bad, r := e.shareDoc(p.clientTok, b.ID, "application/pdf", "invoice.pdf", eicarPDF())
	expectStatus(t, r, http.StatusUnprocessableEntity, documents.CodeDocumentBlocked)
	status, scan, _, key := docRow(t, bad)
	if status != "QUARANTINED" || scan == nil || *scan != "INFECTED:clamav:Eicar-Test-Signature" {
		t.Fatalf("quarantined row = %s %v", status, scan)
	}
	if _, err := st.Head(context.Background(), key); err == nil {
		t.Fatal("the infected object was kept")
	}
	if got := accessActions(t, bad); got != "UPLOAD_URL_ISSUED,QUARANTINED" {
		t.Fatalf("access log = %s", got)
	}
	if auditCount(t, "document.quarantined", bad) != 1 {
		t.Fatal("quarantine not audited")
	}
	// The uploader sees it blocked; the other party never sees it.
	if l := e.docs(p.clientTok, b.ID); len(l.Items) != 1 || l.Items[0].Status != "QUARANTINED" {
		t.Fatalf("owner list = %+v", l.Items)
	}
	if l := e.docs(p.lawyerTok, b.ID); len(l.Items) != 0 {
		t.Fatalf("other party sees a quarantined file: %+v", l.Items)
	}
	expectStatus(t, e.call(http.MethodGet, "/api/v1/documents/"+bad.String()+"/download-url", p.clientTok, nil),
		http.StatusUnprocessableEntity, documents.CodeDocumentBlocked)

	// Scanner down: the file waits in SCANNING and cannot be downloaded.
	sc.down.Store(true)
	pdf := pdfBytes("statement")
	waiting, r := e.shareDoc(p.lawyerTok, b.ID, "application/pdf", "statement.pdf", pdf)
	expectStatus(t, r, http.StatusOK, "")
	var d sharedDoc
	r.decode(t, &d)
	if d.Status != "SCANNING" {
		t.Fatalf("status while the scanner is down = %s", d.Status)
	}
	expectStatus(t, e.call(http.MethodGet, "/api/v1/documents/"+waiting.String()+"/download-url", p.lawyerTok, nil),
		http.StatusConflict, documents.CodeDocumentScanning)
	if l := e.docs(p.clientTok, b.ID); len(l.Items) != 1 { // only the client's own quarantined file
		t.Fatalf("client sees an unscanned file: %+v", l.Items)
	}
	// The background pass leaves it while the scanner is still down…
	res, err := e.documentsModule().ScanPending(context.Background())
	if err != nil || res.Waiting == 0 {
		t.Fatalf("pending pass while down: %+v %v", res, err)
	}
	// …and makes it available once it is back.
	sc.down.Store(false)
	if res, err = e.documentsModule().ScanPending(context.Background()); err != nil || res.Clean < 1 {
		t.Fatalf("pending pass: %+v %v", res, err)
	}
	if status, scan, _, _ := docRow(t, waiting); status != "AVAILABLE" || *scan != "CLEAN:clamav" {
		t.Fatalf("after rescanning: %s %v", status, scan)
	}
	expectStatus(t, e.call(http.MethodGet, "/api/v1/documents/"+waiting.String()+"/download-url", p.clientTok, nil), http.StatusOK, "")

	// Chat attachments go through the same scan.
	c := e.conversationFor(p.clientTok, b.ID)
	infected := e.uploadAttachment(p.clientTok, c.ID, "application/pdf", "x.pdf", eicarPDF())
	expectStatus(t, e.sendDocument(p.clientTok, c.ID, infected, ""), http.StatusUnprocessableEntity, documents.CodeDocumentBlocked)
	sc.down.Store(true)
	pending := e.uploadAttachment(p.clientTok, c.ID, "application/pdf", "y.pdf", pdfBytes("y"))
	expectStatus(t, e.sendDocument(p.clientTok, c.ID, pending, ""), http.StatusConflict, documents.CodeDocumentScanning)
	sc.down.Store(false)
	if _, err := e.documentsModule().ScanPending(context.Background()); err != nil {
		t.Fatal(err)
	}
	expectStatus(t, e.sendDocument(p.clientTok, c.ID, pending, ""), http.StatusCreated, "")
}

func TestLawyerVerificationDocumentsAreScanned(t *testing.T) {
	e, sc, _ := docEnv(t)
	// A newly registered (DRAFT) lawyer may upload verification documents.
	tok := e.register("lawyer", newPhone(), newEmail()).AccessToken
	expectStatus(t, e.uploadDocument(tok, "GOVT_ID", "application/pdf", eicarPDF()), http.StatusUnprocessableEntity, "DOCUMENT_BLOCKED")
	sc.down.Store(true)
	expectStatus(t, e.uploadDocument(tok, "GOVT_ID", "application/pdf", pdfBytes("id")), http.StatusServiceUnavailable, "SERVICE_UNAVAILABLE")
	sc.down.Store(false)
	expectStatus(t, e.uploadDocument(tok, "GOVT_ID", "application/pdf", pdfBytes("id")), http.StatusOK, "")
}

func TestBookingDocumentsAfterTheBooking(t *testing.T) {
	e, _, _ := docEnv(t)
	p := e.parties()
	b := e.paidBooking(p, 10)
	id, r := e.shareDoc(p.lawyerTok, b.ID, "image/jpeg", "whiteboard.jpg", jpegBytes())
	expectStatus(t, r, http.StatusOK, "")

	expectStatus(t, e.action(p.clientTok, b.ID, "cancel", nil), http.StatusOK, "")
	l := e.docs(p.clientTok, b.ID)
	if l.CanUpload || l.ReadOnlyReason == nil || len(l.Items) != 1 {
		t.Fatalf("after cancellation: %+v", l)
	}
	expectStatus(t, e.startDoc(p.clientTok, b.ID, "application/pdf", 10, "late.pdf"), http.StatusConflict, documents.CodeDocumentsReadOnly)
	// Still downloadable, and the owner can still remove it.
	r = e.call(http.MethodGet, "/api/v1/documents/"+id.String()+"/download-url", p.clientTok, nil)
	expectStatus(t, r, http.StatusOK, "")
	var link struct {
		URL string `json:"url"`
	}
	r.decode(t, &link)
	resp, err := http.Get(link.URL)
	if err != nil {
		t.Fatal(err)
	}
	_ = resp.Body.Close()
	if resp.Header.Get("Content-Type") != "image/jpeg" || !strings.HasPrefix(resp.Header.Get("Content-Disposition"), "inline") {
		t.Fatalf("image served as %q %q", resp.Header.Get("Content-Type"), resp.Header.Get("Content-Disposition"))
	}
	expectStatus(t, e.call(http.MethodDelete, "/api/v1/documents/"+id.String(), p.lawyerTok, nil), http.StatusOK, "")

	// Uploads started and never completed are removed after a day.
	b2 := e.paidBooking(p, 12)
	r = e.startDoc(p.clientTok, b2.ID, "application/pdf", 10, "never.pdf")
	var up attachmentUpload
	r.decode(t, &up)
	dm := e.documentsModule()
	dm.SetNow(func() time.Time { return time.Now().Add(25 * time.Hour) })
	if n, err := dm.RemoveAbandoned(context.Background()); err != nil || n < 1 {
		t.Fatalf("abandoned cleanup: %d %v", n, err)
	}
	if status, _, _, _ := docRow(t, up.DocumentID); status != "DELETED" {
		t.Fatalf("abandoned upload status %s", status)
	}
}

// jpegBytes is the smallest JPEG header the type check accepts.
func jpegBytes() []byte {
	return append([]byte{0xFF, 0xD8, 0xFF, 0xE0}, bytes.Repeat([]byte{0}, 60)...)
}

var _ storage.ObjectStorage = (*storage.S3)(nil)
