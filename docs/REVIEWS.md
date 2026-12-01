# Ratings and reviews

Status: **Implemented in Phase 20.** Code: `backend/internal/reviews`, migration `000023_review_ratings`, `frontend/lib/features/reviews`, `admin/src/app/(console)/reviews`. Endpoints are in `backend/api/openapi.yaml`.

## Rules

| Rule | Value | Enforced by |
|---|---|---|
| Who can review | The client of the booking; anyone else gets 404 | API, and a composite foreign key to the booking's parties |
| When | The booking is paid and `COMPLETED` | API and trigger |
| How long | 30 days after completion | API |
| How many | One per booking | Unique index `ux_reviews_booking` |
| Ratings | Overall, professionalism, communication and timeliness, each 1 to 5 and all required | API and `CHECK` constraints |
| Comment | Optional, up to 2000 characters, control and invisible formatting characters removed | API and `CHECK` |
| Editing | The author, for 7 days, while it is visible and has no open reports | API; a trigger freezes ratings and text after the window |
| Reporting | The lawyer reviewed, or a client with a completed consultation; once each | API and `UNIQUE (review_id, reporter_id)` |
| Auto-hide | 3 open reports hide the review until a moderator decides | API, in one transaction with the review locked |

## Preventing fake reviews

- **A review needs a real, paid consultation.** The reviewer and lawyer come from the booking, never from the request. A booking's client must be a `CLIENT` account, so lawyers cannot book themselves. The migration's trigger also refuses a self-review as a second check; the account rule means no test can reach it through normal data.
- **The record cannot be rewritten.** The trigger refuses changes to a review's booking, client, lawyer, creation time and edit deadline, even from SQL. After the edit window it also refuses changes to ratings and non-empty text.
- **Reports cannot be used as a weapon.** Other lawyers and accounts without a completed consultation cannot report, so competitors and throwaway accounts cannot hide a review. The response never reveals how many reports exist.
- **Reports cannot be dodged.** A review with an open report, or under moderation, cannot be edited. One report can therefore freeze a review's text until a moderator decides.
- **A cleared review stays up.** Restoring a review dismisses its open reports, and the same people cannot report it again.
- **Moderators see evidence.** The detail view shows attendance and how many reviews this client has written of this lawyer.

Attendance is evidence, not a condition. A client whose lawyer never appeared must still be able to say so, and in-person consultations may have no attendance record. `POST /bookings/{id}/complete` does not require attendance either, so a lawyer and a colluding client could complete a paid booking with no consultation. That still costs them the booking price and fee, and the moderator can see the missing attendance.

## Aggregation

`GET /lawyers/{id}/reviews` returns the average, total, count per star and the average of each aspect, computed from visible reviews, with keyset pagination. `lawyer_profiles.rating_avg` and `rating_count` follow visible reviews through the existing trigger, including edits, hiding and restoring. The directory shows a rating only from `minReviewsForRating` reviews.

Reviewers are never identified publicly: every review reads "Verified client". Moderators can see who wrote it.

## Moderation

Needs `review.moderate`. `GET /admin/reviews` defaults to the queue (hidden pending review, or with open reports); `?status=VISIBLE|HIDDEN|ALL` shows others. `POST /admin/reviews/{id}/moderate` takes `HIDE` or `RESTORE` with a required reason:

| Action | Review | Open reports |
|---|---|---|
| `HIDE` | `HIDDEN` | `ACTIONED` |
| `RESTORE` | `VISIBLE` | `DISMISSED` |

Audit log actions: `review.created`, `review.edited`, `review.reported`, `review.auto_hidden`, `review.hidden`, `review.restored`. Comment text and report details are not copied into the audit log.

## Not included

- **Lawyer responses** (`POST /reviews/{id}/response`) were not part of this phase. The column and the display exist; nothing writes them yet. See DEVELOPMENT_PLAN Phase 27.
- **Staff sign-in.** The moderation pages are complete, but staff cannot sign in to the console until MFA sign-in ships. The API is tested with directly issued staff tokens.
- **Notifying people** of a hidden review or a report's outcome (Phase 28). Lawyers are notified of new reviews and clients reminded to review (Phase 21).
- **Deleting a review.** Nothing sets `DELETED` yet; account deletion will (Phase 28).
