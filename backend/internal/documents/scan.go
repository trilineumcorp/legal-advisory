package documents

import (
	"context"
	"errors"

	"github.com/trilineum/legaladvisory/backend/pkg/antivirus"
	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
	"github.com/trilineum/legaladvisory/backend/pkg/storage"
)

// Scan results stored in documents.scan_result.
const (
	scanNotScanned = "NOT_SCANNED" // scanning disabled (development only)
	scanClean      = "CLEAN"
	scanInfected   = "INFECTED"
)

// scanOutcome is what to record after scanning a file.
type scanOutcome struct {
	status  string  // AVAILABLE or SCANNING
	result  *string // scan_result; nil while the scan is pending
	blocked bool    // a threat was found: quarantine
}

// scan runs the configured scanner. Without a scanner (development only,
// enforced by configuration) files are made available marked NOT_SCANNED.
// When the scanner cannot be reached the file waits in SCANNING; it is
// never treated as clean.
func (m *Module) scan(ctx context.Context, d *Document, data []byte) scanOutcome {
	s := m.deps.Scanner
	if s == nil {
		r := scanNotScanned
		return scanOutcome{status: StatusAvailable, result: &r}
	}
	v, err := s.Scan(ctx, data)
	if err != nil {
		// IDs and the cause only: never the file name or content.
		m.log.WarnContext(ctx, "document scan deferred", "document_id", d.ID.String(), "scanner", s.Name(), "error", err)
		return scanOutcome{status: StatusScanning}
	}
	if !v.Clean {
		r := scanInfected + ":" + s.Name() + ":" + antivirus.CleanSignature(v.Signature)
		return scanOutcome{blocked: true, result: &r}
	}
	r := scanClean + ":" + s.Name()
	return scanOutcome{status: StatusAvailable, result: &r}
}

// quarantine blocks a file the scanner flagged: the object is deleted, the
// row is kept as QUARANTINED with the threat name, and the event is logged
// and audited.
func (m *Module) quarantine(ctx context.Context, d *Document, result *string) error {
	err := m.deps.Tx.WithTx(ctx, func(ctx context.Context) error {
		tag, err := m.deps.Tx.Conn(ctx).Exec(ctx, `
			UPDATE documents SET status = 'QUARANTINED', scan_result = $2
			 WHERE id = $1 AND status IN ('PENDING_UPLOAD', 'SCANNING')`, d.ID, result)
		if err != nil || tag.RowsAffected() == 0 {
			return err
		}
		if err := m.logAccess(ctx, d.ID, systemActor, "QUARANTINED", ""); err != nil {
			return err
		}
		return m.audit.Record(ctx, auditlog.Entry{Action: "document.quarantined", Outcome: auditlog.Failure,
			ResourceType: "document", ResourceID: auditlog.ID(d.ID),
			Changes: map[string]any{"scan_result": *result, "context": d.Context, "booking_id": d.BookingID, "owner_id": d.OwnerID}})
	})
	if err != nil {
		return err
	}
	m.log.WarnContext(ctx, "document quarantined", "document_id", d.ID.String(), "scan_result", *result)
	_ = m.deps.Storage.Delete(context.WithoutCancel(ctx), d.objectKey)
	return nil
}

// ScanResult counts what one pass of ScanPending did.
type ScanResult struct {
	Clean   int
	Blocked int
	Waiting int
}

// ScanPending scans files that are waiting in SCANNING (the scanner was
// unreachable when they were uploaded). Safe on several instances: rows
// are claimed with SKIP LOCKED, and each update only applies to a row
// still in SCANNING.
func (m *Module) ScanPending(ctx context.Context) (ScanResult, error) {
	var res ScanResult
	if m.deps.Scanner == nil {
		// Scanning was turned off (development): release waiting files.
		tag, err := m.deps.Tx.Conn(ctx).Exec(ctx, `UPDATE documents SET status = 'AVAILABLE', scan_result = $1 WHERE status = 'SCANNING'`, scanNotScanned)
		if err != nil {
			return res, err
		}
		res.Clean = int(tag.RowsAffected())
		return res, nil
	}
	var docs []*Document
	err := m.deps.Tx.WithTx(ctx, func(ctx context.Context) error {
		rows, err := m.deps.Tx.Conn(ctx).Query(ctx, `SELECT `+docCols+` FROM documents
			 WHERE status = 'SCANNING' ORDER BY updated_at LIMIT 20 FOR UPDATE SKIP LOCKED`)
		if err != nil {
			return err
		}
		defer rows.Close()
		for rows.Next() {
			d, err := scanDoc(rows)
			if err != nil {
				return err
			}
			docs = append(docs, d)
		}
		return rows.Err()
	})
	if err != nil {
		return res, err
	}
	for _, d := range docs {
		data, _, err := m.deps.Storage.Get(ctx, d.objectKey, MaxBytes)
		if errors.Is(err, storage.ErrNotFound) {
			res.Waiting++
			continue
		}
		if err != nil {
			return res, err
		}
		out := m.scan(ctx, d, data)
		switch {
		case out.blocked:
			if err := m.quarantine(ctx, d, out.result); err != nil {
				return res, err
			}
			res.Blocked++
		case out.status == StatusAvailable:
			if _, err := m.deps.Tx.Conn(ctx).Exec(ctx, `UPDATE documents SET status = 'AVAILABLE', scan_result = $2
				 WHERE id = $1 AND status = 'SCANNING'`, d.ID, out.result); err != nil {
				return res, err
			}
			res.Clean++
		default:
			res.Waiting++
			// Still unreachable: try the rest next time.
			return res, nil
		}
	}
	return res, nil
}
