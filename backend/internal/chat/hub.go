package chat

import (
	"context"
	"encoding/json"
	"log/slog"
	"strings"
	"sync"
	"time"

	"github.com/google/uuid"
	"github.com/redis/go-redis/v9"
)

// Realtime events sent to participants.
const (
	EventMessageCreated   = "message.created"
	EventConversationRead = "conversation.read"
)

// Event is what travels between API instances over Redis Pub/Sub. It holds
// IDs only; each instance loads and renders the message for its own
// connections, so message text never passes through Redis.
type Event struct {
	Type              string     `json:"type"`
	ConversationID    uuid.UUID  `json:"conversation_id"`
	MessageID         *uuid.UUID `json:"message_id,omitempty"`
	UserID            *uuid.UUID `json:"user_id,omitempty"`
	LastReadMessageID *uuid.UUID `json:"last_read_message_id,omitempty"`
}

// frame is what a socket receives: {"type": ..., "data": ...}.
type frame struct {
	Type string `json:"type"`
	Data any    `json:"data,omitempty"`
}

// MaxConnectionsPerUser caps sockets per user on one instance (several
// devices); the oldest is closed when a new one exceeds it.
const MaxConnectionsPerUser = 5

const sendBuffer = 64

func userChannel(id uuid.UUID) string { return "chat:user:" + id.String() }

// client is one authenticated socket.
type client struct {
	userID uuid.UUID
	send   chan []byte
	kicked chan closeReason // buffered (1): why the server is closing it
	once   sync.Once
}

func newClient(userID uuid.UUID) *client {
	return &client{userID: userID, send: make(chan []byte, sendBuffer), kicked: make(chan closeReason, 1)}
}

// kick asks the socket's writer to close with a reason (first reason wins).
func (c *client) kick(r closeReason) {
	c.once.Do(func() { c.kicked <- r })
}

// enqueue queues a frame. A socket that cannot keep up is closed; it
// reconnects and catches up through the REST API.
func (c *client) enqueue(b []byte) {
	select {
	case c.send <- b:
	default:
		c.kick(closeSlowConsumer)
	}
}

// renderFunc turns an event into the frame data for one user (false: skip).
type renderFunc func(ctx context.Context, userID uuid.UUID, ev Event) (any, bool)

// hub tracks this instance's sockets and relays events from Redis to them.
// Every instance receives every event (they are small and carry IDs only)
// and drops those for users it has no socket for.
type hub struct {
	rdb    redis.UniversalClient
	log    *slog.Logger
	render renderFunc

	mu      sync.Mutex
	clients map[uuid.UUID][]*client
	ps      *redis.PubSub
}

func newHub(rdb redis.UniversalClient, log *slog.Logger, render renderFunc) *hub {
	return &hub{rdb: rdb, log: log, render: render, clients: map[uuid.UUID][]*client{}}
}

// register adds a socket. The first one starts this instance's Redis
// subscription (one pattern subscription for every user, confirmed by Redis
// before any socket is told it is ready, so no event published afterwards
// is missed). It returns a socket to evict when the user has too many.
func (h *hub) register(ctx context.Context, c *client) (*client, error) {
	h.mu.Lock()
	defer h.mu.Unlock()
	if h.rdb != nil && h.ps == nil {
		ps := h.rdb.PSubscribe(context.WithoutCancel(ctx), "chat:user:*")
		if _, err := ps.Receive(ctx); err != nil {
			_ = ps.Close()
			return nil, err
		}
		h.ps = ps
		go h.receive(ps.Channel())
	}
	list := append(h.clients[c.userID], c)
	var evicted *client
	if len(list) > MaxConnectionsPerUser {
		evicted, list = list[0], list[1:]
	}
	h.clients[c.userID] = list
	return evicted, nil
}

// unregister removes a socket.
func (h *hub) unregister(c *client) {
	h.mu.Lock()
	defer h.mu.Unlock()
	list := h.clients[c.userID]
	for i, x := range list {
		if x == c {
			list = append(list[:i:i], list[i+1:]...)
			break
		}
	}
	if len(list) > 0 {
		h.clients[c.userID] = list
	} else {
		delete(h.clients, c.userID)
	}
}

// publish announces an event to one user's sockets on every instance. With
// no Redis it delivers to this instance only.
func (h *hub) publish(ctx context.Context, userID uuid.UUID, ev Event) error {
	if h.rdb == nil {
		h.dispatch(userID, ev)
		return nil
	}
	b, err := json.Marshal(ev)
	if err != nil {
		return err
	}
	return h.rdb.Publish(ctx, userChannel(userID), b).Err()
}

func (h *hub) receive(ch <-chan *redis.Message) {
	for msg := range ch {
		id, err := uuid.Parse(strings.TrimPrefix(msg.Channel, "chat:user:"))
		if err != nil {
			continue
		}
		var ev Event
		if err := json.Unmarshal([]byte(msg.Payload), &ev); err != nil {
			h.log.Warn("chat event ignored: malformed")
			continue
		}
		h.dispatch(id, ev)
	}
}

// dispatch renders an event once and queues it on the user's sockets here.
func (h *hub) dispatch(userID uuid.UUID, ev Event) {
	h.mu.Lock()
	targets := append([]*client(nil), h.clients[userID]...)
	h.mu.Unlock()
	if len(targets) == 0 {
		return
	}
	ctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer cancel()
	data, ok := h.render(ctx, userID, ev)
	if !ok {
		return
	}
	b, err := json.Marshal(frame{Type: ev.Type, Data: data})
	if err != nil {
		return
	}
	for _, c := range targets {
		c.enqueue(b)
	}
}

// announce tells both participants (all their devices) about an event.
// Delivery is best effort: clients catch up with the REST API, so a failure
// is logged (IDs only) and the request still succeeds.
func (m *Module) announce(ctx context.Context, s *session, ev Event) {
	for _, p := range s.parts {
		if err := m.hub.publish(context.WithoutCancel(ctx), p.UserID, ev); err != nil {
			m.log.Warn("chat event not published", "event", ev.Type, "conversation_id", ev.ConversationID.String(), "error", err)
		}
	}
}

// deliverable renders an event for one user's sockets.
func (m *Module) deliverable(ctx context.Context, userID uuid.UUID, ev Event) (any, bool) {
	parts, err := m.participants(ctx, []uuid.UUID{ev.ConversationID})
	if err != nil {
		m.log.Warn("chat event not rendered", "conversation_id", ev.ConversationID.String(), "error", err)
		return nil, false
	}
	member := false
	for _, p := range parts[ev.ConversationID] {
		member = member || p.UserID == userID
	}
	if !member {
		return nil, false
	}
	switch ev.Type {
	case EventMessageCreated:
		if ev.MessageID == nil {
			return nil, false
		}
		row, err := m.message(ctx, ev.ConversationID, *ev.MessageID)
		if err != nil || row == nil {
			return nil, false
		}
		views, err := m.views(ctx, userID, parts[ev.ConversationID], []*msgRow{row})
		if err != nil {
			return nil, false
		}
		return views[0], true
	case EventConversationRead:
		return map[string]any{"conversation_id": ev.ConversationID, "user_id": ev.UserID,
			"last_read_message_id": ev.LastReadMessageID}, true
	}
	return nil, false
}
