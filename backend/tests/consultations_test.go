//go:build integration

package tests

import (
	"bytes"
	"context"
	"crypto/sha256"
	"encoding/base64"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strconv"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/golang-jwt/jwt/v5"
	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/internal/config"
	"github.com/trilineum/legaladvisory/backend/internal/consultations"
	"github.com/trilineum/legaladvisory/backend/internal/module"
)

const (
	lkKey    = "test-key"
	lkSecret = "test-livekit-secret-long-enough-for-hs256"
)

// ---------------------------------------------------------------------------
// helpers
// ---------------------------------------------------------------------------

// fakeRooms stands in for LiveKit's room API.
type fakeRooms struct {
	mu      sync.Mutex
	deleted []string
	fail    bool
}

func (f *fakeRooms) ServeHTTP(w http.ResponseWriter, r *http.Request) {
	f.mu.Lock()
	defer f.mu.Unlock()
	if f.fail {
		w.WriteHeader(http.StatusInternalServerError)
		return
	}
	var in map[string]string
	_ = json.NewDecoder(r.Body).Decode(&in)
	f.deleted = append(f.deleted, in["room"])
	w.WriteHeader(http.StatusOK)
}

func (f *fakeRooms) count(room string) int {
	f.mu.Lock()
	defer f.mu.Unlock()
	n := 0
	for _, d := range f.deleted {
		if d == room {
			n++
		}
	}
	return n
}

// consultEnv is an environment with LiveKit configured, and clocks the test
// moves together.
type consultEnv struct {
	*authEnv
	rooms *fakeRooms
	mod   *consultations.Module
	p     *bookingParties
}

func newConsultEnv(t *testing.T) *consultEnv {
	t.Helper()
	rooms := &fakeRooms{}
	srv := httptest.NewServer(rooms)
	t.Cleanup(srv.Close)
	e := buildEnvWith(t, nil, nil, func(c *config.Config, _ *module.Deps) {
		c.Consult.LiveKitURL = strings.Replace(srv.URL, "http://", "ws://", 1)
		c.Consult.LiveKitAPIKey, c.Consult.LiveKitAPISecret = lkKey, lkSecret
	})
	ce := &consultEnv{authEnv: e, rooms: rooms, p: e.parties()}
	for _, m := range e.modules {
		if c, ok := m.(*consultations.Module); ok {
			ce.mod = c
		}
	}
	return ce
}

// at moves the booking and consultation clocks.
func (c *consultEnv) at(t time.Time) {
	c.p.bookingClock.Set(t)
	c.mod.SetNow(func() time.Time { return t })
}

// accepted returns a paid booking the lawyer accepted, of service index svc.
func (c *consultEnv) accepted(token string, service uuid.UUID, hour int) bookingView {
	c.t.Helper()
	b := c.book(token, service, at10(c.p.slotDay, hour, 0))
	c.pay(b.ID, b.Price.Total)
	return b
}

type consultParticipant struct {
	Role               string     `json:"role"`
	Name               string     `json:"name"`
	IsMe               bool       `json:"is_me"`
	InRoom             bool       `json:"in_room"`
	FirstJoinedAt      *time.Time `json:"first_joined_at"`
	TotalSeconds       int        `json:"total_seconds"`
	LateBySeconds      int        `json:"late_by_seconds"`
	LeftEarlyBySeconds int        `json:"left_early_by_seconds"`
}

type consultView struct {
	Mode              string               `json:"mode"`
	Status            string               `json:"status"`
	CanJoin           bool                 `json:"can_join"`
	JoinBlockedReason *string              `json:"join_blocked_reason"`
	CanEnd            bool                 `json:"can_end"`
	MyRole            string               `json:"my_role"`
	OpensAt           time.Time            `json:"opens_at"`
	ClosesAt          time.Time            `json:"closes_at"`
	UnderReview       bool                 `json:"under_review"`
	Participants      []consultParticipant `json:"participants"`
	Timeline          []struct {
		Type string  `json:"type"`
		Role *string `json:"role"`
	} `json:"timeline"`
	Location *struct {
		Address struct {
			Line1 string `json:"line1"`
		} `json:"address"`
	} `json:"location"`
}

func (v consultView) of(role string) consultParticipant {
	for _, p := range v.Participants {
		if p.Role == role {
			return p
		}
	}
	return consultParticipant{}
}

func (v consultView) types() string {
	var out []string
	for _, i := range v.Timeline {
		s := i.Type
		if i.Role != nil {
			s += ":" + *i.Role
		}
		out = append(out, s)
	}
	return strings.Join(out, ",")
}

type joinResult struct {
	Kind    string `json:"kind"`
	LiveKit *struct {
		URL          string    `json:"url"`
		Token        string    `json:"token"`
		Room         string    `json:"room"`
		Identity     string    `json:"identity"`
		ExpiresAt    time.Time `json:"expires_at"`
		PublishVideo bool      `json:"publish_video"`
	} `json:"livekit"`
	Consultation consultView `json:"consultation"`
}

func (c *consultEnv) consultPath(id uuid.UUID, suffix string) string {
	return "/api/v1/bookings/" + id.String() + "/consultation" + suffix
}

func (c *consultEnv) view(token string, id uuid.UUID) consultView {
	c.t.Helper()
	r := c.call(http.MethodGet, c.consultPath(id, ""), token, nil)
	expectStatus(c.t, r, http.StatusOK, "")
	var v consultView
	r.decode(c.t, &v)
	return v
}

func (c *consultEnv) join(token string, id uuid.UUID) joinResult {
	c.t.Helper()
	r := c.call(http.MethodPost, c.consultPath(id, "/join"), token, nil)
	expectStatus(c.t, r, http.StatusOK, "")
	var j joinResult
	r.decode(c.t, &j)
	return j
}

// webhook posts an event signed like LiveKit does.
func (c *consultEnv) webhook(body []byte, secret string) apiResponse {
	c.t.Helper()
	sum := sha256.Sum256(body)
	tok, err := jwt.NewWithClaims(jwt.SigningMethodHS256, jwt.MapClaims{
		"iss": lkKey, "exp": time.Now().Add(time.Minute).Unix(), "sha256": base64.StdEncoding.EncodeToString(sum[:]),
	}).SignedString([]byte(secret))
	if err != nil {
		c.t.Fatal(err)
	}
	req := httptest.NewRequest(http.MethodPost, "/api/v1/webhooks/livekit", bytes.NewReader(body))
	req.Header.Set("Authorization", tok)
	req.Header.Set("Content-Type", "application/webhook+json")
	rec := httptest.NewRecorder()
	c.handler.ServeHTTP(rec, req)
	out := apiResponse{Status: rec.Code, Raw: rec.Body.String()}
	_ = json.Unmarshal(rec.Body.Bytes(), &out)
	return out
}

// lkEvent sends a participant event for a booking's room.
func (c *consultEnv) lkEvent(event, id string, booking, user uuid.UUID, sid string, at time.Time) apiResponse {
	c.t.Helper()
	body, _ := json.Marshal(map[string]any{
		"event": event, "id": id, "createdAt": strconv.FormatInt(at.Unix(), 10),
		"room":        map[string]string{"name": "bk_" + booking.String(), "sid": "RM_1"},
		"participant": map[string]string{"sid": sid, "identity": user.String()},
	})
	r := c.webhook(body, lkSecret)
	expectStatus(c.t, r, http.StatusOK, "")
	return r
}

// parseToken verifies a join token with the secret, as LiveKit would.
func parseToken(t *testing.T, tok string) jwt.MapClaims {
	t.Helper()
	claims := jwt.MapClaims{}
	if _, err := jwt.ParseWithClaims(tok, claims, func(*jwt.Token) (any, error) { return []byte(lkSecret), nil }); err != nil {
		t.Fatalf("token: %v", err)
	}
	return claims
}

func eid() string { return "EV_" + uuid.NewString()[:12] }

// ---------------------------------------------------------------------------
// Access and the join window
// ---------------------------------------------------------------------------

func TestConsultationAccessAndWindow(t *testing.T) {
	c := newConsultEnv(t)
	p := c.p
	unpaid := c.book(p.clientTok, p.lawyer.Services[0], at10(p.slotDay, 9, 0))
	expectStatus(t, c.call(http.MethodGet, c.consultPath(unpaid.ID, ""), p.clientTok, nil), http.StatusConflict, consultations.CodeNotAvailable)
	expectStatus(t, c.call(http.MethodPost, c.consultPath(unpaid.ID, "/join"), p.clientTok, nil), http.StatusConflict, consultations.CodeNotAvailable)

	b := c.accepted(p.clientTok, p.lawyer.Services[0], 11)

	// Only the booking's two parties get anywhere; IDs cannot be probed.
	staffTok, _ := c.staffToken("SUPPORT")
	for _, tok := range []string{p.otherTok, p.otherLawyer} {
		for _, r := range []apiResponse{
			c.call(http.MethodGet, c.consultPath(b.ID, ""), tok, nil),
			c.call(http.MethodPost, c.consultPath(b.ID, "/join"), tok, nil),
			c.call(http.MethodPost, c.consultPath(b.ID, "/leave"), tok, nil),
			c.call(http.MethodPost, c.consultPath(b.ID, "/end"), tok, nil),
		} {
			expectStatus(t, r, http.StatusNotFound, "NOT_FOUND")
		}
	}
	expectStatus(t, c.call(http.MethodPost, c.consultPath(b.ID, "/join"), staffTok, nil), http.StatusForbidden, "FORBIDDEN")
	expectStatus(t, c.call(http.MethodPost, c.consultPath(b.ID, "/join"), "", nil), http.StatusUnauthorized, "UNAUTHENTICATED")
	expectStatus(t, c.call(http.MethodGet, c.consultPath(uuid.New(), ""), p.clientTok, nil), http.StatusNotFound, "NOT_FOUND")

	// Paid but not accepted: scheduled, not open.
	v := c.view(p.clientTok, b.ID)
	if v.Status != "SCHEDULED" || v.CanJoin || v.JoinBlockedReason == nil || *v.JoinBlockedReason != consultations.BlockedNotAccepted || v.MyRole != "CLIENT" {
		t.Fatalf("not accepted: %+v", v)
	}
	expectStatus(t, c.call(http.MethodPost, c.consultPath(b.ID, "/join"), p.clientTok, nil), http.StatusConflict, consultations.CodeNotOpen)

	expectStatus(t, c.action(p.lawyerTok, b.ID, "accept", nil), http.StatusOK, "")
	start := b.StartAt

	// Before the window.
	c.at(start.Add(-11 * time.Minute))
	if v := c.view(p.clientTok, b.ID); v.CanJoin || *v.JoinBlockedReason != consultations.BlockedTooEarly || !v.OpensAt.Equal(start.Add(-10*time.Minute)) {
		t.Fatalf("too early: %+v", v)
	}
	r := c.call(http.MethodPost, c.consultPath(b.ID, "/join"), p.lawyerTok, nil)
	expectStatus(t, r, http.StatusConflict, consultations.CodeNotOpen)
	if _, ok := r.Error.Details["opens_at"]; !ok {
		t.Fatal("no opens_at in the error")
	}

	// In the window: the client gets a token limited to this room; waiting does not start it.
	c.at(start.Add(-5 * time.Minute))
	j := c.join(p.clientTok, b.ID)
	if j.Kind != "LIVEKIT" || j.LiveKit == nil || j.Consultation.Status != "SCHEDULED" || !j.LiveKit.PublishVideo {
		t.Fatalf("client join: %+v", j)
	}
	if j.LiveKit.Room != "bk_"+b.ID.String() || j.LiveKit.Identity != p.clientID.String() || !strings.HasPrefix(j.LiveKit.URL, "ws://") {
		t.Fatalf("access: %+v", j.LiveKit)
	}
	claims := parseToken(t, j.LiveKit.Token)
	video := claims["video"].(map[string]any)
	if claims["sub"] != p.clientID.String() || claims["iss"] != lkKey || video["room"] != "bk_"+b.ID.String() || video["roomJoin"] != true {
		t.Fatalf("claims: %+v", claims)
	}
	for _, banned := range []string{"roomAdmin", "roomCreate", "roomRecord", "roomList"} {
		if _, ok := video[banned]; ok {
			t.Fatalf("token grants %s", banned)
		}
	}
	if j.LiveKit.ExpiresAt.After(j.Consultation.ClosesAt.Add(time.Second)) {
		t.Fatalf("token outlives the window: %v > %v", j.LiveKit.ExpiresAt, j.Consultation.ClosesAt)
	}

	// The lawyer joining starts it.
	if v := c.join(p.lawyerTok, b.ID); v.Consultation.Status != "STARTED" || !v.Consultation.CanEnd || statusOf(t, b.ID) != "IN_PROGRESS" {
		t.Fatalf("lawyer join: %+v, booking %s", v.Consultation, statusOf(t, b.ID))
	}
	if v := c.view(p.clientTok, b.ID); v.CanEnd {
		t.Fatal("the client can end the consultation")
	}
	// Reconnecting asks again, and works (late or after a drop), into the grace period.
	c.at(b.EndAt.Add(14 * time.Minute))
	c.join(p.clientTok, b.ID)
	// Past the grace period, no more.
	c.at(b.EndAt.Add(15 * time.Minute))
	expectStatus(t, c.call(http.MethodPost, c.consultPath(b.ID, "/join"), p.clientTok, nil), http.StatusConflict, consultations.CodeEnded)

	// Never started by the end of its time: closed.
	late := c.accepted(p.clientTok, p.lawyer.Services[0], 14)
	c.at(time.Now())
	expectStatus(t, c.action(p.lawyerTok, late.ID, "accept", nil), http.StatusOK, "")
	c.at(late.EndAt)
	expectStatus(t, c.call(http.MethodPost, c.consultPath(late.ID, "/join"), p.clientTok, nil), http.StatusConflict, consultations.CodeEnded)
	if v := c.view(p.clientTok, late.ID); *v.JoinBlockedReason != consultations.BlockedTimePassed {
		t.Fatalf("time passed: %+v", v)
	}

	// A cancelled consultation cannot be joined.
	cancelled := c.accepted(p.clientTok, p.lawyer.Services[0], 16)
	c.at(time.Now())
	expectStatus(t, c.action(p.clientTok, cancelled.ID, "cancel", nil), http.StatusOK, "")
	c.at(cancelled.StartAt)
	expectStatus(t, c.call(http.MethodPost, c.consultPath(cancelled.ID, "/join"), p.clientTok, nil), http.StatusConflict, consultations.CodeEnded)
	if v := c.view(p.clientTok, cancelled.ID); v.Status != "CANCELLED" || !strings.Contains(v.types(), "CANCELLED") {
		t.Fatalf("cancelled: %+v %s", v, v.types())
	}
}

func TestConsultationResponsesNeverContainTheSecret(t *testing.T) {
	c := newConsultEnv(t)
	p := c.p
	b := c.accepted(p.clientTok, p.lawyer.Services[0], 11)
	expectStatus(t, c.action(p.lawyerTok, b.ID, "accept", nil), http.StatusOK, "")
	c.at(b.StartAt)
	r := c.call(http.MethodPost, c.consultPath(b.ID, "/join"), p.clientTok, nil)
	expectStatus(t, r, http.StatusOK, "")
	if strings.Contains(r.Raw, lkSecret) || strings.Contains(r.Raw, lkKey+`"`) {
		t.Fatal("the LiveKit secret or key reached the app")
	}
	var j joinResult
	r.decode(t, &j)
	if strings.Contains(j.LiveKit.Token, lkSecret) {
		t.Fatal("the secret is in the token")
	}
}

func TestAudioConsultationPublishesMicrophoneOnly(t *testing.T) {
	c := newConsultEnv(t)
	p := c.p
	b := c.accepted(p.clientTok, p.lawyer.Services[1], 11) // the AUDIO service
	expectStatus(t, c.action(p.lawyerTok, b.ID, "accept", nil), http.StatusOK, "")
	c.at(b.StartAt)
	j := c.join(p.clientTok, b.ID)
	if j.Consultation.Mode != "AUDIO" || j.LiveKit.PublishVideo {
		t.Fatalf("audio: %+v", j)
	}
	sources := parseToken(t, j.LiveKit.Token)["video"].(map[string]any)["canPublishSources"].([]any)
	if len(sources) != 1 || sources[0] != "microphone" {
		t.Fatalf("sources = %v", sources)
	}
}

func TestVideoUnavailableWithoutLiveKit(t *testing.T) {
	e := newAuthEnv(t, nil)
	p := e.parties()
	b := e.book(p.clientTok, p.lawyer.Services[0], at10(p.slotDay, 11, 0))
	e.pay(b.ID, b.Price.Total)
	expectStatus(t, e.action(p.lawyerTok, b.ID, "accept", nil), http.StatusOK, "")
	p.bookingClock.Set(b.StartAt)
	for _, m := range e.modules {
		if c, ok := m.(*consultations.Module); ok {
			c.SetNow(func() time.Time { return b.StartAt })
		}
	}
	expectStatus(t, e.call(http.MethodPost, "/api/v1/bookings/"+b.ID.String()+"/consultation/join", p.lawyerTok, nil),
		http.StatusServiceUnavailable, "SERVICE_UNAVAILABLE")
	if statusOf(t, b.ID) != "ACCEPTED" {
		t.Fatal("the consultation started without a room")
	}
	body := []byte(`{}`)
	req := httptest.NewRequest(http.MethodPost, "/api/v1/webhooks/livekit", bytes.NewReader(body))
	rec := httptest.NewRecorder()
	e.handler.ServeHTTP(rec, req)
	if rec.Code != http.StatusServiceUnavailable {
		t.Fatalf("webhook without LiveKit: %d", rec.Code)
	}
}

// ---------------------------------------------------------------------------
// Attendance from webhooks
// ---------------------------------------------------------------------------

func TestConsultationAttendanceFromWebhooks(t *testing.T) {
	c := newConsultEnv(t)
	p := c.p
	b := c.accepted(p.clientTok, p.lawyer.Services[0], 11)
	expectStatus(t, c.action(p.lawyerTok, b.ID, "accept", nil), http.StatusOK, "")
	start := b.StartAt
	c.at(start)
	c.join(p.lawyerTok, b.ID)

	// Unsigned, wrongly signed and tampered events are refused.
	body, _ := json.Marshal(map[string]any{"event": "participant_joined", "id": eid(),
		"room":        map[string]string{"name": "bk_" + b.ID.String()},
		"participant": map[string]string{"sid": "PA_x", "identity": p.clientID.String()}})
	req := httptest.NewRequest(http.MethodPost, "/api/v1/webhooks/livekit", bytes.NewReader(body))
	rec := httptest.NewRecorder()
	c.handler.ServeHTTP(rec, req)
	if rec.Code != http.StatusUnauthorized {
		t.Fatalf("unsigned webhook: %d", rec.Code)
	}
	expectStatus(t, c.webhook(body, "another-secret-of-a-decent-length-0000000"), http.StatusUnauthorized, consultations.CodeInvalidWebhook)
	if v := c.view(p.clientTok, b.ID); v.of("CLIENT").FirstJoinedAt != nil {
		t.Fatal("an unsigned event changed attendance")
	}

	// The lawyer on time, the client 7 minutes late.
	c.lkEvent("participant_joined", eid(), b.ID, p.lawyer.UserID, "PA_l1", start)
	lateJoin := eid()
	c.lkEvent("participant_joined", lateJoin, b.ID, p.clientID, "PA_c1", start.Add(7*time.Minute))
	c.at(start.Add(8 * time.Minute))
	v := c.view(p.clientTok, b.ID)
	cl, la := v.of("CLIENT"), v.of("LAWYER")
	if !cl.InRoom || !cl.IsMe || cl.LateBySeconds != 420 || cl.TotalSeconds != 60 {
		t.Fatalf("client: %+v", cl)
	}
	if !la.InRoom || la.LateBySeconds != 0 || la.IsMe {
		t.Fatalf("lawyer: %+v", la)
	}
	// LiveKit redelivering an event changes nothing.
	c.lkEvent("participant_joined", lateJoin, b.ID, p.clientID, "PA_c1", start.Add(7*time.Minute))
	if got := strings.Count(c.view(p.clientTok, b.ID).types(), "PARTICIPANT_JOINED:CLIENT"); got != 1 {
		t.Fatalf("duplicate event counted: %d joins", got)
	}
	// Someone who is not a party is not attendance; another room is ignored.
	c.lkEvent("participant_joined", eid(), b.ID, uuid.New(), "PA_x", start.Add(8*time.Minute))
	other, _ := json.Marshal(map[string]any{"event": "participant_joined", "id": eid(), "room": map[string]string{"name": "not-ours"}})
	expectStatus(t, c.webhook(other, lkSecret), http.StatusOK, "")

	// Switching device: the new connection arrives, then the old one leaves.
	c.lkEvent("participant_joined", eid(), b.ID, p.clientID, "PA_c2", start.Add(9*time.Minute))
	c.lkEvent("participant_left", eid(), b.ID, p.clientID, "PA_c1", start.Add(9*time.Minute))
	if !c.view(p.clientTok, b.ID).of("CLIENT").InRoom {
		t.Fatal("a replaced connection ended the client's presence")
	}

	// A drop and a reconnect: time is added up, not restarted.
	c.lkEvent("participant_left", eid(), b.ID, p.clientID, "PA_c2", start.Add(10*time.Minute))
	c.at(start.Add(11 * time.Minute))
	cl = c.view(p.clientTok, b.ID).of("CLIENT")
	if cl.InRoom || cl.TotalSeconds != 180 || cl.LeftEarlyBySeconds != 1200 { // 3 minutes in; 20 minutes before the end
		t.Fatalf("after dropping: %+v", cl)
	}
	c.lkEvent("participant_joined", eid(), b.ID, p.clientID, "PA_c3", start.Add(12*time.Minute))
	c.at(start.Add(13 * time.Minute))
	cl = c.view(p.clientTok, b.ID).of("CLIENT")
	if !cl.InRoom || cl.TotalSeconds != 240 || cl.LeftEarlyBySeconds != 0 || cl.LateBySeconds != 420 {
		t.Fatalf("after reconnecting: %+v", cl)
	}

	// An early leave stays recorded after the room ends.
	c.lkEvent("participant_connection_aborted", eid(), b.ID, p.clientID, "PA_c3", start.Add(14*time.Minute))
	finished, _ := json.Marshal(map[string]any{"event": "room_finished", "id": eid(),
		"createdAt": start.Add(15 * time.Minute).Unix(), "room": map[string]string{"name": "bk_" + b.ID.String()}})
	expectStatus(t, c.webhook(finished, lkSecret), http.StatusOK, "")
	v = c.view(p.lawyerTok, b.ID)
	if v.of("LAWYER").InRoom || v.of("CLIENT").LeftEarlyBySeconds != 960 {
		t.Fatalf("after the room finished: %+v", v.Participants)
	}
	want := "SCHEDULED,STARTED,PARTICIPANT_JOINED:LAWYER,PARTICIPANT_JOINED:CLIENT,PARTICIPANT_JOINED:CLIENT,PARTICIPANT_LEFT:CLIENT,PARTICIPANT_JOINED:CLIENT,PARTICIPANT_LEFT:CLIENT,PARTICIPANT_LEFT:LAWYER"
	if got := v.types(); got != want {
		t.Fatalf("timeline\n got %s\nwant %s", got, want)
	}

	// The record is append-only.
	_, err := requireDB(t).Exec(context.Background(), `UPDATE consultation_events SET occurred_at = now() WHERE type = 'PARTICIPANT_JOINED'`)
	expectSQLState(t, err, "42501", "editing attendance")
	_, err = requireDB(t).Exec(context.Background(), `DELETE FROM consultation_events`)
	expectSQLState(t, err, "42501", "deleting attendance")
}

// ---------------------------------------------------------------------------
// Ending and closing
// ---------------------------------------------------------------------------

func TestLawyerEndsConsultation(t *testing.T) {
	c := newConsultEnv(t)
	p := c.p
	b := c.accepted(p.clientTok, p.lawyer.Services[0], 11)
	expectStatus(t, c.action(p.lawyerTok, b.ID, "accept", nil), http.StatusOK, "")
	c.at(b.StartAt)
	expectStatus(t, c.call(http.MethodPost, c.consultPath(b.ID, "/end"), p.lawyerTok, nil), http.StatusConflict, "INVALID_BOOKING_TRANSITION")
	c.join(p.lawyerTok, b.ID)
	c.join(p.clientTok, b.ID)
	c.lkEvent("participant_joined", eid(), b.ID, p.clientID, "PA_c", b.StartAt)
	c.at(b.StartAt.Add(10 * time.Minute))

	expectStatus(t, c.call(http.MethodPost, c.consultPath(b.ID, "/end"), p.clientTok, nil), http.StatusForbidden, "FORBIDDEN")
	r := c.call(http.MethodPost, c.consultPath(b.ID, "/end"), p.lawyerTok, nil)
	expectStatus(t, r, http.StatusOK, "")
	var v consultView
	r.decode(t, &v)
	if v.Status != "COMPLETED" || v.CanJoin || statusOf(t, b.ID) != "COMPLETED" {
		t.Fatalf("after ending: %+v", v)
	}
	if c.rooms.count("bk_"+b.ID.String()) != 1 {
		t.Fatal("the room was not closed")
	}
	cl := v.of("CLIENT")
	if cl.InRoom || cl.TotalSeconds != 600 || cl.LeftEarlyBySeconds != 0 {
		t.Fatalf("attendance closed with the room: %+v", cl)
	}
	// No way back in; ending again is harmless.
	expectStatus(t, c.call(http.MethodPost, c.consultPath(b.ID, "/join"), p.clientTok, nil), http.StatusConflict, consultations.CodeEnded)
	expectStatus(t, c.call(http.MethodPost, c.consultPath(b.ID, "/end"), p.lawyerTok, nil), http.StatusOK, "")
}

func TestConsultationSweep(t *testing.T) {
	c := newConsultEnv(t)
	p := c.p
	ctx := context.Background()
	review := func(id uuid.UUID) *string {
		t.Helper()
		var r *string
		if err := requireDB(t).QueryRow(ctx, `SELECT review_reason FROM consultation_sessions WHERE booking_id = $1`, id).Scan(&r); err != nil {
			t.Fatal(err)
		}
		return r
	}
	accept := func(hour int) bookingView {
		c.at(time.Now())
		b := c.accepted(p.clientTok, p.lawyer.Services[0], hour)
		expectStatus(t, c.action(p.lawyerTok, b.ID, "accept", nil), http.StatusOK, "")
		return b
	}

	both := accept(9)
	clientAbsent := accept(10)
	lawyerAbsent := accept(11)
	nobody := accept(12)
	notOver := accept(16)

	for _, b := range []bookingView{both, clientAbsent} {
		c.at(b.StartAt)
		c.join(p.lawyerTok, b.ID)
		c.lkEvent("participant_joined", eid(), b.ID, p.lawyer.UserID, "PA_l", b.StartAt)
	}
	c.at(both.StartAt)
	c.lkEvent("participant_joined", eid(), both.ID, p.clientID, "PA_c", both.StartAt)
	c.at(lawyerAbsent.StartAt)
	c.join(p.clientTok, lawyerAbsent.ID)
	c.lkEvent("participant_joined", eid(), lawyerAbsent.ID, p.clientID, "PA_c", lawyerAbsent.StartAt)

	// During the grace period nothing is closed.
	c.at(both.EndAt.Add(14 * time.Minute))
	if res, err := c.mod.Sweep(ctx); err != nil || c.rooms.count("bk_"+both.ID.String()) != 0 {
		t.Fatalf("in grace: %+v %v", res, err)
	}
	// After it, the room closes and attendance with it; the booking is not touched yet.
	c.at(both.EndAt.Add(16 * time.Minute))
	if _, err := c.mod.Sweep(ctx); err != nil {
		t.Fatal(err)
	}
	if c.rooms.count("bk_"+both.ID.String()) != 1 || statusOf(t, both.ID) != "IN_PROGRESS" {
		t.Fatalf("after grace: rooms %d, booking %s", c.rooms.count("bk_"+both.ID.String()), statusOf(t, both.ID))
	}
	if c.view(p.clientTok, both.ID).of("CLIENT").InRoom {
		t.Fatal("attendance stayed open after the room closed")
	}

	// A room that cannot be closed is retried, not forgotten.
	c.rooms.mu.Lock()
	c.rooms.fail = true
	c.rooms.mu.Unlock()
	c.at(clientAbsent.EndAt.Add(16 * time.Minute))
	if _, err := c.mod.Sweep(ctx); err != nil {
		t.Fatal(err)
	}
	c.rooms.mu.Lock()
	c.rooms.fail = false
	c.rooms.mu.Unlock()
	if _, err := c.mod.Sweep(ctx); err != nil {
		t.Fatal(err)
	}
	if c.rooms.count("bk_"+clientAbsent.ID.String()) != 1 {
		t.Fatal("the room was not closed on the retry")
	}

	// Two hours after the end: attended → completed; otherwise flagged; no money moves.
	c.at(nobody.EndAt.Add(2*time.Hour + time.Minute))
	res, err := c.mod.Sweep(ctx)
	if err != nil {
		t.Fatal(err)
	}
	// At least these: the database is shared with other tests' bookings.
	if res.Completed < 1 || res.Flagged < 3 {
		t.Fatalf("sweep: %+v", res)
	}
	if statusOf(t, both.ID) != "COMPLETED" {
		t.Fatalf("attended: %s", statusOf(t, both.ID))
	}
	for id, want := range map[uuid.UUID]string{clientAbsent.ID: "CLIENT_ABSENT", lawyerAbsent.ID: "LAWYER_ABSENT", nobody.ID: "BOTH_ABSENT"} {
		if got := review(id); got == nil || *got != want {
			t.Fatalf("review reason = %v, want %s", got, want)
		}
		if st := statusOf(t, id); st == "COMPLETED" || st == "NO_SHOW" || st == "REFUND_PENDING" {
			t.Fatalf("flagged booking moved to %s", st)
		}
		if !c.view(p.clientTok, id).UnderReview {
			t.Fatal("not shown as under review")
		}
		if auditCount(t, "consultation.flagged", id) != 1 {
			t.Fatal("flag not audited")
		}
	}
	if statusOf(t, notOver.ID) != "ACCEPTED" {
		t.Fatalf("a later consultation was touched: %s", statusOf(t, notOver.ID))
	}
	// Repeating changes nothing.
	if res, err := c.mod.Sweep(ctx); err != nil || res.Completed != 0 || res.Flagged != 0 {
		t.Fatalf("second sweep: %+v %v", res, err)
	}
}

// ---------------------------------------------------------------------------
// Chat and in person
// ---------------------------------------------------------------------------

func TestChatAndInPersonConsultations(t *testing.T) {
	c := newConsultEnv(t)
	db := requireDB(t)
	l := makeLawyer(t, db, lawyerSpec{Name: "Modes Advocate", City: uniqueCity(), Services: []serviceSpec{
		{Template: "family-law-consultation", Mode: "CHAT", Duration: 30, Price: 100000},
		{Template: "family-law-consultation", Mode: "IN_PERSON", Duration: 30, Price: 100000}}})
	lawyerTok := c.tokenFor(l.UserID, "LAWYER")
	p := c.p

	// Chat: no room and no token; attendance comes from the app.
	chatB := c.accepted(p.clientTok, l.Services[0], 11)
	expectStatus(t, c.action(lawyerTok, chatB.ID, "accept", nil), http.StatusOK, "")
	c.at(chatB.StartAt)
	j := c.join(p.clientTok, chatB.ID)
	if j.Kind != "CHAT" || j.LiveKit != nil || !j.Consultation.of("CLIENT").InRoom || j.Consultation.Status != "SCHEDULED" {
		t.Fatalf("chat join: %+v", j)
	}
	if len(c.rooms.deleted) != 0 {
		t.Fatal("a room was touched")
	}
	// Joining twice is one join; the lawyer joining starts it.
	c.join(p.clientTok, chatB.ID)
	j = c.join(lawyerTok, chatB.ID)
	if j.Consultation.Status != "STARTED" || strings.Count(j.Consultation.types(), "PARTICIPANT_JOINED:CLIENT") != 1 {
		t.Fatalf("chat started: %s %s", j.Consultation.Status, j.Consultation.types())
	}
	c.at(chatB.StartAt.Add(5 * time.Minute))
	r := c.call(http.MethodPost, c.consultPath(chatB.ID, "/leave"), p.clientTok, nil)
	expectStatus(t, r, http.StatusOK, "")
	var v consultView
	r.decode(t, &v)
	if cl := v.of("CLIENT"); cl.InRoom || cl.TotalSeconds != 300 || cl.LeftEarlyBySeconds != 1500 {
		t.Fatalf("chat leave: %+v", cl)
	}
	// Leaving twice is harmless.
	expectStatus(t, c.call(http.MethodPost, c.consultPath(chatB.ID, "/leave"), p.clientTok, nil), http.StatusOK, "")
	expectStatus(t, c.call(http.MethodPost, c.consultPath(chatB.ID, "/end"), lawyerTok, nil), http.StatusOK, "")
	if len(c.rooms.deleted) != 0 {
		t.Fatal("ending a chat consultation touched LiveKit")
	}

	// In person: the office is shared with the parties, and they check in.
	c.at(time.Now())
	office := c.accepted(p.clientTok, l.Services[1], 14)
	expectStatus(t, c.action(lawyerTok, office.ID, "accept", nil), http.StatusOK, "")
	if v := c.view(p.clientTok, office.ID); v.Location == nil || v.Location.Address.Line1 != "1 Private Lane" {
		t.Fatalf("location: %+v", v.Location)
	}
	if v := c.view(p.clientTok, chatB.ID); v.Location != nil {
		t.Fatal("a chat consultation has a location")
	}
	expectStatus(t, c.call(http.MethodGet, c.consultPath(office.ID, ""), p.otherTok, nil), http.StatusNotFound, "NOT_FOUND")
	c.at(office.StartAt.Add(3 * time.Minute))
	if j := c.join(p.clientTok, office.ID); j.Kind != "IN_PERSON" || j.LiveKit != nil || !j.Consultation.of("CLIENT").InRoom {
		t.Fatalf("check-in: %+v", j)
	}
	c.at(office.StartAt.Add(10 * time.Minute))
	if j := c.join(lawyerTok, office.ID); j.Consultation.Status != "STARTED" || j.Consultation.of("LAWYER").LateBySeconds != 600 {
		t.Fatalf("lawyer check-in: %+v", j.Consultation.of("LAWYER"))
	}
}
