package audit

import (
	"context"
	"encoding/json"
	"fmt"
	"net/netip"

	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
	"github.com/trilineum/legaladvisory/backend/pkg/database"
	"github.com/trilineum/legaladvisory/backend/pkg/middleware"
	"github.com/trilineum/legaladvisory/backend/pkg/requestid"
)

// Recorder writes audit entries to audit_logs.
type Recorder struct {
	tx *database.TxManager
}

// NewRecorder returns a Recorder using tx (joins the transaction in ctx).
func NewRecorder(tx *database.TxManager) *Recorder { return &Recorder{tx: tx} }

var _ auditlog.Recorder = (*Recorder)(nil)

// Record implements auditlog.Recorder. The request ID and client IP are
// taken from the request context.
func (r *Recorder) Record(ctx context.Context, e auditlog.Entry) error {
	if e.Outcome == "" {
		e.Outcome = auditlog.Success
	}
	if e.ActorRoles == nil {
		e.ActorRoles = []string{}
	}
	var changes []byte
	if len(e.Changes) > 0 {
		b, err := json.Marshal(e.Changes)
		if err != nil {
			return fmt.Errorf("audit: encode changes: %w", err)
		}
		changes = b
	}
	var ip *netip.Addr
	if a, err := netip.ParseAddr(middleware.ClientIPFromContext(ctx)); err == nil {
		ip = &a
	}
	var reqID *string
	if id := requestid.FromContext(ctx); id != "" {
		reqID = &id
	}
	var reason *string
	if e.Reason != "" {
		reason = &e.Reason
	}
	var resourceType *string
	if e.ResourceType != "" {
		resourceType = &e.ResourceType
	}

	_, err := r.tx.Conn(ctx).Exec(ctx, `
		INSERT INTO audit_logs (actor_id, actor_roles, actor_ip, action, resource_type, resource_id,
		                        outcome, reason, changes, request_id)
		VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)`,
		e.ActorID, e.ActorRoles, ip, e.Action, resourceType, e.ResourceID, e.Outcome, reason, changes, reqID)
	if err != nil {
		return fmt.Errorf("audit: insert %s: %w", e.Action, err)
	}
	return nil
}
