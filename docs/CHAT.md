# Booking chat

Status: **Implemented in Phase 17.** Code: `backend/internal/chat` (conversations, messages, realtime), `backend/internal/documents` (attachments), `pkg/sealbox` (message encryption); app: `frontend/lib/features/chat`. Database: the tables from migration `000009_support_documents_chat` (no new migration). API: the Chat tag in `backend/api/openapi.yaml`.

## 1. Model

- **One conversation per booking.** It has exactly two participants: the booking's client and its lawyer. `UNIQUE (booking_id)` and `UNIQUE (conversation_id, role)` enforce this in the database.
- **Lazy creation.** The conversation is created the first time either party opens it (`GET /bookings/{id}/conversation`). It then appears in both parties' inboxes.
- **Messages** are `TEXT` or `DOCUMENT`. `SYSTEM` is reserved for server notices. A `DOCUMENT` message references a row in `documents`; files are never stored inline.
- **Read status:** each participant has `last_read_message_id`. Unread means messages from the other side after that position. Sending a message moves your own position to it.

## 2. Who may chat, and when

Access is decided from the booking on **every** request, never from the client app.

| Booking | Chat |
|---|---|
| Never paid (`PENDING`, `PAYMENT_PENDING`, or cancelled before payment) | None. `409 CHAT_NOT_AVAILABLE`. |
| `CONFIRMED`, `ACCEPTED`, `RESCHEDULE_REQUESTED`, `IN_PROGRESS` | Open. |
| `COMPLETED` | Open until the chat window after `completed_at` (default 7 days, `CHAT_WINDOW`), then read-only. |
| `CANCELLED`, `REJECTED`, `REFUND_PENDING`, `REFUNDED`, `NO_SHOW` after payment | Read-only: history stays, nothing new can be sent (`409 CONVERSATION_READ_ONLY`). |

- **Participants only.** Every endpoint resolves the caller's participant row, then re-checks that the caller is still the booking's party in the same role (the client user, or the user who owns the lawyer profile). Anyone else gets **404**, the same as for an ID that does not exist, so IDs cannot be probed. Staff get 403. Reason-gated staff access (disputes) is not implemented yet (§9).
- **Status cache.** `conversations.status` and `closes_at` are kept in step with the booking whenever the conversation is read; the booking remains the source of truth.

## 3. REST API

| Method | Path | Notes |
|---|---|---|
| GET | `/conversations` | Inbox, most recent activity first, with `unread_count` and `last_message`. Cursor pagination. |
| GET | `/conversations/unread` | `{conversations, messages}` for badges. |
| GET | `/bookings/{id}/conversation` | The booking's conversation (created on first open). |
| GET | `/conversations/{id}` | One conversation. |
| GET | `/conversations/{id}/messages` | History, always oldest first. Default: the newest 30. `before=<message id>` pages back; `after=<message id>` catches up. `has_more` and `next_cursor` continue in the same direction. Limit 1–100. |
| POST | `/conversations/{id}/messages` | `{client_message_id, kind, body?, document_id?}`. 201, or 200 for a retry. |
| POST | `/conversations/{id}/read` | `{last_read_message_id}`. Only moves forward; tells the other side. |
| POST | `/conversations/{id}/attachments` | Starts an upload (§4). |
| GET | `/conversations/{id}/attachments/{documentId}/url` | 5-minute link to a sent file. |

- **Idempotent sends.** `client_message_id` (8–64 of `A-Z a-z 0-9 _ -`) is unique per sender and conversation in the database. A retry returns the stored message with 200. The same ID with different content gets `422 CLIENT_MESSAGE_ID_REUSED`. A retry of a message stored before the chat closed still succeeds.
- **Ordering.** Sends take a row lock on the conversation, so messages get increasing `created_at` values in the order they are stored. History and cursors use `(created_at, id)`.
- **Text.** 1–4000 characters after trimming; control characters other than line breaks and tabs are removed.
- **Rate limits.** 30 messages per minute and 20 attachment uploads per hour, per user.

## 4. Attachments

1. `POST /conversations/{id}/attachments {content_type, size_bytes, filename}`. Only PDF, JPEG and PNG, up to 10 MB, and only while the chat is open. The server records a `documents` row (`PENDING_UPLOAD`, context `MESSAGE`, owner = caller, `booking_id` = the conversation's booking) and returns `{document_id, upload}`: a presigned PUT valid for 15 minutes.
2. The app uploads the bytes straight to the private bucket. The bytes never pass through the API, and the upload carries no API token.
3. `POST .../messages {kind: "DOCUMENT", document_id, body?}`. Before storing the message the server checks the file: it must belong to the caller, this booking and the `MESSAGE` context, exist in storage, fit the declared size, and start with the magic bytes of its declared type. It then records the SHA-256 and marks it `AVAILABLE`. A mismatched file is deleted (`422 INVALID_DOCUMENT`). A file can be sent once (`409 ATTACHMENT_ALREADY_SENT`).
4. Either participant gets a link with `GET .../attachments/{documentId}/url`, but only for a file sent in that conversation. Links last 5 minutes. Images are served inline and PDFs as downloads.

Every upload URL and download URL issued is written to `document_access_logs` (actor, role, IP, user agent). Object keys are opaque (`bookings/<booking>/message/<document>`); file names are only metadata. Uploads never completed are removed after a day by the documents module's background job. Attachments are scanned for malware like every document (DOCUMENTS.md §5). An infected file is refused (`422 DOCUMENT_BLOCKED`). A file the scanner could not check yet cannot be sent (`409 DOCUMENT_SCANNING`, try again shortly).

## 5. Realtime (WebSocket)

```
app ── REST: POST /messages ──► API instance A ── store (Postgres) ── PUBLISH chat:user:<id> {type, ids} ─► Redis
                                                                                                      │
app ◄── WS frame {message.created, message} ── API instance B ◄── PSUBSCRIBE chat:user:* ◄─────────────┘
                                               (loads and decrypts the message for its own sockets)
```

- **Endpoint:** `GET /api/v1/ws`, outside the per-request timeout.
- **Auth:** the first frame, within 10 s: `{"type":"auth","token":"<access token>"}`. **Never** in the URL, where it would end up in proxy and access logs. The server answers `{"type":"ready","data":{"user_id","expires_at","heartbeat_seconds":25}}`. Only CLIENT and LAWYER accounts may connect.
- **Events:** `message.created` (the message as the receiving user sees it) and `conversation.read` (`{conversation_id, user_id, last_read_message_id}`). Both go to every device of both participants. Nobody else receives them.
- **Sending:** messages are always sent with REST. The socket only delivers. If delivery fails, nothing is lost: the message is already stored.
- **Heartbeat:** the server sends WebSocket pings every 25 s. The app sends `{"type":"ping"}` every 25 s (answered with `pong`). It treats more than 70 s without any frame as a dead connection.
- **Token lifetime:** before `expires_at` the app sends another `auth` frame with a fresh token. Otherwise the server closes the socket with 4002 at expiry.
- **Close codes:** 4001 unauthenticated, 4002 token expired, 4003 forbidden (role, suspended, or a re-auth as another user), 4004 session ended, 4005 replaced (more than 5 sockets per user and instance: the oldest goes), 4008 too slow to receive, 1013 try again later.
- **Across instances:** every API instance holds one Redis pattern subscription (`chat:user:*`), confirmed by Redis before any socket is told it is ready. Events carry **IDs only**. Each instance loads, decrypts and renders the message for its own sockets, so message text never passes through Redis.

**Reconnection (app, `ChatRealtime`):**
- Retries with exponential backoff (1 s, 2 s, 4 s … capped at 30 s, plus up to 20% jitter).
- Reconnects at once when the app returns to the foreground.
- On 4002 it refreshes the access token (sharing the single-flight refresher with the REST client) and reconnects immediately.
- On 4001, 4003, 4004 and 4005 it stops retrying.
- After every reconnection it emits `Reconnected`. Each open chat then fetches `?after=<newest message id>` until `has_more` is false, and refreshes the conversation, whose status may have changed.
- The socket is open only while a chat screen or the inbox is shown.

**Sending from the app:** a message shows at once as pending, with a fresh `client_message_id`. A failed send can be retried with the same ID, so a retry after a lost response never duplicates it. Attachments keep their `document_id` across retries, so the file is uploaded once.

## 6. Encryption at rest

`messages.body_enc` holds AES-256-GCM ciphertext (`pkg/sealbox`):

```
0x01 | key ID length | key ID | 12-byte random nonce | ciphertext + tag
```

The additional data is `conversation_id || message_id`, so a ciphertext copied to another row does not open.

- **Configuration:** `MESSAGE_ENCRYPTION_KEY` (base64, exactly 32 bytes) and `MESSAGE_ENCRYPTION_KEY_ID`. Required outside development. In development a missing key is replaced by a per-process key, with a warning, and messages are then unreadable after a restart.
- **Rotation:** set a new key and ID, and list the old ones in `MESSAGE_ENCRYPTION_PREVIOUS_KEYS` (`id:base64,…`). New messages use the new key; old ones still open.
- **Unreadable messages:** a message that cannot be decrypted is returned with `body: null` and `body_unavailable: true`. The warning is logged with the message ID only.
- **KMS:** in production the key is meant to be a KMS-wrapped data key, unwrapped at startup (SECURITY.md §7). The KMS integration itself is part of production hardening.

## 7. Logging and privacy

- **Never logged:** message text, captions, file names, tokens, presigned URLs or ciphertexts.
- **What is logged:** failures are logged with IDs (conversation, message), event types and error causes. The access log records only method, path and status. The WebSocket path carries no token.
- **Error codes:** `CHAT_NOT_AVAILABLE`, `CONVERSATION_READ_ONLY`, `ATTACHMENT_ALREADY_SENT`, `CLIENT_MESSAGE_ID_REUSED`, `INVALID_DOCUMENT`.

## 8. Tests

- **Backend unit:**
  - `pkg/sealbox`: round trip; tampering, wrong additional data and wrong key refused; rotation.
  - `internal/chat`: the availability rules for every booking status.
  - `internal/config`: keys and window.
- **Backend integration (`tests/chat_test.go`):**
  - access control for strangers, the other lawyer, staff and anonymous users, and unknown or malformed IDs;
  - validation; idempotent retries; key reuse;
  - encryption at rest, including a ciphertext moved to another row;
  - unread counts and read receipts that only move forward;
  - pagination both ways, and cursors from another conversation;
  - inbox order and paging; the per-user rate limit;
  - read-only after cancellation and after the chat window;
  - attachments end to end on MinIO: type checks, ownership, single use, cross-booking isolation, the access log, a mismatched file;
  - WebSocket auth, events, isolation, ping, re-auth, eviction, token expiry, fan-out across two instances, and a JSON error for non-upgrade requests.
- **Flutter:**
  - realtime client: auth frame, backoff and cap, 4002 refresh, terminal codes, ready timeout, heartbeat and silence, re-auth, resume, frame decoding, closing;
  - chat screens: history, sending, retry with the same ID, live messages, read receipts, reconnect catch-up, older pages, read-only, unpaid, attachment upload, the size limit, the inbox and account entries.

## 9. Not yet implemented

- **Push notifications** for recipients who are offline (needs the notifications module and FCM). Until then, unread counts show in the inbox and the account hubs.
- **Staff access** to conversations, for disputes, through a reason-required and audited path (`conversation.read_private`).
- **Message editing and deletion.** The schema has `edited_at` and `deleted_at`, and the API already renders deleted messages.
- **Typing indicators** and **system messages** (for example "booking rescheduled").
- **KMS-wrapped keys** (§6).
