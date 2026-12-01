# Consultations

Status: **Implemented in Phase 19.** Code: `backend/internal/consultations` (join rules, attendance, sweep), `backend/pkg/livekit` (tokens, webhook verification, closing rooms); app: `frontend/lib/features/consultation`. Database: migration `000022_consultations`. API: the Consultations tag in `backend/api/openapi.yaml`.

## 1. Modes

| Mode | How it happens | Joining gives | Attendance comes from |
|---|---|---|---|
| `VIDEO` | LiveKit room | Token: camera and microphone | Signed LiveKit webhooks |
| `AUDIO` | LiveKit room, in the app | Token: microphone only | Signed LiveKit webhooks |
| `CHAT` | The booking's chat ([CHAT.md](CHAT.md)) | Opens the chat | The app (`join`, `leave`) |
| `IN_PERSON` | The lawyer's office | Checks the party in; the address is shared with the parties only | The app (`join`, `leave`) |

**Phone:** `AUDIO` is an in-app call, so neither party's phone number is revealed. A real phone leg would need a telephony provider with masked numbers (for example LiveKit SIP with a trunk). That is an open decision, not built (§9).

## 2. Status and timeline

The status comes from the booking, so it cannot disagree with the booking state machine ([BOOKINGS.md](BOOKINGS.md)).

| Status | Booking |
|---|---|
| `SCHEDULED` | Paid: `CONFIRMED`, `ACCEPTED`, `RESCHEDULE_REQUESTED` |
| `STARTED` | `IN_PROGRESS` |
| `COMPLETED` | `COMPLETED` |
| `CANCELLED` | `CANCELLED`, `REJECTED`, and their refunds |
| `NO_SHOW` | `NO_SHOW`, and its refund |

`GET /bookings/{id}/consultation` returns a merged `timeline`:
- `SCHEDULED`, `STARTED`, `COMPLETED` and `CANCELLED` come from the booking.
- `PARTICIPANT_JOINED` and `PARTICIPANT_LEFT` come from `consultation_events`, an append-only table (enforced by a trigger, because attendance decides refunds).

For each party the view also gives `in_room`, `first_joined_at`, `last_left_at`, `total_seconds`, `late_by_seconds` and `left_early_by_seconds`.

## 3. Who can join, and when

**Parties only.** The caller must be the booking's client or the user who owns its lawyer profile, checked against the booking on every request. Anyone else gets 404, like an unknown booking. Staff get 403. Unpaid bookings get `409 CONSULTATION_NOT_AVAILABLE`.

**The window** is configured with `CONSULTATION_JOIN_EARLY` (default 10 minutes, at most 10, because a lawyer can start a booking from then on) and `CONSULTATION_JOIN_GRACE` (default 15 minutes):

| Booking | Can join |
|---|---|
| `CONFIRMED`, `RESCHEDULE_REQUESTED` | No: `409 CONSULTATION_NOT_OPEN` (the lawyer has not accepted) |
| `ACCEPTED` | From `start − early` until the scheduled end. Before: `409 CONSULTATION_NOT_OPEN` with `details.opens_at`. After: `409 CONSULTATION_ENDED` (a lawyer cannot start it any more) |
| `IN_PROGRESS` | Until `end + grace`, so a late or dropped participant can get back in. After: `409 CONSULTATION_ENDED` |
| Anything else | No: `409 CONSULTATION_ENDED` |

**Starting.** A lawyer joining starts the consultation (`ACCEPTED → IN_PROGRESS`). A client can join first and wait; that does not start it.

**Ending.** `POST /consultation/end` is lawyer-only: it completes the booking and closes the room for everyone. The existing `POST /bookings/{id}/complete` also works; the sweep then closes the room.

The app never decides any of this. It shows the server's `can_join` and `join_blocked_reason`, and refreshes every 20 seconds while the screen is open.

## 4. LiveKit security

- **The API key and secret stay on the server.** They are read from `LIVEKIT_API_KEY` and `LIVEKIT_API_SECRET`, and a test checks that they never appear in responses. Video and audio return 503 while LiveKit is not configured; outside development startup fails without it, and it must use `wss://`.
- **Tokens** (`POST /consultation/join`) are JWTs signed with the secret, limited to:
  - one room, `bk_<booking id>`;
  - the caller's user ID as identity;
  - what the mode may publish: `camera` and `microphone`, or `microphone` only for audio;
  - no data channel, no admin, no create, no recording;
  - expiry when the window closes, at most 2 hours.

  Issuing one writes a `TOKEN_ISSUED` event and an audit entry (`consultation.token_issued`), never the token itself. Join requests are rate limited per user. The token is passed in the response body, so it does not reach access logs.
- **Webhooks** (`POST /webhooks/livekit`) are verified before anything is read: the `Authorization` JWT must be signed with the secret, issued by our key, unexpired, and carry the body's SHA-256. Anything else gets `401 INVALID_WEBHOOK_SIGNATURE` and an audit entry; the body and header are never logged. Events for other rooms or for people who are not parties are acknowledged and ignored, and a redelivered event (same ID) changes nothing.
- **Recording is off** (decision D-07). Tokens do not grant it, and no egress is started.

## 5. Attendance

`consultation_sessions` holds each party's first join, last leave, total seconds and current connection. It is created at the first join.

- **Reconnection** adds up time instead of restarting it. LiveKit reports a departure only after it gives up on a reconnect.
- **Switching device:** when the same user joins from a new device, the old connection's departure is ignored (matched by participant SID), so time is not double counted.
- **Late join:** `late_by_seconds` when the first join is more than a minute after the start.
- **Early leave:** `left_early_by_seconds` when someone left more than a minute before the end and stayed away. The end is the scheduled end, or the lawyer's completion if sooner, so leaving when the lawyer ends the call is not "early". Rejoining clears it.
- **Empty rooms:** `room_finished` closes open attendance; joining again reopens the room.

## 6. The sweep

`Sweep` runs every minute, and is safe to repeat and to run on several instances.

1. **Close what is over.** Sessions whose booking finished, or whose window closed, have their room deleted (disconnecting anyone inside), attendance closed and `ended_at` set. If the room cannot be closed, it is retried next time.
2. **Settle what was left open** (`CONSULTATION_AUTO_COMPLETE_AFTER`, default 2 hours after the scheduled end, BR-B7), for bookings still `ACCEPTED` or `IN_PROGRESS`:
   - **Both parties attended:** the booking completes automatically (actor SYSTEM).
   - **Otherwise:** the session is flagged for no-show handling: `review_reason` is `CLIENT_ABSENT`, `LAWYER_ABSENT` or `BOTH_ABSENT`, audited as `consultation.flagged`, and shown as `under_review`. **No money moves**: refunds (lawyer no-show 100%, client no-show 0%) are a staff decision on this evidence, and the staff tool is not built yet (§9).

## 7. The app

`ConsultationScreen` is the same for both parties and adapts to the mode.

- **Connection failure and reconnection** (`CallController`, on the `CallEngine` interface; production uses `LiveKitCallEngine`):
  - **Brief loss:** the SDK resumes it; the call shows "Reconnecting…" and carries on.
  - **Lost connection:** the app asks the server again (a fresh token, and the window is re-checked) and reconnects, up to 4 attempts with growing delays (2, 4, 8 s), then offers "Join" again with an explanation.
  - **No network when joining:** the same retries, never shown as the consultation ending.
  - **Server refusal:** a window that closed, or a consultation that ended, stops the retries and says so.
  - **Room closed by the server:** the call ends and the screen refreshes.
  - **Same account on another device:** this one disconnects and says why; it does not fight back.
- **Microphone or camera denied:** the person stays in the call and is told to check permissions.
- **Late join:** the lobby says when it started and when it still ends.
- **Early leave:** leaving before the end asks first and says until when they can rejoin. In the call, the other party leaving shows that they can rejoin, and until when.
- **Time:** a pill shows the last 5 minutes, and another when past the scheduled end.
- **Chat mode:** joining opens the booking's chat; coming back records leaving.
- **In person:** shows the office with a maps link, "I've arrived" and "I've left".

Permissions: Android `CAMERA`, `RECORD_AUDIO` and related entries; iOS camera and microphone usage descriptions, and background audio so a call survives switching apps.

## 8. Tests

- **Backend unit:** the join window at every boundary, status mapping, late and early rules, review reasons, token claims (one room, no admin grants), webhook signatures (wrong secret, wrong issuer, other body, expired, `alg: none`), config.
- **Backend integration (`tests/consultations_test.go`):**
  - access for strangers, staff and anonymous users;
  - the window for every state; the secret absent from responses; audio limited to the microphone;
  - attendance from webhooks: unsigned refused, duplicates ignored, device switch, drop and reconnect, early leave, `room_finished`, the append-only record;
  - ending; the sweep (grace, retry after a failed close, auto-complete, flags, no money moved);
  - chat and in-person flows.
- **Live (`tests/livekit_live_test.go`, needs `TEST_LIVEKIT_URL`):** against a real LiveKit server in Docker, our token is accepted and a forged one refused, real webhooks pass our verification, and rooms close. `participant_joined` needs a real media connection, so it is covered by signed test events only.
- **Flutter (`test/features/consultation`):** lobby states, polling, late notice, attendance, joining, audio without camera, denied media, brief loss, rejoin with a fresh token, retry limit, no network, window closed mid-retry, room closed, another device, early leave, lawyer ending, chat and in-person flows.
- **Mutation checks:**
  - Backend: dropping the party check, the early check or the webhook signature check, letting audio publish video, or auto-completing with one party absent each fails a test.
  - App: retrying forever, treating a closed room as a lost connection, ignoring the server's `can_join`, or turning on the camera for audio each fails a test.

## 9. Not yet implemented

- **Staff tools:** the queue for flagged consultations, deciding no-shows and their refunds, and disputes.
- **Client or lawyer no-show reporting** in the app (the flags cover it automatically after 2 hours).
- **Phone calls** with masked numbers (§1).
- **A real two-device call:** the app logic is tested against a fake engine, and tokens and webhooks against a real server, but no end-to-end call has been made on real devices.
- **Notifications** when the room opens or the other party joins.
- **Production LiveKit** (D-08: LiveKit Cloud is the default) and its webhook URL.
- **`POST /bookings/{id}/complete`** does not check attendance, so a lawyer can complete a consultation the client never joined. Attendance is recorded either way; whether to restrict this is a business decision.
