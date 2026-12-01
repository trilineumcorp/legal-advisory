//go:build integration

package tests

import (
	"context"
	"crypto/ed25519"
	"crypto/rand"
	"net/http"
	"slices"
	"strings"
	"testing"
	"time"

	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/internal/auth"
)

// ---------------------------------------------------------------------------
// Registration
// ---------------------------------------------------------------------------

func TestRegisterClient(t *testing.T) {
	e := newAuthEnv(t, nil)
	tk := e.register("client", newPhone(), newEmail())

	if tk.AccessToken == "" || tk.RefreshToken == "" || tk.SessionID == uuid.Nil {
		t.Fatalf("missing tokens: %+v", tk)
	}
	if tk.User.AccountType != "CLIENT" || !slices.Equal(tk.User.Roles, []string{"CLIENT"}) {
		t.Fatalf("roles must come from the endpoint: %+v", tk.User)
	}
	me := e.call(http.MethodGet, "/api/v1/me", tk.AccessToken, nil)
	expectStatus(t, me, http.StatusOK, "")
	if !strings.Contains(me.Raw, `"phone_verified":true`) {
		t.Fatalf("phone should be verified by OTP: %s", me.Raw)
	}

	var profiles int
	_ = requireDB(t).QueryRow(context.Background(), `SELECT count(*) FROM client_profiles WHERE user_id = $1`, tk.User.ID).Scan(&profiles)
	if profiles != 1 {
		t.Fatal("client profile not created")
	}
	if auditCount(t, "auth.register", tk.User.ID) != 1 {
		t.Fatal("registration not audited")
	}
	var stored string
	_ = requireDB(t).QueryRow(context.Background(), `SELECT password_hash FROM users WHERE id = $1`, tk.User.ID).Scan(&stored)
	if !strings.HasPrefix(stored, "$argon2id$") || strings.Contains(stored, testPassword) {
		t.Fatal("password must be stored as an argon2id hash")
	}
}

func TestRegisterLawyerCreatesDraftProfile(t *testing.T) {
	e := newAuthEnv(t, nil)
	tk := e.register("lawyer", newPhone(), newEmail())
	if tk.User.AccountType != "LAWYER" || !slices.Equal(tk.User.Roles, []string{"LAWYER"}) {
		t.Fatalf("unexpected user: %+v", tk.User)
	}
	if tk.User.Lawyer == nil || tk.User.Lawyer.VerificationStatus != "DRAFT" {
		t.Fatalf("lawyer profile must start in DRAFT: %+v", tk.User.Lawyer)
	}

	// Lawyers must provide an email.
	phone := newPhone()
	r := e.call(http.MethodPost, "/api/v1/auth/register/lawyer", "", map[string]string{
		"verification_token": e.verify(phone, auth.PurposeRegister), "full_name": "No Email",
		"password": testPassword, "terms_version": "2026-10",
	})
	expectStatus(t, r, http.StatusUnprocessableEntity, "VALIDATION_FAILED")
}

func TestDuplicateRegistration(t *testing.T) {
	e := newAuthEnv(t, nil)
	phone, email := newPhone(), newEmail()
	e.register("client", phone, email)

	// Same phone again (even as a lawyer).
	r := e.call(http.MethodPost, "/api/v1/auth/register/lawyer", "", map[string]string{
		"verification_token": e.verify(phone, auth.PurposeRegister), "full_name": "Again",
		"email": newEmail(), "password": testPassword, "terms_version": "2026-10",
	})
	expectStatus(t, r, http.StatusConflict, auth.CodeAccountExists)

	// Same email on a different phone (case-insensitive).
	r = e.call(http.MethodPost, "/api/v1/auth/register/client", "", map[string]string{
		"verification_token": e.verify(newPhone(), auth.PurposeRegister), "full_name": "Other",
		"email": strings.ToUpper(email), "password": testPassword, "terms_version": "2026-10",
	})
	expectStatus(t, r, http.StatusConflict, auth.CodeEmailAlreadyRegistered)
}

func TestRoleCannotBeSuppliedByClient(t *testing.T) {
	e := newAuthEnv(t, nil)
	for _, field := range []string{"role", "roles", "account_type"} {
		r := e.call(http.MethodPost, "/api/v1/auth/register/client", "", map[string]any{
			"verification_token": e.verify(newPhone(), auth.PurposeRegister), "full_name": "Sneaky",
			"password": testPassword, "terms_version": "2026-10", field: "SUPER_ADMIN",
		})
		expectStatus(t, r, http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	}
}

func TestRegistrationRequiresVerifiedPhoneAndStrongPassword(t *testing.T) {
	e := newAuthEnv(t, nil)
	r := e.call(http.MethodPost, "/api/v1/auth/register/client", "", map[string]string{
		"verification_token": "forged-token-value", "full_name": "X Y", "password": testPassword, "terms_version": "v1",
	})
	expectStatus(t, r, http.StatusBadRequest, auth.CodeInvalidVerificationToken)

	// A LOGIN verification cannot be used to register.
	phone := newPhone()
	e.register("client", phone, "")
	loginVT := e.verify(phone, auth.PurposeLogin)
	r = e.call(http.MethodPost, "/api/v1/auth/register/client", "", map[string]string{
		"verification_token": loginVT, "full_name": "X Y", "password": testPassword, "terms_version": "v1",
	})
	expectStatus(t, r, http.StatusBadRequest, auth.CodeInvalidVerificationToken)

	// Weak password: rejected, and the verification token stays usable.
	phone = newPhone()
	vt := e.verify(phone, auth.PurposeRegister)
	r = e.call(http.MethodPost, "/api/v1/auth/register/client", "", map[string]string{
		"verification_token": vt, "full_name": "X Y", "password": "password123", "terms_version": "v1",
	})
	expectStatus(t, r, http.StatusUnprocessableEntity, auth.CodeWeakPassword)
	r = e.call(http.MethodPost, "/api/v1/auth/register/client", "", map[string]string{
		"verification_token": vt, "full_name": "X Y", "password": testPassword, "terms_version": "v1",
	})
	expectStatus(t, r, http.StatusCreated, "")

	// The verification token is single-use.
	r = e.call(http.MethodPost, "/api/v1/auth/register/client", "", map[string]string{
		"verification_token": vt, "full_name": "X Y", "password": testPassword, "terms_version": "v1",
	})
	expectStatus(t, r, http.StatusBadRequest, auth.CodeInvalidVerificationToken)
}

// ---------------------------------------------------------------------------
// Sign-in
// ---------------------------------------------------------------------------

func TestInvalidCredentials(t *testing.T) {
	e := newAuthEnv(t, nil)
	phone, email := newPhone(), newEmail()
	e.register("client", phone, email)

	wrong := e.login(phone, "not-the-password-1")
	unknownPhone := e.login(newPhone(), testPassword)
	unknownEmail := e.login(newEmail(), testPassword)
	for _, r := range []apiResponse{wrong, unknownPhone, unknownEmail} {
		expectStatus(t, r, http.StatusUnauthorized, auth.CodeInvalidCredentials)
	}
	if wrong.Error.Message != unknownPhone.Error.Message {
		t.Fatal("wrong password and unknown account must be indistinguishable")
	}

	expectStatus(t, e.login(phone, testPassword), http.StatusOK, "")
	expectStatus(t, e.login(strings.ToUpper(email), testPassword), http.StatusOK, "")
}

func TestBruteForceLockout(t *testing.T) {
	e := newAuthEnv(t, nil)
	phone := newPhone()
	tk := e.register("client", phone, "")

	for i := 0; i < 5; i++ {
		expectStatus(t, e.login(phone, "wrong-password-xx"), http.StatusUnauthorized, auth.CodeInvalidCredentials)
	}
	// Locked: even the correct password is refused.
	r := e.login(phone, testPassword)
	expectStatus(t, r, http.StatusTooManyRequests, auth.CodeTooManyAttempts)
	if r.Header.Get("Retry-After") == "" {
		t.Fatal("lockout must set Retry-After")
	}
	var locked *time.Time
	_ = requireDB(t).QueryRow(context.Background(), `SELECT locked_until FROM users WHERE id = $1`, tk.User.ID).Scan(&locked)
	if locked == nil || time.Until(*locked) < 10*time.Minute {
		t.Fatalf("account should be locked for ~15 minutes, got %v", locked)
	}
	if auditCount(t, "auth.login.failed", tk.User.ID) != 5 {
		t.Fatalf("each failure must be audited")
	}

	// Unknown accounts are throttled the same way (no enumeration).
	ghost := newPhone()
	for i := 0; i < 5; i++ {
		expectStatus(t, e.login(ghost, "wrong-password-xx"), http.StatusUnauthorized, auth.CodeInvalidCredentials)
	}
	expectStatus(t, e.login(ghost, "wrong-password-xx"), http.StatusTooManyRequests, auth.CodeTooManyAttempts)
}

func TestOTPLogin(t *testing.T) {
	e := newAuthEnv(t, nil)
	phone := newPhone()
	e.register("client", phone, "")

	r := e.call(http.MethodPost, "/api/v1/auth/login/otp", "", map[string]string{"verification_token": e.verify(phone, auth.PurposeLogin)})
	expectStatus(t, r, http.StatusOK, "")

	// LOGIN codes are not sent to unregistered numbers, but the response is the same.
	ghost := newPhone()
	r = e.call(http.MethodPost, "/api/v1/auth/otp/send", "", map[string]string{"phone": ghost, "purpose": "LOGIN"})
	expectStatus(t, r, http.StatusAccepted, "")
	if e.sender.sent(ghost, auth.PurposeLogin) {
		t.Fatal("no code may be sent to an unregistered number for LOGIN")
	}
}

func TestOTPAttemptLimitAndCooldown(t *testing.T) {
	e := newAuthEnv(t, nil)
	phone := newPhone()
	r := e.call(http.MethodPost, "/api/v1/auth/otp/send", "", map[string]string{"phone": phone, "purpose": "REGISTER"})
	expectStatus(t, r, http.StatusAccepted, "")
	code := e.sender.code(t, phone, auth.PurposeRegister)

	// Resend within 30 s is refused.
	r = e.call(http.MethodPost, "/api/v1/auth/otp/send", "", map[string]string{"phone": phone, "purpose": "REGISTER"})
	expectStatus(t, r, http.StatusTooManyRequests, "RATE_LIMITED")

	wrong := "000000"
	if code == wrong {
		wrong = "111111"
	}
	for i := 0; i < 5; i++ {
		r = e.call(http.MethodPost, "/api/v1/auth/otp/verify", "", map[string]string{"phone": phone, "purpose": "REGISTER", "code": wrong})
		expectStatus(t, r, http.StatusBadRequest, auth.CodeInvalidOTP)
	}
	// The real code no longer works after 5 failed attempts.
	r = e.call(http.MethodPost, "/api/v1/auth/otp/verify", "", map[string]string{"phone": phone, "purpose": "REGISTER", "code": code})
	expectStatus(t, r, http.StatusBadRequest, auth.CodeInvalidOTP)

	// Codes are stored hashed, never in plain text.
	stored, _ := e.rdb.HGet(context.Background(), "auth:otp:REGISTER:"+phone, "h").Result()
	if strings.Contains(stored, code) {
		t.Fatal("OTP must not be stored in plain text")
	}
}

func TestSuspendedAccount(t *testing.T) {
	e := newAuthEnv(t, nil)
	phone := newPhone()
	tk := e.register("client", phone, "")
	mustExec(t, requireDB(t), `UPDATE users SET status = 'SUSPENDED' WHERE id = $1`, tk.User.ID)

	expectStatus(t, e.login(phone, testPassword), http.StatusForbidden, auth.CodeAccountSuspended)
	expectStatus(t, e.call(http.MethodGet, "/api/v1/me", tk.AccessToken, nil), http.StatusForbidden, auth.CodeAccountSuspended)
	expectStatus(t, e.call(http.MethodPost, "/api/v1/auth/refresh", "", map[string]string{"refresh_token": tk.RefreshToken}),
		http.StatusUnauthorized, auth.CodeInvalidRefreshToken)
}

func TestStaffPasswordLoginRequiresMFA(t *testing.T) {
	e := newAuthEnv(t, nil)
	email := newEmail()
	id := uuid.New()
	hash := mustHashForTest(t)
	mustExec(t, requireDB(t), `INSERT INTO users (id, email, full_name, account_type, password_hash) VALUES ($1, $2, 'Ops', 'STAFF', $3)`, id, email, hash)
	expectStatus(t, e.login(email, testPassword), http.StatusForbidden, auth.CodeMFARequired)
	// Wrong password still looks like any other failure.
	expectStatus(t, e.login(email, "wrong-password-xx"), http.StatusUnauthorized, auth.CodeInvalidCredentials)
}

// ---------------------------------------------------------------------------
// Tokens and sessions
// ---------------------------------------------------------------------------

func TestMissingAndMalformedTokens(t *testing.T) {
	e := newAuthEnv(t, nil)
	expectStatus(t, e.call(http.MethodGet, "/api/v1/me", "", nil), http.StatusUnauthorized, "UNAUTHENTICATED")
	expectStatus(t, e.call(http.MethodGet, "/api/v1/me", "garbage.token.value", nil), http.StatusUnauthorized, "UNAUTHENTICATED")

	// A correctly structured token signed by another key.
	_, otherKey, _ := ed25519.GenerateKey(rand.Reader)
	forged, _, _ := auth.NewTokenService(otherKey, "k1", "legaladvisory-api", "legaladvisory", time.Minute, nil).
		IssueAccess(uuid.New(), uuid.New())
	expectStatus(t, e.call(http.MethodGet, "/api/v1/me", forged, nil), http.StatusUnauthorized, "UNAUTHENTICATED")

	// A validly signed token for a session that does not exist.
	ghost, _, _ := auth.NewTokenService(e.key, "k1", "legaladvisory-api", "legaladvisory", time.Minute, nil).
		IssueAccess(uuid.New(), uuid.New())
	expectStatus(t, e.call(http.MethodGet, "/api/v1/me", ghost, nil), http.StatusUnauthorized, auth.CodeSessionRevoked)
}

func TestExpiredToken(t *testing.T) {
	past := newAuthEnv(t, func() time.Time { return time.Now().Add(-time.Hour) })
	tk := past.register("client", newPhone(), "")

	present := newAuthEnv(t, nil)
	expectStatus(t, present.call(http.MethodGet, "/api/v1/me", tk.AccessToken, nil), http.StatusUnauthorized, auth.CodeTokenExpired)

	// The session itself is still valid: refreshing yields a working token.
	r := present.call(http.MethodPost, "/api/v1/auth/refresh", "", map[string]string{"refresh_token": tk.RefreshToken})
	expectStatus(t, r, http.StatusOK, "")
	var fresh tokens
	r.decode(t, &fresh)
	expectStatus(t, present.call(http.MethodGet, "/api/v1/me", fresh.AccessToken, nil), http.StatusOK, "")
}

func TestLogoutRevokesTokens(t *testing.T) {
	e := newAuthEnv(t, nil)
	tk := e.register("client", newPhone(), "")
	expectStatus(t, e.call(http.MethodGet, "/api/v1/me", tk.AccessToken, nil), http.StatusOK, "") // warms the principal cache

	expectStatus(t, e.call(http.MethodPost, "/api/v1/auth/logout", tk.AccessToken, nil), http.StatusOK, "")

	// Revocation is immediate, even though the access token has not expired.
	expectStatus(t, e.call(http.MethodGet, "/api/v1/me", tk.AccessToken, nil), http.StatusUnauthorized, auth.CodeSessionRevoked)
	expectStatus(t, e.call(http.MethodPost, "/api/v1/auth/refresh", "", map[string]string{"refresh_token": tk.RefreshToken}),
		http.StatusUnauthorized, auth.CodeInvalidRefreshToken)
	if auditCount(t, "auth.logout", tk.SessionID) != 1 {
		t.Fatal("logout not audited")
	}
}

func TestRefreshRotationAndReuseDetection(t *testing.T) {
	e := newAuthEnv(t, nil)
	tk := e.register("client", newPhone(), "")

	r := e.call(http.MethodPost, "/api/v1/auth/refresh", "", map[string]string{"refresh_token": tk.RefreshToken})
	expectStatus(t, r, http.StatusOK, "")
	var rotated tokens
	r.decode(t, &rotated)
	if rotated.RefreshToken == tk.RefreshToken || rotated.SessionID != tk.SessionID {
		t.Fatal("refresh must rotate the token within the same session")
	}

	// Replaying the old refresh token signals theft: the whole session dies.
	r = e.call(http.MethodPost, "/api/v1/auth/refresh", "", map[string]string{"refresh_token": tk.RefreshToken})
	expectStatus(t, r, http.StatusUnauthorized, auth.CodeInvalidRefreshToken)
	expectStatus(t, e.call(http.MethodPost, "/api/v1/auth/refresh", "", map[string]string{"refresh_token": rotated.RefreshToken}),
		http.StatusUnauthorized, auth.CodeInvalidRefreshToken)
	expectStatus(t, e.call(http.MethodGet, "/api/v1/me", rotated.AccessToken, nil), http.StatusUnauthorized, auth.CodeSessionRevoked)
	if auditCount(t, "auth.refresh.reuse_detected", tk.SessionID) != 1 {
		t.Fatal("reuse detection not audited")
	}
}

func TestInvalidRefreshToken(t *testing.T) {
	e := newAuthEnv(t, nil)
	for _, tok := range []string{"definitely-not-a-token", strings.Repeat("A", 43)} {
		expectStatus(t, e.call(http.MethodPost, "/api/v1/auth/refresh", "", map[string]string{"refresh_token": tok}),
			http.StatusUnauthorized, auth.CodeInvalidRefreshToken)
	}
	expectStatus(t, e.call(http.MethodPost, "/api/v1/auth/refresh", "", map[string]string{}), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	// An access token is not a refresh token.
	tk := e.register("client", newPhone(), "")
	expectStatus(t, e.call(http.MethodPost, "/api/v1/auth/refresh", "", map[string]string{"refresh_token": tk.AccessToken}),
		http.StatusUnprocessableEntity, "VALIDATION_FAILED") // longer than a refresh token may be
}

func TestSessionsListAndLogoutAll(t *testing.T) {
	e := newAuthEnv(t, nil)
	phone := newPhone()
	first := e.register("client", phone, "")
	r := e.login(phone, testPassword)
	expectStatus(t, r, http.StatusOK, "")
	var second tokens
	r.decode(t, &second)

	r = e.call(http.MethodGet, "/api/v1/me/sessions", second.AccessToken, nil)
	expectStatus(t, r, http.StatusOK, "")
	var list struct {
		Items []struct {
			ID      uuid.UUID `json:"id"`
			Current bool      `json:"current"`
		} `json:"items"`
	}
	r.decode(t, &list)
	if len(list.Items) != 2 {
		t.Fatalf("expected 2 sessions, got %d", len(list.Items))
	}
	for _, s := range list.Items {
		if s.Current != (s.ID == second.SessionID) {
			t.Fatalf("current flag wrong: %+v", list.Items)
		}
	}

	r = e.call(http.MethodPost, "/api/v1/auth/logout-all", second.AccessToken, nil)
	expectStatus(t, r, http.StatusOK, "")
	for _, tok := range []string{first.AccessToken, second.AccessToken} {
		expectStatus(t, e.call(http.MethodGet, "/api/v1/me", tok, nil), http.StatusUnauthorized, auth.CodeSessionRevoked)
	}
}

// ---------------------------------------------------------------------------
// Authorization
// ---------------------------------------------------------------------------

func TestWrongRole(t *testing.T) {
	e := newAuthEnv(t, nil)
	client := e.register("client", newPhone(), "")
	lawyer := e.register("lawyer", newPhone(), newEmail())

	for _, tok := range []string{client.AccessToken, lawyer.AccessToken} {
		expectStatus(t, e.call(http.MethodGet, "/api/v1/admin/me", tok, nil), http.StatusForbidden, "FORBIDDEN")
	}
	expectStatus(t, e.call(http.MethodGet, "/api/v1/admin/me", "", nil), http.StatusUnauthorized, "UNAUTHENTICATED")

	support, _ := e.staffToken("SUPPORT")
	r := e.call(http.MethodGet, "/api/v1/admin/me", support, nil)
	expectStatus(t, r, http.StatusOK, "")
	var admin struct {
		Roles       []string `json:"roles"`
		Permissions []string `json:"permissions"`
	}
	r.decode(t, &admin)
	if !slices.Equal(admin.Roles, []string{"SUPPORT"}) || !slices.Contains(admin.Permissions, "support.manage") ||
		slices.Contains(admin.Permissions, "refund.create") {
		t.Fatalf("support permissions wrong: %+v", admin)
	}

	super, _ := e.staffToken("SUPER_ADMIN")
	r = e.call(http.MethodGet, "/api/v1/admin/me", super, nil)
	expectStatus(t, r, http.StatusOK, "")
	r.decode(t, &admin)
	if len(admin.Permissions) < 29 {
		t.Fatalf("super admin should have every permission, got %d", len(admin.Permissions))
	}
}

func TestRolesComeFromServerNotToken(t *testing.T) {
	e := newAuthEnv(t, nil)
	client := e.register("client", newPhone(), "")
	// Even if a database role is removed after the token was issued, the next
	// request (after the cache window) reflects the server state. Here the
	// cache is cold, so the change is visible immediately.
	mustExec(t, requireDB(t), `DELETE FROM user_roles WHERE user_id = $1`, client.User.ID)
	r := e.call(http.MethodGet, "/api/v1/me", client.AccessToken, nil)
	expectStatus(t, r, http.StatusOK, "")
	if !strings.Contains(r.Raw, `"roles":[]`) {
		t.Fatalf("roles must be read from the database: %s", r.Raw)
	}
}

func TestUnauthorizedResourceAccess(t *testing.T) {
	e := newAuthEnv(t, nil)
	alice := e.register("client", newPhone(), "")
	bob := e.register("client", newPhone(), "")

	// Alice cannot end Bob's session; it looks like it does not exist.
	r := e.call(http.MethodDelete, "/api/v1/me/sessions/"+bob.SessionID.String(), alice.AccessToken, nil)
	expectStatus(t, r, http.StatusNotFound, "NOT_FOUND")
	expectStatus(t, e.call(http.MethodGet, "/api/v1/me", bob.AccessToken, nil), http.StatusOK, "")

	// Malformed IDs are also not found (no distinction for probing).
	expectStatus(t, e.call(http.MethodDelete, "/api/v1/me/sessions/1%20OR%201=1", alice.AccessToken, nil), http.StatusNotFound, "NOT_FOUND")

	// Alice can end her own session.
	expectStatus(t, e.call(http.MethodDelete, "/api/v1/me/sessions/"+alice.SessionID.String(), alice.AccessToken, nil), http.StatusOK, "")
	expectStatus(t, e.call(http.MethodGet, "/api/v1/me", alice.AccessToken, nil), http.StatusUnauthorized, auth.CodeSessionRevoked)

	// /me never returns another user's data.
	r = e.call(http.MethodGet, "/api/v1/me", bob.AccessToken, nil)
	if !strings.Contains(r.Raw, bob.User.ID.String()) || strings.Contains(r.Raw, alice.User.ID.String()) {
		t.Fatal("/me must describe only the caller")
	}
}

// ---------------------------------------------------------------------------
// Password reset
// ---------------------------------------------------------------------------

func TestPasswordReset(t *testing.T) {
	e := newAuthEnv(t, nil)
	phone := newPhone()
	tk := e.register("client", phone, "")

	vt := e.verify(phone, auth.PurposePasswordReset)
	r := e.call(http.MethodPost, "/api/v1/auth/password/reset", "", map[string]string{"verification_token": vt, "new_password": "short"})
	expectStatus(t, r, http.StatusUnprocessableEntity, auth.CodeWeakPassword)

	const newPassword = "quartz-meadow-lantern-7" // gitleaks:allow (test-only password)
	r = e.call(http.MethodPost, "/api/v1/auth/password/reset", "", map[string]string{"verification_token": vt, "new_password": newPassword})
	expectStatus(t, r, http.StatusOK, "")

	// All existing sessions are signed out; only the new password works.
	expectStatus(t, e.call(http.MethodGet, "/api/v1/me", tk.AccessToken, nil), http.StatusUnauthorized, auth.CodeSessionRevoked)
	expectStatus(t, e.login(phone, testPassword), http.StatusUnauthorized, auth.CodeInvalidCredentials)
	expectStatus(t, e.login(phone, newPassword), http.StatusOK, "")

	// The reset token cannot be replayed.
	r = e.call(http.MethodPost, "/api/v1/auth/password/reset", "", map[string]string{"verification_token": vt, "new_password": "another-good-pass-9"})
	expectStatus(t, r, http.StatusBadRequest, auth.CodeInvalidVerificationToken)
	if auditCount(t, "auth.password.reset", tk.User.ID) != 1 {
		t.Fatal("password reset not audited")
	}

	// Forgot-password for an unknown number: same response, nothing sent.
	ghost := newPhone()
	r = e.call(http.MethodPost, "/api/v1/auth/password/forgot", "", map[string]string{"phone": ghost})
	expectStatus(t, r, http.StatusAccepted, "")
	if e.sender.sent(ghost, auth.PurposePasswordReset) {
		t.Fatal("no reset code may be sent to an unregistered number")
	}
}

func mustHashForTest(t *testing.T) string {
	t.Helper()
	// Same fast parameters the test environment uses.
	return hashWithFastParams(t, testPassword)
}
