// Package authz carries the authenticated principal through a request and
// enforces role- and permission-based access (RBAC).
//
// The principal is built by the authentication middleware from server-side
// state (the user's account, roles and permissions in the database). Nothing
// a client sends — request bodies, headers or token claims beyond the signed
// subject and session — is ever used to decide roles.
package authz

import (
	"context"
	"net/http"
	"slices"

	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/pkg/response"
)

// Role is a role code from the roles table.
type Role string

// System roles.
const (
	RoleClient     Role = "CLIENT"
	RoleLawyer     Role = "LAWYER"
	RoleAdmin      Role = "ADMIN"
	RoleSuperAdmin Role = "SUPER_ADMIN"
	RoleSupport    Role = "SUPPORT"
)

// StaffRoles are the roles that may use the admin console.
var StaffRoles = []Role{RoleSuperAdmin, RoleAdmin, RoleSupport}

// IsStaff reports whether r is a staff role.
func (r Role) IsStaff() bool { return slices.Contains(StaffRoles, r) }

// Principal is the authenticated caller.
type Principal struct {
	UserID      uuid.UUID `json:"user_id"`
	SessionID   uuid.UUID `json:"session_id"`
	AccountType string    `json:"account_type"`
	Status      string    `json:"status"`
	Roles       []Role    `json:"roles"`
	Permissions []string  `json:"permissions"`
	// PasswordChangeRequired is set for a staff member still on a temporary
	// password: they hold no permissions until they change it.
	PasswordChangeRequired bool `json:"password_change_required"`
}

// HasRole reports whether p holds any of roles.
func (p *Principal) HasRole(roles ...Role) bool {
	if p == nil {
		return false
	}
	for _, r := range roles {
		if slices.Contains(p.Roles, r) {
			return true
		}
	}
	return false
}

// RoleNames returns the role codes as strings (for audit entries).
func (p *Principal) RoleNames() []string {
	if p == nil {
		return nil
	}
	out := make([]string, len(p.Roles))
	for i, r := range p.Roles {
		out[i] = string(r)
	}
	return out
}

// IsStaff reports whether p holds a staff role.
func (p *Principal) IsStaff() bool { return p.HasRole(StaffRoles...) }

// Can reports whether p has the permission code (staff permissions such as
// "refund.create").
//
// A staff member who must still change their temporary password has none.
func (p *Principal) Can(permission string) bool {
	return p != nil && !p.PasswordChangeRequired && slices.Contains(p.Permissions, permission)
}

type ctxKey struct{}

// WithPrincipal returns ctx carrying p.
func WithPrincipal(ctx context.Context, p *Principal) context.Context {
	return context.WithValue(ctx, ctxKey{}, p)
}

// FromContext returns the principal, or nil for anonymous requests.
func FromContext(ctx context.Context) *Principal {
	p, _ := ctx.Value(ctxKey{}).(*Principal)
	return p
}

// MustPrincipal returns the principal or an UNAUTHENTICATED error. Use it in
// handlers mounted behind the authentication middleware.
func MustPrincipal(ctx context.Context) (*Principal, error) {
	if p := FromContext(ctx); p != nil {
		return p, nil
	}
	return nil, response.Unauthenticated()
}

// RequireRoles allows the request only if the principal holds at least one
// of roles. Anonymous requests get 401, authenticated ones without the role 403.
func RequireRoles(roles ...Role) func(http.Handler) http.Handler {
	return guard(func(p *Principal) bool { return p.HasRole(roles...) }, false)
}

// RequireStaff allows any staff role, unless the staff member must still
// change their temporary password (403 PASSWORD_CHANGE_REQUIRED).
func RequireStaff() func(http.Handler) http.Handler {
	return guard(func(p *Principal) bool { return p.HasRole(StaffRoles...) }, true)
}

// RequireStaffPendingPasswordChange allows any staff role, including one who
// must still change their temporary password. Only for the password change
// itself and the console's identity check.
func RequireStaffPendingPasswordChange() func(http.Handler) http.Handler {
	return guard(func(p *Principal) bool { return p.HasRole(StaffRoles...) }, false)
}

// RequirePermission allows the request only if the principal has permission.
func RequirePermission(permission string) func(http.Handler) http.Handler {
	return guard(func(p *Principal) bool { return slices.Contains(p.Permissions, permission) }, true)
}

func guard(allowed func(*Principal) bool, needsSettledPassword bool) func(http.Handler) http.Handler {
	return func(next http.Handler) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			p := FromContext(r.Context())
			if p == nil {
				response.WriteError(w, r, response.Unauthenticated())
				return
			}
			if !allowed(p) {
				response.WriteError(w, r, response.Forbidden())
				return
			}
			if needsSettledPassword && p.PasswordChangeRequired {
				response.WriteError(w, r, response.NewError(http.StatusForbidden, response.CodePasswordChangeRequired,
					"Change your temporary password to continue."))
				return
			}
			next.ServeHTTP(w, r)
		})
	}
}
