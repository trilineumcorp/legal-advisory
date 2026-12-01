package users

import (
	"context"
	"errors"
	"net/http"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/listing"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// Admin console: client and lawyer accounts (user.read, user.manage). Staff
// accounts are managed under Admin users.

// AdminUser is an account as staff see it.
type AdminUser struct {
	ID          uuid.UUID  `json:"id"`
	FullName    string     `json:"full_name"`
	Email       *string    `json:"email"`
	Phone       *string    `json:"phone"`
	AccountType string     `json:"account_type"`
	Status      string     `json:"status"`
	CreatedAt   time.Time  `json:"created_at"`
	LastLoginAt *time.Time `json:"last_login_at"`
}

const adminUserCols = `id, full_name, email::text, phone_e164, account_type, status, created_at, last_login_at`

func scanAdminUser(row pgx.CollectableRow) (AdminUser, error) {
	var u AdminUser
	err := row.Scan(&u.ID, &u.FullName, &u.Email, &u.Phone, &u.AccountType, &u.Status, &u.CreatedAt, &u.LastLoginAt)
	return u, err
}

var adminUserSorts = listing.Sorts{
	"-created":    "created_at DESC, id DESC",
	"created":     "created_at, id",
	"name":        "full_name, id",
	"-name":       "full_name DESC, id DESC",
	"-last_login": "last_login_at DESC NULLS LAST, id DESC",
}

func (m *Module) adminListUsers(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	q, err := listing.Parse(r, adminUserSorts, "-created")
	if err != nil {
		return err
	}
	typ, err := validator.QueryEnum(r, "type", "CLIENT", "LAWYER")
	if err != nil {
		return err
	}
	status, err := validator.QueryEnum(r, "status", "ACTIVE", "SUSPENDED", "PENDING_DELETION", "DELETED")
	if err != nil {
		return err
	}
	var where listing.Where
	where.Add("account_type <> 'STAFF'")
	if typ != "" {
		where.Add("account_type = ?", typ)
	}
	if status != "" {
		where.Add("status = ?", status)
	}
	if q.Search != "" {
		where.Add("(full_name ILIKE ? OR email::text ILIKE ? OR phone_e164 ILIKE ?)", q.Like(), q.Like(), q.Like())
	}
	db := m.deps.Tx.Conn(ctx)
	var total int
	if err := db.QueryRow(ctx, `SELECT count(*) FROM users`+where.SQL(), where.Args...).Scan(&total); err != nil {
		return err
	}
	rows, err := db.Query(ctx, `SELECT `+adminUserCols+` FROM users`+where.SQL()+` ORDER BY `+q.OrderBy+where.Limit(q), where.Args...)
	if err != nil {
		return err
	}
	items, err := pgx.CollectRows(rows, scanAdminUser)
	if err != nil {
		return err
	}
	response.OK(w, listing.NewPage(q, items, total), "")
	return nil
}

func (m *Module) adminUser(ctx context.Context, id uuid.UUID) (*AdminUser, error) {
	rows, err := m.deps.Tx.Conn(ctx).Query(ctx, `SELECT `+adminUserCols+` FROM users WHERE id = $1 AND account_type <> 'STAFF'`, id)
	if err != nil {
		return nil, err
	}
	u, err := pgx.CollectOneRow(rows, scanAdminUser)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, nil
	}
	return &u, err
}

func (m *Module) adminGetUser(w http.ResponseWriter, r *http.Request) error {
	id, err := validator.PathUUID(r, "userID")
	if err != nil {
		return err
	}
	u, err := m.adminUser(r.Context(), id)
	if err != nil {
		return err
	}
	if u == nil {
		return response.NotFound()
	}
	response.OK(w, u, "")
	return nil
}

type userReasonRequest struct {
	Reason string `json:"reason" validate:"required,min=10,max=1000"`
}

// adminSetUserStatus suspends or reinstates a client or lawyer account. A
// suspended account is signed out everywhere and cannot sign in.
func (m *Module) adminSetUserStatus(w http.ResponseWriter, r *http.Request, from, to, action string) error {
	ctx := r.Context()
	p, err := authz.MustPrincipal(ctx)
	if err != nil {
		return err
	}
	id, err := validator.PathUUID(r, "userID")
	if err != nil {
		return err
	}
	var in userReasonRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	reason := strings.TrimSpace(in.Reason)
	err = m.deps.Tx.WithTx(ctx, func(ctx context.Context) error {
		var status string
		err := m.deps.Tx.Conn(ctx).QueryRow(ctx, `SELECT status FROM users WHERE id = $1 AND account_type <> 'STAFF' FOR UPDATE`, id).Scan(&status)
		if errors.Is(err, pgx.ErrNoRows) {
			return response.NotFound()
		}
		if err != nil {
			return err
		}
		if status != from {
			return response.Conflict("INVALID_USER_STATUS", "This account is "+status+".")
		}
		if _, err := m.deps.Tx.Conn(ctx).Exec(ctx, `UPDATE users SET status = $2 WHERE id = $1`, id, to); err != nil {
			return err
		}
		if to == "SUSPENDED" {
			if _, err := m.svc.auth.RevokeAllSessions(ctx, id, "ACCOUNT_SUSPENDED"); err != nil {
				return err
			}
		}
		return m.svc.audit.Record(ctx, auditlog.Entry{Action: action, ActorID: auditlog.ID(p.UserID), ActorRoles: p.RoleNames(),
			ResourceType: "user", ResourceID: auditlog.ID(id), Reason: reason, Changes: map[string]any{"from": from, "to": to}})
	})
	if err != nil {
		return err
	}
	u, err := m.adminUser(ctx, id)
	if err != nil {
		return err
	}
	response.OK(w, u, "")
	return nil
}

func (m *Module) adminSuspendUser(w http.ResponseWriter, r *http.Request) error {
	return m.adminSetUserStatus(w, r, "ACTIVE", "SUSPENDED", "user.suspended")
}

func (m *Module) adminReinstateUser(w http.ResponseWriter, r *http.Request) error {
	return m.adminSetUserStatus(w, r, "SUSPENDED", "ACTIVE", "user.reinstated")
}

// CountUsers counts client and lawyer accounts that are not deleted,
// optionally only those created in [from, to).
func (m *Module) CountUsers(ctx context.Context, from, to *time.Time) (int, error) {
	q := `SELECT count(*) FROM users WHERE account_type <> 'STAFF' AND status <> 'DELETED'`
	args := []any{}
	if from != nil {
		q += ` AND created_at >= $1 AND created_at < $2`
		args = append(args, *from, *to)
	}
	var n int
	err := m.deps.Tx.Conn(ctx).QueryRow(ctx, q, args...).Scan(&n)
	return n, err
}
