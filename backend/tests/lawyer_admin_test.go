//go:build integration

package tests

import (
	"context"
	"encoding/json"
	"net/http"
	"strings"
	"testing"

	"github.com/google/uuid"
)

// Phase 24: lawyer verification in the admin console. Every decision is
// authorized, audited and recorded in the status history with the admin,
// time, previous and new status and reason; rejected and suspended lawyers
// cannot be booked.

type statusEvent struct {
	Action         string     `json:"action"`
	FromStatus     *string    `json:"from_status"`
	ToStatus       string     `json:"to_status"`
	ActorType      string     `json:"actor_type"`
	ActorID        *uuid.UUID `json:"actor_id"`
	ActorName      *string    `json:"actor_name"`
	Reason         *string    `json:"reason"`
	VerificationID *uuid.UUID `json:"verification_id"`
	Backfilled     bool       `json:"backfilled"`
}

type reviewDetail struct {
	Status         string  `json:"status"`
	ProfileStatus  string  `json:"profile_status"`
	AssignedToName *string `json:"assigned_to_name"`
	DecidedByName  *string `json:"decided_by_name"`
	Application    struct {
		Profile struct {
			Personal struct {
				DisplayName string `json:"display_name"`
			} `json:"personal"`
			BarEnrolment struct {
				EnrolmentNumber *string `json:"enrolment_number"`
			} `json:"bar_enrolment"`
			PracticeAreas []struct {
				Category struct {
					Slug string `json:"slug"`
				} `json:"category"`
			} `json:"practice_areas"`
		} `json:"profile"`
		Services     []json.RawMessage `json:"services"`
		Availability []json.RawMessage `json:"availability"`
	} `json:"application"`
	Documents []lawyerDoc `json:"documents"`
	Lawyer    struct {
		VerificationStatus string  `json:"verification_status"`
		SuspendedFrom      *string `json:"suspended_from"`
		Account            *struct {
			Email  *string `json:"email"`
			Phone  *string `json:"phone"`
			Status string  `json:"status"`
		} `json:"account"`
		UpcomingBookings int `json:"upcoming_bookings"`
	} `json:"lawyer"`
	Attempts []struct {
		AttemptNo      int     `json:"attempt_no"`
		Status         string  `json:"status"`
		DecisionReason *string `json:"decision_reason"`
	} `json:"attempts"`
	History []statusEvent `json:"history"`
}

func (e *authEnv) review(token string, id uuid.UUID) reviewDetail {
	e.t.Helper()
	r := e.admin(http.MethodGet, "/verifications/"+id.String(), token, nil, http.StatusOK)
	var d reviewDetail
	r.decode(e.t, &d)
	if strings.Contains(r.Raw, "object_key") || strings.Contains(r.Raw, "lawyer-documents/") {
		e.t.Fatal("storage keys leaked to the admin API")
	}
	return d
}

// expectEvent checks one history entry.
func expectEvent(t *testing.T, ev statusEvent, action, from, to string, actor uuid.UUID, reason string) {
	t.Helper()
	if ev.Action != action || ev.FromStatus == nil || *ev.FromStatus != from || ev.ToStatus != to ||
		ev.ActorID == nil || *ev.ActorID != actor || ev.ActorName == nil || ev.Backfilled {
		t.Fatalf("event = %+v, want %s %s→%s by %s", ev, action, from, to, actor)
	}
	if (reason == "") != (ev.Reason == nil) || (ev.Reason != nil && *ev.Reason != reason) {
		t.Fatalf("event %s reason = %v, want %q", action, ev.Reason, reason)
	}
}

// auditChange returns the from/to recorded in an action's audit entry.
func auditChange(t *testing.T, action string, resource uuid.UUID) (actor uuid.UUID, from, to, reason string) {
	t.Helper()
	var changes []byte
	var r *string
	if err := requireDB(t).QueryRow(context.Background(), `SELECT actor_id, changes, reason FROM audit_logs
		WHERE action = $1 AND resource_id = $2 ORDER BY occurred_at DESC LIMIT 1`, action, resource).Scan(&actor, &changes, &r); err != nil {
		t.Fatalf("audit %s: %v", action, err)
	}
	var c struct{ From, To string }
	_ = json.Unmarshal(changes, &c)
	if r != nil {
		reason = *r
	}
	return actor, c.From, c.To, reason
}

func TestLawyerVerificationReviewAndHistory(t *testing.T) {
	st := minioStorage(t)
	e := buildEnv(t, nil, st)
	l := e.onboardLawyer()
	admin, adminID := e.staffToken("ADMIN")
	support, _ := e.staffToken("SUPPORT")

	// Attempt 1: more information requested.
	v1 := e.submit(l.token)
	e.admin(http.MethodGet, "/verifications/"+v1.String(), support, nil, http.StatusForbidden)
	e.admin(http.MethodPost, "/verifications/"+v1.String()+"/start-review", support, nil, http.StatusForbidden)
	e.admin(http.MethodPost, "/verifications/"+v1.String()+"/start-review", admin, nil, http.StatusOK)
	askReason := "Please upload a clearer copy of the enrolment certificate."
	e.admin(http.MethodPost, "/verifications/"+v1.String()+"/request-information", admin,
		map[string]any{"reason": askReason}, http.StatusOK)

	// Attempt 2: approved with a note.
	v2 := e.submit(l.token)
	e.admin(http.MethodPost, "/verifications/"+v2.String()+"/start-review", admin, nil, http.StatusOK)
	note := "Checked against the State Bar Council roll."
	e.admin(http.MethodPost, "/verifications/"+v2.String()+"/approve", admin,
		map[string]any{"checklist": fullChecklist, "internal_notes": note}, http.StatusOK)

	d := e.review(admin, v2)
	// The application, as submitted, in sections.
	if d.Status != "APPROVED" || d.ProfileStatus != "APPROVED" ||
		d.Application.Profile.Personal.DisplayName != "Adv. Meera Iyer" ||
		d.Application.Profile.BarEnrolment.EnrolmentNumber == nil || *d.Application.Profile.BarEnrolment.EnrolmentNumber != l.enrolment ||
		len(d.Application.Profile.PracticeAreas) != 1 || len(d.Application.Services) != 1 || len(d.Application.Availability) != 2 ||
		len(d.Documents) != 3 {
		t.Fatalf("detail = %+v", d)
	}
	if d.Lawyer.Account == nil || d.Lawyer.Account.Email == nil || d.Lawyer.Account.Status != "ACTIVE" ||
		d.AssignedToName == nil || d.DecidedByName == nil {
		t.Fatalf("lawyer/reviewer = %+v / %v / %v", d.Lawyer, d.AssignedToName, d.DecidedByName)
	}
	// Submission history: both attempts, newest first.
	if len(d.Attempts) != 2 || d.Attempts[0].AttemptNo != 2 || d.Attempts[0].Status != "APPROVED" ||
		d.Attempts[1].Status != "MORE_INFORMATION_REQUIRED" || d.Attempts[1].DecisionReason == nil {
		t.Fatalf("attempts = %+v", d.Attempts)
	}
	// Status history: every change with who, from, to and why.
	if len(d.History) != 6 {
		t.Fatalf("history = %+v", d.History)
	}
	expectEvent(t, d.History[0], "APPROVED", "UNDER_REVIEW", "APPROVED", adminID, note)
	expectEvent(t, d.History[1], "REVIEW_STARTED", "SUBMITTED", "UNDER_REVIEW", adminID, "")
	expectEvent(t, d.History[2], "SUBMITTED", "MORE_INFORMATION_REQUIRED", "SUBMITTED", l.userID, "")
	expectEvent(t, d.History[3], "MORE_INFORMATION_REQUESTED", "UNDER_REVIEW", "MORE_INFORMATION_REQUIRED", adminID, askReason)
	expectEvent(t, d.History[4], "REVIEW_STARTED", "SUBMITTED", "UNDER_REVIEW", adminID, "")
	expectEvent(t, d.History[5], "SUBMITTED", "DRAFT", "SUBMITTED", l.userID, "")
	if d.History[2].ActorType != "LAWYER" || d.History[0].ActorType != "STAFF" {
		t.Fatalf("actor types = %s, %s", d.History[2].ActorType, d.History[0].ActorType)
	}
	// The audit log carries the same transition.
	if actor, from, to, _ := auditChange(t, "lawyer.verification.approved", v2); actor != adminID || from != "UNDER_REVIEW" || to != "APPROVED" {
		t.Fatalf("approval audit = %s %s→%s", actor, from, to)
	}
	if _, from, to, reason := auditChange(t, "lawyer.verification.more_information_required", v1); from != "UNDER_REVIEW" ||
		to != "MORE_INFORMATION_REQUIRED" || reason != askReason {
		t.Fatalf("request audit = %s→%s (%q)", from, to, reason)
	}

	// Suspend and reinstate an approved lawyer: same records.
	why := "Client complaints under investigation by the trust team."
	r := e.admin(http.MethodPost, "/lawyers/"+l.profileID.String()+"/suspend", admin, map[string]any{"reason": why}, http.StatusOK)
	if !strings.Contains(r.Raw, `"upcoming_bookings":0`) {
		t.Fatalf("suspend response = %s", r.Raw)
	}
	if e.visible(l) {
		t.Fatal("suspended lawyer is visible")
	}
	if actor, from, to, reason := auditChange(t, "lawyer.suspended", l.profileID); actor != adminID || from != "APPROVED" ||
		to != "SUSPENDED" || reason != why {
		t.Fatalf("suspension audit = %s %s→%s %q", actor, from, to, reason)
	}
	e.admin(http.MethodPost, "/lawyers/"+l.profileID.String()+"/reinstate", admin,
		map[string]any{"reason": "Investigation closed without findings."}, http.StatusOK)
	if !e.visible(l) {
		t.Fatal("reinstated lawyer is not visible")
	}

	// The lawyer page has the state and the full history too.
	r = e.admin(http.MethodGet, "/lawyers/"+l.profileID.String(), admin, nil, http.StatusOK)
	var page struct {
		State struct {
			VerificationStatus string `json:"verification_status"`
		} `json:"state"`
		History []statusEvent `json:"history"`
	}
	r.decode(t, &page)
	if page.State.VerificationStatus != "APPROVED" || len(page.History) != 8 {
		t.Fatalf("lawyer page = %s", r.Raw)
	}
	expectEvent(t, page.History[0], "REINSTATED", "SUSPENDED", "APPROVED", adminID, "Investigation closed without findings.")
	expectEvent(t, page.History[1], "SUSPENDED", "APPROVED", "SUSPENDED", adminID, why)

	// The history cannot be edited or deleted, by anyone.
	db := requireDB(t)
	if _, err := db.Exec(context.Background(), `UPDATE lawyer_status_events SET reason = 'x' WHERE lawyer_id = $1`, l.profileID); err == nil {
		t.Fatal("status history was updated")
	}
	if _, err := db.Exec(context.Background(), `DELETE FROM lawyer_status_events WHERE lawyer_id = $1`, l.profileID); err == nil {
		t.Fatal("status history was deleted")
	}
}

// Suspending an applicant closes the open review; they cannot resubmit until
// reinstated, and then return to where they were.
func TestSuspendingAnApplicant(t *testing.T) {
	st := minioStorage(t)
	e := buildEnv(t, nil, st)
	admin, adminID := e.staffToken("ADMIN")
	support, _ := e.staffToken("SUPPORT")

	// A DRAFT profile cannot be suspended.
	draft := e.register("lawyer", newPhone(), newEmail())
	r := e.call(http.MethodPost, "/api/v1/admin/lawyers/"+e.profileID(draft.AccessToken).String()+"/suspend", admin,
		map[string]any{"reason": "Suspicious registration details."})
	expectStatus(t, r, http.StatusConflict, "INVALID_STATUS_TRANSITION")

	l := e.onboardLawyer()
	v := e.submit(l.token)
	e.admin(http.MethodPost, "/verifications/"+v.String()+"/start-review", admin, nil, http.StatusOK)
	why := "The enrolment certificate appears to be forged."
	e.admin(http.MethodPost, "/lawyers/"+l.profileID.String()+"/suspend", support, map[string]any{"reason": why}, http.StatusForbidden)
	e.admin(http.MethodPost, "/lawyers/"+l.profileID.String()+"/suspend", admin, map[string]any{"reason": why}, http.StatusOK)

	d := e.review(admin, v)
	if d.Status != "REJECTED" || d.ProfileStatus != "SUSPENDED" || d.Lawyer.SuspendedFrom == nil || *d.Lawyer.SuspendedFrom != "REJECTED" {
		t.Fatalf("after suspension = %+v", d)
	}
	expectEvent(t, d.History[0], "SUSPENDED", "UNDER_REVIEW", "SUSPENDED", adminID, why)
	if d.History[0].VerificationID == nil || *d.History[0].VerificationID != v {
		t.Fatal("the suspension does not name the closed attempt")
	}

	// The lawyer sees a neutral reason, not the staff one, and cannot resubmit.
	r = e.call(http.MethodGet, "/api/v1/lawyer/verification", l.token, nil)
	expectStatus(t, r, http.StatusOK, "")
	if !strings.Contains(r.Raw, `"verification_status":"SUSPENDED"`) || strings.Contains(r.Raw, "forged") ||
		!strings.Contains(r.Raw, "closed because the account was suspended") {
		t.Fatalf("lawyer view = %s", r.Raw)
	}
	r = e.call(http.MethodPost, "/api/v1/lawyer/verification/submit", l.token, map[string]any{"declaration": true})
	expectStatus(t, r, http.StatusConflict, "INVALID_STATUS_TRANSITION")
	if e.visible(l) {
		t.Fatal("suspended applicant is visible")
	}

	// Reinstated: back to REJECTED, so they can apply again.
	r = e.admin(http.MethodPost, "/lawyers/"+l.profileID.String()+"/reinstate", admin,
		map[string]any{"reason": "The certificate was confirmed genuine."}, http.StatusOK)
	if !strings.Contains(r.Raw, `"verification_status":"REJECTED"`) {
		t.Fatalf("reinstate = %s", r.Raw)
	}
	if v2 := e.submit(l.token); v2 == v {
		t.Fatal("resubmission reused the attempt")
	}
}

// Rejected and suspended lawyers cannot be booked: no new booking, no payment
// for a slot held earlier, no move to a new time.
func TestSuspendedLawyerIsNotBookable(t *testing.T) {
	e := newPayEnv(t)
	p := e.parties()
	admin, _ := e.staffToken("ADMIN")

	held := e.book(p.clientTok, p.lawyer.Services[0], at10(p.slotDay, 10, 0))
	paid := e.book(p.otherTok, p.lawyer.Services[0], at10(p.slotDay, 11, 0))
	e.pay(paid.ID, paid.Price.Total)
	expectStatus(t, e.action(p.lawyerTok, paid.ID, "accept", nil), http.StatusOK, "")

	r := e.admin(http.MethodPost, "/lawyers/"+p.lawyer.ID.String()+"/suspend", admin,
		map[string]any{"reason": "Repeated no-shows reported by clients."}, http.StatusOK)
	if !strings.Contains(r.Raw, `"upcoming_bookings":1`) {
		t.Fatalf("suspend response = %s", r.Raw)
	}

	// No new booking.
	r = e.call(http.MethodPost, "/api/v1/bookings", p.clientTok, bookBody(p.lawyer.Services[0], at10(p.slotDay, 14, 0)))
	expectStatus(t, r, http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	// No payment for the slot held before the suspension.
	r = e.call(http.MethodPost, "/api/v1/payments/orders", p.clientTok, map[string]any{"booking_id": held.ID})
	expectStatus(t, r, http.StatusConflict, "BOOKING_NOT_PAYABLE")
	if n := countRows(t, `SELECT count(*) FROM payments WHERE booking_id = $1`, held.ID); n != 0 {
		t.Fatalf("payments created for an unbookable lawyer: %d", n)
	}
	// No rescheduling of the existing booking.
	r = e.action(p.otherTok, paid.ID, "reschedule", map[string]any{"start_at": at10(p.slotDay, 15, 0)})
	expectStatus(t, r, http.StatusConflict, "LAWYER_UNAVAILABLE")
	// The existing booking itself is kept for staff to handle.
	if s := statusOf(t, paid.ID); s != "ACCEPTED" {
		t.Fatalf("existing booking = %s", s)
	}

	// Reinstated: bookable again.
	e.admin(http.MethodPost, "/lawyers/"+p.lawyer.ID.String()+"/reinstate", admin,
		map[string]any{"reason": "Clients confirmed the sessions took place."}, http.StatusOK)
	e.order(p.clientTok, held.ID, http.StatusCreated)
	expectStatus(t, e.action(p.otherTok, paid.ID, "reschedule", map[string]any{"start_at": at10(p.slotDay, 15, 0)}), http.StatusOK, "")
}
