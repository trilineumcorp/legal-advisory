package lawyers

import (
	"errors"
	"slices"
	"testing"
	"time"

	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/pkg/response"
)

func ptr[T any](v T) *T { return &v }

func completeInput() progressInput {
	now := time.Date(2026, 10, 8, 0, 0, 0, 0, time.UTC)
	return progressInput{
		Status: StatusDraft, Gender: ptr("FEMALE"), Headline: ptr("Family lawyer"),
		Bio:             ptr("Practising family law for nine years, focusing on mediation and custody."),
		ExperienceYears: 9, BarCouncil: ptr("KARNATAKA"), EnrolmentNumber: ptr("KAR/1/2015"),
		EnrolmentDate: ptr(time.Date(2015, 7, 1, 0, 0, 0, 0, time.UTC)), PracticeAreas: 2, PrimaryAreas: 1,
		Languages: 1, Courts: 1, PracticeStates: 1, HasOffice: true, Modes: []string{"VIDEO"},
		ActiveServices: 1, ServiceModes: []string{"VIDEO"}, HasAvailability: true,
		CurrentDocTypes: []string{"BAR_ID_CARD", "GOVT_ID", "PHOTO"}, Now: now,
	}
}

func stepOf(t *testing.T, steps []StepState, name string) StepState {
	t.Helper()
	for _, s := range steps {
		if s.Step == name {
			return s
		}
	}
	t.Fatalf("step %s missing", name)
	return StepState{}
}

func TestChecklistCompleteDraftIsReadyToSubmit(t *testing.T) {
	steps := checklist(completeInput())
	if len(steps) != len(Steps) || len(Steps) != 13 {
		t.Fatalf("got %d steps", len(steps))
	}
	for i, s := range steps {
		if s.Step != Steps[i] {
			t.Fatalf("step %d = %s, want %s", i, s.Step, Steps[i])
		}
	}
	if _, ok := readyToSubmit(steps); !ok {
		t.Fatal("complete profile is not ready to submit")
	}
	if got := currentStep(steps); got != StepSubmission {
		t.Fatalf("current step = %s, want SUBMISSION", got)
	}
}

func TestChecklistReportsEachMissingRequirement(t *testing.T) {
	cases := []struct {
		name   string
		mutate func(*progressInput)
		step   string
	}{
		{"gender", func(in *progressInput) { in.Gender = nil }, StepPersonal},
		{"short bio", func(in *progressInput) { in.Bio = ptr("Too short") }, StepProfessional},
		{"experience above enrolment", func(in *progressInput) { in.ExperienceYears = 30 }, StepProfessional},
		{"no enrolment", func(in *progressInput) { in.EnrolmentNumber = nil }, StepBarEnrolment},
		{"no areas", func(in *progressInput) { in.PracticeAreas, in.PrimaryAreas = 0, 0 }, StepPracticeAreas},
		{"two primaries", func(in *progressInput) { in.PrimaryAreas = 2 }, StepPracticeAreas},
		{"no languages", func(in *progressInput) { in.Languages = 0 }, StepLanguages},
		{"no courts", func(in *progressInput) { in.Courts = 0 }, StepJurisdiction},
		{"no office", func(in *progressInput) { in.HasOffice = false }, StepOffice},
		{"no modes", func(in *progressInput) { in.Modes = nil }, StepConsultationTypes},
		{"no services", func(in *progressInput) { in.ActiveServices = 0 }, StepServices},
		{"service mode disabled", func(in *progressInput) { in.ServiceModes = []string{"CHAT"} }, StepServices},
		{"no prices", func(in *progressInput) { in.ActiveServices = 0 }, StepPricing},
		{"no availability", func(in *progressInput) { in.HasAvailability = false }, StepAvailability},
		{"no bar document", func(in *progressInput) { in.CurrentDocTypes = []string{"GOVT_ID", "PHOTO"} }, StepDocuments},
		{"no photo", func(in *progressInput) { in.CurrentDocTypes = []string{"BAR_ENROLMENT_CERT", "GOVT_ID"} }, StepDocuments},
		{"no government id", func(in *progressInput) { in.CurrentDocTypes = []string{"BAR_ENROLMENT_CERT", "PHOTO"} }, StepDocuments},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			in := completeInput()
			tc.mutate(&in)
			steps := checklist(in)
			s := stepOf(t, steps, tc.step)
			if s.Complete || len(s.Missing) == 0 {
				t.Fatalf("%s should be incomplete: %+v", tc.step, s)
			}
			incomplete, ok := readyToSubmit(steps)
			if ok || !slices.ContainsFunc(incomplete, func(x StepState) bool { return x.Step == tc.step }) {
				t.Fatalf("submission should be blocked by %s", tc.step)
			}
		})
	}
}

func TestChecklistSubmissionStep(t *testing.T) {
	for status, done := range map[string]bool{
		StatusDraft: false, StatusMoreInfo: false, StatusRejected: false,
		StatusSubmitted: true, StatusUnderReview: true, StatusApproved: true, StatusSuspended: true,
	} {
		in := completeInput()
		in.Status = status
		if got := stepOf(t, checklist(in), StepSubmission).Complete; got != done {
			t.Errorf("%s: submission complete = %v, want %v", status, got, done)
		}
	}
	in := completeInput()
	in.Status = StatusApproved
	if got := currentStep(checklist(in)); got != stepComplete {
		t.Fatalf("approved current step = %s", got)
	}
}

func errCode(err error) string {
	var e *response.Error
	if errors.As(err, &e) {
		return e.Code
	}
	return ""
}

func TestEditableErr(t *testing.T) {
	for _, step := range Steps {
		for _, status := range []string{StatusDraft, StatusMoreInfo, StatusRejected} {
			if err := editableErr(status, step); err != nil {
				t.Errorf("%s/%s should be editable: %v", status, step, err)
			}
		}
		for _, status := range []string{StatusSubmitted, StatusUnderReview} {
			if got := errCode(editableErr(status, step)); got != CodeProfileLocked {
				t.Errorf("%s/%s = %q, want PROFILE_LOCKED", status, step, got)
			}
		}
		if got := errCode(editableErr(StatusSuspended, step)); got != CodeProfileSuspended {
			t.Errorf("SUSPENDED/%s = %q", step, got)
		}
		want := ""
		if slices.Contains(regulatedSteps, step) {
			want = CodeReverificationRequired
		}
		if got := errCode(editableErr(StatusApproved, step)); got != want {
			t.Errorf("APPROVED/%s = %q, want %q", step, got, want)
		}
	}
	// Reading is always allowed.
	for _, status := range []string{StatusSubmitted, StatusSuspended, StatusApproved} {
		if err := editableErr(status, ""); err != nil {
			t.Errorf("read in %s refused", status)
		}
	}
}

func TestCursors(t *testing.T) {
	id := uuid.New()
	got, err := decodeIDCursor(encodeIDCursor(id))
	if err != nil || got != id {
		t.Fatalf("id cursor round trip: %v %v", got, err)
	}
	ts := time.Date(2026, 10, 8, 10, 30, 0, 123456000, time.UTC)
	gotT, gotID, err := decodeTimeCursor(encodeTimeCursor(ts, id))
	if err != nil || !gotT.Equal(ts) || gotID != id {
		t.Fatalf("time cursor round trip: %v %v %v", gotT, gotID, err)
	}
	for _, bad := range []string{"", "!!!", "bm90LWEtY3Vyc29y", encodeIDCursor(id) + "x"} {
		if _, err := decodeIDCursor(bad); err == nil {
			t.Errorf("id cursor %q accepted", bad)
		}
		if _, _, err := decodeTimeCursor(bad); err == nil {
			t.Errorf("time cursor %q accepted", bad)
		}
	}
}

func TestCleanFilename(t *testing.T) {
	for in, want := range map[string]string{
		"certificate.pdf":         "certificate.pdf",
		"../../etc/passwd":        "passwd",
		`C:\Users\me\id card.png`: "id card.png",
		"bad\"name\x00.pdf":       "badname.pdf",
	} {
		if got, ok := cleanFilename(in); !ok || got != want {
			t.Errorf("cleanFilename(%q) = %q, %v; want %q", in, got, ok, want)
		}
	}
	for _, in := range []string{"", "..", "/", "   "} {
		if _, ok := cleanFilename(in); ok {
			t.Errorf("cleanFilename(%q) accepted", in)
		}
	}
}
