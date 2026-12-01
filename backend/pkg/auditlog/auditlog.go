// Package auditlog defines the audit trail contract shared by all modules.
// The implementation (internal/audit) appends to the audit_logs table.
//
// Audit entries must never contain secrets (passwords, OTPs, tokens) or raw
// personal identifiers; use IDs and redacted values only.
package auditlog

import (
	"context"

	"github.com/google/uuid"
)

// Outcomes.
const (
	Success = "SUCCESS"
	Denied  = "DENIED"
	Failure = "FAILURE"
)

// Entry is one audit event.
type Entry struct {
	// Action is a dotted lower-case verb phrase, e.g. "auth.login.failed".
	Action       string
	Outcome      string
	ActorID      *uuid.UUID
	ActorRoles   []string
	ResourceType string
	ResourceID   *uuid.UUID
	Reason       string
	// Changes holds redacted before/after values or context.
	Changes map[string]any
}

// Recorder appends audit entries. When ctx carries a database transaction
// the entry is written inside it, so it commits or rolls back with the change
// it describes.
type Recorder interface {
	Record(ctx context.Context, e Entry) error
}

// Discard is a Recorder that drops entries (tests and tools only).
type Discard struct{}

// Record implements Recorder.
func (Discard) Record(context.Context, Entry) error { return nil }

// ID returns a pointer to id, for optional Entry fields.
func ID(id uuid.UUID) *uuid.UUID { return &id }
