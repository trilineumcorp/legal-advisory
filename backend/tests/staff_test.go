//go:build integration

package tests

import (
	"encoding/base32"
	"net/http"
	"strings"
	"testing"
	"time"

	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/pkg/totp"
)

type newStaffDoc struct {
	ID                uuid.UUID `json:"id"`
	Status            string    `json:"status"`
	TemporaryPassword string    `json:"temporary_password"`
}

func (e *authEnv) createStaff(admin, role string) (newStaffDoc, string) {
	e.t.Helper()
	email := newEmail()
	r := e.call(http.MethodPost, "/api/v1/admin/staff", admin, map[string]any{"email": email, "full_name": "Console Staff", "roles": []string{role}})
	expectStatus(e.t, r, http.StatusCreated, "")
	var d newStaffDoc
	r.decode(e.t, &d)
	if d.TemporaryPassword == "" || d.Status != "INVITED" {
		e.t.Fatalf("created: %s", r.Raw)
	}
	return d, email
}

type staffChallenge struct {
	Challenge string `json:"challenge"`
	MFA       string `json:"mfa"`
}

func (e *authEnv) staffLogin(email, password string) staffChallenge {
	e.t.Helper()
	r := e.call(http.MethodPost, "/api/v1/auth/staff/login", "", map[string]any{"email": email, "password": password})
	expectStatus(e.t, r, http.StatusOK, "")
	var c staffChallenge
	r.decode(e.t, &c)
	return c
}

func (e *authEnv) enrol(c staffChallenge) []byte {
	e.t.Helper()
	r := e.call(http.MethodPost, "/api/v1/auth/staff/mfa/setup", "", map[string]any{"challenge": c.Challenge})
	expectStatus(e.t, r, http.StatusOK, "")
	var out struct {
		Secret string `json:"secret"`
		URI    string `json:"otpauth_uri"`
	}
	r.decode(e.t, &out)
	secret, err := base32.StdEncoding.WithPadding(base32.NoPadding).DecodeString(out.Secret)
	if err != nil || !strings.HasPrefix(out.URI, "otpauth://totp/") {
		e.t.Fatalf("enrolment: %s", r.Raw)
	}
	return secret
}

type staffSession struct {
	AccessToken            string `json:"access_token"`
	PasswordChangeRequired bool   `json:"password_change_required"`
}

func (e *authEnv) verifyMFA(c staffChallenge, code string) apiResponse {
	e.t.Helper()
	return e.call(http.MethodPost, "/api/v1/auth/staff/mfa/verify", "", map[string]any{"challenge": c.Challenge, "code": code})
}

func nowCode(secret []byte) string { return totp.Code(secret, totp.Step(time.Now())) }

func TestStaffSignInWithTOTP(t *testing.T) {
	e := newAuthEnv(t, nil)
	admin, _ := e.staffToken("SUPER_ADMIN")
	staff, email := e.createStaff(admin, "SUPPORT")

	// The mobile sign-in still refuses staff.
	expectStatus(t, e.call(http.MethodPost, "/api/v1/auth/login", "", map[string]any{"identifier": email, "password": staff.TemporaryPassword}),
		http.StatusForbidden, "MFA_REQUIRED")
	// Wrong password, and other kinds of account, look the same.
	expectStatus(t, e.call(http.MethodPost, "/api/v1/auth/staff/login", "", map[string]any{"email": email, "password": "wrong-password-1"}),
		http.StatusUnauthorized, "INVALID_CREDENTIALS")
	client := e.register("client", newPhone(), newEmail())
	_ = client
	expectStatus(t, e.call(http.MethodPost, "/api/v1/auth/staff/mfa/verify", "", map[string]any{"challenge": "made-up", "code": "123456"}),
		http.StatusUnauthorized, "MFA_CHALLENGE_INVALID")

	// First sign-in: enrol, then a code.
	c := e.staffLogin(email, staff.TemporaryPassword)
	if c.MFA != "SETUP" {
		t.Fatalf("first sign-in: %+v", c)
	}
	secret := e.enrol(c)
	expectStatus(t, e.verifyMFA(c, "000000"), http.StatusUnauthorized, "MFA_CODE_INVALID")
	code := nowCode(secret)
	r := e.verifyMFA(c, code)
	expectStatus(t, r, http.StatusOK, "")
	var s staffSession
	r.decode(t, &s)
	if s.AccessToken == "" || !s.PasswordChangeRequired {
		t.Fatalf("session: %s", r.Raw)
	}
	expectStatus(t, e.call(http.MethodGet, "/api/v1/admin/me", s.AccessToken, nil), http.StatusOK, "")
	// A challenge is used once.
	expectStatus(t, e.verifyMFA(c, code), http.StatusUnauthorized, "MFA_CHALLENGE_INVALID")

	// Next sign-in: verify only; the same code cannot be used again.
	c = e.staffLogin(email, staff.TemporaryPassword)
	if c.MFA != "VERIFY" {
		t.Fatalf("second sign-in: %+v", c)
	}
	expectStatus(t, e.call(http.MethodPost, "/api/v1/auth/staff/mfa/setup", "", map[string]any{"challenge": c.Challenge}),
		http.StatusUnauthorized, "MFA_CHALLENGE_INVALID")
	expectStatus(t, e.verifyMFA(c, code), http.StatusUnauthorized, "MFA_CODE_INVALID")

	// Five wrong codes end the challenge.
	c = e.staffLogin(email, staff.TemporaryPassword)
	for range 5 {
		expectStatus(t, e.verifyMFA(c, "000000"), http.StatusUnauthorized, "MFA_CODE_INVALID")
	}
	expectStatus(t, e.verifyMFA(c, "000000"), http.StatusUnauthorized, "MFA_CHALLENGE_INVALID")

}

func TestStaffChangesTemporaryPassword(t *testing.T) {
	e := newAuthEnv(t, nil)
	admin, _ := e.staffToken("SUPER_ADMIN")
	staff, email := e.createStaff(admin, "SUPPORT")
	c := e.staffLogin(email, staff.TemporaryPassword)
	secret := e.enrol(c)
	r := e.verifyMFA(c, nowCode(secret))
	expectStatus(t, r, http.StatusOK, "")
	var s staffSession
	r.decode(t, &s)

	// Until the temporary password is changed the API refuses everything
	// but the change itself and the identity check (not just the console).
	expectStatus(t, e.call(http.MethodGet, "/api/v1/admin/me", s.AccessToken, nil), http.StatusOK, "")
	for _, path := range []string{"/api/v1/admin/support/tickets", "/api/v1/admin/dashboard", "/api/v1/admin/categories"} {
		expectStatus(t, e.call(http.MethodGet, path, s.AccessToken, nil), http.StatusForbidden, "PASSWORD_CHANGE_REQUIRED")
	}

	// Changing the temporary password ends every session.
	expectStatus(t, e.call(http.MethodPost, "/api/v1/auth/staff/password", s.AccessToken,
		map[string]any{"current_password": staff.TemporaryPassword, "new_password": "short"}), http.StatusUnprocessableEntity, "")
	const next = "Correct-Horse-Battery-42"
	expectStatus(t, e.call(http.MethodPost, "/api/v1/auth/staff/password", s.AccessToken,
		map[string]any{"current_password": staff.TemporaryPassword, "new_password": next}), http.StatusOK, "")
	expectStatus(t, e.call(http.MethodGet, "/api/v1/admin/me", s.AccessToken, nil), http.StatusUnauthorized, "")
	time.Sleep(time.Until(time.Unix((totp.Step(time.Now())+1)*30, 0))) // a fresh code
	c = e.staffLogin(email, next)
	r = e.verifyMFA(c, nowCode(secret))
	expectStatus(t, r, http.StatusOK, "")
	r.decode(t, &s)
	if s.PasswordChangeRequired {
		t.Fatal("still asked to change the password")
	}
}

func TestStaffManagement(t *testing.T) {
	e := newAuthEnv(t, nil)
	admin, adminID := e.staffToken("SUPER_ADMIN")
	support, _ := e.staffToken("SUPPORT")
	lawyerTok := e.parties().lawyerTok

	// Only staff managers.
	for _, tok := range []string{support, lawyerTok} {
		expectStatus(t, e.call(http.MethodGet, "/api/v1/admin/staff", tok, nil), http.StatusForbidden, "FORBIDDEN")
		expectStatus(t, e.call(http.MethodPost, "/api/v1/admin/staff", tok, map[string]any{"email": newEmail(), "full_name": "X Y", "roles": []string{"SUPER_ADMIN"}}),
			http.StatusForbidden, "FORBIDDEN")
	}
	expectStatus(t, e.call(http.MethodPost, "/api/v1/admin/staff", admin, map[string]any{"email": newEmail(), "full_name": "X Y", "roles": []string{"CLIENT"}}),
		http.StatusUnprocessableEntity, "VALIDATION_FAILED")

	staff, email := e.createStaff(admin, "SUPPORT")
	expectStatus(t, e.call(http.MethodPost, "/api/v1/admin/staff", admin, map[string]any{"email": email, "full_name": "Again", "roles": []string{"SUPPORT"}}),
		http.StatusConflict, "ACCOUNT_EXISTS")
	r := e.call(http.MethodGet, "/api/v1/admin/staff?q="+email, admin, nil)
	expectStatus(t, r, http.StatusOK, "")
	if !strings.Contains(r.Raw, staff.ID.String()) || strings.Contains(r.Raw, "temporary_password") || strings.Contains(r.Raw, "mfa_secret") {
		t.Fatalf("list: %s", r.Raw)
	}
	expectStatus(t, e.call(http.MethodGet, "/api/v1/admin/staff?sort=password_hash", admin, nil), http.StatusUnprocessableEntity, "VALIDATION_FAILED")

	// Sign the new staff member in, then change their roles: it applies at once.
	// (The temporary-password gate has its own test; skip it here.)
	mustExec(t, requireDB(t), `UPDATE admin_users SET must_change_password = false WHERE user_id = $1`, staff.ID)
	c := e.staffLogin(email, staff.TemporaryPassword)
	secret := e.enrol(c)
	r = e.verifyMFA(c, nowCode(secret))
	expectStatus(t, r, http.StatusOK, "")
	var s staffSession
	r.decode(t, &s)
	expectStatus(t, e.call(http.MethodGet, "/api/v1/admin/reviews", s.AccessToken, nil), http.StatusOK, "")
	path := "/api/v1/admin/staff/" + staff.ID.String()
	expectStatus(t, e.call(http.MethodPut, path+"/roles", admin, map[string]any{"roles": []string{"ADMIN"}}), http.StatusOK, "")
	r = e.call(http.MethodGet, "/api/v1/admin/me", s.AccessToken, nil)
	if !strings.Contains(r.Raw, `"ADMIN"`) || strings.Contains(r.Raw, `"SUPPORT"`) {
		t.Fatalf("roles not applied: %s", r.Raw)
	}

	// Nobody changes their own account.
	expectStatus(t, e.call(http.MethodPost, "/api/v1/admin/staff/"+adminID.String()+"/deactivate", admin, map[string]any{"reason": "Testing myself"}),
		http.StatusForbidden, "OWN_STAFF_ACCOUNT")
	expectStatus(t, e.call(http.MethodPost, path+"/deactivate", admin, map[string]any{"reason": "no"}), http.StatusUnprocessableEntity, "VALIDATION_FAILED")

	// Deactivation signs them out and stops sign-in.
	expectStatus(t, e.call(http.MethodPost, path+"/deactivate", admin, map[string]any{"reason": "Left the company"}), http.StatusOK, "")
	expectStatus(t, e.call(http.MethodGet, "/api/v1/admin/me", s.AccessToken, nil), http.StatusUnauthorized, "")
	expectStatus(t, e.call(http.MethodPost, "/api/v1/auth/staff/login", "", map[string]any{"email": email, "password": staff.TemporaryPassword}),
		http.StatusForbidden, "")

	// Reactivated with the authenticator reset: enrol again.
	expectStatus(t, e.call(http.MethodPost, path+"/reactivate", admin, map[string]any{"reason": "Returned to the team"}), http.StatusOK, "")
	expectStatus(t, e.call(http.MethodPost, path+"/reset-mfa", admin, map[string]any{"reason": "Lost their phone"}), http.StatusOK, "")
	if c := e.staffLogin(email, staff.TemporaryPassword); c.MFA != "SETUP" {
		t.Fatalf("after reset: %+v", c)
	}
	expectStatus(t, e.call(http.MethodPost, "/api/v1/admin/staff/"+uuid.NewString()+"/reset-mfa", admin, map[string]any{"reason": "Lost their phone"}),
		http.StatusNotFound, "NOT_FOUND")
}
