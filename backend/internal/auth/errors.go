package auth

import (
	"net/http"
	"time"

	"github.com/trilineum/legaladvisory/backend/pkg/response"
)

// Error codes owned by the auth module (documented in api/openapi.yaml).
//
//nolint:gosec // G101 false positive: these are error code names, not credentials.
const (
	CodeInvalidCredentials       = "INVALID_CREDENTIALS"
	CodeTokenExpired             = "TOKEN_EXPIRED"
	CodeSessionRevoked           = "SESSION_REVOKED"
	CodeInvalidRefreshToken      = "INVALID_REFRESH_TOKEN"
	CodeAccountSuspended         = "ACCOUNT_SUSPENDED"
	CodeMFARequired              = "MFA_REQUIRED"
	CodeTooManyAttempts          = "TOO_MANY_ATTEMPTS"
	CodeAccountExists            = "ACCOUNT_EXISTS"
	CodeEmailAlreadyRegistered   = "EMAIL_ALREADY_REGISTERED"
	CodeAccountNotFound          = "ACCOUNT_NOT_FOUND"
	CodeInvalidOTP               = "INVALID_OTP"
	CodeInvalidVerificationToken = "INVALID_VERIFICATION_TOKEN"
	CodeWeakPassword             = "WEAK_PASSWORD"
)

// Codes lists the module's error codes (checked against the OpenAPI document).
var Codes = []string{
	CodeInvalidCredentials, CodeTokenExpired, CodeSessionRevoked, CodeInvalidRefreshToken,
	CodeAccountSuspended, CodeMFARequired, CodeTooManyAttempts, CodeAccountExists,
	CodeEmailAlreadyRegistered, CodeAccountNotFound, CodeInvalidOTP, CodeInvalidVerificationToken,
	CodeWeakPassword, CodeIncorrectPassword, CodeChallengeInvalid, CodeMFACodeInvalid, CodeLastSuperAdmin, CodeOwnAccount,
}

func errInvalidCredentials() *response.Error {
	// Same response for unknown account, wrong password and missing password,
	// so callers cannot discover which accounts exist.
	return response.NewError(http.StatusUnauthorized, CodeInvalidCredentials, "The phone number, email or password is incorrect.")
}

func errTokenExpired() *response.Error {
	return response.NewError(http.StatusUnauthorized, CodeTokenExpired, "Your session has expired. Please refresh your token.")
}

func errSessionRevoked() *response.Error {
	return response.NewError(http.StatusUnauthorized, CodeSessionRevoked, "This session has ended. Please sign in again.")
}

func errInvalidRefresh() *response.Error {
	return response.NewError(http.StatusUnauthorized, CodeInvalidRefreshToken, "The refresh token is invalid or has expired. Please sign in again.")
}

func errSuspended() *response.Error {
	return response.NewError(http.StatusForbidden, CodeAccountSuspended, "This account is suspended. Please contact support.")
}

func errMFARequired() *response.Error {
	return response.NewError(http.StatusForbidden, CodeMFARequired,
		"Staff accounts must sign in with two-factor authentication through the admin console.")
}

func errTooManyAttempts(retryAfter time.Duration) *response.Error {
	e := response.TooManyRequests(retryAfter)
	e.Code = CodeTooManyAttempts
	e.Message = "Too many attempts. Please wait and try again."
	return e
}

func errAccountExists() *response.Error {
	return response.Conflict(CodeAccountExists, "An account with this phone number already exists. Please sign in.")
}

func errEmailTaken() *response.Error {
	return response.Conflict(CodeEmailAlreadyRegistered, "This email address is already registered.")
}

func errAccountNotFound() *response.Error {
	return response.NewError(http.StatusNotFound, CodeAccountNotFound, "No account is registered with this phone number.")
}

func errInvalidOTP() *response.Error {
	return response.NewError(http.StatusBadRequest, CodeInvalidOTP, "The code is incorrect or has expired.")
}

func errInvalidVerification() *response.Error {
	return response.NewError(http.StatusBadRequest, CodeInvalidVerificationToken,
		"The verification has expired or was already used. Please verify your phone number again.")
}

func errSMSUnavailable() *response.Error {
	return response.Unavailable("Verification codes cannot be sent right now. Please try again later.")
}

func errWeakPassword(code, message string) *response.Error {
	e := response.Validation([]response.FieldError{{Field: "password", Code: code, Message: message}})
	e.Code = CodeWeakPassword
	e.Message = "The password does not meet the requirements."
	return e
}
