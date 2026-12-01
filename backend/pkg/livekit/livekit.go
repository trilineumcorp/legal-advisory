// Package livekit is the small part of LiveKit the backend needs: access
// tokens, webhook verification and closing rooms (docs/CONSULTATIONS.md).
//
// The API secret stays on the server. Apps only ever receive short-lived
// tokens limited to one room.
package livekit

import (
	"bytes"
	"context"
	"crypto/sha256"
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"strings"
	"time"

	"github.com/golang-jwt/jwt/v5"
)

// Client issues tokens and talks to the LiveKit server.
type Client struct {
	url       string // what apps connect to (ws:// or wss://)
	apiURL    string // the same server over http(s)
	apiKey    string
	apiSecret []byte
	http      *http.Client
	now       func() time.Time
}

// New returns a client. url is the LiveKit server as apps reach it.
func New(url, apiKey, apiSecret string) *Client {
	api := strings.Replace(strings.Replace(url, "wss://", "https://", 1), "ws://", "http://", 1)
	return &Client{url: url, apiURL: strings.TrimRight(api, "/"), apiKey: apiKey, apiSecret: []byte(apiSecret),
		http: &http.Client{Timeout: 10 * time.Second}, now: time.Now}
}

// URL is the address apps connect to.
func (c *Client) URL() string { return c.url }

// Publish sources a participant may send.
const (
	SourceCamera     = "camera"
	SourceMicrophone = "microphone"
)

// videoGrant is LiveKit's "video" claim.
type videoGrant struct {
	Room              string   `json:"room,omitempty"`
	RoomJoin          bool     `json:"roomJoin,omitempty"`
	RoomCreate        bool     `json:"roomCreate,omitempty"`
	CanPublish        *bool    `json:"canPublish,omitempty"`
	CanSubscribe      *bool    `json:"canSubscribe,omitempty"`
	CanPublishData    *bool    `json:"canPublishData,omitempty"`
	CanPublishSources []string `json:"canPublishSources,omitempty"`
}

type tokenClaims struct {
	jwt.RegisteredClaims
	Video    videoGrant `json:"video"`
	Name     string     `json:"name,omitempty"`
	Metadata string     `json:"metadata,omitempty"`
}

// Grant describes one participant's access to one room.
type Grant struct {
	Room     string
	Identity string
	Name     string
	// Sources limits what may be published ([SourceMicrophone] for audio-only).
	Sources []string
	TTL     time.Duration
}

// JoinToken returns a token for one room and when it expires. It can join
// that room only, publish only the given sources, and cannot record, create
// or administer anything.
func (c *Client) JoinToken(g Grant) (string, time.Time, error) {
	if g.Room == "" || g.Identity == "" || g.TTL <= 0 {
		return "", time.Time{}, errors.New("livekit: room, identity and a positive TTL are required")
	}
	yes, no := true, false
	now := c.now()
	exp := now.Add(g.TTL)
	claims := tokenClaims{
		RegisteredClaims: jwt.RegisteredClaims{
			Issuer: c.apiKey, Subject: g.Identity,
			NotBefore: jwt.NewNumericDate(now.Add(-5 * time.Second)), ExpiresAt: jwt.NewNumericDate(exp),
		},
		Name: g.Name,
		Video: videoGrant{Room: g.Room, RoomJoin: true, CanPublish: &yes, CanSubscribe: &yes, CanPublishData: &no,
			CanPublishSources: g.Sources},
	}
	s, err := jwt.NewWithClaims(jwt.SigningMethodHS256, claims).SignedString(c.apiSecret)
	return s, exp, err
}

// ErrInvalidWebhook is returned for webhooks that fail verification.
var ErrInvalidWebhook = errors.New("livekit: invalid webhook signature")

type webhookClaims struct {
	jwt.RegisteredClaims
	SHA256 string `json:"sha256"`
}

// VerifyWebhook checks a webhook's Authorization header: a JWT signed with
// the API secret, issued by this API key, carrying the body's SHA-256.
func (c *Client) VerifyWebhook(body []byte, authorization string) error {
	token := strings.TrimSpace(strings.TrimPrefix(strings.TrimPrefix(authorization, "Bearer "), "bearer "))
	if token == "" {
		return ErrInvalidWebhook
	}
	var claims webhookClaims
	_, err := jwt.ParseWithClaims(token, &claims, func(*jwt.Token) (any, error) { return c.apiSecret, nil },
		jwt.WithValidMethods([]string{jwt.SigningMethodHS256.Alg()}), jwt.WithIssuer(c.apiKey), jwt.WithTimeFunc(c.now))
	if err != nil {
		return ErrInvalidWebhook
	}
	sum := sha256.Sum256(body)
	// LiveKit sends standard base64; accept the unpadded form too.
	got := strings.TrimRight(claims.SHA256, "=")
	if got == "" || got != strings.TrimRight(base64.StdEncoding.EncodeToString(sum[:]), "=") {
		return ErrInvalidWebhook
	}
	return nil
}

// Event is the part of a LiveKit webhook this backend uses.
type Event struct {
	ID          string       `json:"id"`
	Event       string       `json:"event"`
	Room        *Room        `json:"room"`
	Participant *Participant `json:"participant"`
	CreatedAt   flexInt      `json:"createdAt"`
}

// Room identifies a room in an event.
type Room struct {
	Name string `json:"name"`
	SID  string `json:"sid"`
}

// Participant identifies a participant in an event.
type Participant struct {
	SID      string `json:"sid"`
	Identity string `json:"identity"`
}

// flexInt reads an int64 that protobuf JSON may send as a string.
type flexInt int64

// UnmarshalJSON implements json.Unmarshaler.
func (f *flexInt) UnmarshalJSON(b []byte) error {
	var n int64
	if err := json.Unmarshal(bytes.Trim(b, `"`), &n); err != nil {
		return err
	}
	*f = flexInt(n)
	return nil
}

// At is when the event happened (zero when the event has no time).
func (e Event) At() time.Time {
	if e.CreatedAt == 0 {
		return time.Time{}
	}
	return time.Unix(int64(e.CreatedAt), 0)
}

// Webhook event names.
const (
	EventParticipantJoined = "participant_joined"
	EventParticipantLeft   = "participant_left"
	EventConnectionAborted = "participant_connection_aborted"
	EventRoomFinished      = "room_finished"
)

// DeleteRoom disconnects everyone and closes a room. Closing a room that
// does not exist is not an error.
func (c *Client) DeleteRoom(ctx context.Context, room string) error {
	now := c.now()
	claims := tokenClaims{
		RegisteredClaims: jwt.RegisteredClaims{Issuer: c.apiKey, Subject: "legaladvisory-api",
			NotBefore: jwt.NewNumericDate(now.Add(-5 * time.Second)), ExpiresAt: jwt.NewNumericDate(now.Add(time.Minute))},
		Video: videoGrant{RoomCreate: true},
	}
	token, err := jwt.NewWithClaims(jwt.SigningMethodHS256, claims).SignedString(c.apiSecret)
	if err != nil {
		return err
	}
	body, err := json.Marshal(map[string]string{"room": room})
	if err != nil {
		return err
	}
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, c.apiURL+"/twirp/livekit.RoomService/DeleteRoom", bytes.NewReader(body))
	if err != nil {
		return err
	}
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("Authorization", "Bearer "+token)
	resp, err := c.http.Do(req)
	if err != nil {
		return fmt.Errorf("livekit: delete room: %w", err)
	}
	defer func() { _ = resp.Body.Close() }()
	if resp.StatusCode == http.StatusOK || resp.StatusCode == http.StatusNotFound {
		return nil
	}
	_, _ = io.Copy(io.Discard, io.LimitReader(resp.Body, 4<<10))
	return fmt.Errorf("livekit: delete room: status %d", resp.StatusCode)
}

// SetNow replaces the clock (tests only).
func (c *Client) SetNow(now func() time.Time) { c.now = now }
