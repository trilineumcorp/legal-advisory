# Legal Advisory — Product Requirements

Status: **v1 (Phase 1 — design; structure updated in Phase 2)**
Last updated: 2026-10-08

---

## 1. Vision

A trusted marketplace where people in India can find a **verified** lawyer, understand their expertise and fees up front, book a consultation for a specific time, pay securely, consult by video/audio/chat, share documents privately, and leave an honest review.

## 2. Goals and non-goals

### Goals (v1)
- Clients can go from search to a paid, confirmed consultation in under 3 minutes.
- Only admin-verified lawyers are discoverable.
- Zero double bookings; zero client-controlled pricing.
- Payments, refunds and lawyer earnings are fully traceable.
- Legal documents are private by default and every access is logged.

### Non-goals (v1)
- Multi-currency or international payments (INR only).
- Law-firm accounts with multiple lawyers under one entity (future).
- Subscription plans, retainer agreements, case management.
- Pre-booking free chat / lead marketplace.
- AI legal advice.
- Web client for end users (mobile only; admin is web).

## 3. Personas and roles

| Role | Surface | Description |
|---|---|---|
| CLIENT | Flutter app | Individual seeking legal advice. |
| LAWYER | Flutter app | Advocate enrolled with a State Bar Council, offering consultations. |
| SUPPORT | Admin web | Handles tickets, views bookings/payments read-only, can escalate. No financial actions or role management. |
| ADMIN | Admin web | Operates the platform: verifications, catalogue, moderation, refunds within limits. |
| SUPER_ADMIN | Admin web | Everything, including admin user management, roles/permissions, platform settings, unlimited refunds. |

Permissions are granular (see SECURITY §Authorization); roles are bundles of permissions.

## 4. Functional requirements

Priority: **P0** = launch blocker, **P1** = launch target, **P2** = post-launch.

### 4.1 Client

| ID | Feature | Requirement | Pri |
|---|---|---|---|
| C-01 | Registration | Register with mobile number (OTP) and name; optional email. Accept Terms + Privacy Policy (versioned consent recorded). | P0 |
| C-02 | Login | Phone OTP login. Optional email + password login. | P0 |
| C-03 | OTP | 6-digit OTP, 5-minute expiry, max 5 verify attempts, resend cooldown 30 s, max sends per phone/IP per hour. | P0 |
| C-04 | Profile | Name, photo, email, city/state, preferred languages. Completion required before first booking (name + city minimum). | P0 |
| C-05 | Legal categories | Browse hierarchical categories (e.g. Family → Divorce). Admin-managed with icons. | P0 |
| C-06 | Lawyer discovery | Home: featured categories, top-rated lawyers near me, recently viewed. | P1 |
| C-07 | Search | Free-text over lawyer name, practice areas, services, city; typo-tolerant. | P0 |
| C-08 | Filters | Category, city/distance, language, price range, experience years, rating, consultation mode, availability (today / this week), gender (optional). Sort: relevance, rating, price, experience, next available. | P0 |
| C-09 | Lawyer profile | Photo, name, verified badge, enrolment state, experience, practice areas, languages, courts, bio, office location (map), services with prices/durations, rating summary, reviews. | P0 |
| C-10 | Services | Each service: name, description, mode (video/audio/chat/in-person), duration, price (server-defined). | P0 |
| C-11 | Availability | Pick a date; see available slots in client's local timezone, computed by the server. | P0 |
| C-12 | Booking | Select service + slot → booking created with a 15-minute payment hold; brief description of the matter (optional, max 2000 chars). | P0 |
| C-13 | Payments | Cashfree checkout (UPI, cards, netbanking, wallets). Price breakdown shown from server. Booking confirmed only on backend-confirmed capture. | P0 |
| C-14 | Booking history | Upcoming / past / cancelled lists; detail with status timeline, payment and refund info. | P0 |
| C-15 | Consultation | Join video/audio call 10 minutes before start; in-call chat; reconnect support; ends at scheduled end + grace. | P0 |
| C-16 | Chat | Per-booking conversation with the lawyer, available from confirmation until 7 days after completion (configurable). Text + document attachments. | P1 |
| C-17 | Documents | Upload documents to a booking (PDF, JPG, PNG, DOCX; ≤ 20 MB each); view documents shared by lawyer. | P1 |
| C-18 | Notifications | Push + in-app inbox: booking confirmed, reminders (24 h, 1 h, 10 min), lawyer declined/cancelled, refund updates, new message, review reminder. Preferences per channel. | P0 |
| C-19 | Ratings/reviews | 1–5 stars + optional text, only for own COMPLETED booking, one per booking, editable within 7 days. Report a review. | P1 |
| C-20 | Cancellation | Client may cancel CONFIRMED bookings; refund amount computed by server from the cancellation policy and shown before confirming. | P0 |
| C-21 | Refund status | Refund status & ETA on booking detail (INITIATED, PROCESSED, FAILED). | P0 |
| C-22 | Support | Create ticket (optionally linked to a booking), message thread, status. FAQ links. | P1 |
| C-23 | Settings | Notification preferences, language, logout, logout all devices, legal docs. | P1 |
| C-24 | Account deletion | In-app deletion request; blocked while upcoming bookings exist; PII anonymised after grace period (30 days), financial records retained per law. | P0 (store requirement) |

### 4.2 Lawyer

| ID | Feature | Requirement | Pri |
|---|---|---|---|
| L-01 | Registration | Phone OTP + email (verified) + name. Selects "I'm a lawyer". | P0 |
| L-02 | Professional onboarding | Multi-step wizard, resumable: personal details, Bar Council enrolment number + State Bar Council + enrolment date, practice courts, experience, education, office address (Maps place picker), bio. | P0 |
| L-03 | Verification | Upload: Bar Council ID / Certificate of Enrolment, government ID, (optional) Certificate of Practice, photo. Submit for review. See status, rejection reasons, resubmit. | P0 |
| L-04 | Professional profile | Edit public profile; changes to regulated fields (enrolment details, name) require re-verification. | P0 |
| L-05 | Practice areas | Select up to N categories (default 10) from catalogue; mark primary. | P0 |
| L-06 | Languages | Select spoken languages from master list. | P0 |
| L-07 | Services | Create services from admin-defined templates (legal_services) or custom within a category; mode, duration (15/30/45/60 min), description, active toggle. | P0 |
| L-08 | Pricing | Price per service within admin-set min/max bounds per service template. | P0 |
| L-09 | Availability | Weekly recurring schedule in own timezone; date overrides (blocked days, extra hours); buffer between bookings; minimum notice; booking horizon (e.g. 30 days). | P0 |
| L-10 | Bookings | Upcoming / past lists; detail; decline a confirmed booking with reason (full refund to client, counts against reliability score); mark complete; report client no-show. | P0 |
| L-11 | Consultation | Join call; same window rules as client. | P0 |
| L-12 | Chat | Per-booking chat with client. | P1 |
| L-13 | Documents | View client-shared documents; share documents with client within booking. | P1 |
| L-14 | Reviews | View reviews; respond publicly once per review; report abusive reviews. | P1 |
| L-15 | Earnings | Totals: pending, available, paid out; per-booking breakdown (gross, commission, taxes, net). | P0 |
| L-16 | Transactions | Ledger-derived transaction list with filters and export (CSV). | P1 |
| L-17 | Payouts | Add/verify bank account (penny-drop if supported); payout history and status. | P0 |
| L-18 | Notifications | New booking, cancellation, reminders, verification result, payout processed, new review, new message. | P0 |
| L-19 | Settings | Notifications, pause accepting bookings (vacation mode), logout, account deletion request (blocked with upcoming bookings / unsettled balance). | P1 |

### 4.3 Admin console

| ID | Feature | Requirement | Pri |
|---|---|---|---|
| A-01 | Dashboard | KPIs: GMV, bookings (by status), conversion, new users, pending verifications, open tickets, refund rate, payment failures, webhook lag. Date range filter. | P0 |
| A-02 | User management | Search/filter users; view profile, bookings, payments; suspend/unsuspend; force logout; process deletion requests. | P0 |
| A-03 | Lawyer management | Lawyer list with verification state; view full profile; suspend; feature/unfeature; edit visibility. | P0 |
| A-04 | Lawyer verification | Queue (FIFO with SLA timer); assign to self; view documents (audited); checklist; approve / reject / request changes with reason. | P0 |
| A-05 | Categories | CRUD hierarchical categories, icon, ordering, active flag. | P0 |
| A-06 | Services | CRUD service templates with min/max price bounds and allowed durations/modes. | P0 |
| A-07 | Bookings | Search/filter; status timeline; admin cancel with reason; resolve disputes. | P0 |
| A-08 | Payments | Payment list, details, raw provider events (sanitised), reconciliation status. | P0 |
| A-09 | Refunds | Initiate full/partial refund (bounded by permission & threshold), status tracking, retry failed. | P0 |
| A-10 | Reviews | Moderation queue for reported reviews; hide/restore with reason. | P1 |
| A-11 | Documents | Metadata view; content access only with reason (audited); quarantine management. | P1 |
| A-12 | Notifications | Templates management; broadcast to segments (P2); delivery logs. | P1 |
| A-13 | Support | Ticket queue, assignment, internal notes, replies, SLA, status changes. | P0 |
| A-14 | Reports | Financial (GMV, commission, refunds, payouts), operational (bookings, cancellations, no-shows), CSV export. | P1 |
| A-15 | Settings | Commission rate, payment hold duration, cancellation policy, chat window, payout schedule, feature flags. SUPER_ADMIN only for financial settings. | P0 |
| A-16 | Audit logs | Searchable, read-only log of all privileged and security-relevant actions. | P0 |
| A-17 | Admin users | Invite admin (email), assign roles, deactivate, reset MFA. SUPER_ADMIN only. | P0 |
| A-18 | Roles & permissions | View roles and their permissions; SUPER_ADMIN can create custom roles from the fixed permission set. | P1 |
| A-19 | Payouts | Review payout batch, approve, mark paid/failed, export. | P0 |

## 5. Business rules

### 5.1 Booking
- BR-B1: A lawyer cannot have two active bookings with overlapping time ranges (including buffer). Active = PENDING_PAYMENT (unexpired), CONFIRMED, IN_PROGRESS.
- BR-B2: Booking price = lawyer service price at booking time (snapshot), computed by the server. Client-sent amounts are ignored.
- BR-B3: Payment hold = 15 minutes (configurable). Unpaid bookings expire and release the slot.
- BR-B4: Minimum notice = lawyer-configured (default 2 h); horizon = lawyer-configured (default 30 days).
- BR-B5: A client cannot hold more than 3 PENDING_PAYMENT bookings at once (abuse prevention).
- BR-B6: A client cannot book themselves (if a lawyer also has a client account in future).
- BR-B7: Booking auto-completes 2 hours after scheduled end if not disputed and both parties joined; otherwise flagged for no-show handling.

### 5.2 Cancellation & refunds (default policy — **requires business confirmation**)
| Who / when | Refund to client |
|---|---|
| Client cancels ≥ 24 h before start | 100 % |
| Client cancels 2–24 h before start | 50 % |
| Client cancels < 2 h before start | 0 % |
| Lawyer declines/cancels any time | 100 % |
| Lawyer no-show (verified by session events) | 100 % |
| Client no-show | 0 % |
| Platform/technical failure | 100 % |

Refunds go to the original payment method via Cashfree. Gateway fees on refunds are absorbed by the platform (decision pending).

### 5.3 Earnings
- Platform commission: configurable percentage (default placeholder 15 %, **requires business confirmation**).
- Lawyer earnings move from *pending* to *available* after booking COMPLETED + 48 h dispute window.
- Payouts weekly for available balance ≥ ₹500 (configurable).

### 5.4 Reviews
- Only the client of a COMPLETED booking may review; exactly one review per booking (DB-enforced).
- Review window: 30 days after completion.
- Reviews are visible immediately; reported reviews remain visible until moderation unless auto-hidden by threshold (3 reports).
- Rating summary = average of visible reviews; displayed only when ≥ 3 reviews.

### 5.5 Verification
- Lawyer is searchable only when: verification APPROVED, account active, ≥ 1 active service, availability configured, not in vacation mode.

## 6. Non-functional requirements

| Area | Requirement |
|---|---|
| Availability | 99.9 % monthly for API (excluding planned maintenance). |
| Performance | p95 < 300 ms read APIs, < 800 ms booking create; app cold start < 3 s on mid-range Android. |
| Scale (launch) | 50k clients, 2k lawyers, 1k bookings/day; architecture should scale 10× without redesign. |
| Security | See [SECURITY.md](SECURITY.md); OWASP ASVS L2 target. |
| Privacy | Compliance with India's Digital Personal Data Protection Act 2023 (consent, purpose limitation, deletion, breach notification). |
| Accessibility | WCAG 2.1 AA for admin; Flutter semantics labels, dynamic text sizes, contrast. |
| Platforms | Android 8+ (API 26), iOS 15+. |
| Localisation | English at launch; i18n-ready. |
| Auditability | All money movement and privileged actions traceable to an actor and time. |
| Backups | RPO ≤ 5 min (PITR), RTO ≤ 4 h. |

## 7. Out-of-scope integrations (v1)
- In-person appointment check-in, calendar sync (Google/Outlook) — P2.
- E-invoicing / GST invoices generation — **needs decision** (likely required for platform fee).

## 8. Open product questions
Tracked in the root README → "Decisions requiring attention".
