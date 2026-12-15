# Legal Advisory Mobile App (Flutter)

One app for CLIENT and LAWYER users. Staff accounts are refused and sent to the web admin console. Design: [docs/ARCHITECTURE.md §5](../docs/ARCHITECTURE.md).

## Stack

Riverpod, GoRouter, Dio, Freezed, json_serializable, flutter_secure_storage, shared_preferences (non-sensitive flags only), intl, flutter_cashfree_pg_sdk (Cashfree checkout), image_picker (profile photo), file_picker (verification documents, chat attachments), web_socket_channel (chat realtime), livekit_client (video and audio calls) and url_launcher (support links, opening documents).

## Layout

```
lib/
  main.dart, app.dart      bootstrap: AppConfig + SharedPreferences → ProviderScope → MaterialApp.router;
                           re-checks the session when the app resumes
  core/
    config/                AppConfig from --dart-define (HTTPS enforced outside development)
    network/               Dio clients; AuthInterceptor (bearer token, single-flight refresh,
                           reports sessions the server ended)
    auth/                  UserRole, SessionUser, AuthState (freezed union), SessionEndReason
    router/                GoRouter + pure resolveRedirect() role guard
    storage/               TokenStorage (refresh token in Keychain/Keystore, access token in memory),
                           shared preferences
    errors/                ApiError, AppException mapping, describeError() user-facing text
    pagination/            Paged/PagedState and PagedNotifier (cursor lists, load more)
    format/ reference/     money, dates and times; ISO state and language names
    widgets/               skeletons, empty/error states, PagedListView, banners, responsive helpers
    theme/ constants/
  features/
    auth/
      data/                AuthRepository (/auth/*, /me), API models
      domain/              input validation and phone normalisation
      application/         AuthController (session), AuthFlowController (OTP flows), TokenRefresher
      presentation/        splash, login, register, OTP, details, forgot/reset password,
                           access restricted
    onboarding/            introduction, shown at every launch while signed out
    client/                client routes, Search filters state, the tab shell (bar / rail)
    home/                  client home and lawyer dashboard
    lawyer/                lawyer routes; LawyerRepository (/lawyer/*); onboarding, verification,
                           documents, profile sections, services, pricing, availability, bookings,
                           earnings, reviews
    catalog/               categories and services from the API; categories screen
    lawyers/               directory search, filters, lawyer card, profile, reviews
    bookings/              service → slot → confirm flow, bookings tabs, details, reschedule
    payments/              orders and verification, CheckoutGateway (Cashfree SDK), payment screen
    chat/                  booking chat: ChatRepository, ChatRealtime (WebSocket, reconnection),
                           ChatThread controller, chat and Messages screens
    documents/             booking documents: DocumentsRepository (presigned upload/download),
                           BookingDocuments controller, Documents screen
    consultation/          ConsultationRepository, CallController (reconnection), CallEngine
                           (LiveKit behind an interface), lobby and call screens
    profile/               account hub, profile editing and photo, settings, devices, support
```

## Client experience

| Screen | Route | API |
|---|---|---|
| Home | `/client` | `GET /categories`, `GET /bookings` (next active), `GET /lawyers?sort=recommended` |
| Legal categories | `/client/categories` | `GET /categories` |
| Lawyer search and filters | `/client/search` | `GET /lawyers` with filters, sort and cursor; `GET /services` for the service filter |
| Lawyer profile | `/client/lawyers/:id` | `GET /lawyers/:id`, `GET /lawyers/:id/reviews?limit=3` |
| Reviews | `/client/lawyers/:id/reviews` | `GET /lawyers/:id/reviews` (paginated) |
| Services | `/client/lawyers/:id/book` | `GET /lawyers/:id/services` |
| Date & time | `/client/lawyers/:id/book/:serviceId` | `GET /lawyers/:id/availability?service_id=&from=&days=14`; Continue → `POST /bookings` (holds the slot, idempotency key per time) |
| Booking summary & payment | `/client/bookings/:id/pay` (`?new=1` from the flow) | `GET /bookings/:id` (final amount), `POST /payments/orders` → Cashfree Web Checkout (`payment_session_id`) → `POST /payments/verify {order_id}` |
| Payment result | `/client/bookings/:id/payment-result?hint=` | `GET /bookings/:id`, polled while the server confirms |
| Bookings | `/client/bookings` | `GET /bookings` (Upcoming / Past, paginated) |
| Booking details | `/client/bookings/:id` | `GET /bookings/:id`, `POST …/cancel`, `POST …/reschedule` |
| Chat | `/client/bookings/:id/chat` | `GET /bookings/:id/conversation`, `/conversations/:id/messages` (history, `before`/`after`), `POST …/messages`, `POST …/read`, `POST …/attachments` → presigned PUT, `GET …/attachments/:doc/url`; live events over `/ws` |
| Messages | `/client/messages` | `GET /conversations`, `GET /conversations/unread` (badge in Account) |
| Documents | `/client/bookings/:id/documents` | `GET /bookings/:id/documents`; share: `POST /documents/upload-url` → presigned PUT → `POST /documents/:id/complete`; open: `GET /documents/:id/download-url`; `DELETE /documents/:id` (own files) |
| Consultation | `/client/bookings/:id/consultation` | `GET /bookings/:id/consultation`, `POST …/join` (LiveKit token), `POST …/leave`; refreshed every 20 s while open |
| Profile | `/client/account/profile` | `GET /me` (ETag), `PUT /me` (If-Match), `/me/avatar/*` |
| Settings | `/client/account/settings` | `PUT /me/notification-preferences`, `GET/PUT /notifications/preferences` (push per category), `/me/sessions`, `/auth/logout-all`, `/me/deletion-request` |
| Notifications | `/client/notifications` (bell on Home) | `GET /notifications` (paginated), `GET /notifications/unread-count`, `POST /notifications/read` |
| Support | `/client/account/support` | Contact channels from `SUPPORT_EMAIL` / `SUPPORT_PHONE` |

Prices always come from the server; the app sends only the service and the slot. Checkout opens through `CheckoutGateway` with the `payment_session_id` and environment the server returned. Whatever the SDK callback says (success, failure, cancel), the app then asks the server, which checks the order with Cashfree; a success callback is never treated as proof. The app never marks anything paid and never holds a Cashfree secret.

**Booking flow:** Lawyer profile → Service → Date → Slot → Summary → Payment → Result.
- **Hold:** continuing from the time screen holds the slot for 15 minutes.
- **Summary:** shows that booking's server price, fees and total.
- **Result:** after checkout the result screen reads the booking from the server and `resolveOutcome()` decides what to show; the checkout callback is only a hint.
  - **Success:** only when the server shows the booking paid.
  - **Success callback not yet confirmed by the server:** "Confirming", polled every 3 seconds; offline is never shown as a failure.
  - **Failed or cancelled:** the hold stays, so the user can try again or pick another time.
  - **Expired or timed out:** a new time must be chosen.
  - **Paid after expiry:** refunded.
- **Leaving early:** leaving the summary of a fresh hold asks before releasing the time.

Failures are shown with "Try again" (automatic provider retries are disabled). Lists use skeletons while loading, explain empty results, support pull-to-refresh and load more pages on scroll. On screens 840 px and wider the tabs move to a navigation rail and results flow into columns.

## Lawyer experience

A LAWYER lands on `/lawyer` with Dashboard, Bookings, Earnings and Account tabs.

| Screen | Route | API |
|---|---|---|
| Dashboard | `/lawyer` | `GET /lawyer/onboarding`; once approved also `GET /bookings` (today, upcoming, requests) and `GET /lawyer/earnings?limit=1` |
| Onboarding | `/lawyer/onboarding` | `GET /lawyer/onboarding` |
| Verification | `/lawyer/verification` | `GET /lawyer/verification`, `POST /lawyer/verification/submit` |
| Documents | `/lawyer/documents` | `/lawyer/documents`, `…/upload-url` → presigned PUT → `…/complete`, `…/{id}/download-url` |
| Profile and sections | `/lawyer/profile`, `/lawyer/profile/{personal,professional,bar-enrolment,jurisdiction,office,consultation-types}` | `GET /lawyer/profile`, `PUT /lawyer/profile/{section}` |
| Practice areas, Languages | `/lawyer/practice-areas`, `/lawyer/languages` | `GET /categories`, `PUT /lawyer/profile/practice-areas` and `/languages` |
| Services, Pricing | `/lawyer/services`, `/lawyer/pricing` | `/lawyer/services`, `GET /services` (templates), `POST /lawyer/pricing/preview`, `PUT /lawyer/pricing` |
| Availability | `/lawyer/availability` | `/lawyer/availability` (settings, rules, dates, blocks) |
| Bookings, Booking details | `/lawyer/bookings`, `/lawyer/bookings/:id` | `GET /bookings` (Requests / Upcoming / Past), `GET /bookings/:id`, `POST …/{accept,reject,start,complete,cancel,reschedule}` |
| Chat, Messages | `/lawyer/bookings/:id/chat`, `/lawyer/messages` | as for clients |
| Documents | `/lawyer/bookings/:id/documents` | as for clients |
| Consultation | `/lawyer/bookings/:id/consultation` | as for clients, plus `POST …/end`; joining starts the consultation |
| Earnings, Transactions, Payouts | `/lawyer/earnings`, `/lawyer/transactions`, `/lawyer/payouts` | `GET /lawyer/earnings` (balances and totals from the ledger), `GET /lawyer/transactions`, `GET /lawyer/payouts` |
| Reviews | `/lawyer/reviews` | `GET /lawyers/:id/reviews` (once verified) |
| Notifications | `/lawyer/notifications` (bell on the dashboard) | as for clients |
| Settings, Support | `/lawyer/settings`, `/lawyer/support` | as for clients |

- **Before approval:** the dashboard shows verification progress, the steps left and the next action. Bookings, Earnings and Transactions show "available once you are verified" and request nothing. The server enforces the same rule: unverified lawyers are not listed and cannot be booked.
- **Locks:** each step's `editable` flag from `/lawyer/onboarding` locks its editor, for example while in review or when a change would need re-verification. The screen says why.
- **Actions:** booking actions come from the server's `allowed_actions`. Declining and cancelling need a reason.
- **Earnings:** earnings are computed by the server from bookings, net of commission at each booking's rate ([BOOKINGS.md §9](../docs/BOOKINGS.md#9-lawyer-earnings-read-only)). The app does no money arithmetic.
- **Documents:** they go straight to private storage through a presigned URL, never through the API, and are opened through five-minute links.

## Chat

Rules, API and protocol: [docs/CHAT.md](../docs/CHAT.md).

- **Sending is REST:** messages are posted, never sent over the socket. Each message shows at once as pending, with a random `client_message_id`. "Retry" sends the same ID again, so a retry after a lost response never duplicates it. An attachment is uploaded once and its `document_id` kept for retries.
- **Live updates:** `ChatRealtime` (`features/chat/realtime`) holds one socket while a chat or the Messages screen is open.
  - It authenticates with its first frame (never the URL) and pings every 25 s.
  - It treats 70 s of silence as a dead connection.
  - It re-authenticates before the token expires and reconnects with backoff (1 s doubling to 30 s, with jitter), or at once when the app returns to the foreground.
  - Close code 4002 refreshes the token and reconnects. 4001, 4003, 4004 and 4005 stop it.
  - After every reconnect, each open chat fetches `?after=<newest message id>`, so nothing is missed.
- **Read receipts:** messages from the other side are marked read while the chat is open. "Seen" shows under your newest message the other side has read.
- **Tests:** `socketConnectorProvider` is replaceable. Tests use `FakeSocketServer` (`test/helpers/chat_fixtures.dart`) to script frames and close codes. Elsewhere the socket never connects, so no test touches the network.

## Consultations

Rules and API: [docs/CONSULTATIONS.md](../docs/CONSULTATIONS.md). The server decides who can join and when; the app shows `can_join` and `join_blocked_reason`.

- **Calls** go through `CallEngine`, with `LiveKitCallEngine` in production. The app only ever receives a token for one room, never the LiveKit key or secret.
- **Reconnection:** the SDK resumes brief losses. `CallController` rejoins lost connections with a fresh token, up to 4 attempts with growing delays, then offers "Join" again. A closed window, a closed room or a second device stop it with an explanation.
- **Tests:** `callEngineFactoryProvider` is replaceable; `test/features/consultation` scripts connection failures with a fake engine.
- **Local calls:** `docker compose --profile consultation up -d` runs LiveKit, then set `LIVEKIT_URL`, `LIVEKIT_API_KEY` and `LIVEKIT_API_SECRET` in `backend/.env`. On a device or emulator the LiveKit URL must be reachable from it, so the compose defaults (localhost only) need adjusting for that.

## Authentication

| Flow | Screens | API |
|---|---|---|
| Launch | Splash | `POST /auth/refresh` (rotates), `GET /me` |
| Sign in with password | Login | `POST /auth/login` (phone or email) |
| Sign in with SMS code | Login → OTP | `POST /auth/otp/send` (LOGIN) → `/auth/otp/verify` → `/auth/login/otp` |
| Register | Register (account type, phone) → OTP → Details | `POST /auth/otp/send` (REGISTER) → `/auth/otp/verify` → `/auth/register/client` or `/auth/register/lawyer` |
| Reset password | Forgot → OTP → Reset → Login | `POST /auth/password/forgot` → `/auth/otp/verify` (PASSWORD_RESET) → `/auth/password/reset` |
| Sign out | Account menu | `POST /auth/logout`, then local tokens are deleted |

**Tokens.**
- **Storage:** the refresh token lives only in secure storage (iOS Keychain, Android Keystore). The access token lives only in memory, and verification tokens are held only for the flow that needs them.
- **Logging:** nothing logs request or response bodies or headers.
- **Rotation:** refresh tokens rotate. The new one is persisted before use, and concurrent refreshes share one request, because presenting a rotated token again revokes the whole session on the server.

**Session end.** The sign-in screen explains why the user was signed out:

| Situation | Result |
|---|---|
| `TOKEN_EXPIRED` on any request | Refreshed once and retried transparently |
| Refresh token rejected | Signed out: "Session expired" |
| `SESSION_REVOKED` | Signed out: "Signed out" (another device or a password change) |
| `ACCOUNT_SUSPENDED` | Signed out: "Account suspended" |
| Offline, timeout or 5xx | The session is kept and the error is shown with a retry. At launch the splash screen keeps the tokens and offers "Try again". |

**Roles.** The app routes by the roles the server returns. It never sends a role and never authorizes anything itself.
- CLIENT goes to `/client/*` and LAWYER to `/lawyer/*`; each is kept inside its own tree.
- Staff accounts (ADMIN, SUPER_ADMIN, SUPPORT) are refused by the server at sign-in (`MFA_REQUIRED`). If staff roles ever appear, the app ends the server session and shows the access-restricted screen.

## Run

```bash
flutter pub get
dart run build_runner build --force-jit
flutter run --dart-define-from-file=env/dev.json
```

`env/dev.json` points at `http://10.0.2.2:8080`, which is the host machine as seen from the Android emulator. Use your machine's LAN IP for a physical device. Staging and production values are injected by CI. Never put secrets in these files, because anything compiled into an app can be extracted.

In development the API writes SMS codes to its log (`DEVELOPMENT ONLY: OTP code … dev_otp_code=123456`) instead of sending them.

`--force-jit` is required with the current SDK. build_runner's default AOT mode fails on a dependency that uses native build hooks.

After running build_runner, run `dart format --line-length 100 lib`. Code generators write 80-column code, and the committed generated files are formatted at the project width of 100. CI checks both.

## Checks

```bash
dart format --line-length 100 lib test test_live integration_test
flutter analyze
flutter test
flutter test integration_test -d flutter-tester   # headless, as CI runs it
flutter test integration_test -d emulator-5554    # on an emulator or device
```

`flutter test` runs unit and widget tests. The widget tests drive the real router, screens, controllers, repository and interceptor against a fake HTTP transport (`test/helpers/fake_api.dart`).

`integration_test/` runs whole user journeys through the app: registration to a confirmed booking, a lawyer's document upload and submission, a failed payment, cancellations and refunds, and another user's booking. Only the network and Cashfree checkout are scripted. On an emulator or device it exercises the real engine and plugins (secure storage, preferences). See [docs/TESTING.md](../docs/TESTING.md).

`test_live/` runs the same code against a real development API on `localhost:8080`, reading SMS codes from the API log:
- `auth_live_test.dart` takes about a minute because of the 30-second resend cooldown.
- `client_live_test.dart` registers a client and parses every client read and account call with the app's models. Lawyer details and availability are checked only when the database has an approved lawyer.

```bash
# from backend/: start the API with its log in a file
go run ./cmd/api > /tmp/api.log 2>&1 &
# from frontend/:
LA_API_LOG=/tmp/api.log flutter test test_live
```

Optional build settings (`--dart-define`): `SUPPORT_EMAIL` and `SUPPORT_PHONE` show contact channels on the Support screen; each is hidden when not set.

Push notifications (docs/NOTIFICATIONS.md) need `FIREBASE_API_KEY`, `FIREBASE_PROJECT_ID`, `FIREBASE_SENDER_ID` and `FIREBASE_ANDROID_APP_ID` or `FIREBASE_IOS_APP_ID` from the Firebase console. They identify the project and are not secrets. Without them the app runs without push; the inbox still works. At sign-in the app asks for permission and registers its token; a foreground message shows a banner, and tapping any notification opens the screen it refers to. iOS also needs the Push Notifications capability and an APNs key in Firebase, set up in Xcode.

**Platform notes.**
- **Android:** release builds declare `INTERNET`; cleartext HTTP is allowed only in debug builds (for the local API); app backups are disabled because the app holds a refresh token.
- **iOS:** declares a photo-library usage description for the profile photo.
- **Payments:** Cashfree checkout runs on Android and iOS (iOS 13+; UPI app schemes are declared in `Info.plist`, and `upi://pay` intent queries in `AndroidManifest.xml`); on other platforms the Payment screen says so.
