package auth

import (
	"context"
	"errors"
	"net/http"
	"strings"
	"time"

	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/logger"
	"github.com/trilineum/legaladvisory/backend/pkg/middleware"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// Request bodies. Unknown fields are rejected by the decoder, so a client
// cannot smuggle a "role" or "account_type" into registration.

type otpSendRequest struct {
	Phone   string `json:"phone" validate:"required,e164"`
	Purpose string `json:"purpose" validate:"required,oneof=REGISTER LOGIN"`
}

type otpVerifyRequest struct {
	Phone   string `json:"phone" validate:"required,e164"`
	Purpose string `json:"purpose" validate:"required,oneof=REGISTER LOGIN PASSWORD_RESET"`
	Code    string `json:"code" validate:"required,len=6,numeric"`
}

type registerClientRequest struct {
	VerificationToken string `json:"verification_token" validate:"required,max=128"`
	FullName          string `json:"full_name" validate:"required,min=2,max=200"`
	Email             string `json:"email" validate:"omitempty,email,max=254"`
	Password          string `json:"password" validate:"required,max=128"`
	TermsVersion      string `json:"terms_version" validate:"required,max=32"`
	DeviceID          string `json:"device_id" validate:"omitempty,max=128"`
}

type registerLawyerRequest struct {
	VerificationToken string `json:"verification_token" validate:"required,max=128"`
	FullName          string `json:"full_name" validate:"required,min=2,max=200"`
	Email             string `json:"email" validate:"required,email,max=254"`
	Password          string `json:"password" validate:"required,max=128"`
	TermsVersion      string `json:"terms_version" validate:"required,max=32"`
	DeviceID          string `json:"device_id" validate:"omitempty,max=128"`
}

type loginRequest struct {
	Identifier string `json:"identifier" validate:"required,max=254"`
	Password   string `json:"password" validate:"required,max=128"`
	DeviceID   string `json:"device_id" validate:"omitempty,max=128"`
}

type loginOTPRequest struct {
	VerificationToken string `json:"verification_token" validate:"required,max=128"`
	DeviceID          string `json:"device_id" validate:"omitempty,max=128"`
}

type refreshRequest struct {
	RefreshToken string `json:"refresh_token" validate:"required,max=256"`
	DeviceID     string `json:"device_id" validate:"omitempty,max=128"`
}

type forgotPasswordRequest struct {
	Phone string `json:"phone" validate:"required,e164"`
}

type resetPasswordRequest struct {
	VerificationToken string `json:"verification_token" validate:"required,max=128"`
	NewPassword       string `json:"new_password" validate:"required,max=128"`
}

type handlers struct {
	svc *Service
	v   *validator.Validator
}

func meta(r *http.Request, deviceID string) RequestMeta {
	return RequestMeta{
		IP:        middleware.ClientIPFromContext(r.Context()),
		UserAgent: r.UserAgent(),
		DeviceID:  strings.TrimSpace(deviceID),
	}
}

const otpSentMessage = "If the number can receive a code, it has been sent."

func (h *handlers) sendOTP(w http.ResponseWriter, r *http.Request) error {
	var in otpSendRequest
	if err := h.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	if err := h.svc.SendOTP(r.Context(), in.Phone, Purpose(in.Purpose)); err != nil {
		return err
	}
	response.JSON(w, http.StatusAccepted, map[string]any{"expires_in": int(h.svc.otp.ttl.Seconds())}, otpSentMessage)
	return nil
}

func (h *handlers) verifyOTP(w http.ResponseWriter, r *http.Request) error {
	var in otpVerifyRequest
	if err := h.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	token, err := h.svc.VerifyOTP(r.Context(), in.Phone, Purpose(in.Purpose), in.Code)
	if err != nil {
		return err
	}
	response.OK(w, map[string]any{
		"verification_token": token,
		"expires_in":         int(verificationTTL.Seconds()),
		"purpose":            in.Purpose,
	}, "Phone number verified.")
	return nil
}

func (h *handlers) registerClient(w http.ResponseWriter, r *http.Request) error {
	var in registerClientRequest
	if err := h.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	res, err := h.svc.Register(r.Context(), string(authz.RoleClient), RegisterInput{
		VerificationToken: in.VerificationToken, FullName: in.FullName, Email: in.Email,
		Password: in.Password, TermsVersion: in.TermsVersion,
	}, meta(r, in.DeviceID))
	if err != nil {
		return err
	}
	response.Created(w, res, "Account created.")
	return nil
}

func (h *handlers) registerLawyer(w http.ResponseWriter, r *http.Request) error {
	var in registerLawyerRequest
	if err := h.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	res, err := h.svc.Register(r.Context(), string(authz.RoleLawyer), RegisterInput{
		VerificationToken: in.VerificationToken, FullName: in.FullName, Email: in.Email,
		Password: in.Password, TermsVersion: in.TermsVersion,
	}, meta(r, in.DeviceID))
	if err != nil {
		return err
	}
	response.Created(w, res, "Lawyer account created. Complete your professional profile to get verified.")
	return nil
}

func (h *handlers) login(w http.ResponseWriter, r *http.Request) error {
	var in loginRequest
	if err := h.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	res, err := h.svc.Login(r.Context(), in.Identifier, in.Password, meta(r, in.DeviceID))
	if err != nil {
		return err
	}
	response.OK(w, res, "Signed in.")
	return nil
}

func (h *handlers) loginOTP(w http.ResponseWriter, r *http.Request) error {
	var in loginOTPRequest
	if err := h.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	res, err := h.svc.LoginWithOTP(r.Context(), in.VerificationToken, meta(r, in.DeviceID))
	if err != nil {
		return err
	}
	response.OK(w, res, "Signed in.")
	return nil
}

func (h *handlers) refresh(w http.ResponseWriter, r *http.Request) error {
	var in refreshRequest
	if err := h.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	pair, err := h.svc.Refresh(r.Context(), in.RefreshToken, meta(r, in.DeviceID))
	if err != nil {
		return err
	}
	response.OK(w, pair, "Token refreshed.")
	return nil
}

func (h *handlers) logout(w http.ResponseWriter, r *http.Request) error {
	p, err := authz.MustPrincipal(r.Context())
	if err != nil {
		return err
	}
	if err := h.svc.Logout(r.Context(), p); err != nil {
		return err
	}
	response.OK(w, nil, "Signed out.")
	return nil
}

func (h *handlers) logoutAll(w http.ResponseWriter, r *http.Request) error {
	p, err := authz.MustPrincipal(r.Context())
	if err != nil {
		return err
	}
	n, err := h.svc.LogoutAll(r.Context(), p)
	if err != nil {
		return err
	}
	response.OK(w, map[string]int{"sessions_revoked": n}, "Signed out of all devices.")
	return nil
}

func (h *handlers) forgotPassword(w http.ResponseWriter, r *http.Request) error {
	var in forgotPasswordRequest
	if err := h.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	if err := h.svc.ForgotPassword(r.Context(), in.Phone); err != nil {
		return err
	}
	response.JSON(w, http.StatusAccepted, map[string]any{"expires_in": int(h.svc.otp.ttl.Seconds())},
		"If an account exists for this number, a reset code has been sent.")
	return nil
}

func (h *handlers) resetPassword(w http.ResponseWriter, r *http.Request) error {
	var in resetPasswordRequest
	if err := h.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	if err := h.svc.ResetPassword(r.Context(), in.VerificationToken, in.NewPassword); err != nil {
		return err
	}
	response.OK(w, nil, "Password updated. Please sign in again on all devices.")
	return nil
}

func (h *handlers) sessions(w http.ResponseWriter, r *http.Request) error {
	p, err := authz.MustPrincipal(r.Context())
	if err != nil {
		return err
	}
	list, err := h.svc.Sessions(r.Context(), p)
	if err != nil {
		return err
	}
	response.OK(w, map[string]any{"items": list}, "")
	return nil
}

func (h *handlers) revokeSession(w http.ResponseWriter, r *http.Request) error {
	p, err := authz.MustPrincipal(r.Context())
	if err != nil {
		return err
	}
	id, err := validator.PathUUID(r, "sessionID")
	if err != nil {
		return err
	}
	if err := h.svc.RevokeSession(r.Context(), p, id); err != nil {
		return err
	}
	response.OK(w, nil, "Session ended.")
	return nil
}

func (h *handlers) adminMe(w http.ResponseWriter, r *http.Request) error {
	p, err := authz.MustPrincipal(r.Context())
	if err != nil {
		return err
	}
	v, err := h.svc.AdminMe(r.Context(), p)
	if err != nil {
		return err
	}
	response.OK(w, v, "")
	return nil
}

// Authenticate verifies the bearer token, resolves the principal from
// server-side state and stores it in the request context. Requests without
// a valid token are rejected with 401.
func (s *Service) Authenticate(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		raw, ok := bearerToken(r)
		if !ok {
			response.WriteError(w, r, response.Unauthenticated())
			return
		}
		p, _, err := s.AuthenticateToken(r.Context(), raw)
		if err != nil {
			response.WriteError(w, r, err)
			return
		}
		ctx := authz.WithPrincipal(r.Context(), p)
		ctx = logger.WithContext(ctx, logger.FromContext(ctx).With("user_id", p.UserID.String()))
		next.ServeHTTP(w, r.WithContext(ctx))
	})
}

// AuthenticateToken verifies a raw access token and resolves its principal
// from server-side state (revoked sessions and suspended accounts are
// refused). It also returns when the token expires. Errors are API errors
// (401 TOKEN_EXPIRED, SESSION_REVOKED or UNAUTHENTICATED; 403 suspended).
func (s *Service) AuthenticateToken(ctx context.Context, raw string) (*authz.Principal, time.Time, error) {
	if raw == "" || len(raw) > 4096 {
		return nil, time.Time{}, response.Unauthenticated()
	}
	userID, sessionID, expiresAt, err := s.tokens.ParseAccessExpiry(raw)
	switch {
	case errors.Is(err, ErrTokenExpired):
		return nil, time.Time{}, errTokenExpired()
	case err != nil:
		return nil, time.Time{}, response.Unauthenticated()
	}
	p, err := s.principal(ctx, userID, sessionID)
	switch {
	case errors.Is(err, errPrincipalRevoked):
		return nil, time.Time{}, errSessionRevoked()
	case errors.Is(err, errPrincipalSuspended):
		return nil, time.Time{}, errSuspended()
	case err != nil:
		return nil, time.Time{}, err
	}
	return p, expiresAt, nil
}

func bearerToken(r *http.Request) (string, bool) {
	h := r.Header.Get("Authorization")
	scheme, token, ok := strings.Cut(h, " ")
	if !ok || !strings.EqualFold(scheme, "Bearer") {
		return "", false
	}
	token = strings.TrimSpace(token)
	return token, token != "" && len(token) <= 4096
}
