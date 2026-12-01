//go:build integration

package tests

import (
	"context"
	"encoding/json"
	"io"
	"net"
	"net/http"
	"os"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/coder/websocket"
	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/pkg/livekit"
)

// TestLiveKitLive checks the LiveKit client against a real server:
//
//	docker compose --profile consultation up -d livekit
//	TEST_LIVEKIT_URL=ws://localhost:57880 TEST_LIVEKIT_KEY=localdev \
//	TEST_LIVEKIT_SECRET=localdev-change-me-localdev-change-me go test -tags integration -run TestLiveKitLive ./tests/
//
// The server's webhooks are received on TEST_LIVEKIT_WEBHOOK_PORT (default
// 8080), which must match LIVEKIT_WEBHOOK_URL in docker compose.
func TestLiveKitLive(t *testing.T) {
	url, key, secret := os.Getenv("TEST_LIVEKIT_URL"), os.Getenv("TEST_LIVEKIT_KEY"), os.Getenv("TEST_LIVEKIT_SECRET")
	if url == "" {
		t.Skip("TEST_LIVEKIT_URL not set (LiveKit from docker compose)")
	}
	c := livekit.New(url, key, secret)
	httpURL := strings.Replace(url, "ws://", "http://", 1)
	ctx, cancel := context.WithTimeout(context.Background(), time.Minute)
	defer cancel()

	// Receive webhooks, verified with the real signature check.
	var mu sync.Mutex
	var seen []livekit.Event
	var rejected int
	port := os.Getenv("TEST_LIVEKIT_WEBHOOK_PORT")
	if port == "" {
		port = "8080"
	}
	ln, err := (&net.ListenConfig{}).Listen(ctx, "tcp", "0.0.0.0:"+port)
	if err != nil {
		t.Skipf("webhook port is busy: %v", err)
	}
	srv := &http.Server{ReadHeaderTimeout: 5 * time.Second, Handler: http.HandlerFunc(func(_ http.ResponseWriter, r *http.Request) {
		body, _ := io.ReadAll(r.Body)
		mu.Lock()
		defer mu.Unlock()
		if err := c.VerifyWebhook(body, r.Header.Get("Authorization")); err != nil {
			rejected++
			return
		}
		var ev livekit.Event
		if err := json.Unmarshal(body, &ev); err != nil {
			t.Errorf("real webhook did not parse: %v", err)
			return
		}
		seen = append(seen, ev)
	})}
	go func() { _ = srv.Serve(ln) }()
	defer func() { _ = srv.Close() }()

	room := "bk_" + uuid.NewString()
	identity := uuid.NewString()
	token, _, err := c.JoinToken(livekit.Grant{Room: room, Identity: identity, Name: "Live Test",
		Sources: []string{livekit.SourceMicrophone}, TTL: 2 * time.Minute})
	if err != nil {
		t.Fatal(err)
	}

	validate := func(tok string) int {
		req, _ := http.NewRequestWithContext(ctx, http.MethodGet, httpURL+"/rtc/validate?access_token="+tok, nil)
		resp, err := http.DefaultClient.Do(req)
		if err != nil {
			t.Fatal(err)
		}
		defer func() { _ = resp.Body.Close() }()
		return resp.StatusCode
	}
	if got := validate(token); got != http.StatusOK {
		t.Fatalf("the server refused our token: %d", got)
	}
	forged, _, _ := livekit.New(url, key, "another-secret-of-a-similar-length-000000").JoinToken(
		livekit.Grant{Room: room, Identity: identity, TTL: time.Minute})
	if got := validate(forged); got != http.StatusUnauthorized {
		t.Fatalf("the server accepted a token signed with another secret: %d", got)
	}

	// Connecting creates the room (no media needed for the signal connection).
	conn, resp, err := websocket.Dial(ctx, url+"/rtc?access_token="+token+"&protocol=15&auto_subscribe=1", nil)
	if resp != nil && resp.Body != nil {
		_ = resp.Body.Close()
	}
	if err != nil {
		t.Fatalf("signal connection refused: %v", err)
	}
	defer func() { _ = conn.CloseNow() }()
	go func() {
		for {
			if _, _, err := conn.Read(ctx); err != nil {
				return
			}
		}
	}()

	waitFor := func(event string) {
		t.Helper()
		deadline := time.Now().Add(20 * time.Second)
		for time.Now().Before(deadline) {
			mu.Lock()
			for _, ev := range seen {
				if ev.Event == event && ev.Room != nil && ev.Room.Name == room {
					if ev.ID == "" || ev.At().IsZero() {
						t.Errorf("%s has no id or time: %+v", event, ev)
					}
					mu.Unlock()
					return
				}
			}
			mu.Unlock()
			time.Sleep(200 * time.Millisecond)
		}
		mu.Lock()
		defer mu.Unlock()
		t.Fatalf("no %s webhook (rejected %d, seen %d)", event, rejected, len(seen))
	}
	waitFor("room_started")

	// Closing the room disconnects everyone and is reported.
	if err := c.DeleteRoom(ctx, room); err != nil {
		t.Fatalf("delete room: %v", err)
	}
	waitFor(livekit.EventRoomFinished)
	if err := c.DeleteRoom(ctx, room); err != nil {
		t.Fatalf("closing a closed room: %v", err)
	}
	mu.Lock()
	defer mu.Unlock()
	if rejected != 0 {
		t.Fatalf("%d real webhooks failed verification", rejected)
	}
	for _, ev := range seen {
		t.Logf("verified webhook: %s (%s)", ev.Event, ev.ID)
	}
}
