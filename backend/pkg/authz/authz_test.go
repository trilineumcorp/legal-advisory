package authz

import (
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/google/uuid"
)

var ok = http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) { w.WriteHeader(http.StatusOK) })

func serve(mw func(http.Handler) http.Handler, p *Principal) int {
	req := httptest.NewRequest(http.MethodGet, "/", nil)
	if p != nil {
		req = req.WithContext(WithPrincipal(req.Context(), p))
	}
	rec := httptest.NewRecorder()
	mw(ok).ServeHTTP(rec, req)
	return rec.Code
}

func principal(roles ...Role) *Principal {
	return &Principal{UserID: uuid.New(), SessionID: uuid.New(), Roles: roles}
}

func TestRequireRoles(t *testing.T) {
	cases := []struct {
		name string
		mw   func(http.Handler) http.Handler
		p    *Principal
		want int
	}{
		{"anonymous", RequireRoles(RoleClient), nil, http.StatusUnauthorized},
		{"client on client route", RequireRoles(RoleClient), principal(RoleClient), http.StatusOK},
		{"lawyer on client route", RequireRoles(RoleClient), principal(RoleLawyer), http.StatusForbidden},
		{"client on lawyer route", RequireRoles(RoleLawyer), principal(RoleClient), http.StatusForbidden},
		{"client on staff route", RequireStaff(), principal(RoleClient), http.StatusForbidden},
		{"lawyer on staff route", RequireStaff(), principal(RoleLawyer), http.StatusForbidden},
		{"support on staff route", RequireStaff(), principal(RoleSupport), http.StatusOK},
		{"admin on super-admin route", RequireRoles(RoleSuperAdmin), principal(RoleAdmin), http.StatusForbidden},
		{"no roles", RequireRoles(RoleClient), principal(), http.StatusForbidden},
	}
	for _, tc := range cases {
		if got := serve(tc.mw, tc.p); got != tc.want {
			t.Errorf("%s: got %d want %d", tc.name, got, tc.want)
		}
	}
}

func TestRequirePermission(t *testing.T) {
	admin := principal(RoleAdmin)
	admin.Permissions = []string{"refund.create"}
	if got := serve(RequirePermission("refund.create"), admin); got != http.StatusOK {
		t.Fatalf("granted: %d", got)
	}
	if got := serve(RequirePermission("payout.manage"), admin); got != http.StatusForbidden {
		t.Fatalf("missing permission: %d", got)
	}
	if got := serve(RequirePermission("refund.create"), nil); got != http.StatusUnauthorized {
		t.Fatalf("anonymous: %d", got)
	}
}

func TestPrincipalHelpers(t *testing.T) {
	var nilP *Principal
	if nilP.HasRole(RoleClient) || nilP.Can("x") {
		t.Fatal("nil principal must have nothing")
	}
	if !principal(RoleSupport).IsStaff() || principal(RoleLawyer).IsStaff() {
		t.Fatal("IsStaff mismatch")
	}
}
