package livekit

import (
	"context"
	"crypto/sha256"
	"encoding/base64"
	"encoding/json"
	"errors"
	"io"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"

	"github.com/golang-jwt/jwt/v5"
)

const (
	testKey    = "test-key"
	testSecret = "test-secret-that-is-long-enough-for-hs256" // gitleaks:allow (test-only value)
)

// SignWebhook builds what LiveKit sends for a body.
func signWebhook(t *testing.T, secret, issuer string, body []byte, exp time.Time) string {
	t.Helper()
	sum := sha256.Sum256(body)
	s, err := jwt.NewWithClaims(jwt.SigningMethodHS256, webhookClaims{
		RegisteredClaims: jwt.RegisteredClaims{Issuer: issuer, ExpiresAt: jwt.NewNumericDate(exp)},
		SHA256:           base64.StdEncoding.EncodeToString(sum[:]),
	}).SignedString([]byte(secret))
	if err != nil {
		t.Fatal(err)
	}
	return s
}

func TestJoinTokenIsLimitedToOneRoom(t *testing.T) {
	c := New("wss://lk.example.test", testKey, testSecret)
	tok, exp, err := c.JoinToken(Grant{Room: "bk_1", Identity: "user-1", Name: "Asha", Sources: []string{SourceMicrophone}, TTL: 10 * time.Minute})
	if err != nil {
		t.Fatal(err)
	}
	if until := time.Until(exp); until <= 9*time.Minute || until > 10*time.Minute {
		t.Fatalf("expiry in %v", until)
	}
	var claims tokenClaims
	if _, err := jwt.ParseWithClaims(tok, &claims, func(*jwt.Token) (any, error) { return []byte(testSecret), nil }); err != nil {
		t.Fatal(err)
	}
	if claims.Issuer != testKey || claims.Subject != "user-1" || claims.Name != "Asha" {
		t.Fatalf("claims = %+v", claims)
	}
	g := claims.Video
	if g.Room != "bk_1" || !g.RoomJoin || g.RoomCreate || *g.CanPublishData || !*g.CanSubscribe {
		t.Fatalf("grant = %+v", g)
	}
	if len(g.CanPublishSources) != 1 || g.CanPublishSources[0] != SourceMicrophone {
		t.Fatalf("sources = %v", g.CanPublishSources)
	}
	// The token carries no secret and no admin or recording grant.
	payload, _ := base64.RawURLEncoding.DecodeString(strings.Split(tok, ".")[1])
	for _, banned := range []string{testSecret, "roomAdmin", "roomRecord", "roomList", "ingressAdmin"} {
		if strings.Contains(string(payload), banned) {
			t.Fatalf("token contains %q: %s", banned, payload)
		}
	}
	for _, g := range []Grant{{Identity: "u", TTL: time.Minute}, {Room: "r", TTL: time.Minute}, {Room: "r", Identity: "u"}} {
		if _, _, err := c.JoinToken(g); err == nil {
			t.Errorf("accepted %+v", g)
		}
	}
}

func TestVerifyWebhook(t *testing.T) {
	c := New("wss://lk.example.test", testKey, testSecret)
	body := []byte(`{"event":"participant_joined","id":"EV_1"}`)
	future := time.Now().Add(time.Minute)

	if err := c.VerifyWebhook(body, signWebhook(t, testSecret, testKey, body, future)); err != nil {
		t.Fatalf("valid webhook: %v", err)
	}
	if err := c.VerifyWebhook(body, "Bearer "+signWebhook(t, testSecret, testKey, body, future)); err != nil {
		t.Fatalf("valid webhook with a Bearer prefix: %v", err)
	}
	none, _ := jwt.NewWithClaims(jwt.SigningMethodNone, webhookClaims{SHA256: "x"}).SignedString(jwt.UnsafeAllowNoneSignatureType)
	cases := map[string]string{
		"empty":        "",
		"garbage":      "not-a-jwt",
		"wrong secret": signWebhook(t, "another-secret-of-a-decent-length-000", testKey, body, future),
		"wrong issuer": signWebhook(t, testSecret, "another-key", body, future),
		"other body":   signWebhook(t, testSecret, testKey, []byte(`{"event":"room_finished"}`), future),
		"expired":      signWebhook(t, testSecret, testKey, body, time.Now().Add(-time.Minute)),
		"alg none":     none,
	}
	for name, header := range cases {
		if err := c.VerifyWebhook(body, header); !errors.Is(err, ErrInvalidWebhook) {
			t.Errorf("%s: %v", name, err)
		}
	}
}

func TestEventParsing(t *testing.T) {
	for _, raw := range []string{`{"createdAt":"1700000000"}`, `{"createdAt":1700000000}`} {
		var e Event
		if err := json.Unmarshal([]byte(raw), &e); err != nil || e.At().Unix() != 1700000000 {
			t.Errorf("%s: %v %v", raw, e.At(), err)
		}
	}
	var e Event
	if err := json.Unmarshal([]byte(`{"event":"room_finished"}`), &e); err != nil || !e.At().IsZero() {
		t.Errorf("no time: %v %v", e.At(), err)
	}
}

func TestDeleteRoom(t *testing.T) {
	var gotPath, gotRoom, gotAuth string
	status := http.StatusOK
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		gotPath, gotAuth = r.URL.Path, r.Header.Get("Authorization")
		b, _ := io.ReadAll(r.Body)
		var in map[string]string
		_ = json.Unmarshal(b, &in)
		gotRoom = in["room"]
		w.WriteHeader(status)
	}))
	defer srv.Close()
	c := New(strings.Replace(srv.URL, "http://", "ws://", 1), testKey, testSecret)
	if err := c.DeleteRoom(context.Background(), "bk_1"); err != nil {
		t.Fatal(err)
	}
	if gotPath != "/twirp/livekit.RoomService/DeleteRoom" || gotRoom != "bk_1" || !strings.HasPrefix(gotAuth, "Bearer ") {
		t.Fatalf("request: %s %s %s", gotPath, gotRoom, gotAuth)
	}
	status = http.StatusNotFound
	if err := c.DeleteRoom(context.Background(), "gone"); err != nil {
		t.Fatalf("missing room: %v", err)
	}
	status = http.StatusInternalServerError
	if err := c.DeleteRoom(context.Background(), "bk_1"); err == nil {
		t.Fatal("a server error was ignored")
	}
}
