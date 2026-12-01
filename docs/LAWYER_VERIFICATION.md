# Lawyer verification

A lawyer on Legal Advisory can be found and booked only after staff have checked their application. Staff review it in the admin console's **Verification** page. This document covers the review page, the decisions staff can make, what each one records, and what each status means for bookings. Phase 24 added the review page, the status history and suspension of applicants. Onboarding and the first version of the workflow came in Phase 7.

## 1. Statuses

| Status | Meaning | Visible and bookable |
|---|---|---|
| DRAFT | Onboarding in progress. | No |
| SUBMITTED | Waiting for a reviewer. | No |
| UNDER_REVIEW | A reviewer has taken it. | No |
| MORE_INFORMATION_REQUIRED | The lawyer must update the application and resubmit. | No |
| APPROVED | Verified. | Yes, while accepting bookings and offering a service |
| REJECTED | Not verified. The lawyer may correct the application and resubmit. | No |
| SUSPENDED | Blocked by staff. The lawyer cannot resubmit until reinstated. | No |

The allowed changes are enforced twice, in the application and by a database trigger:

```
DRAFT ─┐
MORE_INFORMATION_REQUIRED ─┼─▶ SUBMITTED ─▶ UNDER_REVIEW ─┬─▶ APPROVED
REJECTED ─┘                                             ├─▶ MORE_INFORMATION_REQUIRED
                                                        └─▶ REJECTED

APPROVED, SUBMITTED, UNDER_REVIEW, MORE_INFORMATION_REQUIRED, REJECTED ─▶ SUSPENDED
SUSPENDED ─▶ the status it came from (an open review counts as REJECTED)
```

## 2. The review page

The page is `/verifications/{id}` in the console, served by `GET /admin/verifications/{id}` and requiring `lawyer.verify`.

**Main column**
- **Personal information:** name and gender as submitted, plus the account's email, phone, status and join date.
- **Professional information:** headline, bio, experience, education, languages, consultation types, states and courts of practice, and office.
- **Enrolment information:** Bar Council, enrolment number and date, and years since enrolment. A warning appears when the stated experience is longer than the time since enrolment.
- **Practice areas,** with the primary one marked.
- **Documents:** type, size and upload time. Opening a document asks for a reason, is audited and gives a link valid for 5 minutes.
- **Application:** the services, fees and weekly availability submitted.

**Side column**
- **Verification status:** this attempt's status and the lawyer's current status, the reviewer and dates, the message to the lawyer, internal notes, and the checklist once the attempt is decided.
- **Actions:** only those the viewer may take now. The API checks again whatever the page shows.
- **Submission history:** every attempt with its outcome; the page says when it shows an older attempt.
- **Status history:** every change, newest first.

The application shown is a snapshot taken at submission. If the lawyer has changed their profile since, the page still shows what was reviewed.

## 3. Actions

| Action | Endpoint | Permission | Allowed from | Reason |
|---|---|---|---|---|
| Start review | `POST /admin/verifications/{id}/start-review` | `lawyer.verify` | SUBMITTED | None |
| Approve | `POST /admin/verifications/{id}/approve` | `lawyer.verify`, assigned reviewer or super admin | UNDER_REVIEW | Optional internal note; the four checklist items are required |
| Request more information | `POST /admin/verifications/{id}/request-information` | as Approve | UNDER_REVIEW | Required (10+ characters), shown to the lawyer |
| Reject | `POST /admin/verifications/{id}/reject` | as Approve | UNDER_REVIEW | Required (10+ characters), shown to the lawyer |
| Suspend | `POST /admin/lawyers/{id}/suspend` | `lawyer.manage`, plus `lawyer.verify` if a review is open | APPROVED, SUBMITTED, UNDER_REVIEW, MORE_INFORMATION_REQUIRED, REJECTED | Required (10+ characters), staff only |
| Reinstate | `POST /admin/lawyers/{id}/reinstate` | `lawyer.manage` | SUSPENDED | Required (10+ characters), staff only |

By default, ADMIN and SUPER_ADMIN hold `lawyer.verify` and `lawyer.manage`; SUPPORT holds neither.

**Every action** runs in one database transaction that:
1. locks the lawyer's profile and the attempt;
2. checks the transition (an invalid one returns `409 INVALID_STATUS_TRANSITION`);
3. changes the status;
4. writes a `lawyer_status_events` row with the action, `from_status`, `to_status`, actor type and ID, reason and time;
5. writes an audit entry (`lawyer.verification.*`, `lawyer.suspended`, `lawyer.reinstated`) whose `changes` include `from` and `to`;
6. for every decision, suspension and reinstatement, notifies the lawyer with a generic push ("There is an update on your verification"). Starting a review sends nothing.

`lawyer_status_events` is append-only (a trigger refuses updates and deletes). Rows created by migration 000027 from earlier attempts and audit entries are marked `backfilled`; for those, the previous status of a submission is derived from the attempt before it.

**Suspending an applicant** closes their open review as REJECTED. The lawyer sees a neutral message ("This application was closed because the account was suspended. Please contact support."), and the staff reason goes into the internal notes and the history. Reinstating returns the lawyer to the status recorded in `lawyer_profiles.suspended_from`: APPROVED, MORE_INFORMATION_REQUIRED, or REJECTED.

## 4. Bookings

A lawyer who is not APPROVED cannot be booked:

| Check | Where | Response |
|---|---|---|
| New booking | `POST /bookings` (`IsDiscoverable`) | `422` "is not a bookable service" |
| Paying for a slot held before the change | `POST /payments/orders` (`IsApproved`) | `409 BOOKING_NOT_PAYABLE`; nothing is charged and the hold expires |
| Proposing or accepting a new time | `POST /bookings/{id}/reschedule` (`IsApproved`) | `409 LAWYER_UNAVAILABLE` |
| Public profile, search, slots | `publicPredicate` | Not shown |

**Existing paid bookings** are kept: the suspend response and the review page count the upcoming ones, and the dialog links to them. Cancelling and refunding them is a staff decision; a client can also dispute a booking after it ends ([SUPPORT.md](SUPPORT.md)).

**Known gap:** a payment already completed in Cashfree's checkout before the suspension can still be reported by its webhook. The booking then confirms, and staff see it among the upcoming bookings.

## 5. Tests

- `backend/tests/lawyer_admin_test.go` covers:
  - **Review and history:** the review payload, the full history and the audit entries.
  - **Permissions:** SUPPORT is refused.
  - **Immutability:** the history cannot be updated or deleted.
  - **Applicants:** suspension closes the open review, the lawyer cannot resubmit, and reinstatement returns them to REJECTED.
  - **Bookability:** no new booking, payment or reschedule for a suspended lawyer, and everything works again after reinstatement.
- `admin/src/lib/__tests__/verification.test.ts` covers which actions the page offers.
