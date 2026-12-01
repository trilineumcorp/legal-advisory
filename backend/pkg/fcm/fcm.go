// Package fcm sends push notifications through the Firebase Cloud Messaging
// HTTP v1 API, signing in with a service account.
//
// Device tokens and the service account key never appear in errors.
package fcm

import (
	"bytes"
	"context"
	"crypto/rsa"
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"net/url"
	"strconv"
	"strings"
	"sync"
	"time"

	"github.com/golang-jwt/jwt/v5"
)

const (
	defaultBaseURL  = "https://fcm.googleapis.com"
	defaultTokenURI = "https://oauth2.googleapis.com/token" //nolint:gosec // a public endpoint, not a credential
	scope           = "https://www.googleapis.com/auth/firebase.messaging"
	assertionTTL    = time.Hour
)

// ErrUnregistered means the token will never work again: drop the device.
var ErrUnregistered = errors.New("fcm: device token is no longer valid")

// SendError is a failed send. Code is safe to store and log.
type SendError struct {
	Code string
	// Retryable says that trying again later may work.
	Retryable bool
}

func (e *SendError) Error() string { return "fcm: send failed: " + e.Code }

// Message is one push to one device. Everything in it is visible to Google and
// Apple, and the title and body to anyone who can see the phone.
type Message struct {
	Token string
	Title string
	Body  string
	Data  map[string]string
	TTL   time.Duration
}

// Sender sends push messages.
type Sender interface {
	// Send returns the provider's message ID. Failures are ErrUnregistered or
	// *SendError.
	Send(ctx context.Context, m Message) (string, error)
}

// ServiceAccount is the part of a Google service account key that is used.
type ServiceAccount struct {
	ProjectID   string `json:"project_id"`
	ClientEmail string `json:"client_email"`
	PrivateKey  string `json:"private_key"`
	TokenURI    string `json:"token_uri"`
	key         *rsa.PrivateKey
}

// ParseServiceAccount reads a service account key. Errors never quote it.
func ParseServiceAccount(raw string) (*ServiceAccount, error) {
	var sa ServiceAccount
	if err := json.Unmarshal([]byte(raw), &sa); err != nil {
		return nil, errors.New("not valid JSON")
	}
	if sa.ProjectID == "" || sa.ClientEmail == "" || sa.PrivateKey == "" {
		return nil, errors.New("project_id, client_email and private_key are required")
	}
	key, err := jwt.ParseRSAPrivateKeyFromPEM([]byte(sa.PrivateKey))
	if err != nil {
		return nil, errors.New("private_key is not a valid RSA key")
	}
	sa.key = key
	if sa.TokenURI == "" {
		sa.TokenURI = defaultTokenURI
	}
	return &sa, nil
}

// Client is a Sender.
type Client struct {
	sa      *ServiceAccount
	baseURL string
	http    *http.Client
	now     func() time.Time

	mu      sync.Mutex
	token   string
	expires time.Time
}

var _ Sender = (*Client)(nil)

// New builds a client. baseURL may be empty for the real service.
func New(serviceAccountJSON, baseURL string) (*Client, error) {
	sa, err := ParseServiceAccount(serviceAccountJSON)
	if err != nil {
		return nil, err
	}
	if baseURL == "" {
		baseURL = defaultBaseURL
	}
	return &Client{sa: sa, baseURL: strings.TrimRight(baseURL, "/"), http: &http.Client{Timeout: 10 * time.Second}, now: time.Now}, nil
}

// accessToken returns a cached OAuth token, fetching a new one near expiry.
func (c *Client) accessToken(ctx context.Context) (string, error) {
	c.mu.Lock()
	defer c.mu.Unlock()
	now := c.now()
	if c.token != "" && now.Before(c.expires) {
		return c.token, nil
	}
	assertion, err := jwt.NewWithClaims(jwt.SigningMethodRS256, jwt.MapClaims{
		"iss": c.sa.ClientEmail, "scope": scope, "aud": c.sa.TokenURI,
		"iat": now.Unix(), "exp": now.Add(assertionTTL).Unix(),
	}).SignedString(c.sa.key)
	if err != nil {
		return "", err
	}
	form := url.Values{"grant_type": {"urn:ietf:params:oauth:grant-type:jwt-bearer"}, "assertion": {assertion}}
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, c.sa.TokenURI, strings.NewReader(form.Encode()))
	if err != nil {
		return "", err
	}
	req.Header.Set("Content-Type", "application/x-www-form-urlencoded")
	res, err := c.http.Do(req)
	if err != nil {
		return "", errors.New("token request failed")
	}
	defer func() { _ = res.Body.Close() }()
	if res.StatusCode != http.StatusOK {
		return "", fmt.Errorf("token request returned %d", res.StatusCode)
	}
	var out struct {
		AccessToken string `json:"access_token"`
		ExpiresIn   int    `json:"expires_in"`
	}
	if err := json.NewDecoder(res.Body).Decode(&out); err != nil || out.AccessToken == "" {
		return "", errors.New("token response unreadable")
	}
	c.token = out.AccessToken
	c.expires = now.Add(time.Duration(out.ExpiresIn)*time.Second - time.Minute)
	return c.token, nil
}

func (c *Client) dropToken() {
	c.mu.Lock()
	c.token = ""
	c.mu.Unlock()
}

// Send implements Sender.
func (c *Client) Send(ctx context.Context, m Message) (string, error) {
	token, err := c.accessToken(ctx)
	if err != nil {
		return "", &SendError{Code: "AUTH_FAILED", Retryable: true}
	}
	body, err := json.Marshal(map[string]any{"message": c.payload(m)})
	if err != nil {
		return "", err
	}
	req, err := http.NewRequestWithContext(ctx, http.MethodPost,
		c.baseURL+"/v1/projects/"+url.PathEscape(c.sa.ProjectID)+"/messages:send", bytes.NewReader(body))
	if err != nil {
		return "", err
	}
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("Authorization", "Bearer "+token)
	res, err := c.http.Do(req)
	if err != nil {
		return "", &SendError{Code: "NETWORK", Retryable: true}
	}
	defer func() { _ = res.Body.Close() }()
	if res.StatusCode == http.StatusOK {
		var out struct {
			Name string `json:"name"`
		}
		if err := json.NewDecoder(res.Body).Decode(&out); err != nil {
			return "", nil // sent; only the ID is unknown
		}
		return out.Name, nil
	}
	if res.StatusCode == http.StatusUnauthorized {
		c.dropToken()
	}
	return "", classify(res)
}

func (c *Client) payload(m Message) map[string]any {
	ttl := int(m.TTL / time.Second)
	return map[string]any{
		"token":        m.Token,
		"notification": map[string]string{"title": m.Title, "body": m.Body},
		"data":         m.Data,
		"android":      map[string]any{"priority": "HIGH", "ttl": strconv.Itoa(ttl) + "s"},
		"apns": map[string]any{
			"headers": map[string]string{"apns-priority": "10", "apns-expiration": strconv.FormatInt(c.now().Add(m.TTL).Unix(), 10)},
			"payload": map[string]any{"aps": map[string]any{"sound": "default"}},
		},
	}
}

// classify turns an error response into ErrUnregistered or a *SendError. The
// response body is read only for its error code.
func classify(res *http.Response) error {
	var out struct {
		Error struct {
			Status  string `json:"status"`
			Details []struct {
				ErrorCode string `json:"errorCode"`
			} `json:"details"`
		} `json:"error"`
	}
	_ = json.NewDecoder(res.Body).Decode(&out)
	code := out.Error.Status
	for _, d := range out.Error.Details {
		if d.ErrorCode != "" {
			code = d.ErrorCode
		}
	}
	if code == "UNREGISTERED" || code == "SENDER_ID_MISMATCH" || res.StatusCode == http.StatusNotFound {
		return ErrUnregistered
	}
	if code == "" {
		code = "HTTP_" + strconv.Itoa(res.StatusCode)
	}
	retryable := res.StatusCode == http.StatusTooManyRequests || res.StatusCode == http.StatusUnauthorized || res.StatusCode >= 500
	return &SendError{Code: code, Retryable: retryable}
}
