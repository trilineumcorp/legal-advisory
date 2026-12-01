# Notifications

Status: **Implemented in Phase 21.** Code: `backend/internal/notifications`, `backend/pkg/notify`, `backend/pkg/fcm`, migration `000024_notifications_push`, `frontend/lib/features/notifications`. Endpoints are in `backend/api/openapi.yaml`.

## How it works

1. A module changes something (a booking is accepted, a payment captured) and, **in the same transaction**, calls `notify.Notifier.Notify` with an event type, a recipient and at most a booking ID.
2. The notifications module writes the inbox row and, if the user allows push for that kind of event, one queued delivery per active device. A rolled-back change leaves no notification; a committed one always has its row.
3. A background dispatcher (every 5 s) claims due deliveries with `FOR UPDATE SKIP LOCKED` and a 2-minute lease, and sends them through the FCM HTTP v1 API. Several API instances can run it. A crash mid-send can repeat a push; it cannot lose one.

Without `FCM_SERVICE_ACCOUNT_JSON` (development only; required elsewhere) nothing is queued and the inbox still works.

## Events

| Type | Who | When | Opens |
|---|---|---|---|
| `BOOKING_CREATED` | client | a booking is held | booking |
| `NEW_BOOKING` | lawyer | it is paid | booking |
| `PAYMENT_SUCCESS` / `PAYMENT_FAILED` | client | Cashfree reports it (once per payment) | booking |
| `BOOKING_CONFIRMED` | client | the lawyer accepts | booking |
| `BOOKING_REJECTED` | client | the lawyer, or the deadline, rejects it | booking |
| `BOOKING_RESCHEDULED` | the other party (both if the system) | a new time is proposed, accepted, declined, withdrawn or lapses | booking |
| `BOOKING_REMINDER` | both | 24 h, 1 h and 10 min before an accepted booking | booking |
| `CONSULTATION_STARTED` | client | the consultation starts | consultation |
| `CONSULTATION_COMPLETED` | both | it completes | booking |
| `REFUND_PROCESSED` | client | Cashfree processes a refund | booking |
| `REVIEW_REMINDER` | client | a day after completion, if not reviewed | review form |
| `NEW_REVIEW` | lawyer | a review is written | reviews |
| `VERIFICATION_UPDATE` | lawyer | verification is approved, rejected or needs information | verification |
| `PAYOUT_UPDATE` | lawyer | a payout completes, fails or is reversed (Phase 22) | payouts |

Webhook replays and overlapping sweeps cannot notify twice: such events carry a dedupe key, unique per user.

## Nothing sensitive in a push

Push text reaches lock screens, Google and Apple. So:

- **Text is fixed per type** (`internal/notifications/templates.go`), e.g. "Booking confirmed / Your lawyer has confirmed your booking." `notify.Event` has no field for text, so no caller can put a name, service, practice area, amount, reason or review in a push. A unit test checks every template; an integration test plants all of these and searches every push sent.
- **Data holds IDs only:** `type`, `notification_id` and, where relevant, `booking_id`. The app builds the route itself from these (a payload can never choose a path), and the screen it opens loads through the API, which answers 404 for anything that is not the caller's.
- **Tokens** are never returned, logged or stored in delivery errors; only error codes are.

## Devices

- `POST /devices` registers or refreshes a token, at sign-in and on every token refresh. A token moves to whoever registered it last; a new token from the same install (`device_id`) replaces the old one.
- A device belongs to the session that registered it. Signing out, signing out everywhere, a password change, reuse detection and suspension all end sessions, and that stops their devices in the same transaction. Pushes already queued for a device that has since moved to another user are dropped, never sent.
- The app also deletes its token when signing out, which covers signing out offline.
- FCM's `UNREGISTERED` removes the device. Temporary failures retry with backoff, up to 5 attempts. A push past its useful life (1 h for reminders and start notices, 24 h otherwise) is dropped.

## Preferences

The master switch is `push` in `/me/notification-preferences` (Phase 7). `GET/PUT /notifications/preferences` turns push on or off per category: bookings, reminders, payments, consultations, reviews, account. The inbox keeps everything regardless. The app shows the categories that apply to clients or to lawyers.

## The app

- **Foreground:** an in-app banner with a "View" action, and the badge and inbox refresh.
- **Background:** the system shows the notification; a tap opens the screen.
- **Terminated:** the launching notification opens once the session is restored, or after signing in.
- **Inbox:** `/client/notifications` and `/lawyer/notifications`, with an unread badge on the home screen bell and "mark all read".

Firebase settings are build-time values (`FIREBASE_API_KEY`, `FIREBASE_PROJECT_ID`, `FIREBASE_SENDER_ID`, `FIREBASE_ANDROID_APP_ID`, `FIREBASE_IOS_APP_ID`); they identify the project and are not secrets. Without them the app runs without push.

## Not done or not verified

- **Not run on a device.** Push was tested against a fake FCM server and with widget tests; real Android and iOS delivery is unverified.
- **iOS** needs the Push Notifications capability and an APNs key uploaded to Firebase, set in Xcode on a Mac. `remote-notification` background mode is set.
- **Android** uses FCM's default channel; a custom high-importance channel needs `flutter_local_notifications`.
- **firebase_messaging 17** deprecates `getToken` in favour of installation IDs. The app keeps the token API, which the server's HTTP v1 sends use, until both can be moved and tested together.
- **Not in the requested events:** booking cancellations, new chat messages and shared documents, and a review being hidden. Each is one `Notify` call; see DEVELOPMENT_PLAN Phase 26.
- **Retention:** notifications and delivery rows are kept until the retention decision (D-12).
- **Email and SMS** are not sent yet.
