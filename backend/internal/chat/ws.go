package chat

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"
	"net/url"
	"strings"
	"time"

	"github.com/coder/websocket"
	"github.com/coder/websocket/wsjson"
	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
)

// WebSocket protocol (docs/CHAT.md §5).
//
//  1. Connect to /api/v1/ws. The access token is never put in the URL.
//  2. Within 10 seconds send {"type":"auth","token":"<access token>"}.
//     The server answers {"type":"ready","data":{"user_id","expires_at",
//     "heartbeat_seconds"}} or closes with a 4xxx code.
//  3. The server sends {"type":"message.created","data":<Message>} and
//     {"type":"conversation.read","data":{...}} events, and WebSocket pings
//     every 25 seconds. Clients may send {"type":"ping"} (answered with
//     {"type":"pong"}).
//  4. Before the token expires, send another auth message with a fresh
//     token; otherwise the server closes with 4002 at expiry.
//  5. After any disconnect, reconnect with backoff, then fetch
//     GET /conversations/{id}/messages?after=<last message id> to catch up.
//     Messages are sent with the REST API, never over the socket.

const (
	heartbeatInterval = 25 * time.Second
	authTimeout       = 10 * time.Second
	writeTimeout      = 10 * time.Second
	maxClientFrame    = 16 << 10
)

// closeReason is a WebSocket close code with its text.
type closeReason struct {
	code   websocket.StatusCode
	reason string
}

// Close codes (4000-4999 are application codes).
var (
	closeUnauthenticated = closeReason{4001, "unauthenticated"}
	closeTokenExpired    = closeReason{4002, "token expired"}
	closeForbidden       = closeReason{4003, "forbidden"}
	closeSessionEnded    = closeReason{4004, "session ended"}
	closeReplaced        = closeReason{4005, "replaced by a newer connection"}
	closeSlowConsumer    = closeReason{4008, "too slow"}
	closeUnavailable     = closeReason{websocket.StatusTryAgainLater, "try again later"}
)

// clientFrame is what a client may send.
type clientFrame struct {
	Type  string `json:"type"`
	Token string `json:"token,omitempty"`
}

// Ready is sent after authentication.
type Ready struct {
	UserID           uuid.UUID `json:"user_id"`
	ExpiresAt        time.Time `json:"expires_at"`
	HeartbeatSeconds int       `json:"heartbeat_seconds"`
}

// closeFor maps an authentication failure to a close code.
func closeFor(err error) closeReason {
	var re *response.Error
	if errors.As(err, &re) {
		switch re.Code {
		case "TOKEN_EXPIRED":
			return closeTokenExpired
		case "SESSION_REVOKED":
			return closeSessionEnded
		case "ACCOUNT_SUSPENDED":
			return closeForbidden
		}
	}
	return closeUnauthenticated
}

// originPatterns allows browser origins from the CORS allowlist. Requests
// without an Origin header (the mobile app) are always accepted.
func (m *Module) originPatterns() []string {
	var out []string
	for _, o := range m.deps.Config.HTTP.CORSAllowedOrigins {
		if u, err := url.Parse(o); err == nil && u.Host != "" {
			out = append(out, u.Host)
		}
	}
	return out
}

// authenticate checks a token and the role allowed to use chat.
func (m *Module) authenticate(ctx context.Context, token string) (*authz.Principal, time.Time, *closeReason) {
	p, exp, err := m.opts.Auth.AuthenticateToken(ctx, token)
	if err != nil {
		r := closeFor(err)
		return nil, time.Time{}, &r
	}
	if !p.HasRole(authz.RoleClient, authz.RoleLawyer) {
		return nil, time.Time{}, &closeForbidden
	}
	return p, exp, nil
}

func (m *Module) serveWS(w http.ResponseWriter, r *http.Request) {
	if m.opts.Auth == nil {
		response.WriteError(w, r, response.Unavailable("Realtime updates are not available."))
		return
	}
	if !strings.EqualFold(r.Header.Get("Upgrade"), "websocket") {
		response.WriteError(w, r, response.NewError(http.StatusUpgradeRequired, response.CodeBadRequest,
			"This endpoint accepts WebSocket connections only."))
		return
	}
	// The server's read and write timeouts are meant for ordinary requests;
	// a socket lives far longer and has its own heartbeat.
	rc := http.NewResponseController(w)
	_ = rc.SetReadDeadline(time.Time{})
	_ = rc.SetWriteDeadline(time.Time{})
	conn, err := websocket.Accept(w, r, &websocket.AcceptOptions{OriginPatterns: m.originPatterns()})
	if err != nil {
		return // Accept has answered the request
	}
	conn.SetReadLimit(maxClientFrame)
	ctx, cancel := context.WithCancel(r.Context())
	defer cancel()

	// 1. Authenticate with the first message.
	authCtx, authCancel := context.WithTimeout(ctx, authTimeout)
	var first clientFrame
	err = wsjson.Read(authCtx, conn, &first)
	authCancel()
	if err != nil || first.Type != "auth" {
		_ = conn.Close(closeUnauthenticated.code, closeUnauthenticated.reason)
		return
	}
	p, expires, bad := m.authenticate(ctx, first.Token)
	if bad != nil {
		_ = conn.Close(bad.code, bad.reason)
		return
	}

	// 2. Register, then confirm.
	c := newClient(p.UserID)
	evicted, err := m.hub.register(ctx, c)
	if err != nil {
		m.log.Warn("chat socket not registered", "error", err)
		_ = conn.Close(closeUnavailable.code, closeUnavailable.reason)
		return
	}
	defer m.hub.unregister(c)
	if evicted != nil {
		evicted.kick(closeReplaced)
	}
	ready := func(exp time.Time) []byte {
		b, _ := json.Marshal(frame{Type: "ready", Data: Ready{UserID: p.UserID, ExpiresAt: exp, HeartbeatSeconds: int(heartbeatInterval / time.Second)}})
		return b
	}
	c.enqueue(ready(expires))

	// 3. Read client frames until the socket closes.
	reauth := make(chan time.Time, 1)
	go func() {
		defer cancel()
		for {
			var in clientFrame
			if err := wsjson.Read(ctx, conn, &in); err != nil {
				return
			}
			switch in.Type {
			case "ping":
				c.enqueue([]byte(`{"type":"pong"}`))
			case "auth":
				p2, exp2, bad := m.authenticate(ctx, in.Token)
				switch {
				case bad != nil:
					c.kick(*bad)
				case p2.UserID != p.UserID:
					c.kick(closeForbidden)
				default:
					select {
					case reauth <- exp2:
					default:
					}
					c.enqueue(ready(exp2))
				}
			default:
				b, _ := json.Marshal(frame{Type: "error", Data: map[string]string{"code": "UNKNOWN_FRAME", "message": "Unknown message type."}})
				c.enqueue(b)
			}
		}
	}()

	// 4. Write events, heartbeats and the expiry close.
	heartbeat := time.NewTicker(heartbeatInterval)
	defer heartbeat.Stop()
	expiry := time.NewTimer(time.Until(expires))
	defer expiry.Stop()
	for {
		select {
		case <-ctx.Done():
			_ = conn.Close(websocket.StatusNormalClosure, "")
			return
		case reason := <-c.kicked:
			_ = conn.Close(reason.code, reason.reason)
			return
		case exp := <-reauth:
			expiry.Reset(time.Until(exp))
		case <-expiry.C:
			_ = conn.Close(closeTokenExpired.code, closeTokenExpired.reason)
			return
		case b := <-c.send:
			wctx, wcancel := context.WithTimeout(ctx, writeTimeout)
			err := conn.Write(wctx, websocket.MessageText, b)
			wcancel()
			if err != nil {
				return
			}
		case <-heartbeat.C:
			pctx, pcancel := context.WithTimeout(ctx, writeTimeout)
			err := conn.Ping(pctx)
			pcancel()
			if err != nil {
				return
			}
		}
	}
}
