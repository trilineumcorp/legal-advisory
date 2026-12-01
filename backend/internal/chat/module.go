// Package chat is the chat module: booking conversations, messages, read
// status and realtime delivery (docs/CHAT.md).
//
// Owned tables: conversations, conversation_participants, messages.
//
// A conversation belongs to exactly one paid booking and has exactly two
// participants: the booking's client and its lawyer. Who may read and write
// is decided from the booking on every request (rules.go); the conversation
// row is created the first time either party opens it. Messages are stored
// first (REST, idempotent per client_message_id) and then announced over
// WebSockets; Redis Pub/Sub carries the announcements (IDs only, never
// message text) between API instances. Message bodies are encrypted before
// they are stored.
package chat

import (
	"context"
	"crypto/rand"
	"log/slog"
	"net/http"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/internal/bookings"
	"github.com/trilineum/legaladvisory/backend/internal/documents"
	"github.com/trilineum/legaladvisory/backend/internal/module"
	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/middleware"
	"github.com/trilineum/legaladvisory/backend/pkg/ratelimit"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/sealbox"
	"github.com/trilineum/legaladvisory/backend/pkg/storage"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// Name is the module's stable identifier.
const Name = "chat"

// Bookings provides the facts chat decisions are based on (bookings module).
type Bookings interface {
	FactsFor(ctx context.Context, ids []uuid.UUID) (map[uuid.UUID]*bookings.Facts, error)
}

// Lawyers maps between lawyer profiles and user accounts (lawyers module).
type Lawyers interface {
	ProfileIDForUser(ctx context.Context, userID uuid.UUID) (*uuid.UUID, error)
	UserIDsForProfiles(ctx context.Context, profileIDs []uuid.UUID) (map[uuid.UUID]uuid.UUID, error)
	DisplayNames(ctx context.Context, profileIDs []uuid.UUID) (map[uuid.UUID]string, error)
}

// People provides client names (users module).
type People interface {
	DisplayNames(ctx context.Context, userIDs []uuid.UUID) (map[uuid.UUID]string, error)
}

// Files stores attachments (documents module).
type Files interface {
	StartUpload(ctx context.Context, in documents.UploadRequest) (*documents.Upload, error)
	Complete(ctx context.Context, id, ownerID, bookingID uuid.UUID, ctxName string) (*documents.Document, error)
	Documents(ctx context.Context, ids []uuid.UUID) (map[uuid.UUID]*documents.Document, error)
	DownloadURL(ctx context.Context, id, bookingID uuid.UUID, actor documents.Actor) (storage.PresignedRequest, error)
}

// Authenticator verifies access tokens sent over the WebSocket (auth module).
type Authenticator interface {
	AuthenticateToken(ctx context.Context, raw string) (*authz.Principal, time.Time, error)
}

// Options are the collaborators of the module.
type Options struct {
	Bookings Bookings
	Lawyers  Lawyers
	People   People
	Files    Files
	Auth     Authenticator
}

// Module is the chat module.
type Module struct {
	deps   module.Deps
	v      *validator.Validator
	opts   Options
	box    *sealbox.Box
	window time.Duration
	hub    *hub
	log    *slog.Logger
	now    func() time.Time
}

// New constructs the module. Configuration is validated at startup (a key
// is required outside development); a module built without a key, as in
// tests that only list routes, uses a per-process key. It panics on an
// invalid key, which validation makes a programming error.
func New(deps module.Deps, opts Options) *Module {
	cfg := deps.Config.Chat
	if len(cfg.EncryptionKey) == 0 {
		cfg.EncryptionKey = make([]byte, 32)
		_, _ = rand.Read(cfg.EncryptionKey)
		if cfg.EncryptionKeyID == "" {
			cfg.EncryptionKeyID = "ephemeral"
		}
	}
	var prev []sealbox.Key
	for _, k := range cfg.PreviousKeys {
		prev = append(prev, sealbox.Key{ID: k.ID, Secret: k.Secret})
	}
	box, err := sealbox.New(sealbox.Key{ID: cfg.EncryptionKeyID, Secret: cfg.EncryptionKey}, prev...)
	if err != nil {
		panic("chat: " + err.Error())
	}
	window := cfg.Window
	if window <= 0 {
		window = 7 * 24 * time.Hour
	}
	log := deps.Logger
	if log == nil {
		log = slog.New(slog.DiscardHandler)
	}
	m := &Module{deps: deps, v: deps.Validator, opts: opts, box: box, window: window, log: log, now: time.Now}
	m.hub = newHub(deps.Redis, log, m.deliverable)
	return m
}

// Name implements module.Module.
func (m *Module) Name() string { return Name }

var (
	limitSendPerUser   = ratelimit.Limit{Rate: 30, Burst: 30, Period: time.Minute}
	limitUploadPerUser = ratelimit.Limit{Rate: 20, Burst: 20, Period: time.Hour}
)

// RegisterRoutes implements module.Module.
func (m *Module) RegisterRoutes(r chi.Router) {
	if m.deps.Authenticate == nil || m.opts.Bookings == nil {
		return
	}
	w := response.Wrap
	// The WebSocket authenticates with its first message, not a header.
	r.Get(WebSocketPath, m.serveWS)
	r.Group(func(r chi.Router) {
		r.Use(m.deps.Authenticate, authz.RequireRoles(authz.RoleClient, authz.RoleLawyer))
		r.Get("/conversations", w(m.inbox))
		r.Get("/conversations/unread", w(m.unreadTotals))
		r.Get("/bookings/{bookingID}/conversation", w(m.forBooking))
		r.Get("/conversations/{conversationID}", w(m.get))
		r.Get("/conversations/{conversationID}/messages", w(m.messages))
		r.With(m.limit("chat-send", limitSendPerUser)).Post("/conversations/{conversationID}/messages", w(m.send))
		r.Post("/conversations/{conversationID}/read", w(m.markRead))
		r.With(m.limit("chat-upload", limitUploadPerUser)).Post("/conversations/{conversationID}/attachments", w(m.startAttachment))
		r.Get("/conversations/{conversationID}/attachments/{documentID}/url", w(m.attachmentURL))
	})
}

// WebSocketPath is the realtime endpoint under /api/v1. The server mounts
// it outside the per-request timeout.
const WebSocketPath = "/ws"

func (m *Module) limit(scope string, l ratelimit.Limit) func(http.Handler) http.Handler {
	if m.deps.Limiter == nil {
		return func(next http.Handler) http.Handler { return next }
	}
	return middleware.RateLimit(m.deps.Limiter, middleware.ByUser(scope, l), middleware.RateLimitOptions{FailOpen: false})
}

// Error codes owned by the chat module.
const (
	CodeChatNotAvailable  = "CHAT_NOT_AVAILABLE"
	CodeReadOnly          = "CONVERSATION_READ_ONLY"
	CodeAttachmentUsed    = "ATTACHMENT_ALREADY_SENT"
	CodeClientMessageUsed = "CLIENT_MESSAGE_ID_REUSED"
)

// Codes lists the module's error codes.
var Codes = []string{CodeChatNotAvailable, CodeReadOnly, CodeAttachmentUsed, CodeClientMessageUsed}

// SetNow replaces the module's clock (tests only).
func (m *Module) SetNow(now func() time.Time) { m.now = now }

var _ module.Module = (*Module)(nil)
