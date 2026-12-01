package lawyers

import (
	"bytes"
	"context"
	"crypto/sha256"
	"encoding/json"
	"errors"
	"net/http"
	"path"
	"strings"
	"unicode"

	"github.com/google/uuid"
	"github.com/redis/go-redis/v9"

	"github.com/trilineum/legaladvisory/backend/pkg/antivirus"
	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
	"github.com/trilineum/legaladvisory/backend/pkg/database"
	"github.com/trilineum/legaladvisory/backend/pkg/logger"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/storage"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// Verification documents are stored only in the private object store. The
// database keeps metadata: type, size, SHA-256, original name and status.

type documentUploadRequest struct {
	DocType     string `json:"doc_type" validate:"required,oneof=BAR_ENROLMENT_CERT BAR_ID_CARD GOVT_ID CERT_OF_PRACTICE PHOTO OTHER"`
	ContentType string `json:"content_type" validate:"required,oneof=application/pdf image/jpeg image/png"`
	SizeBytes   int64  `json:"size_bytes" validate:"required,min=1,max=10485760"`
	Filename    string `json:"filename" validate:"required,min=1,max=255"`
}

type pendingDocument struct {
	DocType     string `json:"doc_type"`
	ContentType string `json:"content_type"`
	Filename    string `json:"filename"`
	ProfileID   string `json:"profile_id"`
}

// DocumentUploadView is returned when a document upload is started.
type DocumentUploadView struct {
	UploadID uuid.UUID                `json:"upload_id"`
	Upload   storage.PresignedRequest `json:"upload"`
}

func documentKey(profileID, uploadID uuid.UUID) string {
	return "lawyer-documents/" + profileID.String() + "/" + uploadID.String()
}

func uploadStateKey(userID, uploadID uuid.UUID) string {
	return documentUploadPrefix + userID.String() + ":" + uploadID.String()
}

func (m *Module) listDocuments(w http.ResponseWriter, r *http.Request) error {
	_, prof, err := m.own(r.Context(), false)
	if err != nil {
		return err
	}
	docs, err := m.store.documents(r.Context(), prof.ID, false)
	if err != nil {
		return err
	}
	if docs == nil {
		docs = []Document{}
	}
	response.OK(w, map[string]any{"items": docs}, "")
	return nil
}

func (m *Module) startDocumentUpload(w http.ResponseWriter, r *http.Request) error {
	p, prof, err := m.own(r.Context(), false)
	if err != nil {
		return err
	}
	if err := editableErr(prof.Status, StepDocuments); err != nil {
		return err
	}
	if !m.storage.Available() {
		return response.Unavailable("Document uploads are not available right now.")
	}
	var in documentUploadRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	name, ok := cleanFilename(in.Filename)
	if !ok {
		return response.Validation([]response.FieldError{{Field: "filename", Code: "filename", Message: "is not a valid file name"}})
	}
	uploadID, err := uuid.NewV7()
	if err != nil {
		return err
	}
	req, err := m.storage.PresignUpload(r.Context(), storage.UploadInput{
		Key: documentKey(prof.ID, uploadID), ContentType: in.ContentType, SizeBytes: in.SizeBytes,
		TTL: documentUploadTTL, MaxBytes: maxDocumentBytes,
	})
	if err != nil {
		return err
	}
	state, _ := json.Marshal(pendingDocument{DocType: in.DocType, ContentType: in.ContentType, Filename: name, ProfileID: prof.ID.String()})
	if err := m.rdb.Set(r.Context(), uploadStateKey(p.UserID, uploadID), state, documentUploadTTL).Err(); err != nil {
		return err
	}
	response.Created(w, DocumentUploadView{UploadID: uploadID, Upload: req},
		"Upload the file with the returned URL, then call /lawyer/documents/complete.")
	return nil
}

type documentCompleteRequest struct {
	UploadID string `json:"upload_id" validate:"required,uuid"`
}

func (m *Module) completeDocumentUpload(w http.ResponseWriter, r *http.Request) error {
	p, prof, err := m.own(r.Context(), false)
	if err != nil {
		return err
	}
	if err := editableErr(prof.Status, StepDocuments); err != nil {
		return err
	}
	var in documentCompleteRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	uploadID, _ := uuid.Parse(in.UploadID)
	// Upload state is keyed by the caller's user ID: another user's upload
	// ID is not found.
	raw, err := m.rdb.GetDel(r.Context(), uploadStateKey(p.UserID, uploadID)).Bytes()
	if errors.Is(err, redis.Nil) {
		return response.NotFound()
	}
	if err != nil {
		return err
	}
	var pending pendingDocument
	if err := json.Unmarshal(raw, &pending); err != nil || pending.ProfileID != prof.ID.String() {
		return response.NotFound()
	}
	key := documentKey(prof.ID, uploadID)

	data, info, err := m.storage.Get(r.Context(), key, maxDocumentBytes)
	switch {
	case errors.Is(err, storage.ErrNotFound):
		return errInvalidDocument("No uploaded file was found. Upload the file, then try again.")
	case errors.Is(err, storage.ErrTooLarge):
		_ = m.storage.Delete(context.WithoutCancel(r.Context()), key)
		return errInvalidDocument("The file must be 10 MB or smaller.")
	case err != nil:
		return err
	}
	if !bytes.HasPrefix(data, documentMIME[pending.ContentType]) {
		_ = m.storage.Delete(context.WithoutCancel(r.Context()), key)
		return errInvalidDocument("The file content does not match its declared type (PDF, JPEG or PNG).")
	}
	if err := m.scanDocument(r.Context(), p.UserID, key, data); err != nil {
		return err
	}
	sum := sha256.Sum256(data)

	var doc *Document
	var obsoleteKeys []string
	err = m.deps.Tx.WithTx(r.Context(), func(ctx context.Context) error {
		locked, err := m.store.profileByID(ctx, prof.ID, true)
		if err != nil {
			return err
		}
		if err := editableErr(locked.Status, StepDocuments); err != nil {
			return err
		}
		if pending.DocType == "OTHER" {
			var others int
			if err := m.store.db(ctx).QueryRow(ctx, `SELECT count(*) FROM lawyer_documents WHERE lawyer_id = $1 AND doc_type = 'OTHER' AND status = 'AVAILABLE'`, prof.ID).Scan(&others); err != nil {
				return err
			}
			if others >= maxOtherDocuments {
				return response.Conflict(CodeDocumentLimit, "You can upload at most 5 additional documents.")
			}
		} else {
			// Supersede the current document of this type.
			if obsoleteKeys, err = m.supersede(ctx, prof.ID, pending.DocType); err != nil {
				return err
			}
		}
		id, err := uuid.NewV7()
		if err != nil {
			return err
		}
		if err := m.store.exec(ctx, `
			INSERT INTO lawyer_documents (id, lawyer_id, doc_type, object_key, mime_type, size_bytes, sha256, status, original_filename)
			VALUES ($1, $2, $3, $4, $5, $6, $7, 'AVAILABLE', $8)`,
			id, prof.ID, pending.DocType, key, pending.ContentType, info.SizeBytes, sum[:], pending.Filename); err != nil {
			return err
		}
		if doc, err = m.store.document(ctx, prof.ID, id, false); err != nil {
			return err
		}
		if err := m.audit.Record(ctx, auditlog.Entry{Action: "lawyer.document.uploaded", ActorID: auditlog.ID(p.UserID),
			ActorRoles: roleNames(p), ResourceType: "lawyer_document", ResourceID: auditlog.ID(id),
			Changes: map[string]any{"doc_type": pending.DocType, "size_bytes": info.SizeBytes}}); err != nil {
			return err
		}
		return m.OnboardingChanged(ctx, prof.ID)
	})
	if err != nil {
		_ = m.storage.Delete(context.WithoutCancel(r.Context()), key)
		return err
	}
	for _, k := range obsoleteKeys {
		_ = m.storage.Delete(context.WithoutCancel(r.Context()), k)
	}
	response.OK(w, doc, "Document uploaded.")
	return nil
}

// supersede retires the current document of a type. Documents that were
// part of a submitted verification are kept as evidence; others are deleted
// and their objects returned for removal after commit.
func (m *Module) supersede(ctx context.Context, profileID uuid.UUID, docType string) ([]string, error) {
	rows, err := m.store.db(ctx).Query(ctx, `
		UPDATE lawyer_documents
		   SET status = CASE WHEN verification_id IS NULL THEN 'DELETED' ELSE 'SUPERSEDED' END
		 WHERE lawyer_id = $1 AND doc_type = $2 AND status IN ('UPLOADED', 'SCANNING', 'AVAILABLE')
		RETURNING object_key, verification_id IS NULL`, profileID, docType)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	var keys []string
	for rows.Next() {
		var key string
		var deletable bool
		if err := rows.Scan(&key, &deletable); err != nil {
			return nil, err
		}
		if deletable {
			keys = append(keys, key)
		}
	}
	return keys, rows.Err()
}

func (m *Module) ownDocumentURL(w http.ResponseWriter, r *http.Request) error {
	_, prof, err := m.own(r.Context(), false)
	if err != nil {
		return err
	}
	docID, err := validator.PathUUID(r, "documentID")
	if err != nil {
		return err
	}
	doc, err := m.store.document(r.Context(), prof.ID, docID, false)
	if err != nil {
		return err
	}
	if doc == nil {
		return response.NotFound()
	}
	return m.writeDocumentURL(w, r, doc)
}

func (m *Module) writeDocumentURL(w http.ResponseWriter, r *http.Request, doc *Document) error {
	if !m.storage.Available() {
		return response.Unavailable("Documents are not available right now.")
	}
	name := ""
	if doc.OriginalFilename != nil {
		name = *doc.OriginalFilename
	}
	req, err := m.storage.PresignDownload(r.Context(), storage.DownloadInput{Key: doc.objectKey, Filename: name, TTL: documentURLTTL})
	if err != nil {
		return err
	}
	response.OK(w, req, "")
	return nil
}

func (m *Module) deleteDocument(w http.ResponseWriter, r *http.Request) error {
	docID, err := validator.PathUUID(r, "documentID")
	if err != nil {
		return err
	}
	var objectToDelete string
	err = m.deps.Tx.WithTx(r.Context(), func(ctx context.Context) error {
		p, prof, err := m.own(ctx, true)
		if err != nil {
			return err
		}
		if err := editableErr(prof.Status, StepDocuments); err != nil {
			return err
		}
		doc, err := m.store.document(ctx, prof.ID, docID, true)
		if err != nil {
			return err
		}
		if doc == nil || doc.Status == "SUPERSEDED" {
			return response.NotFound()
		}
		status := "DELETED"
		if doc.VerificationID != nil {
			status = "SUPERSEDED" // submitted evidence is retained for the review history
		} else {
			objectToDelete = doc.objectKey
		}
		if err := m.store.exec(ctx, `UPDATE lawyer_documents SET status = $2 WHERE id = $1`, doc.ID, status); err != nil {
			return err
		}
		if err := m.audit.Record(ctx, auditlog.Entry{Action: "lawyer.document.deleted", ActorID: auditlog.ID(p.UserID),
			ActorRoles: roleNames(p), ResourceType: "lawyer_document", ResourceID: auditlog.ID(doc.ID)}); err != nil {
			return err
		}
		return m.OnboardingChanged(ctx, prof.ID)
	})
	if err != nil {
		return err
	}
	if objectToDelete != "" {
		_ = m.storage.Delete(context.WithoutCancel(r.Context()), objectToDelete)
	}
	response.OK(w, nil, "Document removed.")
	return nil
}

// cleanFilename keeps the base name, strips control characters and rejects
// path tricks. The name is only ever used for display and downloads.
func cleanFilename(name string) (string, bool) {
	name = path.Base(strings.ReplaceAll(strings.TrimSpace(name), "\\", "/"))
	name = strings.Map(func(r rune) rune {
		if unicode.IsControl(r) || r == '"' {
			return -1
		}
		return r
	}, name)
	if name == "" || name == "." || name == ".." || name == "/" || len(name) > 255 {
		return "", false
	}
	return name, true
}

func isUnique(err error) bool { return database.IsSQLState(err, database.SQLStateUniqueViolation) }

// scanDocument checks a verification document for malware before it is
// recorded. Unlike booking documents there is no pending state here, so the
// upload fails closed: if the scanner cannot be reached the file is removed
// and the lawyer is asked to try again. Without a scanner (development
// only) nothing is scanned.
func (m *Module) scanDocument(ctx context.Context, userID uuid.UUID, key string, data []byte) error {
	s := m.deps.Scanner
	if s == nil {
		return nil
	}
	v, err := s.Scan(ctx, data)
	if err != nil {
		_ = m.storage.Delete(context.WithoutCancel(ctx), key)
		logger.FromContext(ctx).WarnContext(ctx, "verification document not scanned", "scanner", s.Name(), "error", err)
		return response.Unavailable("The file could not be checked right now. Please try again in a minute.")
	}
	if !v.Clean {
		_ = m.storage.Delete(context.WithoutCancel(ctx), key)
		logger.FromContext(ctx).WarnContext(ctx, "verification document blocked", "user_id", userID.String(), "signature", antivirus.CleanSignature(v.Signature))
		if err := m.audit.Record(ctx, auditlog.Entry{Action: "lawyer.document.blocked", Outcome: auditlog.Failure,
			ActorID: auditlog.ID(userID), ResourceType: "lawyer_document",
			Changes: map[string]any{"scan_result": "INFECTED:" + s.Name() + ":" + antivirus.CleanSignature(v.Signature)}}); err != nil {
			return err
		}
		return response.NewError(http.StatusUnprocessableEntity, CodeDocumentBlocked, "This file was blocked by the virus scan and cannot be used.")
	}
	return nil
}
