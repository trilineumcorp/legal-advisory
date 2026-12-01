//go:build integration

package tests

import (
	"context"
	"crypto/rand"
	"crypto/rsa"
	"crypto/x509"
	"encoding/json"
	"encoding/pem"
	"io"
	"log/slog"
	"net/http"
	"net/http/httptest"
	"slices"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/internal/config"
	"github.com/trilineum/legaladvisory/backend/internal/module"
	"github.com/trilineum/legaladvisory/backend/internal/notifications"
	"github.com/trilineum/legaladvisory/backend/pkg/cashfree"
)

// fakeFCM stands in for Google's token and messaging endpoints.
type fakeFCM struct {
	mu     sync.Mutex
	sent   []string // raw request bodies
	tokens []string // device tokens, in order
	fail   map[string]func(w http.ResponseWriter)
}

func (f *fakeFCM) ServeHTTP(w http.ResponseWriter, r *http.Request) {
	if r.URL.Path == "/token" {
		_ = json.NewEncoder(w).Encode(map[string]any{"access_token": "oauth", "expires_in": 3600})
		return
	}
	raw, _ := io.ReadAll(r.Body)
	var in struct {
		Message struct {
			Token string `json:"token"`
		} `json:"message"`
	}
	_ = json.Unmarshal(raw, &in)
	f.mu.Lock()
	defer f.mu.Unlock()
	f.tokens = append(f.tokens, in.Message.Token)
	if fail := f.fail[in.Message.Token]; fail != nil {
		fail(w)
		return
	}
	f.sent = append(f.sent, string(raw))
	_, _ = io.WriteString(w, `{"name":"projects/p/messages/`+uuid.NewString()+`"}`)
}

func (f *fakeFCM) calls(token string) int {
	f.mu.Lock()
	defer f.mu.Unlock()
	n := 0
	for _, t := range f.tokens {
		if t == token {
			n++
		}
	}
	return n
}

func (f *fakeFCM) failWith(token string, status int, body string) {
	f.mu.Lock()
	defer f.mu.Unlock()
	if f.fail == nil {
		f.fail = map[string]func(http.ResponseWriter){}
	}
	f.fail[token] = func(w http.ResponseWriter) {
		w.WriteHeader(status)
		_, _ = io.WriteString(w, body)
	}
}

func (f *fakeFCM) heal(token string) {
	f.mu.Lock()
	defer f.mu.Unlock()
	delete(f.fail, token)
}

var pushKey = sync.OnceValue(func() string {
	key, err := rsa.GenerateKey(rand.Reader, 2048)
	if err != nil {
		panic(err)
	}
	return string(pem.EncodeToMemory(&pem.Block{Type: "RSA PRIVATE KEY", Bytes: x509.MarshalPKCS1PrivateKey(key)}))
})

type pushEnv struct {
	*authEnv
	fcm  *fakeFCM
	logs *syncBuffer
}

func newPushEnv(t *testing.T) *pushEnv {
	t.Helper()
	fake := &fakeFCM{}
	srv := httptest.NewServer(fake)
	t.Cleanup(srv.Close)
	logs := &syncBuffer{}
	sa, _ := json.Marshal(map[string]string{"project_id": "p", "client_email": "svc@p.example", "private_key": pushKey(), "token_uri": srv.URL + "/token"})
	e := buildEnvWith(t, nil, nil, func(c *config.Config, d *module.Deps) {
		c.Push = config.PushConfig{FCMServiceAccountJSON: string(sa), FCMBaseURL: srv.URL}
		d.Logger = slog.New(slog.NewJSONHandler(logs, &slog.HandlerOptions{Level: slog.LevelDebug}))
	})
	return &pushEnv{authEnv: e, fcm: fake, logs: logs}
}

func (e *authEnv) notificationsModule() *notifications.Module {
	e.t.Helper()
	for _, m := range e.modules {
		if n, ok := m.(*notifications.Module); ok {
			return n
		}
	}
	e.t.Fatal("notifications module not found")
	return nil
}

func newPushToken() string { return "fcm-token-" + uuid.NewString() }

func (e *authEnv) registerDevice(tok, fcmToken, deviceID string) uuid.UUID {
	e.t.Helper()
	body := map[string]any{"platform": "ANDROID", "fcm_token": fcmToken, "app_version": "1.0.0"}
	if deviceID != "" {
		body["device_id"] = deviceID
	}
	r := e.call(http.MethodPost, "/api/v1/devices", tok, body)
	expectStatus(e.t, r, http.StatusOK, "")
	if strings.Contains(r.Raw, fcmToken) {
		e.t.Fatalf("token returned: %s", r.Raw)
	}
	var out struct {
		ID uuid.UUID `json:"id"`
	}
	r.decode(e.t, &out)
	return out.ID
}

type inboxItem struct {
	ID     uuid.UUID         `json:"id"`
	Type   string            `json:"type"`
	Data   map[string]string `json:"data"`
	ReadAt *time.Time        `json:"read_at"`
}

func (e *authEnv) inbox(tok string) []inboxItem {
	e.t.Helper()
	r := e.call(http.MethodGet, "/api/v1/notifications?limit=100", tok, nil)
	expectStatus(e.t, r, http.StatusOK, "")
	var out struct {
		Items []inboxItem `json:"items"`
	}
	r.decode(e.t, &out)
	return out.Items
}

func (e *authEnv) inboxTypes(tok string) []string {
	e.t.Helper()
	out := []string{}
	for _, i := range e.inbox(tok) {
		out = append(out, i.Type)
	}
	slices.Sort(out)
	return out
}

func expectTypes(t *testing.T, who string, got []string, want ...string) {
	t.Helper()
	slices.Sort(want)
	if !slices.Equal(got, want) {
		t.Fatalf("%s got %v, want %v", who, got, want)
	}
}

func TestBookingEventsNotifyTheRightPeople(t *testing.T) {
	e := newAuthEnv(t, nil)
	p := e.parties()

	b := e.book(p.clientTok, p.lawyer.Services[0], at10(p.slotDay, 9, 0))
	expectTypes(t, "client after booking", e.inboxTypes(p.clientTok), "BOOKING_CREATED")
	expectTypes(t, "lawyer before payment", e.inboxTypes(p.lawyerTok))

	e.pay(b.ID, b.Price.Total)
	expectTypes(t, "lawyer after payment", e.inboxTypes(p.lawyerTok), "NEW_BOOKING")

	expectStatus(t, e.action(p.lawyerTok, b.ID, "accept", nil), http.StatusOK, "")
	expectTypes(t, "client after accept", e.inboxTypes(p.clientTok), "BOOKING_CREATED", "BOOKING_CONFIRMED")

	// A reschedule tells the other party only, each way, and does not repeat
	// "confirmed" or "new booking".
	expectStatus(t, e.action(p.clientTok, b.ID, "reschedule", map[string]any{"start_at": at10(p.slotDay, 15, 0)}), http.StatusOK, "")
	expectTypes(t, "lawyer after proposal", e.inboxTypes(p.lawyerTok), "NEW_BOOKING", "BOOKING_RESCHEDULED")
	expectStatus(t, e.action(p.lawyerTok, b.ID, "reschedule", map[string]any{"response": "accept"}), http.StatusOK, "")
	expectTypes(t, "client after acceptance", e.inboxTypes(p.clientTok), "BOOKING_CREATED", "BOOKING_CONFIRMED", "BOOKING_RESCHEDULED")
	expectTypes(t, "lawyer after acceptance", e.inboxTypes(p.lawyerTok), "NEW_BOOKING", "BOOKING_RESCHEDULED")

	b = e.booking(p.clientTok, b.ID)
	p.bookingClock.Set(b.StartAt)
	expectStatus(t, e.action(p.lawyerTok, b.ID, "start", nil), http.StatusOK, "")
	expectStatus(t, e.action(p.lawyerTok, b.ID, "complete", nil), http.StatusOK, "")
	expectTypes(t, "client at the end", e.inboxTypes(p.clientTok), "BOOKING_CREATED", "BOOKING_CONFIRMED", "BOOKING_RESCHEDULED",
		"CONSULTATION_STARTED", "CONSULTATION_COMPLETED")
	expectTypes(t, "lawyer at the end", e.inboxTypes(p.lawyerTok), "NEW_BOOKING", "BOOKING_RESCHEDULED", "CONSULTATION_COMPLETED")

	// The review reaches the lawyer, and the client has nothing new.
	expectStatus(t, e.postReview(p.clientTok, b.ID, stars(1)), http.StatusCreated, "")
	if got := e.inboxTypes(p.lawyerTok); !slices.Contains(got, "NEW_REVIEW") {
		t.Fatalf("lawyer: %v", got)
	}

	// Deep links carry the booking, and nothing else.
	for _, n := range e.inbox(p.clientTok) {
		if n.Data["booking_id"] != b.ID.String() || len(n.Data) != 1 {
			t.Fatalf("%s data: %v", n.Type, n.Data)
		}
	}

	// Rejection.
	p.bookingClock.Set(time.Now())
	r := e.book(p.otherTok, p.lawyer.Services[0], at10(p.slotDay, 11, 0))
	e.pay(r.ID, r.Price.Total)
	expectStatus(t, e.action(p.lawyerTok, r.ID, "reject", map[string]any{"reason": "Conflict of interest."}), http.StatusOK, "")
	if got := e.inboxTypes(p.otherTok); !slices.Contains(got, "BOOKING_REJECTED") {
		t.Fatalf("other client: %v", got)
	}
}

func TestPaymentEventsAreSentOnce(t *testing.T) {
	e := newPayEnv(t)
	p, b := e.setup()
	pay := e.order(p.clientTok, b.ID, http.StatusCreated)

	failed := e.cf.Fail(pay.Checkout.OrderID)
	e.webhook(cashfree.EventPaymentFailed, &failed, nil)
	e.webhook(cashfree.EventPaymentFailed, &failed, nil)
	expectTypes(t, "after failure", e.inboxTypes(p.clientTok), "BOOKING_CREATED", "PAYMENT_FAILED")

	e.order(p.clientTok, b.ID, http.StatusOK)
	rp := e.cf.Pay(pay.Checkout.OrderID, "upi")
	e.webhook(cashfree.EventPaymentSuccess, &rp, nil)
	e.webhook(cashfree.EventPaymentSuccess, &rp, nil)
	expectTypes(t, "after capture", e.inboxTypes(p.clientTok), "BOOKING_CREATED", "PAYMENT_FAILED", "PAYMENT_SUCCESS")
	expectTypes(t, "lawyer", e.inboxTypes(p.lawyerTok), "NEW_BOOKING")

	expectStatus(t, e.action(p.lawyerTok, b.ID, "reject", map[string]any{"reason": "Conflict of interest."}), http.StatusOK, "")
	if _, err := e.payments().Reconcile(context.Background()); err != nil {
		t.Fatal(err)
	}
	expectTypes(t, "after refund", e.inboxTypes(p.clientTok), "BOOKING_CREATED", "PAYMENT_FAILED", "PAYMENT_SUCCESS", "BOOKING_REJECTED", "REFUND_PROCESSED")
}

func TestVerificationDecisionNotifiesTheLawyer(t *testing.T) {
	e := buildEnv(t, nil, minioStorage(t))
	l := e.onboardLawyer()
	admin, _ := e.staffToken("ADMIN")
	id := e.submit(l.token)
	e.admin(http.MethodPost, "/verifications/"+id.String()+"/start-review", admin, nil, http.StatusOK)
	const secret = "The enrolment certificate scan is cut off; please upload the full page."
	e.admin(http.MethodPost, "/verifications/"+id.String()+"/request-information", admin, map[string]any{"reason": secret}, http.StatusOK)
	r := e.call(http.MethodGet, "/api/v1/notifications", l.token, nil)
	expectStatus(t, r, http.StatusOK, "")
	if !strings.Contains(r.Raw, "VERIFICATION_UPDATE") || strings.Contains(r.Raw, "enrolment") {
		t.Fatalf("inbox: %s", r.Raw)
	}
}

// Everything an event could leak is planted, then every push is searched.
func TestPushPayloadsHoldNothingSensitive(t *testing.T) {
	e := newPushEnv(t)
	p := e.parties()
	clientToken, lawyerToken := newPushToken(), newPushToken()
	e.registerDevice(p.clientTok, clientToken, "")
	e.registerDevice(p.lawyerTok, lawyerToken, "")

	b := e.book(p.clientTok, p.lawyer.Services[0], at10(p.slotDay, 9, 0))
	e.pay(b.ID, b.Price.Total)
	expectStatus(t, e.action(p.lawyerTok, b.ID, "accept", nil), http.StatusOK, "")
	p.bookingClock.Set(b.StartAt)
	expectStatus(t, e.action(p.lawyerTok, b.ID, "start", nil), http.StatusOK, "")
	expectStatus(t, e.action(p.lawyerTok, b.ID, "complete", nil), http.StatusOK, "")
	const comment = "Advised me on my divorce and custody dispute"
	body := stars(5)
	body["comment"] = comment
	expectStatus(t, e.postReview(p.clientTok, b.ID, body), http.StatusCreated, "")
	p.bookingClock.Set(time.Now())
	r := e.book(p.clientTok, p.lawyer.Services[0], at10(p.slotDay, 11, 0))
	e.pay(r.ID, r.Price.Total)
	const reason = "Conflict with the opposing party in your property case"
	expectStatus(t, e.action(p.lawyerTok, r.ID, "reject", map[string]any{"reason": reason}), http.StatusOK, "")

	res, err := e.notificationsModule().Dispatch(context.Background())
	if err != nil {
		t.Fatal(err)
	}
	if res.Sent < 8 || res.Failed != 0 {
		t.Fatalf("dispatch: %+v", res)
	}

	var title, reference string
	if err := requireDB(t).QueryRow(context.Background(), `SELECT service_snapshot->>'title', reference FROM bookings WHERE id = $1`, b.ID).Scan(&title, &reference); err != nil {
		t.Fatal(err)
	}
	full := e.booking(p.lawyerTok, b.ID)
	forbidden := []string{comment, reason, title, reference, "Engine Advocate", b.LawyerName, "Family", "divorce", "custody", p.clientID.String(),
		"Test User", "1000", "1500", "amount", "lawyer_name", "client"}
	if full.ClientName != nil {
		forbidden = append(forbidden, *full.ClientName)
	}
	allowed := []string{"type", "notification_id", "booking_id"}
	for _, raw := range e.fcm.sent {
		var msg struct {
			Message struct {
				Data         map[string]string `json:"data"`
				Notification map[string]string `json:"notification"`
			} `json:"message"`
		}
		if err := json.Unmarshal([]byte(raw), &msg); err != nil {
			t.Fatal(err)
		}
		for k := range msg.Message.Data {
			if !slices.Contains(allowed, k) {
				t.Fatalf("data key %q: %s", k, raw)
			}
		}
		visible := msg.Message.Notification["title"] + " " + msg.Message.Notification["body"]
		for k, v := range msg.Message.Data {
			if k != "type" {
				if _, err := uuid.Parse(v); err != nil {
					t.Fatalf("%s is not an ID: %q", k, v)
				}
			}
		}
		for _, s := range forbidden {
			if s != "" && strings.Contains(strings.ToLower(visible), strings.ToLower(s)) {
				t.Fatalf("push holds %q: %s", s, visible)
			}
		}
	}
	// Device tokens never reach the logs.
	for _, tok := range []string{clientToken, lawyerToken} {
		if strings.Contains(e.logs.String(), tok) {
			t.Fatal("logs hold a device token")
		}
	}
}

func TestDeviceRegistrationAndRefresh(t *testing.T) {
	e := newPushEnv(t)
	p := e.parties()
	n := e.notificationsModule()
	ctx := context.Background()

	expectStatus(t, e.call(http.MethodPost, "/api/v1/devices", "", map[string]any{"platform": "ANDROID", "fcm_token": newPushToken()}), http.StatusUnauthorized, "")
	for _, bad := range []map[string]any{
		{"platform": "WINDOWS", "fcm_token": newPushToken()},
		{"platform": "ANDROID", "fcm_token": "short"},
		{"platform": "ANDROID"},
	} {
		expectStatus(t, e.call(http.MethodPost, "/api/v1/devices", p.clientTok, bad), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	}

	// Registering again keeps one device.
	token := newPushToken()
	id := e.registerDevice(p.clientTok, token, "install-1")
	if again := e.registerDevice(p.clientTok, token, "install-1"); again != id {
		t.Fatalf("second registration made device %s", again)
	}

	// A refreshed token replaces the old one on the same install.
	refreshed := newPushToken()
	e.registerDevice(p.clientTok, refreshed, "install-1")
	e.book(p.clientTok, p.lawyer.Services[0], at10(p.slotDay, 9, 0))
	if _, err := n.Dispatch(ctx); err != nil {
		t.Fatal(err)
	}
	if e.fcm.calls(token) != 0 || e.fcm.calls(refreshed) != 1 {
		t.Fatalf("old %d new %d", e.fcm.calls(token), e.fcm.calls(refreshed))
	}

	// Someone else's device cannot be removed, or even detected.
	expectStatus(t, e.call(http.MethodDelete, "/api/v1/devices/"+id.String(), p.otherTok, nil), http.StatusNotFound, "NOT_FOUND")
	expectStatus(t, e.call(http.MethodDelete, "/api/v1/devices/"+uuid.NewString(), p.clientTok, nil), http.StatusNotFound, "NOT_FOUND")

	// The owner can remove one; then nothing is sent to it.
	current := e.registerDevice(p.clientTok, refreshed, "install-1")
	expectStatus(t, e.call(http.MethodDelete, "/api/v1/devices/"+current.String(), p.clientTok, nil), http.StatusOK, "")
	e.book(p.clientTok, p.lawyer.Services[0], at10(p.slotDay, 11, 0))
	if _, err := n.Dispatch(ctx); err != nil {
		t.Fatal(err)
	}
	if e.fcm.calls(refreshed) != 1 {
		t.Fatalf("sent to a removed device: %d", e.fcm.calls(refreshed))
	}
}

// One phone, two people: pushes queued for the first must not reach the second.
func TestTokenMovesToTheLastUserAndOldPushesAreDropped(t *testing.T) {
	e := newPushEnv(t)
	p := e.parties()
	token := newPushToken()
	e.registerDevice(p.clientTok, token, "")
	e.book(p.clientTok, p.lawyer.Services[0], at10(p.slotDay, 9, 0)) // queued for the first user
	e.registerDevice(p.otherTok, token, "")                          // the phone changes hands

	res, err := e.notificationsModule().Dispatch(context.Background())
	if err != nil {
		t.Fatal(err)
	}
	if e.fcm.calls(token) != 0 || res.Failed != 1 {
		t.Fatalf("sent %d, result %+v", e.fcm.calls(token), res)
	}

	e.book(p.otherTok, p.lawyer.Services[0], at10(p.slotDay, 11, 0))
	if _, err := e.notificationsModule().Dispatch(context.Background()); err != nil {
		t.Fatal(err)
	}
	if e.fcm.calls(token) != 1 {
		t.Fatalf("new owner got %d", e.fcm.calls(token))
	}
}

func TestSigningOutStopsPushes(t *testing.T) {
	e := newPushEnv(t)
	p := e.parties()
	ctx := context.Background()
	n := e.notificationsModule()

	// The session is the one in the token used to register.
	single := e.register("client", newPhone(), newEmail())
	token := newPushToken()
	e.registerDevice(single.AccessToken, token, "")
	expectStatus(t, e.call(http.MethodPost, "/api/v1/auth/logout", single.AccessToken, map[string]any{}), http.StatusOK, "")
	var revoked bool
	db := requireDB(t)
	if err := db.QueryRow(ctx, `SELECT revoked_at IS NOT NULL FROM notification_devices WHERE fcm_token = $1`, token).Scan(&revoked); err != nil || !revoked {
		t.Fatalf("after logout revoked = %v %v", revoked, err)
	}

	all := e.register("client", newPhone(), newEmail())
	allToken := newPushToken()
	e.registerDevice(all.AccessToken, allToken, "")
	b := e.book(all.AccessToken, p.lawyer.Services[0], at10(p.slotDay, 9, 0))
	expectStatus(t, e.call(http.MethodPost, "/api/v1/auth/logout-all", all.AccessToken, map[string]any{}), http.StatusOK, "")
	if _, err := n.Dispatch(ctx); err != nil {
		t.Fatal(err)
	}
	if e.fcm.calls(allToken) != 0 {
		t.Fatalf("pushed to a signed-out device for booking %s", b.ID)
	}
}

func TestPushRetriesAndGivesUp(t *testing.T) {
	e := newPushEnv(t)
	p := e.parties()
	ctx := context.Background()
	n := e.notificationsModule()
	base := time.Now()
	at := func(d time.Duration) { n.SetNow(func() time.Time { return base.Add(d) }) }
	at(0)
	db := requireDB(t)
	deliveryState := func(token string) (status string, attempts int, errCode *string) {
		t.Helper()
		err := db.QueryRow(ctx, `SELECT dl.status, dl.attempts, dl.error FROM notification_deliveries dl
			JOIN notification_devices d ON d.id = dl.device_id WHERE d.fcm_token = $1 ORDER BY dl.created_at DESC LIMIT 1`, token).Scan(&status, &attempts, &errCode)
		if err != nil {
			t.Fatal(err)
		}
		return status, attempts, errCode
	}

	// A temporary failure is retried for that device only, after a delay.
	flaky, good := newPushToken(), newPushToken()
	e.fcm.failWith(flaky, 503, `{"error":{"status":"UNAVAILABLE"}}`)
	e.registerDevice(p.clientTok, flaky, "")
	e.registerDevice(p.clientTok, good, "")
	e.book(p.clientTok, p.lawyer.Services[0], at10(p.slotDay, 9, 0))
	if res, err := n.Dispatch(ctx); err != nil || res.Sent != 1 || res.Retried != 1 {
		t.Fatalf("first: %+v %v", res, err)
	}
	if res, err := n.Dispatch(ctx); err != nil || res.Sent+res.Retried != 0 {
		t.Fatalf("too soon: %+v %v", res, err)
	}
	e.fcm.heal(flaky)
	at(time.Minute)
	if res, err := n.Dispatch(ctx); err != nil || res.Sent != 1 {
		t.Fatalf("retry: %+v %v", res, err)
	}
	if e.fcm.calls(good) != 1 || e.fcm.calls(flaky) != 2 {
		t.Fatalf("good %d flaky %d", e.fcm.calls(good), e.fcm.calls(flaky))
	}

	// It gives up after the limit, keeping only a code.
	doomed := newPushToken()
	e.fcm.failWith(doomed, 500, `{"error":{"status":"INTERNAL","message":"`+doomed+`"}}`)
	_, tok := e.newClient()
	e.registerDevice(tok, doomed, "")
	e.book(tok, p.lawyer.Services[0], at10(p.slotDay, 11, 0))
	for i := range 5 {
		at(time.Duration(i+2) * time.Hour / 4)
		if _, err := n.Dispatch(ctx); err != nil {
			t.Fatal(err)
		}
	}
	status, attempts, code := deliveryState(doomed)
	if status != "FAILED" || attempts != 5 || code == nil || *code != "INTERNAL" {
		t.Fatalf("gave up: %s %d %v", status, attempts, code)
	}

	// A dead token removes the device.
	dead := newPushToken()
	e.fcm.failWith(dead, 404, `{"error":{"status":"NOT_FOUND","details":[{"errorCode":"UNREGISTERED"}]}}`)
	_, tok2 := e.newClient()
	e.registerDevice(tok2, dead, "")
	at(3 * time.Hour)
	e.book(tok2, p.lawyer.Services[0], at10(p.slotDay, 13, 0))
	if _, err := n.Dispatch(ctx); err != nil {
		t.Fatal(err)
	}
	var revoked bool
	if err := db.QueryRow(ctx, `SELECT revoked_at IS NOT NULL FROM notification_devices WHERE fcm_token = $1`, dead).Scan(&revoked); err != nil || !revoked {
		t.Fatalf("dead token kept: %v %v", revoked, err)
	}

	// A push too old to be useful is dropped unsent.
	late := newPushToken()
	_, tok3 := e.newClient()
	e.registerDevice(tok3, late, "")
	e.book(tok3, p.lawyer.Services[0], at10(p.slotDay, 15, 0))
	at(3*time.Hour + 25*time.Hour)
	if _, err := n.Dispatch(ctx); err != nil {
		t.Fatal(err)
	}
	if status, _, code := deliveryState(late); status != "FAILED" || *code != "EXPIRED" || e.fcm.calls(late) != 0 {
		t.Fatalf("late: %s %v", status, code)
	}
}

func TestPreferences(t *testing.T) {
	e := newPushEnv(t)
	p := e.parties()
	ctx := context.Background()
	n := e.notificationsModule()
	token := newPushToken()
	e.registerDevice(p.clientTok, token, "")
	path := "/api/v1/notifications/preferences"

	r := e.call(http.MethodGet, path, p.clientTok, nil)
	expectStatus(t, r, http.StatusOK, "")
	var prefs struct {
		Categories []notifications.CategoryPreference `json:"categories"`
	}
	r.decode(t, &prefs)
	if len(prefs.Categories) != len(notifications.Categories) {
		t.Fatalf("categories: %s", r.Raw)
	}
	for _, c := range prefs.Categories {
		if !c.Push {
			t.Fatalf("default off: %+v", c)
		}
	}
	expectStatus(t, e.call(http.MethodPut, path, p.clientTok, map[string]any{"categories": []map[string]any{{"category": "NONSENSE", "push": false}}}),
		http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	expectStatus(t, e.call(http.MethodPut, path, p.clientTok, map[string]any{"categories": []map[string]any{{"category": "BOOKINGS"}}}),
		http.StatusUnprocessableEntity, "VALIDATION_FAILED")

	// Off for bookings: the inbox still has it, and no push.
	expectStatus(t, e.call(http.MethodPut, path, p.clientTok, map[string]any{"categories": []map[string]any{{"category": "BOOKINGS", "push": false}}}), http.StatusOK, "")
	e.book(p.clientTok, p.lawyer.Services[0], at10(p.slotDay, 9, 0))
	if _, err := n.Dispatch(ctx); err != nil {
		t.Fatal(err)
	}
	if e.fcm.calls(token) != 0 || len(e.inbox(p.clientTok)) != 1 {
		t.Fatalf("sent %d inbox %d", e.fcm.calls(token), len(e.inbox(p.clientTok)))
	}

	// Back on, then the master switch in the account settings turns push off.
	expectStatus(t, e.call(http.MethodPut, path, p.clientTok, map[string]any{"categories": []map[string]any{{"category": "BOOKINGS", "push": true}}}), http.StatusOK, "")
	e.book(p.clientTok, p.lawyer.Services[0], at10(p.slotDay, 11, 0))
	if _, err := n.Dispatch(ctx); err != nil {
		t.Fatal(err)
	}
	if e.fcm.calls(token) != 1 {
		t.Fatalf("after turning back on: %d", e.fcm.calls(token))
	}
	expectStatus(t, e.call(http.MethodPut, "/api/v1/me/notification-preferences", p.clientTok,
		map[string]any{"push": false, "email": true, "sms": true, "marketing": false}), http.StatusOK, "")
	e.book(p.clientTok, p.lawyer.Services[0], at10(p.slotDay, 13, 0))
	if _, err := n.Dispatch(ctx); err != nil {
		t.Fatal(err)
	}
	if e.fcm.calls(token) != 1 {
		t.Fatalf("master switch ignored: %d", e.fcm.calls(token))
	}
}

func TestNotificationHistory(t *testing.T) {
	e := newAuthEnv(t, nil)
	p := e.parties()
	for h := 9; h <= 13; h++ {
		e.book(p.clientTok, p.lawyer.Services[0], at10(p.slotDay, h, 0))
	}
	base := "/api/v1/notifications"
	expectStatus(t, e.call(http.MethodGet, base, "", nil), http.StatusUnauthorized, "")
	expectStatus(t, e.call(http.MethodGet, base+"?cursor=garbage", p.clientTok, nil), http.StatusUnprocessableEntity, "VALIDATION_FAILED")

	// Pages cover everything once, newest first.
	var seen []inboxItem
	q := "?limit=2"
	for range 5 {
		r := e.call(http.MethodGet, base+q, p.clientTok, nil)
		expectStatus(t, r, http.StatusOK, "")
		var out struct {
			Items      []inboxItem `json:"items"`
			NextCursor *string     `json:"next_cursor"`
		}
		r.decode(t, &out)
		seen = append(seen, out.Items...)
		if out.NextCursor == nil {
			break
		}
		q = "?limit=2&cursor=" + *out.NextCursor
	}
	if len(seen) != 5 {
		t.Fatalf("paged %d", len(seen))
	}
	for i := 1; i < len(seen); i++ {
		if seen[i-1].ID.String() < seen[i].ID.String() {
			t.Fatalf("order: %v", seen)
		}
	}

	count := func(tok string) int {
		t.Helper()
		r := e.call(http.MethodGet, base+"/unread-count", tok, nil)
		expectStatus(t, r, http.StatusOK, "")
		var c struct {
			Count int `json:"count"`
		}
		r.decode(t, &c)
		return c.Count
	}
	if count(p.clientTok) != 5 {
		t.Fatalf("unread: %d", count(p.clientTok))
	}

	// Someone else's IDs change nothing.
	expectStatus(t, e.call(http.MethodPost, base+"/read", p.otherTok, map[string]any{"ids": []uuid.UUID{seen[0].ID}}), http.StatusOK, "")
	if count(p.clientTok) != 5 {
		t.Fatal("another user marked a notification as read")
	}
	if len(e.inbox(p.otherTok)) != 0 {
		t.Fatal("another user sees the inbox")
	}
	expectStatus(t, e.call(http.MethodPost, base+"/read", p.clientTok, map[string]any{}), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	expectStatus(t, e.call(http.MethodPost, base+"/read", p.clientTok, map[string]any{"ids": []uuid.UUID{seen[0].ID}}), http.StatusOK, "")
	if count(p.clientTok) != 4 {
		t.Fatalf("after one: %d", count(p.clientTok))
	}
	expectStatus(t, e.call(http.MethodPost, base+"/read", p.clientTok, map[string]any{"all": true}), http.StatusOK, "")
	if count(p.clientTok) != 0 {
		t.Fatalf("after all: %d", count(p.clientTok))
	}
}

func TestReminders(t *testing.T) {
	e := newAuthEnv(t, nil)
	p := e.parties()
	ctx := context.Background()
	b := e.paidBooking(p, 9)
	expectStatus(t, e.action(p.lawyerTok, b.ID, "accept", nil), http.StatusOK, "")
	bm := e.bookingsModule()
	reminders := func(tok string) int {
		t.Helper()
		n := 0
		for _, i := range e.inbox(tok) {
			if i.Type == "BOOKING_REMINDER" {
				n++
			}
		}
		return n
	}
	sweepAt := func(tt time.Time) {
		t.Helper()
		p.bookingClock.Set(tt)
		if _, err := bm.Sweep(ctx); err != nil {
			t.Fatal(err)
		}
	}
	// Other tests' bookings share the database; counts here are per user.
	sweepAt(b.StartAt.Add(-26 * time.Hour))
	if reminders(p.clientTok) != 0 {
		t.Fatal("reminded too early")
	}
	sweepAt(b.StartAt.Add(-24*time.Hour + time.Minute))
	sweepAt(b.StartAt.Add(-24*time.Hour + 2*time.Minute)) // overlapping sweep
	if reminders(p.clientTok) != 1 || reminders(p.lawyerTok) != 1 {
		t.Fatalf("24 h: client %d lawyer %d", reminders(p.clientTok), reminders(p.lawyerTok))
	}
	sweepAt(b.StartAt.Add(-time.Hour + time.Minute))
	sweepAt(b.StartAt.Add(-10*time.Minute + time.Minute))
	if reminders(p.clientTok) != 3 || reminders(p.lawyerTok) != 3 {
		t.Fatalf("all: client %d lawyer %d", reminders(p.clientTok), reminders(p.lawyerTok))
	}

	// Only accepted bookings are reminded.
	p.bookingClock.Set(time.Now())
	c := e.book(p.otherTok, p.lawyer.Services[0], at10(p.slotDay, 11, 0))
	sweepAt(c.StartAt.Add(-time.Hour + time.Minute))
	if reminders(p.otherTok) != 0 {
		t.Fatal("reminded of an unpaid booking")
	}

	// Accepted at the last minute: only the reminder still due, not the missed ones.
	p.bookingClock.Set(time.Now())
	late := e.paidBooking(p, 17)
	expectStatus(t, e.action(p.lawyerTok, late.ID, "accept", nil), http.StatusOK, "")
	sweepAt(late.StartAt.Add(-9 * time.Minute))
	if reminders(p.clientTok) != 4 {
		t.Fatalf("late booking: client has %d reminders, want 3 + 1", reminders(p.clientTok))
	}

	// Review reminders: once, a day after completion, and not if reviewed.
	p.bookingClock.Set(time.Now())
	_, tok := e.newClient()
	done := e.completed(p, tok, 13)
	_, tok2 := e.newClient()
	reviewed := e.completed(p, tok2, 15)
	expectStatus(t, e.postReview(tok2, reviewed.ID, stars(5)), http.StatusCreated, "")
	rm := e.reviewsModule()
	count := func(token string) int {
		t.Helper()
		n := 0
		for _, i := range e.inbox(token) {
			if i.Type == "REVIEW_REMINDER" {
				if i.Data["booking_id"] != done.ID.String() {
					t.Fatalf("reminder for %v", i.Data)
				}
				n++
			}
		}
		return n
	}
	rm.SetNow(func() time.Time { return done.StartAt.Add(time.Hour) })
	if err := rm.SendReminders(ctx); err != nil {
		t.Fatal(err)
	}
	if count(tok) != 0 {
		t.Fatal("reminded too soon")
	}
	rm.SetNow(func() time.Time { return done.StartAt.Add(25 * time.Hour) })
	for range 2 {
		if err := rm.SendReminders(ctx); err != nil {
			t.Fatal(err)
		}
	}
	if count(tok) != 1 || count(tok2) != 0 {
		t.Fatalf("reminded client %d, reviewer %d", count(tok), count(tok2))
	}
}
