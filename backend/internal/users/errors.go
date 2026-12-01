package users

import (
	"net/http"

	"github.com/trilineum/legaladvisory/backend/pkg/response"
)

// Error codes owned by the users module (documented in api/openapi.yaml).
const (
	CodePreconditionFailed       = "PRECONDITION_FAILED"
	CodeInvalidImage             = "INVALID_IMAGE"
	CodeUploadNotFound           = "UPLOAD_NOT_FOUND"
	CodeDeletionAlreadyRequested = "DELETION_ALREADY_REQUESTED"
	CodeNoDeletionRequest        = "NO_DELETION_REQUEST"
	CodeOpenBookings             = "ACCOUNT_HAS_OPEN_BOOKINGS"
	CodeUnsettledBalance         = "ACCOUNT_HAS_UNSETTLED_BALANCE"
)

// Codes lists the module's error codes (checked against the OpenAPI document).
var Codes = []string{
	CodePreconditionFailed, CodeInvalidImage, CodeUploadNotFound, CodeDeletionAlreadyRequested,
	CodeNoDeletionRequest, CodeOpenBookings, CodeUnsettledBalance,
}

func errPreconditionFailed() *response.Error {
	return response.NewError(http.StatusPreconditionFailed, CodePreconditionFailed,
		"Your profile was changed elsewhere. Reload it and try again.")
}

func errInvalidImage(msg string) *response.Error {
	return response.NewError(http.StatusUnprocessableEntity, CodeInvalidImage, msg)
}

func errUploadMissing() *response.Error {
	return response.NewError(http.StatusUnprocessableEntity, CodeUploadNotFound,
		"No uploaded file was found. Upload the image, then try again.")
}

func errStorageUnavailable() *response.Error {
	return response.Unavailable("Photo uploads are not available right now.")
}

func errDeletionAlreadyRequested() *response.Error {
	return response.Conflict(CodeDeletionAlreadyRequested, "Account deletion has already been requested.")
}

func errNoDeletionRequest() *response.Error {
	return response.Conflict(CodeNoDeletionRequest, "There is no pending deletion request.")
}

func errOpenBookings() *response.Error {
	return response.Conflict(CodeOpenBookings,
		"You have upcoming or unresolved bookings. Complete or cancel them before deleting your account.")
}

func errUnsettledBalance() *response.Error {
	return response.Conflict(CodeUnsettledBalance,
		"You have earnings that have not been paid out yet. Your account can be deleted after the final payout.")
}
