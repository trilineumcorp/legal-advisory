package lawyers

import (
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"regexp"
	"slices"
	"strings"
	"time"
	_ "time/tzdata" // IANA zones for validation on any host

	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/internal/categories"
	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
)

// ---------------------------------------------------------------------------
// Views
// ---------------------------------------------------------------------------

// PrivateProfile is the lawyer's own view of their profile.
type PrivateProfile struct {
	ID                 uuid.UUID        `json:"id"`
	Slug               string           `json:"slug"`
	VerificationStatus string           `json:"verification_status"`
	OnboardingStep     string           `json:"onboarding_step"`
	VerifiedAt         *time.Time       `json:"verified_at"`
	Personal           PersonalInfo     `json:"personal"`
	Professional       ProfessionalInfo `json:"professional"`
	BarEnrolment       BarEnrolment     `json:"bar_enrolment"`
	PracticeAreas      []PracticeArea   `json:"practice_areas"`
	Languages          []Language       `json:"languages"`
	Jurisdiction       Jurisdiction     `json:"jurisdiction"`
	Office             *Office          `json:"office"`
	ConsultationModes  []string         `json:"consultation_modes"`
	AcceptingBookings  bool             `json:"is_accepting_bookings"`
}

// PersonalInfo is onboarding step 1.
type PersonalInfo struct {
	DisplayName string  `json:"display_name"`
	Gender      *string `json:"gender"`
}

// ProfessionalInfo is onboarding step 2.
type ProfessionalInfo struct {
	Headline        *string     `json:"headline"`
	Bio             *string     `json:"bio"`
	ExperienceYears int         `json:"experience_years"`
	Education       []Education `json:"education"`
}

// Education is a qualification.
type Education struct {
	Degree      string `json:"degree" validate:"required,min=2,max=100"`
	Institution string `json:"institution" validate:"required,min=2,max=200"`
	Year        int    `json:"year" validate:"required,min=1950,max=2100"`
}

// BarEnrolment is onboarding step 3.
type BarEnrolment struct {
	BarCouncilState *string `json:"bar_council_state"`
	EnrolmentNumber *string `json:"enrolment_number"`
	EnrolmentDate   *string `json:"enrolment_date"`
}

// PracticeArea is a practice area with its category.
type PracticeArea struct {
	Category        categories.Ref `json:"category"`
	IsPrimary       bool           `json:"is_primary"`
	YearsExperience *int16         `json:"years_experience"`
}

// Jurisdiction is onboarding step 6.
type Jurisdiction struct {
	Courts         []string `json:"courts"`
	PracticeStates []string `json:"practice_states"`
}

// Office is onboarding step 7.
type Office struct {
	Address  OfficeAddress `json:"address"`
	Location *GeoPoint     `json:"location"`
	Timezone string        `json:"timezone"`
}

// OfficeAddress is the office postal address.
type OfficeAddress struct {
	Line1      string  `json:"line1" validate:"required,min=3,max=200"`
	Line2      *string `json:"line2" validate:"omitempty,max=200"`
	City       string  `json:"city" validate:"required,min=2,max=100"`
	State      string  `json:"state" validate:"required,min=2,max=100"`
	PostalCode string  `json:"postal_code" validate:"required,len=6,numeric"`
}

// GeoPoint is a WGS84 coordinate (from the Google Maps place picker).
type GeoPoint struct {
	Lat float64 `json:"lat" validate:"min=6,max=38"`  // India bounding box
	Lng float64 `json:"lng" validate:"min=68,max=98"` // India bounding box
}

func (m *Module) privateView(ctx context.Context, prof *profileRecord) (*PrivateProfile, error) {
	v := &PrivateProfile{
		ID: prof.ID, Slug: prof.Slug, VerificationStatus: prof.Status, OnboardingStep: prof.OnboardingStep,
		VerifiedAt: prof.VerifiedAt, AcceptingBookings: prof.AcceptingBookings,
		Personal: PersonalInfo{DisplayName: prof.DisplayName, Gender: prof.Gender},
		Professional: ProfessionalInfo{Headline: prof.Headline, Bio: prof.Bio, ExperienceYears: prof.ExperienceYears,
			Education: []Education{}},
		BarEnrolment:      BarEnrolment{BarCouncilState: prof.BarCouncil, EnrolmentNumber: prof.EnrolmentNumber},
		Jurisdiction:      Jurisdiction{Courts: nonNil(prof.Courts), PracticeStates: nonNil(prof.PracticeStates)},
		ConsultationModes: nonNil(prof.Modes),
	}
	if len(prof.Education) > 0 {
		_ = json.Unmarshal(prof.Education, &v.Professional.Education)
	}
	if prof.EnrolmentDate != nil {
		d := prof.EnrolmentDate.Format("2006-01-02")
		v.BarEnrolment.EnrolmentDate = &d
	}
	if len(prof.OfficeAddress) > 0 && string(prof.OfficeAddress) != "null" {
		o := &Office{Timezone: prof.Timezone}
		_ = json.Unmarshal(prof.OfficeAddress, &o.Address)
		if prof.Lat != nil && prof.Lng != nil {
			o.Location = &GeoPoint{Lat: *prof.Lat, Lng: *prof.Lng}
		}
		v.Office = o
	}
	areas, err := m.practiceAreaViews(ctx, prof.ID)
	if err != nil {
		return nil, err
	}
	v.PracticeAreas = areas
	if v.Languages, err = m.store.languages(ctx, prof.ID); err != nil {
		return nil, err
	}
	if v.Languages == nil {
		v.Languages = []Language{}
	}
	return v, nil
}

func (m *Module) practiceAreaViews(ctx context.Context, profileID uuid.UUID) ([]PracticeArea, error) {
	areas, err := m.store.practiceAreas(ctx, profileID)
	if err != nil {
		return nil, err
	}
	ids := make([]uuid.UUID, len(areas))
	for i, a := range areas {
		ids[i] = a.CategoryID
	}
	refs := map[uuid.UUID]categories.Ref{}
	if m.categories != nil {
		if refs, err = m.categories.Refs(ctx, ids); err != nil {
			return nil, err
		}
	}
	out := make([]PracticeArea, 0, len(areas))
	for _, a := range areas {
		ref, ok := refs[a.CategoryID]
		if !ok {
			ref = categories.Ref{ID: a.CategoryID}
		}
		out = append(out, PracticeArea{Category: ref, IsPrimary: a.IsPrimary, YearsExperience: a.YearsExperience})
	}
	return out, nil
}

func nonNil(s []string) []string {
	if s == nil {
		return []string{}
	}
	return s
}

// ---------------------------------------------------------------------------
// Read endpoints
// ---------------------------------------------------------------------------

// OnboardingView is the response of GET /lawyer/onboarding.
type OnboardingView struct {
	VerificationStatus string      `json:"verification_status"`
	CurrentStep        string      `json:"current_step"`
	CanSubmit          bool        `json:"can_submit"`
	Steps              []StepState `json:"steps"`
	LatestDecision     *Decision   `json:"latest_decision"`
}

// Decision is the latest verification outcome as the lawyer sees it.
type Decision struct {
	AttemptNo int        `json:"attempt_no"`
	Status    string     `json:"status"`
	Reason    *string    `json:"reason"`
	DecidedAt *time.Time `json:"decided_at"`
}

func (m *Module) getOnboarding(w http.ResponseWriter, r *http.Request) error {
	_, prof, err := m.own(r.Context(), false)
	if err != nil {
		return err
	}
	steps, err := m.progress(r.Context(), prof)
	if err != nil {
		return err
	}
	_, ready := readyToSubmit(steps)
	canSubmit := ready && slices.Contains([]string{StatusDraft, StatusMoreInfo, StatusRejected}, prof.Status)
	view := OnboardingView{VerificationStatus: prof.Status, CurrentStep: currentStep(steps), CanSubmit: canSubmit, Steps: steps}
	history, err := m.store.verificationsOf(r.Context(), prof.ID)
	if err != nil {
		return err
	}
	if len(history) > 0 {
		h := history[0]
		view.LatestDecision = &Decision{AttemptNo: h.AttemptNo, Status: h.Status, Reason: h.DecisionReason, DecidedAt: h.DecidedAt}
	}
	response.OK(w, view, "")
	return nil
}

func (m *Module) getProfile(w http.ResponseWriter, r *http.Request) error {
	_, prof, err := m.own(r.Context(), false)
	if err != nil {
		return err
	}
	view, err := m.privateView(r.Context(), prof)
	if err != nil {
		return err
	}
	response.OK(w, view, "")
	return nil
}

// ---------------------------------------------------------------------------
// Section updates
// ---------------------------------------------------------------------------

// updateSection runs fn for the caller's profile inside a transaction after
// checking that the section is editable, then audits the change, recomputes
// onboarding progress and returns the fresh profile.
func (m *Module) updateSection(w http.ResponseWriter, r *http.Request, step string, fn func(ctx context.Context, prof *profileRecord) error) error {
	var view *PrivateProfile
	err := m.deps.Tx.WithTx(r.Context(), func(ctx context.Context) error {
		p, prof, err := m.own(ctx, true)
		if err != nil {
			return err
		}
		if err := editableErr(prof.Status, step); err != nil {
			return err
		}
		if err := fn(ctx, prof); err != nil {
			return err
		}
		if err := m.audit.Record(ctx, auditlog.Entry{
			Action: "lawyer.profile.updated", ActorID: auditlog.ID(p.UserID), ActorRoles: roleNames(p),
			ResourceType: "lawyer_profile", ResourceID: auditlog.ID(prof.ID), Changes: map[string]any{"section": step},
		}); err != nil {
			return err
		}
		if err := m.OnboardingChanged(ctx, prof.ID); err != nil {
			return err
		}
		fresh, err := m.store.profileByID(ctx, prof.ID, false)
		if err != nil {
			return err
		}
		view, err = m.privateView(ctx, fresh)
		return err
	})
	if err != nil {
		return err
	}
	response.OK(w, view, "Saved.")
	return nil
}

type personalRequest struct {
	DisplayName string `json:"display_name" validate:"required,min=2,max=200"`
	Gender      string `json:"gender" validate:"required,oneof=FEMALE MALE NON_BINARY UNDISCLOSED"`
}

func (m *Module) putPersonal(w http.ResponseWriter, r *http.Request) error {
	var in personalRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	return m.updateSection(w, r, StepPersonal, func(ctx context.Context, prof *profileRecord) error {
		return m.store.exec(ctx, `UPDATE lawyer_profiles SET display_name = $2, gender = $3, version = version + 1 WHERE id = $1`,
			prof.ID, strings.Join(strings.Fields(in.DisplayName), " "), in.Gender)
	})
}

type professionalRequest struct {
	Headline        string      `json:"headline" validate:"required,min=5,max=200"`
	Bio             string      `json:"bio" validate:"required,min=50,max=5000"`
	ExperienceYears int         `json:"experience_years" validate:"min=0,max=80"`
	Education       []Education `json:"education" validate:"max=10,dive"`
}

func (m *Module) putProfessional(w http.ResponseWriter, r *http.Request) error {
	var in professionalRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	if in.Education == nil {
		in.Education = []Education{}
	}
	for i, e := range in.Education {
		if e.Year > m.now().Year() {
			return response.Validation([]response.FieldError{{Field: fmt.Sprintf("education[%d].year", i), Code: "range", Message: "cannot be in the future"}})
		}
	}
	edu, _ := json.Marshal(in.Education)
	return m.updateSection(w, r, StepProfessional, func(ctx context.Context, prof *profileRecord) error {
		if prof.EnrolmentDate != nil {
			years := int(m.now().Sub(*prof.EnrolmentDate).Hours()/24/365.25) + 1
			if in.ExperienceYears > years {
				return response.Validation([]response.FieldError{{Field: "experience_years", Code: "range",
					Message: fmt.Sprintf("cannot exceed the years since enrolment (%d)", years)}})
			}
		}
		return m.store.exec(ctx, `UPDATE lawyer_profiles SET headline = $2, bio = $3, experience_years = $4, education = $5,
			version = version + 1 WHERE id = $1`, prof.ID, strings.TrimSpace(in.Headline), strings.TrimSpace(in.Bio), in.ExperienceYears, edu)
	})
}

var enrolmentPattern = regexp.MustCompile(`^[A-Za-z0-9][A-Za-z0-9/(). -]{2,49}$`)

type barRequest struct {
	BarCouncilState string `json:"bar_council_state" validate:"required"`
	EnrolmentNumber string `json:"enrolment_number" validate:"required,min=3,max=50"`
	EnrolmentDate   string `json:"enrolment_date" validate:"required,datetime=2006-01-02"`
}

func (m *Module) putBarEnrolment(w http.ResponseWriter, r *http.Request) error {
	var in barRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	var fields []response.FieldError
	if !slices.Contains(BarCouncils, in.BarCouncilState) {
		fields = append(fields, response.FieldError{Field: "bar_council_state", Code: "oneof", Message: "must be a State Bar Council"})
	}
	number := strings.ToUpper(strings.TrimSpace(in.EnrolmentNumber))
	if !enrolmentPattern.MatchString(number) {
		fields = append(fields, response.FieldError{Field: "enrolment_number", Code: "format", Message: "contains unsupported characters"})
	}
	date, _ := time.Parse("2006-01-02", in.EnrolmentDate)
	if date.Year() < 1950 || !date.Before(m.now()) {
		fields = append(fields, response.FieldError{Field: "enrolment_date", Code: "range", Message: "must be a past date after 1950"})
	}
	if len(fields) > 0 {
		return response.Validation(fields)
	}
	return m.updateSection(w, r, StepBarEnrolment, func(ctx context.Context, prof *profileRecord) error {
		err := m.store.exec(ctx, `UPDATE lawyer_profiles SET bar_council_state = $2, enrolment_number = $3, enrolment_date = $4,
			version = version + 1 WHERE id = $1`, prof.ID, in.BarCouncilState, number, date)
		if isUnique(err) {
			return response.Conflict(CodeEnrolmentRegistered, "This Bar Council enrolment is already registered to another lawyer.")
		}
		return err
	})
}

type practiceAreasRequest struct {
	Areas []struct {
		CategoryID      string `json:"category_id" validate:"required,uuid"`
		IsPrimary       bool   `json:"is_primary"`
		YearsExperience *int16 `json:"years_experience" validate:"omitempty,min=0,max=80"`
	} `json:"areas" validate:"required,min=1,max=10,dive"`
}

func (m *Module) putPracticeAreas(w http.ResponseWriter, r *http.Request) error {
	var in practiceAreasRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	areas, err := m.parsePracticeAreas(r.Context(), in)
	if err != nil {
		return err
	}
	return m.updateSection(w, r, StepPracticeAreas, func(ctx context.Context, prof *profileRecord) error {
		return m.store.replacePracticeAreas(ctx, prof.ID, areas)
	})
}

// parsePracticeAreas checks duplicates, the single primary area and that
// every category is active.
func (m *Module) parsePracticeAreas(ctx context.Context, in practiceAreasRequest) ([]practiceArea, error) {
	areas := make([]practiceArea, 0, len(in.Areas))
	ids := make([]uuid.UUID, 0, len(in.Areas))
	primaries := 0
	seen := map[uuid.UUID]bool{}
	var fields []response.FieldError
	for i, a := range in.Areas {
		id, _ := uuid.Parse(a.CategoryID)
		if seen[id] {
			fields = append(fields, response.FieldError{Field: fmt.Sprintf("areas[%d].category_id", i), Code: "duplicate", Message: "is listed twice"})
		}
		seen[id] = true
		if a.IsPrimary {
			primaries++
		}
		ids = append(ids, id)
		areas = append(areas, practiceArea{CategoryID: id, IsPrimary: a.IsPrimary, YearsExperience: a.YearsExperience})
	}
	if primaries != 1 {
		fields = append(fields, response.FieldError{Field: "areas", Code: "primary", Message: "exactly one area must be primary"})
	}
	if m.categories != nil {
		active, err := m.categories.ActiveIDs(ctx, ids)
		if err != nil {
			return nil, err
		}
		for i, id := range ids {
			if !active[id] {
				fields = append(fields, response.FieldError{Field: fmt.Sprintf("areas[%d].category_id", i), Code: "not_found", Message: "is not an available category"})
			}
		}
	}
	if len(fields) > 0 {
		return nil, response.Validation(fields)
	}
	return areas, nil
}

var languageCode = regexp.MustCompile(`^[a-z]{2,3}$`)

type languagesRequest struct {
	Languages []struct {
		Code        string  `json:"code" validate:"required"`
		Proficiency *string `json:"proficiency" validate:"omitempty,oneof=NATIVE FLUENT CONVERSATIONAL"`
	} `json:"languages" validate:"required,min=1,max=10,dive"`
}

func (m *Module) putLanguages(w http.ResponseWriter, r *http.Request) error {
	var in languagesRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	var fields []response.FieldError
	langs := make([]Language, 0, len(in.Languages))
	seen := map[string]bool{}
	for i, l := range in.Languages {
		if !languageCode.MatchString(l.Code) {
			fields = append(fields, response.FieldError{Field: fmt.Sprintf("languages[%d].code", i), Code: "iso639", Message: "must be an ISO 639 code such as en or hi"})
		} else if seen[l.Code] {
			fields = append(fields, response.FieldError{Field: fmt.Sprintf("languages[%d].code", i), Code: "duplicate", Message: "is listed twice"})
		}
		seen[l.Code] = true
		langs = append(langs, Language{Code: l.Code, Proficiency: l.Proficiency})
	}
	if len(fields) > 0 {
		return response.Validation(fields)
	}
	return m.updateSection(w, r, StepLanguages, func(ctx context.Context, prof *profileRecord) error {
		return m.store.replaceLanguages(ctx, prof.ID, langs)
	})
}

var stateCode = regexp.MustCompile(`^IN-[A-Z]{2}$`)

type jurisdictionRequest struct {
	Courts         []string `json:"courts" validate:"required,min=1,max=20,unique,dive,min=3,max=150"`
	PracticeStates []string `json:"practice_states" validate:"required,min=1,max=36,unique,dive"`
}

func (m *Module) putJurisdiction(w http.ResponseWriter, r *http.Request) error {
	var in jurisdictionRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	for i, s := range in.PracticeStates {
		if !stateCode.MatchString(s) {
			return response.Validation([]response.FieldError{{Field: fmt.Sprintf("practice_states[%d]", i), Code: "iso3166",
				Message: "must be an ISO 3166-2:IN code such as IN-KA"}})
		}
	}
	courts := make([]string, len(in.Courts))
	for i, c := range in.Courts {
		courts[i] = strings.Join(strings.Fields(c), " ")
	}
	return m.updateSection(w, r, StepJurisdiction, func(ctx context.Context, prof *profileRecord) error {
		return m.store.exec(ctx, `UPDATE lawyer_profiles SET courts = $2, practice_states = $3, version = version + 1 WHERE id = $1`,
			prof.ID, courts, in.PracticeStates)
	})
}

type officeRequest struct {
	Address  OfficeAddress `json:"address" validate:"required"`
	Location *GeoPoint     `json:"location"`
	Timezone string        `json:"timezone" validate:"required,max=64"`
}

func (m *Module) putOffice(w http.ResponseWriter, r *http.Request) error {
	var in officeRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	if _, err := time.LoadLocation(in.Timezone); err != nil || in.Timezone == "Local" {
		return response.Validation([]response.FieldError{{Field: "timezone", Code: "timezone", Message: "must be an IANA time zone such as Asia/Kolkata"}})
	}
	if in.Address.PostalCode[0] == '0' {
		return response.Validation([]response.FieldError{{Field: "address.postal_code", Code: "postal_code", Message: "must be a 6-digit PIN code"}})
	}
	in.Address.City = strings.TrimSpace(in.Address.City)
	in.Address.State = strings.TrimSpace(in.Address.State)
	addr, _ := json.Marshal(in.Address)
	return m.updateSection(w, r, StepOffice, func(ctx context.Context, prof *profileRecord) error {
		var lat, lng *float64
		if in.Location != nil {
			lat, lng = &in.Location.Lat, &in.Location.Lng
		}
		return m.store.exec(ctx, `
			UPDATE lawyer_profiles SET office_address = $2, city = $3, state = $4, timezone = $5,
			       office_location = CASE WHEN $6::float8 IS NULL THEN NULL
			                              ELSE ST_SetSRID(ST_MakePoint($7::float8, $6::float8), 4326)::geography END,
			       version = version + 1
			 WHERE id = $1`, prof.ID, addr, in.Address.City, in.Address.State, in.Timezone, lat, lng)
	})
}

type consultationTypesRequest struct {
	Modes []string `json:"modes" validate:"required,min=1,max=4,unique,dive,oneof=VIDEO AUDIO CHAT IN_PERSON"`
}

func (m *Module) putConsultationTypes(w http.ResponseWriter, r *http.Request) error {
	var in consultationTypesRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	return m.updateSection(w, r, StepConsultationTypes, func(ctx context.Context, prof *profileRecord) error {
		if slices.Contains(in.Modes, "IN_PERSON") && (len(prof.OfficeAddress) == 0 || string(prof.OfficeAddress) == "null") {
			return response.Validation([]response.FieldError{{Field: "modes", Code: "office_required",
				Message: "in-person consultations require an office address"}})
		}
		if err := m.modesStillCovered(ctx, prof.ID, in.Modes); err != nil {
			return err
		}
		return m.store.exec(ctx, `UPDATE lawyer_profiles SET consultation_modes = $2, version = version + 1 WHERE id = $1`, prof.ID, in.Modes)
	})
}

// modesStillCovered refuses to drop a consultation type that active services use.
func (m *Module) modesStillCovered(ctx context.Context, profileID uuid.UUID, modes []string) error {
	if m.services == nil {
		return nil
	}
	sum, err := m.services.Summary(ctx, profileID)
	if err != nil {
		return err
	}
	for _, used := range sum.Modes {
		if !slices.Contains(modes, used) {
			return response.Conflict(CodeModeInUse, "Active services use "+used+"; deactivate them before removing this consultation type.")
		}
	}
	return nil
}

func roleNames(p *authz.Principal) []string {
	out := make([]string, len(p.Roles))
	for i, r := range p.Roles {
		out[i] = string(r)
	}
	return out
}
