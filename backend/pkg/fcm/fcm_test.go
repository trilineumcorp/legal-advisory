package fcm

import (
	"context"
	"crypto/rand"
	"crypto/rsa"
	"crypto/x509"
	"encoding/json"
	"encoding/pem"
	"errors"
	"io"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync/atomic"
	"testing"
	"time"
)

func serviceAccount(t *testing.T, tokenURI string) string {
	t.Helper()
	key, err := rsa.GenerateKey(rand.Reader, 2048)
	if err != nil {
		t.Fatal(err)
	}
	block := pem.EncodeToMemory(&pem.Block{Type: "RSA PRIVATE KEY", Bytes: x509.MarshalPKCS1PrivateKey(key)})
	raw, _ := json.Marshal(map[string]string{"project_id": "test-project", "client_email": "svc@test-project.example",
		"private_key": string(block), "token_uri": tokenURI})
	return string(raw)
}

func TestParseServiceAccountRefusesBadKeysWithoutQuotingThem(t *testing.T) {
	for _, raw := range []string{"not json secret-value", `{"project_id":"p"}`,
		`{"project_id":"p","client_email":"e","private_key":"secret-value"}`} {
		_, err := ParseServiceAccount(raw)
		if err == nil {
			t.Fatalf("accepted %q", raw)
		}
		if strings.Contains(err.Error(), "secret-value") {
			t.Fatalf("error quotes the key: %v", err)
		}
	}
}

func TestSend(t *testing.T) {
	var tokens, sends atomic.Int32
	var status atomic.Int32
	var body atomic.Value
	status.Store(http.StatusOK)
	reply := `{"name":"projects/test-project/messages/1"}`
	mux := http.NewServeMux()
	mux.HandleFunc("/token", func(w http.ResponseWriter, r *http.Request) {
		tokens.Add(1)
		_ = r.ParseForm()
		if r.Form.Get("grant_type") != "urn:ietf:params:oauth:grant-type:jwt-bearer" || r.Form.Get("assertion") == "" {
			w.WriteHeader(http.StatusBadRequest)
			return
		}
		_ = json.NewEncoder(w).Encode(map[string]any{"access_token": "oauth-token", "expires_in": 3600})
	})
	mux.HandleFunc("/v1/projects/test-project/messages:send", func(w http.ResponseWriter, r *http.Request) {
		sends.Add(1)
		if r.Header.Get("Authorization") != "Bearer oauth-token" {
			w.WriteHeader(http.StatusForbidden)
			return
		}
		raw, _ := io.ReadAll(r.Body)
		body.Store(string(raw))
		w.WriteHeader(int(status.Load()))
		_, _ = io.WriteString(w, reply)
	})
	srv := httptest.NewServer(mux)
	defer srv.Close()
	c, err := New(serviceAccount(t, srv.URL+"/token"), srv.URL)
	if err != nil {
		t.Fatal(err)
	}
	ctx := context.Background()
	msg := Message{Token: "device-token-value", Title: "T", Body: "B", Data: map[string]string{"type": "X"}, TTL: time.Hour}

	id, err := c.Send(ctx, msg)
	if err != nil || id != "projects/test-project/messages/1" {
		t.Fatalf("send = %q %v", id, err)
	}
	var sent struct {
		Message struct {
			Token        string            `json:"token"`
			Notification map[string]string `json:"notification"`
			Data         map[string]string `json:"data"`
			Android      struct {
				TTL string `json:"ttl"`
			} `json:"android"`
		} `json:"message"`
	}
	if err := json.Unmarshal([]byte(body.Load().(string)), &sent); err != nil {
		t.Fatal(err)
	}
	if sent.Message.Token != msg.Token || sent.Message.Notification["title"] != "T" || sent.Message.Data["type"] != "X" || sent.Message.Android.TTL != "3600s" {
		t.Fatalf("sent %+v", sent)
	}

	// The OAuth token is reused.
	if _, err := c.Send(ctx, msg); err != nil {
		t.Fatal(err)
	}
	if tokens.Load() != 1 {
		t.Fatalf("fetched %d tokens", tokens.Load())
	}

	cases := []struct {
		status    int
		reply     string
		gone      bool
		code      string
		retryable bool
	}{
		{404, `{"error":{"status":"NOT_FOUND","details":[{"errorCode":"UNREGISTERED"}]}}`, true, "", false},
		{403, `{"error":{"status":"PERMISSION_DENIED","details":[{"errorCode":"SENDER_ID_MISMATCH"}]}}`, true, "", false},
		{400, `{"error":{"status":"INVALID_ARGUMENT","message":"bad device-token-value"}}`, false, "INVALID_ARGUMENT", false},
		{429, `{"error":{"status":"RESOURCE_EXHAUSTED"}}`, false, "RESOURCE_EXHAUSTED", true},
		{503, `not json`, false, "HTTP_503", true},
	}
	for _, tc := range cases {
		status.Store(int32(tc.status))
		reply = tc.reply
		_, err := c.Send(ctx, msg)
		if tc.gone {
			if !errors.Is(err, ErrUnregistered) {
				t.Fatalf("%d: %v", tc.status, err)
			}
			continue
		}
		var se *SendError
		if !errors.As(err, &se) || se.Code != tc.code || se.Retryable != tc.retryable {
			t.Fatalf("%d: %#v", tc.status, err)
		}
		if strings.Contains(err.Error(), msg.Token) {
			t.Fatalf("error holds the token: %v", err)
		}
	}

	// A rejected OAuth token is replaced next time.
	status.Store(http.StatusUnauthorized)
	reply = `{"error":{"status":"UNAUTHENTICATED"}}`
	if _, err := c.Send(ctx, msg); err == nil {
		t.Fatal("401 accepted")
	}
	status.Store(http.StatusOK)
	reply = `{"name":"n"}`
	if _, err := c.Send(ctx, msg); err != nil {
		t.Fatal(err)
	}
	if tokens.Load() != 2 {
		t.Fatalf("token not refreshed: %d", tokens.Load())
	}

	// A sign-in failure is retryable and sends nothing.
	before := sends.Load()
	broken, err := New(serviceAccount(t, srv.URL+"/missing"), srv.URL)
	if err != nil {
		t.Fatal(err)
	}
	_, err = broken.Send(ctx, msg)
	var se *SendError
	if !errors.As(err, &se) || se.Code != "AUTH_FAILED" || !se.Retryable || sends.Load() != before {
		t.Fatalf("auth failure: %v", err)
	}
}
