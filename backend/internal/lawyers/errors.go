package lawyers

import (
	"net/http"

	"github.com/trilineum/legaladvisory/backend/pkg/response"
)

// Error codes owned by the lawyers module (documented in api/openapi.yaml).
const (
	CodeProfileLocked           = "PROFILE_LOCKED"
	CodeProfileSuspended        = "PROFILE_SUSPENDED"
	CodeReverificationRequired  = "REVERIFICATION_REQUIRED"
	CodeOnboardingIncomplete    = "ONBOARDING_INCOMPLETE"
	CodeInvalidStatusTransition = "INVALID_STATUS_TRANSITION"
	CodeInvalidDocument         = "INVALID_DOCUMENT"
	CodeDocumentLimit           = "DOCUMENT_LIMIT_REACHED"
	CodeDocumentBlocked         = "DOCUMENT_BLOCKED"
	CodeModeInUse               = "CONSULTATION_TYPE_IN_USE"
	CodeNotALawyer              = "LAWYER_PROFILE_NOT_FOUND"
	CodeEnrolmentRegistered     = "ENROLMENT_ALREADY_REGISTERED"
	CodeReviewAssigned          = "REVIEW_ASSIGNED_TO_ANOTHER_REVIEWER"
)

// Codes lists the module's error codes.
var Codes = []string{
	CodeProfileLocked, CodeProfileSuspended, CodeReverificationRequired, CodeOnboardingIncomplete,
	CodeInvalidStatusTransition, CodeInvalidDocument, CodeDocumentLimit, CodeModeInUse, CodeNotALawyer,
	CodeEnrolmentRegistered, CodeReviewAssigned, CodeDocumentBlocked,
}

func errProfileLocked() *response.Error {
	return response.Conflict(CodeProfileLocked, "Your profile is under verification and cannot be changed until a decision is made.")
}

func errProfileSuspended() *response.Error {
	return response.Conflict(CodeProfileSuspended, "Your profile is suspended. Please contact support.")
}

func errReverificationRequired() *response.Error {
	return response.Conflict(CodeReverificationRequired,
		"This information was verified. Changing it requires re-verification; please contact support.")
}

func errIncomplete(steps []StepState) *response.Error {
	e := response.NewError(http.StatusUnprocessableEntity, CodeOnboardingIncomplete, "Complete every onboarding step before submitting.")
	e.Details = map[string]any{"steps": steps}
	return e
}

func errTransition(from, action string) *response.Error {
	return response.Conflict(CodeInvalidStatusTransition, "This action is not possible while the profile is "+from+" ("+action+").")
}

func errInvalidDocument(msg string) *response.Error {
	return response.NewError(http.StatusUnprocessableEntity, CodeInvalidDocument, msg)
}

func errNoProfile() *response.Error {
	return response.NewError(http.StatusNotFound, CodeNotALawyer, "No lawyer profile exists for this account.")
}
