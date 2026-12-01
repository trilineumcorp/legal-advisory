// Package audit is the audit module: the append-only audit trail of
// privileged and security-relevant actions.
//
// Owned tables: audit_logs. Other modules write through the Recorder
// (recorder.go); the admin console reads here (audit_log.read).
package audit

import (
	"encoding/json"
	"net/http"
	"strings"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/internal/module"
	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/listing"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// Name is the module's stable identifier.
const Name = "audit"

// Module is the audit module.
type Module struct {
	deps module.Deps
}

// New constructs the module.
func New(deps module.Deps) *Module { return &Module{deps: deps} }

// Name implements module.Module.
func (m *Module) Name() string { return Name }

// RegisterRoutes implements module.Module.
func (m *Module) RegisterRoutes(r chi.Router) {
	if m.deps.Authenticate == nil {
		return
	}
	r.With(m.deps.Authenticate, authz.RequirePermission("audit_log.read")).Get("/admin/audit-logs", response.Wrap(m.list))
}

var _ module.Module = (*Module)(nil)

// Entry is an audit log entry.
type Entry struct {
	ID           uuid.UUID       `json:"id"`
	OccurredAt   time.Time       `json:"occurred_at"`
	ActorID      *uuid.UUID      `json:"actor_id"`
	ActorRoles   []string        `json:"actor_roles"`
	Action       string          `json:"action"`
	ResourceType *string         `json:"resource_type"`
	ResourceID   *uuid.UUID      `json:"resource_id"`
	Outcome      string          `json:"outcome"`
	Reason       *string         `json:"reason"`
	Changes      json.RawMessage `json:"changes"`
	RequestID    *string         `json:"request_id"`
}

var sorts = listing.Sorts{
	"-occurred": "occurred_at DESC, id DESC",
	"occurred":  "occurred_at, id",
}

// maxRange bounds a query, so the console never scans the whole history.
const maxRange = 366 * 24 * time.Hour

// list searches the audit log: by action (prefix, e.g. "payout." or
// "auth.login"), actor, resource, outcome and a date range (default the last
// 30 days). The IP address is not shown.
func (m *Module) list(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	q, err := listing.Parse(r, sorts, "-occurred")
	if err != nil {
		return err
	}
	outcome, err := validator.QueryEnum(r, "outcome", "SUCCESS", "DENIED", "FAILURE")
	if err != nil {
		return err
	}
	v := r.URL.Query()
	to := time.Now().Add(time.Minute)
	from := to.Add(-30 * 24 * time.Hour)
	var errs []response.FieldError
	day := func(name string, def time.Time, end bool) time.Time {
		raw := v.Get(name)
		if raw == "" {
			return def
		}
		d, err := time.Parse(time.DateOnly, raw)
		if err != nil {
			errs = append(errs, response.FieldError{Field: name, Code: "date", Message: "must be a date (YYYY-MM-DD)"})
			return def
		}
		if end {
			return d.AddDate(0, 0, 1)
		}
		return d
	}
	from, to = day("from", from, false), day("to", to, true)
	if !from.Before(to) || to.Sub(from) > maxRange {
		errs = append(errs, response.FieldError{Field: "from", Code: "range", Message: "must be before to, at most a year apart"})
	}
	var where listing.Where
	where.Add("occurred_at >= ? AND occurred_at < ?", from, to)
	if outcome != "" {
		where.Add("outcome = ?", outcome)
	}
	if a := strings.TrimSpace(v.Get("action")); a != "" {
		if len(a) > 100 || strings.ContainsAny(a, `%_\`) {
			errs = append(errs, response.FieldError{Field: "action", Code: "invalid", Message: "must be an action or its prefix"})
		} else {
			// The "C" collation lets the prefix use ix_audit_logs_action.
			where.Add(`action COLLATE "C" LIKE ?`, a+"%")
		}
	}
	if rt := strings.TrimSpace(v.Get("resource_type")); rt != "" {
		where.Add("resource_type = ?", rt)
	}
	for _, f := range []string{"actor_id", "resource_id"} {
		if raw := v.Get(f); raw != "" {
			id, err := uuid.Parse(raw)
			if err != nil {
				errs = append(errs, response.FieldError{Field: f, Code: "uuid", Message: "must be a UUID"})
				continue
			}
			where.Add(f+" = ?", id)
		}
	}
	if len(errs) > 0 {
		return response.Validation(errs)
	}
	db := m.deps.Tx.Conn(ctx)
	var total int
	if err := db.QueryRow(ctx, `SELECT count(*) FROM audit_logs`+where.SQL(), where.Args...).Scan(&total); err != nil {
		return err
	}
	rows, err := db.Query(ctx, `SELECT id, occurred_at, actor_id, actor_roles, action, resource_type, resource_id, outcome, reason, changes, request_id
		FROM audit_logs`+where.SQL()+` ORDER BY `+q.OrderBy+where.Limit(q), where.Args...)
	if err != nil {
		return err
	}
	items, err := pgx.CollectRows(rows, pgx.RowToStructByPos[Entry])
	if err != nil {
		return err
	}
	response.OK(w, listing.NewPage(q, items, total), "")
	return nil
}
