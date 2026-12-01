//go:build integration

package tests

import (
	"bytes"
	"context"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"image"
	"image/color"
	"image/png"
	"io"
	"net/http"
	"net/url"
	"strings"
	"testing"

	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/pkg/storage"
)

// ---------------------------------------------------------------------------
// helpers
// ---------------------------------------------------------------------------

const familyTemplate = "family-law-consultation"

func pdfBytes(extra string) []byte {
	return []byte("%PDF-1.4\n1 0 obj << /Type /Catalog >> endobj\n% " + extra + "\ntrailer << >>\n%%EOF\n")
}

func pngBytes(t *testing.T) []byte {
	t.Helper()
	img := image.NewRGBA(image.Rect(0, 0, 32, 32))
	for y := 0; y < 32; y++ {
		for x := 0; x < 32; x++ {
			img.Set(x, y, color.RGBA{uint8(x * 8), uint8(y * 8), 120, 255})
		}
	}
	var b bytes.Buffer
	if err := png.Encode(&b, img); err != nil {
		t.Fatal(err)
	}
	return b.Bytes()
}

type lawyerDoc struct {
	ID             uuid.UUID  `json:"id"`
	DocType        string     `json:"doc_type"`
	Status         string     `json:"status"`
	MimeType       string     `json:"mime_type"`
	SizeBytes      int64      `json:"size_bytes"`
	SHA256         string     `json:"sha256"`
	Filename       *string    `json:"original_filename"`
	VerificationID *uuid.UUID `json:"verification_id"`
}

type onboardingDoc struct {
	VerificationStatus string `json:"verification_status"`
	CurrentStep        string `json:"current_step"`
	CanSubmit          bool   `json:"can_submit"`
	Steps              []struct {
		Step     string   `json:"step"`
		Complete bool     `json:"complete"`
		Editable bool     `json:"editable"`
		Missing  []string `json:"missing"`
	} `json:"steps"`
	LatestDecision *struct {
		Status string  `json:"status"`
		Reason *string `json:"reason"`
	} `json:"latest_decision"`
}

// catalogue resolves the seeded family-law category and its consultation template.
func (e *authEnv) catalogue() (categoryID, templateID uuid.UUID) {
	e.t.Helper()
	r := e.call(http.MethodGet, "/api/v1/categories", "", nil)
	expectStatus(e.t, r, http.StatusOK, "")
	var cats struct {
		Items []struct {
			ID       uuid.UUID `json:"id"`
			Slug     string    `json:"slug"`
			Children []struct {
				ID   uuid.UUID `json:"id"`
				Slug string    `json:"slug"`
			} `json:"children"`
		} `json:"items"`
	}
	r.decode(e.t, &cats)
	for _, c := range cats.Items {
		if c.Slug == "family-law" {
			categoryID = c.ID
		}
	}
	if categoryID == uuid.Nil {
		e.t.Fatalf("family-law category not seeded: %s", r.Raw)
	}
	r = e.call(http.MethodGet, "/api/v1/services?category_id="+categoryID.String(), "", nil)
	expectStatus(e.t, r, http.StatusOK, "")
	var tmpl struct {
		Items []struct {
			ID   uuid.UUID `json:"id"`
			Slug string    `json:"slug"`
		} `json:"items"`
	}
	r.decode(e.t, &tmpl)
	for _, x := range tmpl.Items {
		if x.Slug == familyTemplate {
			templateID = x.ID
		}
	}
	if templateID == uuid.Nil {
		e.t.Fatalf("%s template not found: %s", familyTemplate, r.Raw)
	}
	return categoryID, templateID
}

func (e *authEnv) onboarding(token string) onboardingDoc {
	e.t.Helper()
	r := e.call(http.MethodGet, "/api/v1/lawyer/onboarding", token, nil)
	expectStatus(e.t, r, http.StatusOK, "")
	var d onboardingDoc
	r.decode(e.t, &d)
	return d
}

func (e *authEnv) profileID(token string) uuid.UUID {
	e.t.Helper()
	r := e.call(http.MethodGet, "/api/v1/lawyer/profile", token, nil)
	expectStatus(e.t, r, http.StatusOK, "")
	var p struct {
		ID uuid.UUID `json:"id"`
	}
	r.decode(e.t, &p)
	return p.ID
}

// uploadDocument runs the presign → direct upload → complete flow.
func (e *authEnv) uploadDocument(token, docType, contentType string, body []byte) apiResponse {
	e.t.Helper()
	r := e.call(http.MethodPost, "/api/v1/lawyer/documents/upload-url", token, map[string]any{
		"doc_type": docType, "content_type": contentType, "size_bytes": len(body), "filename": strings.ToLower(docType) + ".bin",
	})
	expectStatus(e.t, r, http.StatusCreated, "")
	var up avatarUpload
	r.decode(e.t, &up)
	if code := uploadTo(e.t, up, body); code != http.StatusOK {
		e.t.Fatalf("direct upload status %d", code)
	}
	return e.call(http.MethodPost, "/api/v1/lawyer/documents/complete", token, map[string]any{"upload_id": up.UploadID})
}

func (e *authEnv) mustUploadDocument(token, docType, contentType string, body []byte) lawyerDoc {
	e.t.Helper()
	r := e.uploadDocument(token, docType, contentType, body)
	expectStatus(e.t, r, http.StatusOK, "")
	var d lawyerDoc
	r.decode(e.t, &d)
	return d
}

type onboardedLawyer struct {
	token     string
	userID    uuid.UUID
	profileID uuid.UUID
	serviceID uuid.UUID
	city      string
	enrolment string
}

// onboardLawyer registers a lawyer and completes steps 1–12 through the API.
func (e *authEnv) onboardLawyer() onboardedLawyer {
	e.t.Helper()
	categoryID, templateID := e.catalogue()
	tk := e.register("lawyer", newPhone(), newEmail())
	l := onboardedLawyer{token: tk.AccessToken, userID: tk.User.ID, city: "Testpur " + randomCode(8),
		enrolment: "KAR/" + randomCode(6) + "/2015"}
	steps := []struct {
		path string
		body any
	}{
		{"personal", map[string]any{"display_name": "Adv. Meera  Iyer", "gender": "FEMALE"}},
		{"professional", map[string]any{
			"headline": "Family law advocate", "experience_years": 9,
			"bio":       "Practising family law since 2015 with a focus on mediation, custody and maintenance matters.",
			"education": []map[string]any{{"degree": "LLB", "institution": "National Law School", "year": 2014}},
		}},
		{"bar-enrolment", map[string]any{"bar_council_state": "KARNATAKA", "enrolment_number": l.enrolment, "enrolment_date": "2015-07-01"}},
		{"practice-areas", map[string]any{"areas": []map[string]any{{"category_id": categoryID, "is_primary": true, "years_experience": 9}}}},
		{"languages", map[string]any{"languages": []map[string]any{{"code": "en", "proficiency": "FLUENT"}, {"code": "kn"}}}},
		{"jurisdiction", map[string]any{"courts": []string{"High Court of Karnataka", "Family Court, Bengaluru"}, "practice_states": []string{"IN-KA"}}},
		{"office", map[string]any{
			"address":  map[string]any{"line1": "14 Secret Residency Road", "city": l.city, "state": "Karnataka", "postal_code": "560025"},
			"location": map[string]any{"lat": 12.97, "lng": 77.6}, "timezone": "Asia/Kolkata",
		}},
		{"consultation-types", map[string]any{"modes": []string{"VIDEO", "AUDIO"}}},
	}
	for _, s := range steps {
		r := e.call(http.MethodPut, "/api/v1/lawyer/profile/"+s.path, l.token, s.body)
		expectStatus(e.t, r, http.StatusOK, "")
	}
	r := e.call(http.MethodPost, "/api/v1/lawyer/services", l.token, map[string]any{
		"legal_service_id": templateID, "mode": "VIDEO", "duration_minutes": 30, "price_amount": 100000,
	})
	expectStatus(e.t, r, http.StatusCreated, "")
	var svc struct {
		ID uuid.UUID `json:"id"`
	}
	r.decode(e.t, &svc)
	l.serviceID = svc.ID
	r = e.call(http.MethodPut, "/api/v1/lawyer/pricing", l.token, map[string]any{"items": []map[string]any{{"service_id": svc.ID, "price_amount": 150000}}})
	expectStatus(e.t, r, http.StatusOK, "")
	r = e.call(http.MethodPut, "/api/v1/lawyer/availability", l.token, map[string]any{
		"timezone": "Asia/Kolkata", "min_notice_minutes": 120, "booking_horizon_days": 30, "buffer_minutes": 10,
		"rules": []map[string]any{{"weekday": 1, "start": "10:00", "end": "13:00"}, {"weekday": 3, "start": "14:00", "end": "18:00"}},
	})
	expectStatus(e.t, r, http.StatusOK, "")
	e.mustUploadDocument(l.token, "BAR_ENROLMENT_CERT", "application/pdf", pdfBytes("bar"))
	e.mustUploadDocument(l.token, "GOVT_ID", "application/pdf", pdfBytes("id"))
	e.mustUploadDocument(l.token, "PHOTO", "image/png", pngBytes(e.t))
	l.profileID = e.profileID(l.token)
	return l
}

func (e *authEnv) submit(token string) uuid.UUID {
	e.t.Helper()
	r := e.call(http.MethodPost, "/api/v1/lawyer/verification/submit", token, map[string]any{"declaration": true})
	expectStatus(e.t, r, http.StatusAccepted, "")
	var v struct {
		ID uuid.UUID `json:"id"`
	}
	r.decode(e.t, &v)
	return v.ID
}

var fullChecklist = map[string]bool{
	"identity_matches_documents": true, "enrolment_verified_with_bar_council": true,
	"documents_legible_and_valid": true, "profile_content_appropriate": true,
}

func (e *authEnv) admin(method, path, token string, body any, want int) apiResponse {
	e.t.Helper()
	r := e.call(method, "/api/v1/admin"+path, token, body)
	expectStatus(e.t, r, want, "")
	return r
}

// visible reports whether the lawyer is publicly discoverable, checking the
// profile endpoint and the directory listing.
func (e *authEnv) visible(l onboardedLawyer) bool {
	e.t.Helper()
	r := e.call(http.MethodGet, "/api/v1/lawyers/"+l.profileID.String(), "", nil)
	byProfile := r.Status == http.StatusOK
	if !byProfile && r.Status != http.StatusNotFound {
		e.t.Fatalf("public profile status %d: %s", r.Status, r.Raw)
	}
	r = e.call(http.MethodGet, "/api/v1/lawyers?city="+url.QueryEscape(l.city), "", nil)
	expectStatus(e.t, r, http.StatusOK, "")
	var list struct {
		Items []struct {
			ID uuid.UUID `json:"id"`
		} `json:"items"`
	}
	r.decode(e.t, &list)
	inList := false
	for _, it := range list.Items {
		if it.ID == l.profileID {
			inList = true
		}
	}
	if byProfile != inList {
		e.t.Fatalf("profile endpoint (%v) and listing (%v) disagree", byProfile, inList)
	}
	return byProfile
}

// ---------------------------------------------------------------------------
// Full workflow: onboarding → submission → review → approval → suspension
// ---------------------------------------------------------------------------

func TestLawyerOnboardingToApproval(t *testing.T) {
	st := minioStorage(t)
	e := buildEnv(t, nil, st)

	// A fresh lawyer starts in DRAFT and cannot submit yet.
	fresh := e.register("lawyer", newPhone(), newEmail())
	ob := e.onboarding(fresh.AccessToken)
	if ob.VerificationStatus != "DRAFT" || ob.CanSubmit || ob.CurrentStep != "PERSONAL" || len(ob.Steps) != 13 {
		t.Fatalf("fresh onboarding = %+v", ob)
	}
	r := e.call(http.MethodPost, "/api/v1/lawyer/verification/submit", fresh.AccessToken, map[string]any{"declaration": true})
	expectStatus(t, r, http.StatusUnprocessableEntity, "ONBOARDING_INCOMPLETE")
	if steps, _ := r.Error.Details["steps"].([]any); len(steps) == 0 {
		t.Fatalf("incomplete steps not listed: %s", r.Raw)
	}

	l := e.onboardLawyer()
	ob = e.onboarding(l.token)
	if !ob.CanSubmit || ob.CurrentStep != "SUBMISSION" {
		t.Fatalf("after steps 1-12: %+v", ob)
	}
	for _, s := range ob.Steps {
		if s.Step != "SUBMISSION" && !s.Complete {
			t.Fatalf("step %s incomplete: %v", s.Step, s.Missing)
		}
	}
	if e.visible(l) {
		t.Fatal("DRAFT lawyer is publicly visible")
	}

	// The declaration must be true.
	r = e.call(http.MethodPost, "/api/v1/lawyer/verification/submit", l.token, map[string]any{"declaration": false})
	expectStatus(t, r, http.StatusUnprocessableEntity, "VALIDATION_FAILED")

	verificationID := e.submit(l.token)
	if e.visible(l) {
		t.Fatal("SUBMITTED lawyer is publicly visible")
	}
	if n := auditCount(t, "lawyer.verification.submitted", verificationID); n != 1 {
		t.Fatalf("submission audit rows = %d", n)
	}

	// Everything is locked while under verification.
	r = e.call(http.MethodPut, "/api/v1/lawyer/profile/personal", l.token, map[string]any{"display_name": "Changed Name", "gender": "FEMALE"})
	expectStatus(t, r, http.StatusConflict, "PROFILE_LOCKED")
	r = e.call(http.MethodPut, "/api/v1/lawyer/pricing", l.token, map[string]any{"items": []map[string]any{{"service_id": l.serviceID, "price_amount": 99900}}})
	expectStatus(t, r, http.StatusConflict, "PROFILE_LOCKED")
	r = e.call(http.MethodPost, "/api/v1/lawyer/documents/upload-url", l.token, map[string]any{
		"doc_type": "OTHER", "content_type": "application/pdf", "size_bytes": 100, "filename": "x.pdf"})
	expectStatus(t, r, http.StatusConflict, "PROFILE_LOCKED")
	r = e.call(http.MethodPost, "/api/v1/lawyer/verification/submit", l.token, map[string]any{"declaration": true})
	expectStatus(t, r, http.StatusConflict, "INVALID_STATUS_TRANSITION")

	// Documents are linked to the attempt.
	r = e.call(http.MethodGet, "/api/v1/lawyer/documents", l.token, nil)
	expectStatus(t, r, http.StatusOK, "")
	var docs struct {
		Items []lawyerDoc `json:"items"`
	}
	r.decode(t, &docs)
	if len(docs.Items) != 3 {
		t.Fatalf("documents = %d", len(docs.Items))
	}
	for _, d := range docs.Items {
		if d.VerificationID == nil || *d.VerificationID != verificationID {
			t.Fatalf("document %s not linked to the verification", d.DocType)
		}
	}

	admin, adminID := e.staffToken("ADMIN")

	// Queue shows the submission; detail has the snapshot and document metadata.
	e.admin(http.MethodGet, "/verifications?status=SUBMITTED&limit=100", "", nil, http.StatusUnauthorized)
	r = e.admin(http.MethodGet, "/verifications?status=SUBMITTED&limit=100", admin, nil, http.StatusOK)
	if !strings.Contains(r.Raw, verificationID.String()) {
		t.Fatalf("submission missing from queue: %s", r.Raw)
	}
	r = e.admin(http.MethodGet, "/verifications/"+verificationID.String(), admin, nil, http.StatusOK)
	var detail struct {
		Status      string          `json:"status"`
		Application json.RawMessage `json:"application"`
		Documents   []lawyerDoc     `json:"documents"`
	}
	r.decode(t, &detail)
	if detail.Status != "SUBMITTED" || len(detail.Documents) != 3 || !bytes.Contains(detail.Application, []byte(l.enrolment)) {
		t.Fatalf("detail = %s", r.Raw)
	}
	if strings.Contains(r.Raw, "object_key") || strings.Contains(r.Raw, "lawyer-documents/") {
		t.Fatal("storage keys leaked to the admin API")
	}

	// Deciding before review has started is an invalid transition.
	r = e.call(http.MethodPost, "/api/v1/admin/verifications/"+verificationID.String()+"/approve", admin, map[string]any{"checklist": fullChecklist})
	expectStatus(t, r, http.StatusConflict, "INVALID_STATUS_TRANSITION")

	e.admin(http.MethodPost, "/verifications/"+verificationID.String()+"/start-review", admin, nil, http.StatusOK)
	if n := auditCount(t, "lawyer.verification.review_started", verificationID); n != 1 {
		t.Fatalf("review audit rows = %d", n)
	}
	r = e.call(http.MethodPost, "/api/v1/admin/verifications/"+verificationID.String()+"/start-review", admin, nil)
	expectStatus(t, r, http.StatusConflict, "INVALID_STATUS_TRANSITION")
	if e.visible(l) {
		t.Fatal("UNDER_REVIEW lawyer is publicly visible")
	}

	// Only the assigned reviewer decides.
	other, _ := e.staffToken("ADMIN")
	r = e.call(http.MethodPost, "/api/v1/admin/verifications/"+verificationID.String()+"/approve", other, map[string]any{"checklist": fullChecklist})
	expectStatus(t, r, http.StatusConflict, "REVIEW_ASSIGNED_TO_ANOTHER_REVIEWER")

	// The checklist must be complete.
	r = e.call(http.MethodPost, "/api/v1/admin/verifications/"+verificationID.String()+"/approve", admin,
		map[string]any{"checklist": map[string]bool{"identity_matches_documents": true}})
	expectStatus(t, r, http.StatusUnprocessableEntity, "VALIDATION_FAILED")

	e.admin(http.MethodPost, "/verifications/"+verificationID.String()+"/approve", admin,
		map[string]any{"checklist": fullChecklist, "internal_notes": "Verified with the Karnataka State Bar Council roll."}, http.StatusOK)
	if n := auditCount(t, "lawyer.verification.approved", verificationID); n != 1 {
		t.Fatalf("approval audit rows = %d", n)
	}
	var actor uuid.UUID
	if err := requireDB(t).QueryRow(context.Background(),
		`SELECT actor_id FROM audit_logs WHERE action = 'lawyer.verification.approved' AND resource_id = $1`, verificationID).Scan(&actor); err != nil || actor != adminID {
		t.Fatalf("approval actor = %v (%v), want %v", actor, err, adminID)
	}

	// APPROVED: discoverable, with only public fields.
	if !e.visible(l) {
		t.Fatal("APPROVED lawyer is not visible")
	}
	r = e.call(http.MethodGet, "/api/v1/lawyers/"+l.profileID.String(), "", nil)
	var pub struct {
		DisplayName string `json:"display_name"`
		City        string `json:"city"`
		Verified    bool   `json:"verified"`
		Services    []struct {
			Price struct {
				Amount int64 `json:"amount"`
			} `json:"price"`
			Pricing priceBreakdown `json:"pricing"`
		} `json:"services"`
		PracticeAreas []struct {
			Category struct {
				Slug string `json:"slug"`
			} `json:"category"`
		} `json:"practice_areas"`
	}
	r.decode(t, &pub)
	if pub.DisplayName != "Adv. Meera Iyer" || pub.City != l.city || !pub.Verified || len(pub.Services) != 1 ||
		pub.Services[0].Price.Amount != 150000 || pub.Services[0].Pricing.Total != 150000 || len(pub.PracticeAreas) != 1 || pub.PracticeAreas[0].Category.Slug != "family-law" {
		t.Fatalf("public profile = %s", r.Raw)
	}
	for _, private := range []string{l.enrolment, "enrolment_number", "Secret Residency", "line1", "postal_code", "documents",
		"internal_notes", "sha256", "user_id", "phone", "email", "min_notice", "commission", "lawyer_earnings"} {
		if strings.Contains(r.Raw, private) {
			t.Fatalf("public profile exposes %q: %s", private, r.Raw)
		}
	}
	// Slug lookup works too; filters narrow the directory.
	var slug string
	_ = requireDB(t).QueryRow(context.Background(), `SELECT slug FROM lawyer_profiles WHERE id = $1`, l.profileID).Scan(&slug)
	expectStatus(t, e.call(http.MethodGet, "/api/v1/lawyers/"+slug, "", nil), http.StatusOK, "")
	for query, want := range map[string]bool{
		"&category=family-law": true, "&category=criminal-law": false, "&category=no-such-category": false,
		"&language=kn": true, "&language=ta": false, "&mode=VIDEO": true, "&mode=CHAT": false,
	} {
		r = e.call(http.MethodGet, "/api/v1/lawyers?city="+url.QueryEscape(l.city)+query, "", nil)
		expectStatus(t, r, http.StatusOK, "")
		if got := strings.Contains(r.Raw, l.profileID.String()); got != want {
			t.Fatalf("filter %s: listed = %v, want %v", query, got, want)
		}
	}
	expectStatus(t, e.call(http.MethodGet, "/api/v1/lawyers?mode=TELEPATHY", "", nil), http.StatusUnprocessableEntity, "VALIDATION_FAILED")

	// After approval, verified sections need re-verification; others stay editable.
	r = e.call(http.MethodPut, "/api/v1/lawyer/profile/bar-enrolment", l.token, map[string]any{
		"bar_council_state": "DELHI", "enrolment_number": "D/1/2010", "enrolment_date": "2010-01-01"})
	expectStatus(t, r, http.StatusConflict, "REVERIFICATION_REQUIRED")
	r = e.call(http.MethodPut, "/api/v1/lawyer/profile/languages", l.token, map[string]any{"languages": []map[string]any{{"code": "en"}, {"code": "hi"}}})
	expectStatus(t, r, http.StatusOK, "")

	// The lawyer sees the outcome; the internal notes stay internal.
	r = e.call(http.MethodGet, "/api/v1/lawyer/verification", l.token, nil)
	expectStatus(t, r, http.StatusOK, "")
	if !strings.Contains(r.Raw, `"verification_status":"APPROVED"`) || strings.Contains(r.Raw, "Karnataka State Bar Council roll") {
		t.Fatalf("lawyer verification view = %s", r.Raw)
	}

	// Suspension: requires lawyer.manage and a reason; hides the lawyer at once.
	support, _ := e.staffToken("SUPPORT")
	reason := map[string]any{"reason": "Multiple verified client complaints under investigation."}
	e.admin(http.MethodPost, "/lawyers/"+l.profileID.String()+"/suspend", support, reason, http.StatusForbidden)
	e.admin(http.MethodPost, "/lawyers/"+l.profileID.String()+"/suspend", admin, map[string]any{"reason": "short"}, http.StatusUnprocessableEntity)
	e.admin(http.MethodPost, "/lawyers/"+l.profileID.String()+"/suspend", admin, reason, http.StatusOK)
	if n := auditCount(t, "lawyer.suspended", l.profileID); n != 1 {
		t.Fatalf("suspension audit rows = %d", n)
	}
	if e.visible(l) {
		t.Fatal("SUSPENDED lawyer is publicly visible")
	}
	r = e.call(http.MethodPut, "/api/v1/lawyer/profile/languages", l.token, map[string]any{"languages": []map[string]any{{"code": "en"}}})
	expectStatus(t, r, http.StatusConflict, "PROFILE_SUSPENDED")
	r = e.call(http.MethodPost, "/api/v1/admin/lawyers/"+l.profileID.String()+"/suspend", admin, reason)
	expectStatus(t, r, http.StatusConflict, "INVALID_STATUS_TRANSITION")

	e.admin(http.MethodPost, "/lawyers/"+l.profileID.String()+"/reinstate", admin, map[string]any{"reason": "Investigation closed without findings."}, http.StatusOK)
	if n := auditCount(t, "lawyer.reinstated", l.profileID); n != 1 {
		t.Fatalf("reinstatement audit rows = %d", n)
	}
	if !e.visible(l) {
		t.Fatal("reinstated lawyer is not visible")
	}

	// GET /me reflects the status for the app.
	d, _ := e.me(l.token)
	if d.Lawyer == nil || d.Lawyer.VerificationStatus != "APPROVED" {
		t.Fatalf("me.lawyer = %+v", d.Lawyer)
	}
}

// ---------------------------------------------------------------------------
// More information, rejection and resubmission
// ---------------------------------------------------------------------------

func TestLawyerVerificationMoreInformationAndRejection(t *testing.T) {
	st := minioStorage(t)
	e := buildEnv(t, nil, st)
	l := e.onboardLawyer()
	admin, _ := e.staffToken("ADMIN")

	first := e.submit(l.token)
	e.admin(http.MethodPost, "/verifications/"+first.String()+"/start-review", admin, nil, http.StatusOK)

	path := "/api/v1/admin/verifications/" + first.String() + "/request-information"
	expectStatus(t, e.call(http.MethodPost, path, admin, map[string]any{"reason": "unclear"}), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	expectStatus(t, e.call(http.MethodPost, path, admin, map[string]any{}), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	const ask = "The enrolment certificate scan is cut off; please upload the full page."
	expectStatus(t, e.call(http.MethodPost, path, admin, map[string]any{"reason": ask, "internal_notes": "Checked twice."}), http.StatusOK, "")
	if n := auditCount(t, "lawyer.verification.more_information_required", first); n != 1 {
		t.Fatalf("more-info audit rows = %d", n)
	}
	if e.visible(l) {
		t.Fatal("MORE_INFORMATION_REQUIRED lawyer is publicly visible")
	}

	ob := e.onboarding(l.token)
	if ob.VerificationStatus != "MORE_INFORMATION_REQUIRED" || ob.LatestDecision == nil || ob.LatestDecision.Reason == nil ||
		*ob.LatestDecision.Reason != ask || !ob.CanSubmit {
		t.Fatalf("onboarding after request = %+v", ob)
	}

	// The lawyer fixes the document (the old one is kept as evidence) and resubmits.
	newCert := e.mustUploadDocument(l.token, "BAR_ENROLMENT_CERT", "application/pdf", pdfBytes("full page"))
	second := e.submit(l.token)
	var attempt int
	_ = requireDB(t).QueryRow(context.Background(), `SELECT attempt_no FROM lawyer_verifications WHERE id = $1`, second).Scan(&attempt)
	if attempt != 2 {
		t.Fatalf("attempt_no = %d, want 2", attempt)
	}
	r := e.admin(http.MethodGet, "/verifications/"+second.String(), admin, nil, http.StatusOK)
	if !strings.Contains(r.Raw, newCert.ID.String()) {
		t.Fatalf("second attempt does not include the new certificate: %s", r.Raw)
	}
	var superseded int
	_ = requireDB(t).QueryRow(context.Background(),
		`SELECT count(*) FROM lawyer_documents WHERE lawyer_id = $1 AND verification_id = $2 AND status = 'SUPERSEDED'`, l.profileID, first).Scan(&superseded)
	if superseded != 1 {
		t.Fatalf("first-attempt certificate should be retained as SUPERSEDED, got %d", superseded)
	}

	e.admin(http.MethodPost, "/verifications/"+second.String()+"/start-review", admin, nil, http.StatusOK)
	reject := "/api/v1/admin/verifications/" + second.String() + "/reject"
	expectStatus(t, e.call(http.MethodPost, reject, admin, map[string]any{"reason": "no"}), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	expectStatus(t, e.call(http.MethodPost, reject, admin, map[string]any{"reason": "The enrolment number is not on the State Bar Council roll."}), http.StatusOK, "")
	if n := auditCount(t, "lawyer.verification.rejected", second); n != 1 {
		t.Fatalf("rejection audit rows = %d", n)
	}
	if e.visible(l) {
		t.Fatal("REJECTED lawyer is publicly visible")
	}
	// Decided attempts cannot be decided again.
	expectStatus(t, e.call(http.MethodPost, "/api/v1/admin/verifications/"+second.String()+"/approve", admin,
		map[string]any{"checklist": fullChecklist}), http.StatusConflict, "INVALID_STATUS_TRANSITION")
	// Suspending applicants is covered by TestSuspendingAnApplicant.

	r = e.call(http.MethodGet, "/api/v1/lawyer/verification", l.token, nil)
	expectStatus(t, r, http.StatusOK, "")
	var hist struct {
		Status   string `json:"verification_status"`
		Attempts []struct {
			AttemptNo int     `json:"attempt_no"`
			Status    string  `json:"status"`
			Reason    *string `json:"reason"`
		} `json:"attempts"`
	}
	r.decode(t, &hist)
	if hist.Status != "REJECTED" || len(hist.Attempts) != 2 || hist.Attempts[0].AttemptNo != 2 || hist.Attempts[0].Reason == nil {
		t.Fatalf("history = %s", r.Raw)
	}
	if strings.Contains(r.Raw, "Checked twice") || strings.Contains(r.Raw, "decided_by") {
		t.Fatal("reviewer internals leaked to the lawyer")
	}

	// A rejected lawyer may correct and resubmit.
	third := e.submit(l.token)
	if third == second {
		t.Fatal("resubmission reused the attempt")
	}
}

// ---------------------------------------------------------------------------
// Role-based access
// ---------------------------------------------------------------------------

func TestLawyerOnboardingAuthorization(t *testing.T) {
	e := newAuthEnv(t, nil)
	client := e.register("client", newPhone(), "")
	lawyer := e.register("lawyer", newPhone(), newEmail())
	support, _ := e.staffToken("SUPPORT")
	admin, _ := e.staffToken("ADMIN")

	lawyerRoutes := []struct{ method, path string }{
		{http.MethodGet, "/api/v1/lawyer/onboarding"},
		{http.MethodGet, "/api/v1/lawyer/profile"},
		{http.MethodGet, "/api/v1/lawyer/services"},
		{http.MethodGet, "/api/v1/lawyer/availability"},
		{http.MethodGet, "/api/v1/lawyer/documents"},
		{http.MethodGet, "/api/v1/lawyer/verification"},
	}
	for _, rt := range lawyerRoutes {
		expectStatus(t, e.call(rt.method, rt.path, "", nil), http.StatusUnauthorized, "UNAUTHENTICATED")
		expectStatus(t, e.call(rt.method, rt.path, client.AccessToken, nil), http.StatusForbidden, "FORBIDDEN")
		expectStatus(t, e.call(rt.method, rt.path, admin, nil), http.StatusForbidden, "FORBIDDEN")
		expectStatus(t, e.call(rt.method, rt.path, lawyer.AccessToken, nil), http.StatusOK, "")
	}
	// A client cannot write lawyer sections either (role comes from the server, not the request).
	expectStatus(t, e.call(http.MethodPut, "/api/v1/lawyer/profile/personal", client.AccessToken,
		map[string]any{"display_name": "Not A Lawyer", "gender": "MALE"}), http.StatusForbidden, "FORBIDDEN")

	someID := uuid.NewString()
	verify := []struct{ method, path string }{
		{http.MethodGet, "/api/v1/admin/verifications"},
		{http.MethodGet, "/api/v1/admin/verifications/" + someID},
		{http.MethodPost, "/api/v1/admin/verifications/" + someID + "/start-review"},
		{http.MethodPost, "/api/v1/admin/verifications/" + someID + "/approve"},
		{http.MethodPost, "/api/v1/admin/verifications/" + someID + "/reject"},
		{http.MethodPost, "/api/v1/admin/verifications/" + someID + "/request-information"},
		{http.MethodPost, "/api/v1/admin/lawyers/" + someID + "/documents/" + someID + "/view-url"},
		{http.MethodPost, "/api/v1/admin/lawyers/" + someID + "/suspend"},
		{http.MethodPost, "/api/v1/admin/lawyers/" + someID + "/reinstate"},
	}
	for _, rt := range verify {
		for name, tok := range map[string]string{"lawyer": lawyer.AccessToken, "client": client.AccessToken, "support": support} {
			if r := e.call(rt.method, rt.path, tok, map[string]any{}); r.Status != http.StatusForbidden {
				t.Fatalf("%s %s as %s = %d, want 403", rt.method, rt.path, name, r.Status)
			}
		}
	}
	expectStatus(t, e.call(http.MethodGet, "/api/v1/admin/verifications", admin, nil), http.StatusOK, "")
	expectStatus(t, e.call(http.MethodGet, "/api/v1/admin/verifications/"+someID, admin, nil), http.StatusNotFound, "NOT_FOUND")
	expectStatus(t, e.call(http.MethodGet, "/api/v1/admin/verifications?status=DRAFT", admin, nil), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	expectStatus(t, e.call(http.MethodGet, "/api/v1/admin/verifications?cursor=bm90LWEtY3Vyc29y", admin, nil), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	expectStatus(t, e.call(http.MethodPost, "/api/v1/admin/lawyers/"+someID+"/suspend", admin,
		map[string]any{"reason": "Suspending a lawyer that does not exist."}), http.StatusNotFound, "NOT_FOUND")
}

// ---------------------------------------------------------------------------
// Documents: private storage, metadata only, IDOR
// ---------------------------------------------------------------------------

func TestLawyerDocuments(t *testing.T) {
	st := minioStorage(t)
	e := buildEnv(t, nil, st)
	owner := e.register("lawyer", newPhone(), newEmail())
	intruder := e.register("lawyer", newPhone(), newEmail())

	// Content must match the declared type.
	r := e.uploadDocument(owner.AccessToken, "GOVT_ID", "application/pdf", pngBytes(t))
	expectStatus(t, r, http.StatusUnprocessableEntity, "INVALID_DOCUMENT")

	// Validation of the upload request.
	for _, body := range []map[string]any{
		{"doc_type": "PASSPORT", "content_type": "application/pdf", "size_bytes": 10, "filename": "a.pdf"},
		{"doc_type": "GOVT_ID", "content_type": "application/zip", "size_bytes": 10, "filename": "a.zip"},
		{"doc_type": "GOVT_ID", "content_type": "application/pdf", "size_bytes": 11 << 20, "filename": "a.pdf"},
		{"doc_type": "GOVT_ID", "content_type": "application/pdf", "size_bytes": 10, "filename": ".."},
	} {
		expectStatus(t, e.call(http.MethodPost, "/api/v1/lawyer/documents/upload-url", owner.AccessToken, body), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	}

	body := pdfBytes("government id v1")
	first := e.mustUploadDocument(owner.AccessToken, "GOVT_ID", "application/pdf", body)
	sum := sha256.Sum256(body)
	if first.SHA256 != hex.EncodeToString(sum[:]) || first.SizeBytes != int64(len(body)) || first.MimeType != "application/pdf" || first.Status != "AVAILABLE" {
		t.Fatalf("metadata = %+v", first)
	}

	// PostgreSQL holds metadata and a private object key only, never the file.
	db := requireDB(t)
	var key string
	var stored int
	if err := db.QueryRow(context.Background(), `SELECT object_key, octet_length(sha256) FROM lawyer_documents WHERE id = $1`, first.ID).Scan(&key, &stored); err != nil {
		t.Fatal(err)
	}
	if !strings.HasPrefix(key, "lawyer-documents/") || stored != 32 {
		t.Fatalf("object key %q / sha length %d", key, stored)
	}
	data, _, err := st.Get(context.Background(), key, 1<<20)
	if err != nil || !bytes.Equal(data, body) {
		t.Fatalf("object store content mismatch: %v", err)
	}

	// The owner gets a short-lived signed URL; the bucket itself is private.
	r = e.call(http.MethodGet, "/api/v1/lawyer/documents/"+first.ID.String()+"/download-url", owner.AccessToken, nil)
	expectStatus(t, r, http.StatusOK, "")
	var dl storage.PresignedRequest
	r.decode(t, &dl)
	resp, err := http.Get(dl.URL)
	if err != nil {
		t.Fatal(err)
	}
	got, _ := io.ReadAll(resp.Body)
	_ = resp.Body.Close()
	if resp.StatusCode != http.StatusOK || !bytes.Equal(got, body) {
		t.Fatalf("signed download status %d", resp.StatusCode)
	}
	unsigned := strings.SplitN(dl.URL, "?", 2)[0]
	resp, err = http.Get(unsigned)
	if err != nil {
		t.Fatal(err)
	}
	_ = resp.Body.Close()
	if resp.StatusCode != http.StatusForbidden {
		t.Fatalf("unsigned object URL status %d, want 403", resp.StatusCode)
	}

	// Another lawyer cannot reach the document or complete the owner's upload.
	expectStatus(t, e.call(http.MethodGet, "/api/v1/lawyer/documents/"+first.ID.String()+"/download-url", intruder.AccessToken, nil), http.StatusNotFound, "NOT_FOUND")
	expectStatus(t, e.call(http.MethodDelete, "/api/v1/lawyer/documents/"+first.ID.String(), intruder.AccessToken, nil), http.StatusNotFound, "NOT_FOUND")
	r = e.call(http.MethodPost, "/api/v1/lawyer/documents/upload-url", owner.AccessToken, map[string]any{
		"doc_type": "PHOTO", "content_type": "image/png", "size_bytes": 100, "filename": "me.png"})
	expectStatus(t, r, http.StatusCreated, "")
	var up avatarUpload
	r.decode(t, &up)
	expectStatus(t, e.call(http.MethodPost, "/api/v1/lawyer/documents/complete", intruder.AccessToken, map[string]any{"upload_id": up.UploadID}),
		http.StatusNotFound, "NOT_FOUND")

	// A new document of the same type replaces the old one (never submitted, so it is deleted).
	second := e.mustUploadDocument(owner.AccessToken, "GOVT_ID", "application/pdf", pdfBytes("government id v2"))
	r = e.call(http.MethodGet, "/api/v1/lawyer/documents", owner.AccessToken, nil)
	if strings.Contains(r.Raw, first.ID.String()) || !strings.Contains(r.Raw, second.ID.String()) {
		t.Fatalf("supersede failed: %s", r.Raw)
	}
	if _, _, err := st.Get(context.Background(), key, 1<<20); err == nil {
		t.Fatal("replaced object was not removed from storage")
	}

	// Staff access needs a reason and is audited.
	ownerProfile := e.profileID(owner.AccessToken)
	admin, adminID := e.staffToken("ADMIN")
	view := "/api/v1/admin/lawyers/" + ownerProfile.String() + "/documents/" + second.ID.String() + "/view-url"
	expectStatus(t, e.call(http.MethodPost, view, admin, map[string]any{}), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	expectStatus(t, e.call(http.MethodPost, view, admin, map[string]any{"reason": "Verification review of identity proof."}), http.StatusOK, "")
	var reason string
	if err := db.QueryRow(context.Background(), `SELECT reason FROM audit_logs WHERE action = 'lawyer.document.viewed' AND resource_id = $1 AND actor_id = $2`,
		second.ID, adminID).Scan(&reason); err != nil || reason != "Verification review of identity proof." {
		t.Fatalf("view audit reason = %q (%v)", reason, err)
	}
	// The lawyer ID in the path must own the document.
	wrongOwner := "/api/v1/admin/lawyers/" + e.profileID(intruder.AccessToken).String() + "/documents/" + second.ID.String() + "/view-url"
	expectStatus(t, e.call(http.MethodPost, wrongOwner, admin, map[string]any{"reason": "Verification review of identity proof."}), http.StatusNotFound, "NOT_FOUND")

	// Deleting removes the object.
	expectStatus(t, e.call(http.MethodDelete, "/api/v1/lawyer/documents/"+second.ID.String(), owner.AccessToken, nil), http.StatusOK, "")
	r = e.call(http.MethodGet, "/api/v1/lawyer/documents", owner.AccessToken, nil)
	if strings.Contains(r.Raw, second.ID.String()) {
		t.Fatal("deleted document still listed")
	}
}

// ---------------------------------------------------------------------------
// Section validation, services and pricing rules, IDOR on services
// ---------------------------------------------------------------------------

func TestLawyerSectionValidation(t *testing.T) {
	e := newAuthEnv(t, nil)
	categoryID, templateID := e.catalogue()
	tk := e.register("lawyer", newPhone(), newEmail()).AccessToken
	put := func(section string, body any) apiResponse {
		return e.call(http.MethodPut, "/api/v1/lawyer/profile/"+section, tk, body)
	}
	bad := map[string][]any{
		"personal": {map[string]any{"display_name": "A", "gender": "FEMALE"}, map[string]any{"display_name": "Asha Rao", "gender": "OTHER"},
			map[string]any{"display_name": "Asha Rao", "gender": "FEMALE", "role": "ADMIN"}},
		"professional": {map[string]any{"headline": "Advocate", "bio": "Too short.", "experience_years": 1}},
		"bar-enrolment": {map[string]any{"bar_council_state": "ATLANTIS", "enrolment_number": "KAR/1/2015", "enrolment_date": "2015-01-01"},
			map[string]any{"bar_council_state": "KARNATAKA", "enrolment_number": "KAR/1/2015", "enrolment_date": "2999-01-01"},
			map[string]any{"bar_council_state": "KARNATAKA", "enrolment_number": "<script>", "enrolment_date": "2015-01-01"}},
		"practice-areas": {map[string]any{"areas": []map[string]any{}},
			map[string]any{"areas": []map[string]any{{"category_id": categoryID}}},
			map[string]any{"areas": []map[string]any{{"category_id": uuid.NewString(), "is_primary": true}}}},
		"languages":          {map[string]any{"languages": []map[string]any{{"code": "English"}}}},
		"jurisdiction":       {map[string]any{"courts": []string{"High Court"}, "practice_states": []string{"Karnataka"}}},
		"office":             {map[string]any{"address": map[string]any{"line1": "1 Road", "city": "Pune", "state": "MH", "postal_code": "012345"}, "timezone": "Asia/Kolkata"}, map[string]any{"address": map[string]any{"line1": "1 Road", "city": "Pune", "state": "MH", "postal_code": "411001"}, "timezone": "Mars/Base"}, map[string]any{"address": map[string]any{"line1": "1 Road", "city": "Pune", "state": "MH", "postal_code": "411001"}, "timezone": "Asia/Kolkata", "location": map[string]any{"lat": 51.5, "lng": -0.1}}},
		"consultation-types": {map[string]any{"modes": []string{"IN_PERSON"}}, map[string]any{"modes": []string{"HOLOGRAM"}}},
	}
	for section, bodies := range bad {
		for _, b := range bodies {
			if r := put(section, b); r.Status != http.StatusUnprocessableEntity && r.Status != http.StatusBadRequest {
				t.Fatalf("PUT %s %v = %d: %s", section, b, r.Status, r.Raw)
			}
		}
	}

	// Experience is checked against the enrolment date.
	expectStatus(t, put("bar-enrolment", map[string]any{"bar_council_state": "KARNATAKA", "enrolment_number": "KAR/" + randomCode(6) + "/2020", "enrolment_date": "2020-01-01"}), http.StatusOK, "")
	expectStatus(t, put("professional", map[string]any{"headline": "Advocate", "experience_years": 30,
		"bio": "A long enough biography describing my practice and the matters I handle regularly."}), http.StatusUnprocessableEntity, "VALIDATION_FAILED")

	// One enrolment belongs to one lawyer.
	enrolment := "KAR/" + randomCode(6) + "/2016"
	other := e.register("lawyer", newPhone(), newEmail()).AccessToken
	expectStatus(t, e.call(http.MethodPut, "/api/v1/lawyer/profile/bar-enrolment", other,
		map[string]any{"bar_council_state": "KARNATAKA", "enrolment_number": enrolment, "enrolment_date": "2016-01-01"}), http.StatusOK, "")
	expectStatus(t, put("bar-enrolment", map[string]any{"bar_council_state": "KARNATAKA", "enrolment_number": strings.ToLower(enrolment), "enrolment_date": "2016-01-01"}),
		http.StatusConflict, "ENROLMENT_ALREADY_REGISTERED")

	// Services: the mode must be enabled first; price and duration come from the template.
	svc := func(token string, body map[string]any) apiResponse {
		return e.call(http.MethodPost, "/api/v1/lawyer/services", token, body)
	}
	base := map[string]any{"legal_service_id": templateID, "mode": "VIDEO", "duration_minutes": 30, "price_amount": 100000}
	expectStatus(t, svc(tk, base), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	expectStatus(t, put("consultation-types", map[string]any{"modes": []string{"VIDEO", "CHAT"}}), http.StatusOK, "")
	for field, value := range map[string]any{"price_amount": 100, "duration_minutes": 120, "legal_service_id": uuid.NewString()} {
		b := map[string]any{}
		for k, v := range base {
			b[k] = v
		}
		b[field] = value
		expectStatus(t, svc(tk, b), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	}
	r := svc(tk, base)
	expectStatus(t, r, http.StatusCreated, "")
	var mine struct {
		ID uuid.UUID `json:"id"`
	}
	r.decode(t, &mine)
	expectStatus(t, svc(tk, base), http.StatusConflict, "SERVICE_ALREADY_EXISTS")

	// A mode in use by an active service cannot be removed.
	expectStatus(t, put("consultation-types", map[string]any{"modes": []string{"CHAT"}}), http.StatusConflict, "CONSULTATION_TYPE_IN_USE")

	// Pricing: all-or-nothing, within the template range.
	pricing := func(token string, items ...map[string]any) apiResponse {
		return e.call(http.MethodPut, "/api/v1/lawyer/pricing", token, map[string]any{"items": items})
	}
	expectStatus(t, pricing(tk, map[string]any{"service_id": mine.ID, "price_amount": 99_999_999}), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	expectStatus(t, pricing(tk, map[string]any{"service_id": mine.ID, "price_amount": 50000},
		map[string]any{"service_id": mine.ID, "price_amount": 60000}), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	var price int64
	_ = requireDB(t).QueryRow(context.Background(), `SELECT price_amount FROM lawyer_services WHERE id = $1`, mine.ID).Scan(&price)
	if price != 100000 {
		t.Fatalf("price changed by a rejected request: %d", price)
	}

	// IDOR: another lawyer cannot read, change, price or delete this service.
	expectStatus(t, e.call(http.MethodPatch, "/api/v1/lawyer/services/"+mine.ID.String(), other, map[string]any{"price_amount": 50000}), http.StatusNotFound, "NOT_FOUND")
	expectStatus(t, e.call(http.MethodDelete, "/api/v1/lawyer/services/"+mine.ID.String(), other, nil), http.StatusNotFound, "NOT_FOUND")
	expectStatus(t, pricing(other, map[string]any{"service_id": mine.ID, "price_amount": 50000}), http.StatusNotFound, "NOT_FOUND")
	r = e.call(http.MethodGet, "/api/v1/lawyer/services", other, nil)
	if strings.Contains(r.Raw, mine.ID.String()) {
		t.Fatal("another lawyer's service is listed")
	}
	expectStatus(t, e.call(http.MethodPatch, "/api/v1/lawyer/services/"+mine.ID.String(), tk, map[string]any{"price_amount": 50000}), http.StatusOK, "")

	// Availability rules.
	avail := func(rules ...map[string]any) apiResponse {
		return e.call(http.MethodPut, "/api/v1/lawyer/availability", tk, map[string]any{"timezone": "Asia/Kolkata", "booking_horizon_days": 30, "rules": rules})
	}
	for _, rules := range [][]map[string]any{
		{{"weekday": 1, "start": "10:00", "end": "12:00"}, {"weekday": 1, "start": "11:00", "end": "13:00"}},
		{{"weekday": 8, "start": "10:00", "end": "12:00"}},
		{{"weekday": 2, "start": "10:10", "end": "12:00"}},
		{{"weekday": 2, "start": "12:00", "end": "10:00"}},
	} {
		expectStatus(t, avail(rules...), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	}
	r = avail(map[string]any{"weekday": 2, "start": "09:00", "end": "12:00"}, map[string]any{"weekday": 2, "start": "12:00", "end": "24:00"})
	expectStatus(t, r, http.StatusOK, "")
	if !strings.Contains(r.Raw, `"end":"24:00"`) {
		t.Fatalf("availability = %s", r.Raw)
	}

	// Deleting a service is a soft delete.
	expectStatus(t, e.call(http.MethodDelete, "/api/v1/lawyer/services/"+mine.ID.String(), tk, nil), http.StatusOK, "")
	var deleted bool
	_ = requireDB(t).QueryRow(context.Background(), `SELECT deleted_at IS NOT NULL FROM lawyer_services WHERE id = $1`, mine.ID).Scan(&deleted)
	if !deleted {
		t.Fatal("service row should be kept with deleted_at set")
	}
}

// The database refuses status changes that skip the workflow, whatever the caller.
func TestLawyerStatusTransitionsEnforcedByDatabase(t *testing.T) {
	db := requireDB(t)
	l := newLawyer(t, db)
	for _, to := range []string{"APPROVED", "UNDER_REVIEW", "SUSPENDED", "REJECTED"} {
		_, err := db.Exec(context.Background(), `UPDATE lawyer_profiles SET verification_status = $2 WHERE id = $1`, l.lawyerID, to)
		if err == nil {
			t.Fatalf("DRAFT → %s was allowed", to)
		}
	}
	_, err := db.Exec(context.Background(), `INSERT INTO lawyer_profiles (user_id, display_name, slug, verification_status)
		VALUES ($1, 'X', $2, 'APPROVED')`, newUser(t, db, "LAWYER"), "x-"+strings.ToLower(randomCode(8)))
	if err == nil {
		t.Fatal("a profile was created as APPROVED")
	}
}
