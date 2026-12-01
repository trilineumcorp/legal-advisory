package lawyers

import (
	"slices"
	"time"
)

// Verification statuses (lawyer_profiles.verification_status).
const (
	StatusDraft          = "DRAFT"
	StatusSubmitted      = "SUBMITTED"
	StatusUnderReview    = "UNDER_REVIEW"
	StatusMoreInfo       = "MORE_INFORMATION_REQUIRED"
	StatusApproved       = "APPROVED"
	StatusRejected       = "REJECTED"
	StatusSuspended      = "SUSPENDED"
	stepComplete         = "COMPLETE"
	stepSubmission       = "SUBMISSION"
	minBioLength         = 50
	maxPracticeAreas     = 10
	maxOtherDocuments    = 5
	maxDocumentBytes     = 10 << 20 // 10 MiB
	documentUploadTTL    = 15 * time.Minute
	documentURLTTL       = 5 * time.Minute
	documentUploadPrefix = "lawyers:doc-upload:"
)

// Onboarding steps in order. Each maps to an API section.
const (
	StepPersonal          = "PERSONAL"
	StepProfessional      = "PROFESSIONAL"
	StepBarEnrolment      = "BAR_ENROLMENT"
	StepPracticeAreas     = "PRACTICE_AREAS"
	StepLanguages         = "LANGUAGES"
	StepJurisdiction      = "JURISDICTION"
	StepOffice            = "OFFICE"
	StepConsultationTypes = "CONSULTATION_TYPES"
	StepServices          = "SERVICES"
	StepPricing           = "PRICING"
	StepAvailability      = "AVAILABILITY"
	StepDocuments         = "DOCUMENTS"
	StepSubmission        = "SUBMISSION"
)

// Steps lists the onboarding steps in the order the app presents them.
var Steps = []string{
	StepPersonal, StepProfessional, StepBarEnrolment, StepPracticeAreas, StepLanguages, StepJurisdiction,
	StepOffice, StepConsultationTypes, StepServices, StepPricing, StepAvailability, StepDocuments, StepSubmission,
}

// regulatedSteps change what the platform verified. Once a lawyer is
// approved they cannot be edited without re-verification.
var regulatedSteps = []string{StepPersonal, StepBarEnrolment, StepPracticeAreas, StepJurisdiction, StepDocuments}

// BarCouncils are the State Bar Councils of India (bar_council_state values).
var BarCouncils = []string{
	"ANDHRA_PRADESH", "ASSAM_NAGALAND_MIZORAM_ARUNACHAL_PRADESH_SIKKIM", "BIHAR", "CHHATTISGARH", "DELHI",
	"GUJARAT", "HIMACHAL_PRADESH", "JAMMU_KASHMIR_LADAKH", "JHARKHAND", "KARNATAKA", "KERALA",
	"MADHYA_PRADESH", "MAHARASHTRA_GOA", "MANIPUR", "MEGHALAYA", "ODISHA", "PUNJAB_HARYANA", "RAJASTHAN",
	"TAMIL_NADU_PUDUCHERRY", "TELANGANA", "TRIPURA", "UTTAR_PRADESH", "UTTARAKHAND", "WEST_BENGAL",
}

// Document types and the ones required for submission.
var (
	DocumentTypes = []string{"BAR_ENROLMENT_CERT", "BAR_ID_CARD", "GOVT_ID", "CERT_OF_PRACTICE", "PHOTO", "OTHER"}
	documentMIME  = map[string][]byte{
		"application/pdf": []byte("%PDF-"),
		"image/jpeg":      {0xFF, 0xD8, 0xFF},
		"image/png":       {0x89, 'P', 'N', 'G', '\r', '\n', 0x1A, '\n'},
	}
)

// StepState is one entry of the onboarding checklist.
type StepState struct {
	Step     string   `json:"step"`
	Complete bool     `json:"complete"`
	Editable bool     `json:"editable"`
	Missing  []string `json:"missing"`
}

// progressInput is everything the checklist is computed from.
type progressInput struct {
	Status          string
	Gender          *string
	Headline, Bio   *string
	ExperienceYears int
	BarCouncil      *string
	EnrolmentNumber *string
	EnrolmentDate   *time.Time
	PracticeAreas   int
	PrimaryAreas    int
	Languages       int
	Courts          int
	PracticeStates  int
	HasOffice       bool
	Modes           []string
	ActiveServices  int
	ServiceModes    []string
	HasAvailability bool
	CurrentDocTypes []string
	Now             time.Time
}

func (in progressInput) submitted() bool {
	return in.Status == StatusSubmitted || in.Status == StatusUnderReview || in.Status == StatusApproved || in.Status == StatusSuspended
}

// checklist evaluates every step. It is pure so it can be unit-tested.
func checklist(in progressInput) []StepState {
	missing := map[string][]string{}
	add := func(step, msg string) { missing[step] = append(missing[step], msg) }

	if in.Gender == nil {
		add(StepPersonal, "gender")
	}
	if in.Headline == nil {
		add(StepProfessional, "headline")
	}
	if in.Bio == nil || len([]rune(*in.Bio)) < minBioLength {
		add(StepProfessional, "bio (at least 50 characters)")
	}
	if in.EnrolmentDate != nil {
		years := int(in.Now.Sub(*in.EnrolmentDate).Hours() / 24 / 365.25)
		if in.ExperienceYears > years+1 {
			add(StepProfessional, "experience_years cannot exceed the years since enrolment")
		}
	}
	if in.BarCouncil == nil {
		add(StepBarEnrolment, "bar_council_state")
	}
	if in.EnrolmentNumber == nil {
		add(StepBarEnrolment, "enrolment_number")
	}
	if in.EnrolmentDate == nil {
		add(StepBarEnrolment, "enrolment_date")
	}
	if in.PracticeAreas == 0 {
		add(StepPracticeAreas, "at least one practice area")
	} else if in.PrimaryAreas != 1 {
		add(StepPracticeAreas, "exactly one primary practice area")
	}
	if in.Languages == 0 {
		add(StepLanguages, "at least one language")
	}
	if in.Courts == 0 {
		add(StepJurisdiction, "at least one court")
	}
	if in.PracticeStates == 0 {
		add(StepJurisdiction, "at least one state of practice")
	}
	if !in.HasOffice {
		add(StepOffice, "office address")
	}
	if len(in.Modes) == 0 {
		add(StepConsultationTypes, "at least one consultation type")
	}
	if in.ActiveServices == 0 {
		add(StepServices, "at least one active service")
	}
	for _, m := range in.ServiceModes {
		if !slices.Contains(in.Modes, m) {
			add(StepServices, "services use a consultation type that is not enabled: "+m)
		}
	}
	if in.ActiveServices == 0 {
		add(StepPricing, "price at least one service")
	}
	if !in.HasAvailability {
		add(StepAvailability, "at least one weekly availability window")
	}
	if !slices.Contains(in.CurrentDocTypes, "BAR_ENROLMENT_CERT") && !slices.Contains(in.CurrentDocTypes, "BAR_ID_CARD") {
		add(StepDocuments, "Bar Council enrolment certificate or ID card")
	}
	if !slices.Contains(in.CurrentDocTypes, "GOVT_ID") {
		add(StepDocuments, "government ID")
	}
	if !slices.Contains(in.CurrentDocTypes, "PHOTO") {
		add(StepDocuments, "recent photograph")
	}
	if !in.submitted() {
		add(StepSubmission, "submit for verification")
	}

	out := make([]StepState, 0, len(Steps))
	for _, step := range Steps {
		m := missing[step]
		if m == nil {
			m = []string{}
		}
		out = append(out, StepState{Step: step, Complete: len(m) == 0, Editable: editableErr(in.Status, step) == nil, Missing: m})
	}
	return out
}

// currentStep is the first incomplete step, or COMPLETE.
func currentStep(steps []StepState) string {
	for _, s := range steps {
		if !s.Complete {
			return s.Step
		}
	}
	return stepComplete
}

// readyToSubmit reports whether every step before SUBMISSION is complete.
func readyToSubmit(steps []StepState) ([]StepState, bool) {
	var incomplete []StepState
	for _, s := range steps {
		if s.Step != StepSubmission && !s.Complete {
			incomplete = append(incomplete, s)
		}
	}
	return incomplete, len(incomplete) == 0
}

// editableErr decides whether a section may be changed in a status.
// An empty section means read-only access, which is always allowed.
func editableErr(status, section string) error {
	if section == "" {
		return nil
	}
	switch status {
	case StatusSubmitted, StatusUnderReview:
		return errProfileLocked()
	case StatusSuspended:
		return errProfileSuspended()
	case StatusApproved:
		if slices.Contains(regulatedSteps, section) {
			return errReverificationRequired()
		}
	}
	return nil
}
