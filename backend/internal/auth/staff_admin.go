package auth

import (
	"context"
	"crypto/rand"
	"encoding/base64"
	"errors"
	"net/http"
	"slices"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/database"
	"github.com/trilineum/legaladvisory/backend/pkg/listing"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
)

// Staff management for the admin console (admin_user.manage).

// Error codes of staff management.
const (
	CodeLastSuperAdmin = "LAST_SUPER_ADMIN"
	CodeOwnAccount     = "OWN_STAFF_ACCOUNT"
)

// StaffMember is a staff account as administrators see it.
type StaffMember struct {
	ID                 uuid.UUID  `json:"id"`
	FullName           string     `json:"full_name"`
	Email              string     `json:"email"`
	Roles              []string   `json:"roles"`
	Status             string     `json:"status"` // INVITED, ACTIVE or DEACTIVATED
	MFAEnabled         bool       `json:"mfa_enabled"`
	MustChangePassword bool       `json:"must_change_password"`
	LastLoginAt        *time.Time `json:"last_login_at"`
	InvitedAt          time.Time  `json:"invited_at"`
	DeactivatedAt      *time.Time `json:"deactivated_at"`
}

const staffSelect = `
	SELECT u.id, u.full_name, u.email::text,
	       coalesce((SELECT array_agg(r.code ORDER BY r.code) FROM user_roles ur JOIN roles r ON r.id = ur.role_id WHERE ur.user_id = u.id), '{}'),
	       CASE WHEN a.deactivated_at IS NOT NULL THEN 'DEACTIVATED' WHEN a.activated_at IS NULL THEN 'INVITED' ELSE 'ACTIVE' END,
	       a.mfa_enabled_at IS NOT NULL, a.must_change_password, u.last_login_at, a.invited_at, a.deactivated_at
	  FROM users u JOIN admin_users a ON a.user_id = u.id`

func scanStaff(row pgx.CollectableRow) (StaffMember, error) {
	var m StaffMember
	err := row.Scan(&m.ID, &m.FullName, &m.Email, &m.Roles, &m.Status, &m.MFAEnabled, &m.MustChangePassword, &m.LastLoginAt,
		&m.InvitedAt, &m.DeactivatedAt)
	return m, err
}

var staffSorts = listing.Sorts{
	"name":     "u.full_name, u.id",
	"-name":    "u.full_name DESC, u.id DESC",
	"created":  "a.invited_at, u.id",
	"-created": "a.invited_at DESC, u.id DESC",
}

// ListStaff lists staff accounts with search (?q= name or email) and
// ?status=.
func (s *Service) ListStaff(ctx context.Context, q listing.Query, status string) (listing.Page[StaffMember], error) {
	var w listing.Where
	if q.Search != "" {
		w.Add("(u.full_name ILIKE ? OR u.email::text ILIKE ?)", q.Like(), q.Like())
	}
	switch status {
	case "ACTIVE":
		w.Add("a.deactivated_at IS NULL AND a.activated_at IS NOT NULL")
	case "INVITED":
		w.Add("a.deactivated_at IS NULL AND a.activated_at IS NULL")
	case "DEACTIVATED":
		w.Add("a.deactivated_at IS NOT NULL")
	}
	db := s.tx.Conn(ctx)
	var total int
	if err := db.QueryRow(ctx, `SELECT count(*) FROM users u JOIN admin_users a ON a.user_id = u.id`+w.SQL(), w.Args...).Scan(&total); err != nil {
		return listing.Page[StaffMember]{}, err
	}
	sql := staffSelect + w.SQL() + ` ORDER BY ` + q.OrderBy + w.Limit(q)
	rows, err := db.Query(ctx, sql, w.Args...)
	if err != nil {
		return listing.Page[StaffMember]{}, err
	}
	items, err := pgx.CollectRows(rows, scanStaff)
	return listing.NewPage(q, items, total), err
}

func (s *Service) staffMember(ctx context.Context, id uuid.UUID) (*StaffMember, error) {
	rows, err := s.tx.Conn(ctx).Query(ctx, staffSelect+` WHERE u.id = $1`, id)
	if err != nil {
		return nil, err
	}
	m, err := pgx.CollectOneRow(rows, scanStaff)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, nil
	}
	return &m, err
}

// StaffRoles lists the roles staff can hold.
func (s *Service) StaffRoles(ctx context.Context) ([]string, error) {
	rows, err := s.tx.Conn(ctx).Query(ctx, `SELECT code FROM roles WHERE is_staff ORDER BY code`)
	if err != nil {
		return nil, err
	}
	return pgx.CollectRows(rows, pgx.RowTo[string])
}

func (s *Service) checkStaffRoles(ctx context.Context, roles []string) error {
	known, err := s.StaffRoles(ctx)
	if err != nil {
		return err
	}
	for _, r := range roles {
		if !slices.Contains(known, r) {
			return response.Validation([]response.FieldError{{Field: "roles", Code: "oneof", Message: "must be staff roles: " + strings.Join(known, ", ")}})
		}
	}
	return nil
}

// NewStaff is a created staff account with its temporary password, shown
// once to the administrator who created it.
type NewStaff struct {
	StaffMember
	TemporaryPassword string `json:"temporary_password"`
}

// CreateStaff creates a staff account with a temporary password. The new
// staff member enrols MFA and changes the password at first sign-in.
func (s *Service) CreateStaff(ctx context.Context, by *authz.Principal, email, fullName string, roles []string) (*NewStaff, error) {
	email = strings.ToLower(strings.TrimSpace(email))
	if err := s.checkStaffRoles(ctx, roles); err != nil {
		return nil, err
	}
	raw := make([]byte, 18)
	if _, err := rand.Read(raw); err != nil {
		return nil, err
	}
	// 24 URL-safe characters plus a fixed suffix that meets the policy's
	// character classes.
	temp := base64.RawURLEncoding.EncodeToString(raw) + "-9a"
	hash, err := s.hasher.Hash(temp)
	if err != nil {
		return nil, err
	}
	id, err := uuid.NewV7()
	if err != nil {
		return nil, err
	}
	err = s.tx.WithTx(ctx, func(ctx context.Context) error {
		db := s.tx.Conn(ctx)
		if _, err := db.Exec(ctx, `INSERT INTO users (id, email, email_verified_at, password_hash, password_changed_at, full_name, account_type)
			VALUES ($1, $2, now(), $3, now(), $4, 'STAFF')`, id, email, hash, strings.TrimSpace(fullName)); err != nil {
			return err
		}
		if _, err := db.Exec(ctx, `INSERT INTO admin_users (user_id, invited_by, must_change_password) VALUES ($1, $2, true)`, id, by.UserID); err != nil {
			return err
		}
		if _, err := db.Exec(ctx, `INSERT INTO user_roles (user_id, role_id) SELECT $1, id FROM roles WHERE code = ANY ($2)`, id, roles); err != nil {
			return err
		}
		return s.audit.Record(ctx, auditlog.Entry{Action: "admin_user.created", ActorID: auditlog.ID(by.UserID), ActorRoles: rolesOf(by),
			ResourceType: "user", ResourceID: auditlog.ID(id), Changes: map[string]any{"roles": roles}})
	})
	if database.IsSQLState(err, database.SQLStateUniqueViolation) {
		return nil, response.Conflict(CodeAccountExists, "An account with this email already exists.")
	}
	if err != nil {
		return nil, err
	}
	m, err := s.staffMember(ctx, id)
	if err != nil {
		return nil, err
	}
	return &NewStaff{StaffMember: *m, TemporaryPassword: temp}, nil
}

// activeSuperAdmins counts active SUPER_ADMIN accounts other than except.
func (s *Service) activeSuperAdmins(ctx context.Context, except uuid.UUID) (int, error) {
	var n int
	err := s.tx.Conn(ctx).QueryRow(ctx, `SELECT count(*) FROM admin_users a
		JOIN user_roles ur ON ur.user_id = a.user_id JOIN roles r ON r.id = ur.role_id
		WHERE r.code = 'SUPER_ADMIN' AND a.deactivated_at IS NULL AND a.user_id <> $1`, except).Scan(&n)
	return n, err
}

// changeStaff runs a change to another staff member's account with the
// account locked. Nobody changes their own account here.
func (s *Service) changeStaff(ctx context.Context, by *authz.Principal, id uuid.UUID, fn func(ctx context.Context, m *StaffMember) error) (*StaffMember, error) {
	if id == by.UserID {
		return nil, response.NewError(http.StatusForbidden, CodeOwnAccount, "Ask another administrator to change your own account.")
	}
	err := s.tx.WithTx(ctx, func(ctx context.Context) error {
		var locked uuid.UUID
		if err := s.tx.Conn(ctx).QueryRow(ctx, `SELECT user_id FROM admin_users WHERE user_id = $1 FOR UPDATE`, id).Scan(&locked); err != nil {
			if errors.Is(err, pgx.ErrNoRows) {
				return response.NotFound()
			}
			return err
		}
		// Serialise changes that could remove the last super admin.
		if _, err := s.tx.Conn(ctx).Exec(ctx, `SELECT pg_advisory_xact_lock(hashtextextended('staff-super-admins', 0))`); err != nil {
			return err
		}
		m, err := s.staffMember(ctx, id)
		if err != nil {
			return err
		}
		return fn(ctx, m)
	})
	if err != nil {
		return nil, err
	}
	return s.staffMember(ctx, id)
}

func (s *Service) keepSuperAdmin(ctx context.Context, m *StaffMember, losing bool) error {
	if !losing || !slices.Contains(m.Roles, "SUPER_ADMIN") || m.Status == "DEACTIVATED" {
		return nil
	}
	n, err := s.activeSuperAdmins(ctx, m.ID)
	if err != nil {
		return err
	}
	if n == 0 {
		return response.Conflict(CodeLastSuperAdmin, "At least one active super administrator must remain.")
	}
	return nil
}

// SetStaffRoles replaces a staff member's roles. Their sessions are refreshed
// so the change applies at once.
func (s *Service) SetStaffRoles(ctx context.Context, by *authz.Principal, id uuid.UUID, roles []string) (*StaffMember, error) {
	if err := s.checkStaffRoles(ctx, roles); err != nil {
		return nil, err
	}
	var sessions []uuid.UUID
	m, err := s.changeStaff(ctx, by, id, func(ctx context.Context, m *StaffMember) error {
		if err := s.keepSuperAdmin(ctx, m, !slices.Contains(roles, "SUPER_ADMIN")); err != nil {
			return err
		}
		db := s.tx.Conn(ctx)
		if _, err := db.Exec(ctx, `DELETE FROM user_roles WHERE user_id = $1`, id); err != nil {
			return err
		}
		if _, err := db.Exec(ctx, `INSERT INTO user_roles (user_id, role_id) SELECT $1, id FROM roles WHERE code = ANY ($2)`, id, roles); err != nil {
			return err
		}
		rows, err := db.Query(ctx, `SELECT DISTINCT family_id FROM refresh_tokens WHERE user_id = $1 AND revoked_at IS NULL`, id)
		if err != nil {
			return err
		}
		if sessions, err = pgx.CollectRows(rows, pgx.RowTo[uuid.UUID]); err != nil {
			return err
		}
		return s.audit.Record(ctx, auditlog.Entry{Action: "admin_user.roles_changed", ActorID: auditlog.ID(by.UserID), ActorRoles: rolesOf(by),
			ResourceType: "user", ResourceID: auditlog.ID(id), Changes: map[string]any{"from": m.Roles, "to": roles}})
	})
	if err == nil {
		// Cached principals carry the old permissions.
		s.invalidatePrincipal(ctx, sessions...)
	}
	return m, err
}

// DeactivateStaff ends a staff member's access and signs them out.
func (s *Service) DeactivateStaff(ctx context.Context, by *authz.Principal, id uuid.UUID, reason string) (*StaffMember, error) {
	var revoked []uuid.UUID
	m, err := s.changeStaff(ctx, by, id, func(ctx context.Context, m *StaffMember) error {
		if m.Status == "DEACTIVATED" {
			return nil
		}
		if err := s.keepSuperAdmin(ctx, m, true); err != nil {
			return err
		}
		db := s.tx.Conn(ctx)
		if _, err := db.Exec(ctx, `UPDATE admin_users SET deactivated_at = now() WHERE user_id = $1`, id); err != nil {
			return err
		}
		if _, err := db.Exec(ctx, `UPDATE users SET status = 'SUSPENDED' WHERE id = $1`, id); err != nil {
			return err
		}
		var err error
		if revoked, err = s.store.revokeAllForUser(ctx, id, "ADMIN"); err != nil {
			return err
		}
		return s.audit.Record(ctx, auditlog.Entry{Action: "admin_user.deactivated", ActorID: auditlog.ID(by.UserID), ActorRoles: rolesOf(by),
			ResourceType: "user", ResourceID: auditlog.ID(id), Reason: reason})
	})
	if err == nil {
		s.invalidatePrincipal(ctx, revoked...)
	}
	return m, err
}

// ReactivateStaff restores a deactivated staff member.
func (s *Service) ReactivateStaff(ctx context.Context, by *authz.Principal, id uuid.UUID, reason string) (*StaffMember, error) {
	return s.changeStaff(ctx, by, id, func(ctx context.Context, m *StaffMember) error {
		if m.Status != "DEACTIVATED" {
			return nil
		}
		db := s.tx.Conn(ctx)
		if _, err := db.Exec(ctx, `UPDATE admin_users SET deactivated_at = NULL WHERE user_id = $1`, id); err != nil {
			return err
		}
		if _, err := db.Exec(ctx, `UPDATE users SET status = 'ACTIVE' WHERE id = $1`, id); err != nil {
			return err
		}
		return s.audit.Record(ctx, auditlog.Entry{Action: "admin_user.reactivated", ActorID: auditlog.ID(by.UserID), ActorRoles: rolesOf(by),
			ResourceType: "user", ResourceID: auditlog.ID(id), Reason: reason})
	})
}

// ResetStaffMFA clears a staff member's authenticator (a lost phone). They
// enrol again at their next sign-in, and are signed out now.
func (s *Service) ResetStaffMFA(ctx context.Context, by *authz.Principal, id uuid.UUID, reason string) (*StaffMember, error) {
	var revoked []uuid.UUID
	m, err := s.changeStaff(ctx, by, id, func(ctx context.Context, _ *StaffMember) error {
		db := s.tx.Conn(ctx)
		if _, err := db.Exec(ctx, `UPDATE admin_users SET mfa_secret_enc = NULL, mfa_enabled_at = NULL, mfa_last_step = 0, activated_at = NULL
			WHERE user_id = $1`, id); err != nil {
			return err
		}
		var err error
		if revoked, err = s.store.revokeAllForUser(ctx, id, "ADMIN"); err != nil {
			return err
		}
		return s.audit.Record(ctx, auditlog.Entry{Action: "admin_user.mfa_reset", ActorID: auditlog.ID(by.UserID), ActorRoles: rolesOf(by),
			ResourceType: "user", ResourceID: auditlog.ID(id), Reason: reason})
	})
	if err == nil {
		s.invalidatePrincipal(ctx, revoked...)
	}
	return m, err
}

// SupportAgent is a staff member who can handle support tickets.
type SupportAgent struct {
	ID       uuid.UUID `json:"id"`
	FullName string    `json:"full_name"`
}

// SupportAgents lists active staff whose roles include support.manage, the
// people a ticket can be assigned to. Deactivated staff are suspended
// accounts (DeactivateStaff), so they are left out.
func (m *Module) SupportAgents(ctx context.Context) ([]SupportAgent, error) {
	rows, err := m.svc.tx.Conn(ctx).Query(ctx, `
		SELECT DISTINCT u.id, u.full_name
		  FROM users u
		  JOIN user_roles ur ON ur.user_id = u.id
		  JOIN role_permissions rp ON rp.role_id = ur.role_id
		  JOIN permissions p ON p.id = rp.permission_id AND p.code = 'support.manage'
		 WHERE u.deleted_at IS NULL AND u.status = 'ACTIVE' AND u.account_type = 'STAFF'
		 ORDER BY u.full_name, u.id`)
	if err != nil {
		return nil, err
	}
	return pgx.CollectRows(rows, pgx.RowToStructByPos[SupportAgent])
}

// IsSupportAgent reports whether a user can be assigned support tickets.
func (m *Module) IsSupportAgent(ctx context.Context, id uuid.UUID) (bool, error) {
	agents, err := m.SupportAgents(ctx)
	if err != nil {
		return false, err
	}
	for _, a := range agents {
		if a.ID == id {
			return true, nil
		}
	}
	return false, nil
}
