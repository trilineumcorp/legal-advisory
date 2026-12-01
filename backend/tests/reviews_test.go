//go:build integration

package tests

import (
	"context"
	"net/http"
	"strings"
	"testing"
	"time"

	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/internal/reviews"
)

const stateNotAllowed = "42501"

func (e *authEnv) reviewsModule() *reviews.Module {
	e.t.Helper()
	for _, m := range e.modules {
		if r, ok := m.(*reviews.Module); ok {
			return r
		}
	}
	e.t.Fatal("reviews module not found")
	return nil
}

type ownReview struct {
	ID            uuid.UUID `json:"id"`
	Rating        int       `json:"rating"`
	Timeliness    int       `json:"timeliness"`
	Comment       *string   `json:"comment"`
	Status        string    `json:"status"`
	CanEdit       bool      `json:"can_edit"`
	EditableUntil time.Time `json:"editable_until"`
	EditedAt      *string   `json:"edited_at"`
}

type bookingReview struct {
	Review        *ownReview `json:"review"`
	CanReview     bool       `json:"can_review"`
	BlockedReason *string    `json:"blocked_reason"`
	ReviewUntil   *string    `json:"review_until"`
}

// completed takes a booking of tok's through to COMPLETED using the API.
func (e *authEnv) completed(p *bookingParties, tok string, hour int) bookingView {
	e.t.Helper()
	p.bookingClock.Set(time.Now())
	b := e.book(tok, p.lawyer.Services[0], at10(p.slotDay, hour, 0))
	e.pay(b.ID, b.Price.Total)
	expectStatus(e.t, e.action(p.lawyerTok, b.ID, "accept", nil), http.StatusOK, "")
	p.bookingClock.Set(b.StartAt)
	expectStatus(e.t, e.action(p.lawyerTok, b.ID, "start", nil), http.StatusOK, "")
	expectStatus(e.t, e.action(p.lawyerTok, b.ID, "complete", nil), http.StatusOK, "")
	return b
}

func stars(n int) map[string]any {
	return map[string]any{"rating": n, "professionalism": n, "communication": n, "timeliness": n}
}

func (e *authEnv) postReview(tok string, booking uuid.UUID, body map[string]any) apiResponse {
	e.t.Helper()
	return e.call(http.MethodPost, "/api/v1/bookings/"+booking.String()+"/review", tok, body)
}

func (e *authEnv) mustReview(tok string, booking uuid.UUID, body map[string]any) ownReview {
	e.t.Helper()
	r := e.postReview(tok, booking, body)
	expectStatus(e.t, r, http.StatusCreated, "")
	var v ownReview
	r.decode(e.t, &v)
	return v
}

func (e *authEnv) reviewState(tok string, booking uuid.UUID) bookingReview {
	e.t.Helper()
	r := e.call(http.MethodGet, "/api/v1/bookings/"+booking.String()+"/review", tok, nil)
	expectStatus(e.t, r, http.StatusOK, "")
	var v bookingReview
	r.decode(e.t, &v)
	return v
}

func (e *authEnv) publicReviews(lawyerSlug, query string) (ids []uuid.UUID, summary reviews.Summary, next *string, raw string) {
	e.t.Helper()
	r := e.call(http.MethodGet, "/api/v1/lawyers/"+lawyerSlug+"/reviews"+query, "", nil)
	expectStatus(e.t, r, http.StatusOK, "")
	var out struct {
		Items []struct {
			ID uuid.UUID `json:"id"`
		} `json:"items"`
		Summary    reviews.Summary `json:"summary"`
		NextCursor *string         `json:"next_cursor"`
	}
	r.decode(e.t, &out)
	for _, i := range out.Items {
		ids = append(ids, i.ID)
	}
	return ids, out.Summary, out.NextCursor, r.Raw
}

func (e *authEnv) reportReview(tok string, id uuid.UUID, body map[string]any) apiResponse {
	e.t.Helper()
	return e.call(http.MethodPost, "/api/v1/reviews/"+id.String()+"/reports", tok, body)
}

func TestOnlyTheClientOfACompletedBookingCanReview(t *testing.T) {
	e := newAuthEnv(t, nil)
	p := e.parties()

	// Paid and accepted but not finished.
	open := e.paidBooking(p, 9)
	if s := e.reviewState(p.clientTok, open.ID); s.CanReview || s.BlockedReason == nil || *s.BlockedReason != reviews.BlockedNotCompleted {
		t.Fatalf("unfinished booking state: %+v", s)
	}
	expectStatus(t, e.postReview(p.clientTok, open.ID, stars(5)), http.StatusUnprocessableEntity, reviews.CodeBookingNotCompleted)

	b := e.completed(p, p.clientTok, 11)
	if s := e.reviewState(p.clientTok, b.ID); !s.CanReview || s.ReviewUntil == nil || s.Review != nil {
		t.Fatalf("completed booking state: %+v", s)
	}

	// Nobody else: another client sees nothing, and lawyers are not clients.
	expectStatus(t, e.postReview(p.otherTok, b.ID, stars(1)), http.StatusNotFound, "NOT_FOUND")
	expectStatus(t, e.call(http.MethodGet, "/api/v1/bookings/"+b.ID.String()+"/review", p.otherTok, nil), http.StatusNotFound, "NOT_FOUND")
	expectStatus(t, e.postReview(p.lawyerTok, b.ID, stars(5)), http.StatusForbidden, "FORBIDDEN")
	expectStatus(t, e.postReview(p.otherLawyer, b.ID, stars(5)), http.StatusForbidden, "FORBIDDEN")
	expectStatus(t, e.postReview("", b.ID, stars(5)), http.StatusUnauthorized, "")

	// All four ratings are required and must be 1 to 5.
	for _, bad := range []map[string]any{
		{"rating": 5},
		{"rating": 6, "professionalism": 5, "communication": 5, "timeliness": 5},
		{"rating": 0, "professionalism": 5, "communication": 5, "timeliness": 5},
		{"rating": 5, "professionalism": 5, "communication": 5, "timeliness": -1},
	} {
		expectStatus(t, e.postReview(p.clientTok, b.ID, bad), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	}
	long := stars(5)
	long["comment"] = strings.Repeat("x", reviews.MaxCommentRunes+1)
	expectStatus(t, e.postReview(p.clientTok, b.ID, long), http.StatusUnprocessableEntity, "VALIDATION_FAILED")

	// After the window it is too late.
	m := e.reviewsModule()
	m.SetNow(func() time.Time { return b.EndAt.Add(reviews.ReviewWindow + time.Hour) })
	expectStatus(t, e.postReview(p.clientTok, b.ID, stars(5)), http.StatusUnprocessableEntity, reviews.CodeWindowClosed)
	if s := e.reviewState(p.clientTok, b.ID); s.CanReview || *s.BlockedReason != reviews.BlockedWindowClosed {
		t.Fatalf("closed state: %+v", s)
	}
	m.SetNow(time.Now)

	// One review per booking.
	body := map[string]any{"rating": 4, "professionalism": 5, "communication": 3, "timeliness": 2, "comment": "  Clear advice.  "}
	v := e.mustReview(p.clientTok, b.ID, body)
	if v.Rating != 4 || v.Timeliness != 2 || v.Comment == nil || *v.Comment != "Clear advice." || !v.CanEdit || v.Status != reviews.StatusVisible {
		t.Fatalf("created: %+v", v)
	}
	expectStatus(t, e.postReview(p.clientTok, b.ID, stars(1)), http.StatusConflict, reviews.CodeExists)
	if s := e.reviewState(p.clientTok, b.ID); s.Review == nil || s.Review.ID != v.ID || s.CanReview {
		t.Fatalf("state after review: %+v", s)
	}

	// The parties come from the booking, and the audit has no review text.
	db := requireDB(t)
	var client, lawyer uuid.UUID
	if err := db.QueryRow(context.Background(), `SELECT client_id, lawyer_id FROM reviews WHERE id = $1`, v.ID).Scan(&client, &lawyer); err != nil {
		t.Fatal(err)
	}
	if client != p.clientID || lawyer != p.lawyer.ID {
		t.Fatalf("stored parties: %s %s", client, lawyer)
	}
	var changes string
	if err := db.QueryRow(context.Background(), `SELECT changes::text FROM audit_logs WHERE action = 'review.created' AND resource_id = $1`, v.ID).Scan(&changes); err != nil {
		t.Fatal(err)
	}
	if strings.Contains(changes, "Clear advice") {
		t.Fatalf("audit holds the comment: %s", changes)
	}
}

func TestEditingAReview(t *testing.T) {
	e := newAuthEnv(t, nil)
	p := e.parties()
	b := e.completed(p, p.clientTok, 9)
	body := stars(5)
	body["comment"] = "Good"
	v := e.mustReview(p.clientTok, b.ID, body)
	path := "/api/v1/reviews/" + v.ID.String()

	// Only the author.
	expectStatus(t, e.call(http.MethodPatch, path, p.otherTok, stars(1)), http.StatusNotFound, "NOT_FOUND")
	expectStatus(t, e.call(http.MethodPatch, path, p.lawyerTok, stars(5)), http.StatusForbidden, "FORBIDDEN")
	expectStatus(t, e.call(http.MethodPatch, path, p.clientTok, map[string]any{"rating": 6}), http.StatusUnprocessableEntity, "VALIDATION_FAILED")

	// Omitted fields stay; an empty comment clears it.
	r := e.call(http.MethodPatch, path, p.clientTok, map[string]any{"rating": 3})
	expectStatus(t, r, http.StatusOK, "")
	var got ownReview
	r.decode(t, &got)
	if got.Rating != 3 || got.Timeliness != 5 || got.Comment == nil || *got.Comment != "Good" || got.EditedAt == nil {
		t.Fatalf("edited: %+v", got)
	}
	r = e.call(http.MethodPatch, path, p.clientTok, map[string]any{"comment": "  "})
	expectStatus(t, r, http.StatusOK, "")
	r.decode(t, &got)
	if got.Comment != nil {
		t.Fatalf("comment not cleared: %+v", got)
	}

	// The public summary follows the edit.
	_, s, _, raw := e.publicReviews(p.lawyer.Slug, "")
	if s.Count != 1 || s.Average == nil || *s.Average != 3 || s.Distribution["3"] != 1 || s.Distribution["5"] != 0 {
		t.Fatalf("summary: %+v", s)
	}
	if !strings.Contains(raw, `"edited":true`) {
		t.Fatalf("not marked edited: %s", raw)
	}

	// Editing closes after the window.
	m := e.reviewsModule()
	m.SetNow(func() time.Time { return v.EditableUntil.Add(time.Second) })
	expectStatus(t, e.call(http.MethodPatch, path, p.clientTok, stars(1)), http.StatusConflict, reviews.CodeEditWindowClosed)
	if s := e.reviewState(p.clientTok, b.ID); s.Review.CanEdit {
		t.Fatalf("can_edit after window: %+v", s.Review)
	}
	m.SetNow(time.Now)

	// A reported review cannot be rewritten under the moderator's nose.
	expectStatus(t, e.reportReview(p.lawyerTok, v.ID, map[string]any{"reason_code": "FALSE_INFO"}), http.StatusCreated, "")
	expectStatus(t, e.call(http.MethodPatch, path, p.clientTok, stars(2)), http.StatusConflict, reviews.CodeNotEditable)
}

func TestReportingAReview(t *testing.T) {
	e := newAuthEnv(t, nil)
	p := e.parties()
	b := e.completed(p, p.clientTok, 9)
	body := stars(1)
	body["comment"] = "Terrible"
	v := e.mustReview(p.clientTok, b.ID, body)
	reason := map[string]any{"reason_code": "ABUSIVE", "details": "Insulting"}

	_, second := e.newClient()
	e.completed(p, second, 10)
	_, third := e.newClient()
	e.completed(p, third, 11)
	p.bookingClock.Set(time.Now())
	_, fresh := e.newClient()

	// Reports that could be used to attack a lawyer's or a client's standing.
	expectStatus(t, e.reportReview(p.clientTok, v.ID, reason), http.StatusForbidden, "FORBIDDEN")
	expectStatus(t, e.reportReview(p.otherLawyer, v.ID, reason), http.StatusForbidden, "FORBIDDEN")
	expectStatus(t, e.reportReview(fresh, v.ID, reason), http.StatusForbidden, "FORBIDDEN")
	expectStatus(t, e.reportReview("", v.ID, reason), http.StatusUnauthorized, "")
	expectStatus(t, e.reportReview(second, v.ID, map[string]any{"reason_code": "BECAUSE"}), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	expectStatus(t, e.reportReview(second, uuid.New(), reason), http.StatusNotFound, "NOT_FOUND")

	// Two reports leave it up; the third hides it until a moderator decides.
	expectStatus(t, e.reportReview(p.lawyerTok, v.ID, reason), http.StatusCreated, "")
	expectStatus(t, e.reportReview(p.lawyerTok, v.ID, reason), http.StatusConflict, reviews.CodeAlreadyReported)
	r := e.reportReview(second, v.ID, reason)
	expectStatus(t, r, http.StatusCreated, "")
	if strings.Contains(r.Raw, "open_reports") {
		t.Fatalf("reports reveal the count: %s", r.Raw)
	}
	if ids, _, _, _ := e.publicReviews(p.lawyer.Slug, ""); len(ids) != 1 {
		t.Fatalf("hidden too soon: %v", ids)
	}
	expectStatus(t, e.reportReview(third, v.ID, reason), http.StatusCreated, "")
	ids, s, _, _ := e.publicReviews(p.lawyer.Slug, "")
	if len(ids) != 0 || s.Count != 0 || s.Average != nil {
		t.Fatalf("still public: %v %+v", ids, s)
	}
	var count int
	if err := requireDB(t).QueryRow(context.Background(), `SELECT rating_count FROM lawyer_profiles WHERE id = $1`, p.lawyer.ID).Scan(&count); err != nil || count != 0 {
		t.Fatalf("aggregate = %d %v", count, err)
	}
	// Hidden, it can no longer be reported, and the author can see the state.
	expectStatus(t, e.reportReview(third, v.ID, reason), http.StatusNotFound, "NOT_FOUND")
	if st := e.reviewState(p.clientTok, b.ID); st.Review.Status != reviews.StatusPendingReview || st.Review.CanEdit {
		t.Fatalf("author view: %+v", st.Review)
	}
}

func TestModeratingReviews(t *testing.T) {
	e := newAuthEnv(t, nil)
	p := e.parties()
	b := e.completed(p, p.clientTok, 9)
	body := stars(2)
	body["comment"] = "Not helpful"
	v := e.mustReview(p.clientTok, b.ID, body)
	expectStatus(t, e.reportReview(p.lawyerTok, v.ID, map[string]any{"reason_code": "FALSE_INFO", "details": "Never said that"}), http.StatusCreated, "")

	staff, staffID := e.staffToken("SUPPORT")
	base := "/api/v1/admin/reviews"
	moderate := base + "/" + v.ID.String() + "/moderate"

	// Clients and lawyers have no access, and cannot learn who reported.
	for _, tok := range []string{p.clientTok, p.lawyerTok, p.otherLawyer} {
		expectStatus(t, e.call(http.MethodGet, base, tok, nil), http.StatusForbidden, "FORBIDDEN")
		expectStatus(t, e.call(http.MethodGet, base+"/"+v.ID.String(), tok, nil), http.StatusForbidden, "FORBIDDEN")
		expectStatus(t, e.call(http.MethodPost, moderate, tok, map[string]any{"action": "HIDE", "reason": "Because I can"}), http.StatusForbidden, "FORBIDDEN")
	}
	expectStatus(t, e.call(http.MethodGet, base, "", nil), http.StatusUnauthorized, "")

	// The queue holds it, with the reports and evidence on the detail.
	r := e.call(http.MethodGet, base+"?limit=100", staff, nil)
	expectStatus(t, r, http.StatusOK, "")
	if !strings.Contains(r.Raw, v.ID.String()) {
		t.Fatalf("queue misses the reported review: %s", r.Raw)
	}
	expectStatus(t, e.call(http.MethodGet, base+"?status=NONSENSE", staff, nil), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	expectStatus(t, e.call(http.MethodGet, base+"?cursor=garbage", staff, nil), http.StatusUnprocessableEntity, "VALIDATION_FAILED")

	r = e.call(http.MethodGet, base+"/"+v.ID.String(), staff, nil)
	expectStatus(t, r, http.StatusOK, "")
	var d struct {
		ClientID    uuid.UUID `json:"client_id"`
		OpenReports int       `json:"open_reports"`
		Reports     []struct {
			ReasonCode string  `json:"reason_code"`
			Details    *string `json:"details"`
		} `json:"reports"`
		Evidence struct {
			ClientAttended          bool `json:"client_attended"`
			ReviewsByClientOfLawyer int  `json:"reviews_by_client_of_lawyer"`
		} `json:"evidence"`
	}
	r.decode(t, &d)
	if d.ClientID != p.clientID || d.OpenReports != 1 || len(d.Reports) != 1 || d.Reports[0].ReasonCode != "FALSE_INFO" || d.Evidence.ReviewsByClientOfLawyer != 1 || d.Evidence.ClientAttended {
		t.Fatalf("detail: %s", r.Raw)
	}

	// A decision needs a real reason.
	expectStatus(t, e.call(http.MethodPost, moderate, staff, map[string]any{"action": "HIDE", "reason": "no"}), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	expectStatus(t, e.call(http.MethodPost, moderate, staff, map[string]any{"action": "DELETE", "reason": "Because of policy"}), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	expectStatus(t, e.call(http.MethodPost, base+"/"+uuid.NewString()+"/moderate", staff, map[string]any{"action": "HIDE", "reason": "Because of policy"}), http.StatusNotFound, "NOT_FOUND")

	// Hide: gone from public, aggregates follow, reports resolved, audited.
	expectStatus(t, e.call(http.MethodPost, moderate, staff, map[string]any{"action": "HIDE", "reason": "Breaks the review policy"}), http.StatusOK, "")
	ids, s, _, raw := e.publicReviews(p.lawyer.Slug, "")
	if len(ids) != 0 || s.Count != 0 || strings.Contains(raw, "policy") {
		t.Fatalf("after hide: %v %+v", ids, raw)
	}
	db := requireDB(t)
	ctx := context.Background()
	var reportStatus, by, count string
	if err := db.QueryRow(ctx, `SELECT status, resolved_by::text FROM review_reports WHERE review_id = $1`, v.ID).Scan(&reportStatus, &by); err != nil {
		t.Fatal(err)
	}
	if reportStatus != "ACTIONED" || by != staffID.String() {
		t.Fatalf("report: %s %s", reportStatus, by)
	}
	if err := db.QueryRow(ctx, `SELECT count(*)::text FROM audit_logs WHERE action = 'review.hidden' AND resource_id = $1 AND actor_id = $2`, v.ID, staffID).Scan(&count); err != nil || count != "1" {
		t.Fatalf("audit = %s %v", count, err)
	}
	if st := e.reviewState(p.clientTok, b.ID); st.Review.Status != reviews.StatusHidden || st.Review.CanEdit {
		t.Fatalf("author view: %+v", st.Review)
	}
	expectStatus(t, e.call(http.MethodPatch, "/api/v1/reviews/"+v.ID.String(), p.clientTok, stars(5)), http.StatusConflict, reviews.CodeNotEditable)

	// The filter finds it; the default queue no longer does.
	if r := e.call(http.MethodGet, base+"?status=HIDDEN&limit=100", staff, nil); !strings.Contains(r.Raw, v.ID.String()) {
		t.Fatalf("hidden list: %s", r.Raw)
	}

	// Restore: back in public and in the aggregates.
	expectStatus(t, e.call(http.MethodPost, moderate, staff, map[string]any{"action": "RESTORE", "reason": "Appeal upheld on evidence"}), http.StatusOK, "")
	if ids, s, _, _ := e.publicReviews(p.lawyer.Slug, ""); len(ids) != 1 || s.Count != 1 || *s.Average != 2 {
		t.Fatalf("after restore: %v %+v", ids, s)
	}
	var avg float64
	var n int
	if err := db.QueryRow(ctx, `SELECT rating_avg, rating_count FROM lawyer_profiles WHERE id = $1`, p.lawyer.ID).Scan(&avg, &n); err != nil || avg != 2 || n != 1 {
		t.Fatalf("aggregate = %v %d %v", avg, n, err)
	}
}

func TestRatingSummaryAndPagination(t *testing.T) {
	e := newAuthEnv(t, nil)
	p := e.parties()
	ratings := []int{5, 5, 4, 2, 1}
	var want []uuid.UUID
	for i, n := range ratings {
		b := e.completed(p, p.clientTok, 9+i)
		body := map[string]any{"rating": n, "professionalism": 5, "communication": 4, "timeliness": 3}
		want = append(want, e.mustReview(p.clientTok, b.ID, body).ID)
	}
	_, s, _, raw := e.publicReviews(p.lawyer.Slug, "")
	if s.Count != 5 || s.Average == nil || *s.Average != 3.4 {
		t.Fatalf("summary: %+v", s)
	}
	for star, n := range map[string]int{"1": 1, "2": 1, "3": 0, "4": 1, "5": 2} {
		if s.Distribution[star] != n {
			t.Fatalf("distribution[%s] = %d: %+v", star, s.Distribution[star], s.Distribution)
		}
	}
	if *s.Aspects.Professionalism != 5 || *s.Aspects.Communication != 4 || *s.Aspects.Timeliness != 3 {
		t.Fatalf("aspects: %+v", s.Aspects)
	}
	// Anonymous: no way back to the client.
	for _, private := range []string{p.clientID.String(), "client_id", "booking_id"} {
		if strings.Contains(raw, private) {
			t.Fatalf("exposes %q: %s", private, raw)
		}
	}

	// Pages cover everything, once, newest first.
	var got []uuid.UUID
	q := "?limit=2"
	for page := 0; page < 5; page++ {
		ids, _, next, _ := e.publicReviews(p.lawyer.Slug, q)
		got = append(got, ids...)
		if next == nil {
			break
		}
		q = "?limit=2&cursor=" + *next
	}
	if len(got) != len(want) {
		t.Fatalf("paged %d of %d", len(got), len(want))
	}
	for i := range got {
		if got[i] != want[len(want)-1-i] {
			t.Fatalf("order at %d: %v vs %v", i, got, want)
		}
	}

	// The admin list pages too.
	staff, _ := e.staffToken("SUPPORT")
	seen := map[string]bool{}
	cursor := ""
	for page := 0; page < 200; page++ {
		path := "/api/v1/admin/reviews?status=VISIBLE&limit=50"
		if cursor != "" {
			path += "&cursor=" + cursor
		}
		r := e.call(http.MethodGet, path, staff, nil)
		expectStatus(t, r, http.StatusOK, "")
		var out struct {
			Items []struct {
				ID string `json:"id"`
			} `json:"items"`
			NextCursor *string `json:"next_cursor"`
		}
		r.decode(t, &out)
		for _, i := range out.Items {
			if seen[i.ID] {
				t.Fatalf("%s listed twice", i.ID)
			}
			seen[i.ID] = true
		}
		if out.NextCursor == nil {
			break
		}
		cursor = *out.NextCursor
	}
	for _, id := range want {
		if !seen[id.String()] {
			t.Fatalf("admin list misses %s", id)
		}
	}
}

func TestReviewDatabaseConstraints(t *testing.T) {
	db := requireDB(t)
	ctx := context.Background()
	l := newLawyer(t, db)
	client := newUser(t, db, "CLIENT")
	insert := func(booking, who uuid.UUID) (uuid.UUID, error) {
		id := uuid.New()
		_, err := db.Exec(ctx, `INSERT INTO reviews (id, booking_id, client_id, lawyer_id, rating, professionalism_rating, communication_rating, timeliness_rating, editable_until)
			VALUES ($1, $2, $3, $4, 5, 5, 5, 5, now() + interval '7 days')`, id, booking, who, l.lawyerID)
		return id, err
	}

	// Paid and completed is the only way in.
	b := newBooking(t, db, bookingInput{clientID: client, lawyerID: l.lawyerID, serviceID: l.serviceID, start: slot(t)})
	_, err := insert(b, client)
	expectSQLState(t, err, stateCheck, "review of a pending booking")
	completeBooking(t, db, b)
	id, err := insert(b, client)
	if err != nil {
		t.Fatal(err)
	}

	// Aspect ratings are range checked too.
	for _, col := range []string{"professionalism_rating", "communication_rating", "timeliness_rating"} {
		_, err = db.Exec(ctx, `UPDATE reviews SET `+col+` = 6 WHERE id = $1`, id)
		expectSQLState(t, err, stateCheck, col+" out of range")
	}

	// A review cannot be moved to another booking, person or date.
	other := uuid.New()
	for what, q := range map[string]string{
		"booking": `UPDATE reviews SET booking_id = $2 WHERE id = $1`,
		"client":  `UPDATE reviews SET client_id = $2 WHERE id = $1`,
		"lawyer":  `UPDATE reviews SET lawyer_id = $2 WHERE id = $1`,
	} {
		_, err = db.Exec(ctx, q, id, other)
		expectSQLState(t, err, stateNotAllowed, "moving a review's "+what)
	}
	_, err = db.Exec(ctx, `UPDATE reviews SET created_at = now() - interval '1 year' WHERE id = $1`, id)
	expectSQLState(t, err, stateNotAllowed, "backdating a review")
	_, err = db.Exec(ctx, `UPDATE reviews SET editable_until = now() + interval '1 year' WHERE id = $1`, id)
	expectSQLState(t, err, stateNotAllowed, "extending the edit window")

	// A hidden review needs a moderator and a reason.
	_, err = db.Exec(ctx, `UPDATE reviews SET status = 'HIDDEN' WHERE id = $1`, id)
	expectSQLState(t, err, stateCheck, "hidden without a moderator")

	// After the edit window the words and ratings are frozen, even for SQL,
	// but moderation still works.
	late := newBooking(t, db, bookingInput{clientID: client, lawyerID: l.lawyerID, serviceID: l.serviceID, start: slot(t)})
	completeBooking(t, db, late)
	frozen := uuid.New()
	mustExec(t, db, `INSERT INTO reviews (id, booking_id, client_id, lawyer_id, rating, professionalism_rating, communication_rating, timeliness_rating, comment, editable_until)
		VALUES ($1, $2, $3, $4, 5, 5, 5, 5, 'Fine', now() - interval '1 minute')`, frozen, late, client, l.lawyerID)
	for _, q := range []string{
		`UPDATE reviews SET rating = 1 WHERE id = $1`,
		`UPDATE reviews SET timeliness_rating = 1 WHERE id = $1`,
		`UPDATE reviews SET comment = 'Rewritten' WHERE id = $1`,
	} {
		_, err = db.Exec(ctx, q, frozen)
		expectSQLState(t, err, stateNotAllowed, q)
	}
	mustExec(t, db, `UPDATE reviews SET status = 'HIDDEN_PENDING_REVIEW' WHERE id = $1`, frozen)

	// One report per person per review.
	reporter := newUser(t, db, "CLIENT")
	report := func() error {
		_, err := db.Exec(ctx, `INSERT INTO review_reports (review_id, reporter_id, reason_code) VALUES ($1, $2, 'SPAM')`, id, reporter)
		return err
	}
	if err := report(); err != nil {
		t.Fatal(err)
	}
	expectSQLState(t, report(), stateUnique, "second report by one person")
}
