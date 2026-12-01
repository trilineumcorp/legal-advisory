-- 000027_lawyer_verification_admin: a status history for lawyers, and
-- suspension of applicants as well as approved lawyers. Owning module: lawyers.

BEGIN;

-- ---------------------------------------------------------------------------
-- Status history: one row per verification status change, written in the
-- transaction of the change. Append-only.
-- ---------------------------------------------------------------------------
CREATE TABLE lawyer_status_events (
    id              uuid        PRIMARY KEY,
    lawyer_id       uuid        NOT NULL REFERENCES lawyer_profiles (id),
    verification_id uuid        REFERENCES lawyer_verifications (id),
    action          text        NOT NULL,
    -- NULL only for backfilled rows whose earlier status is unknown.
    from_status     text,
    to_status       text        NOT NULL,
    actor_type      text        NOT NULL,
    actor_id        uuid        REFERENCES users (id),
    reason          text,
    occurred_at     timestamptz NOT NULL DEFAULT now(),
    -- Rebuilt by this migration from verification attempts and audit logs.
    backfilled      boolean     NOT NULL DEFAULT false,
    CONSTRAINT ck_lawyer_status_events_action CHECK (action IN (
        'SUBMITTED', 'REVIEW_STARTED', 'APPROVED', 'MORE_INFORMATION_REQUESTED', 'REJECTED', 'SUSPENDED', 'REINSTATED')),
    CONSTRAINT ck_lawyer_status_events_status CHECK (
        to_status IN ('SUBMITTED', 'UNDER_REVIEW', 'MORE_INFORMATION_REQUIRED', 'APPROVED', 'REJECTED', 'SUSPENDED')
        AND (from_status IS NULL OR from_status IN
            ('DRAFT', 'SUBMITTED', 'UNDER_REVIEW', 'MORE_INFORMATION_REQUIRED', 'APPROVED', 'REJECTED', 'SUSPENDED'))),
    CONSTRAINT ck_lawyer_status_events_from CHECK (backfilled OR from_status IS NOT NULL),
    CONSTRAINT ck_lawyer_status_events_actor CHECK (
        actor_type IN ('LAWYER', 'STAFF') AND (backfilled OR actor_id IS NOT NULL)),
    CONSTRAINT ck_lawyer_status_events_reason CHECK (reason IS NULL OR length(reason) BETWEEN 1 AND 2000)
);
CREATE INDEX ix_lawyer_status_events_lawyer ON lawyer_status_events (lawyer_id, occurred_at DESC, id DESC);
SELECT attach_append_only_trigger('lawyer_status_events');

-- Backfill: submissions (the status before each attempt is the outcome of the
-- previous one, or DRAFT), review starts and decisions.
INSERT INTO lawyer_status_events (id, lawyer_id, verification_id, action, from_status, to_status, actor_type, actor_id,
                                  reason, occurred_at, backfilled)
SELECT gen_random_uuid(), v.lawyer_id, v.id, 'SUBMITTED',
       COALESCE(lag(v.status) OVER (PARTITION BY v.lawyer_id ORDER BY v.attempt_no), 'DRAFT'),
       'SUBMITTED', 'LAWYER', lp.user_id, NULL, v.submitted_at, true
  FROM lawyer_verifications v JOIN lawyer_profiles lp ON lp.id = v.lawyer_id;

INSERT INTO lawyer_status_events (id, lawyer_id, verification_id, action, from_status, to_status, actor_type, actor_id,
                                  occurred_at, backfilled)
SELECT gen_random_uuid(), v.lawyer_id, v.id, 'REVIEW_STARTED', 'SUBMITTED', 'UNDER_REVIEW', 'STAFF', v.assigned_to,
       v.review_started_at, true
  FROM lawyer_verifications v WHERE v.review_started_at IS NOT NULL;

INSERT INTO lawyer_status_events (id, lawyer_id, verification_id, action, from_status, to_status, actor_type, actor_id,
                                  reason, occurred_at, backfilled)
SELECT gen_random_uuid(), v.lawyer_id, v.id,
       CASE v.status WHEN 'MORE_INFORMATION_REQUIRED' THEN 'MORE_INFORMATION_REQUESTED' ELSE v.status END,
       'UNDER_REVIEW', v.status, 'STAFF', v.decided_by, left(v.decision_reason, 2000), v.decided_at, true
  FROM lawyer_verifications v WHERE v.decided_at IS NOT NULL;

-- Suspensions and reinstatements so far were of approved lawyers.
INSERT INTO lawyer_status_events (id, lawyer_id, action, from_status, to_status, actor_type, actor_id, reason,
                                  occurred_at, backfilled)
SELECT gen_random_uuid(), a.resource_id,
       CASE a.action WHEN 'lawyer.suspended' THEN 'SUSPENDED' ELSE 'REINSTATED' END,
       CASE a.action WHEN 'lawyer.suspended' THEN 'APPROVED' ELSE 'SUSPENDED' END,
       CASE a.action WHEN 'lawyer.suspended' THEN 'SUSPENDED' ELSE 'APPROVED' END,
       'STAFF', a.actor_id, NULLIF(left(a.reason, 2000), ''), a.occurred_at, true
  FROM audit_logs a
 WHERE a.action IN ('lawyer.suspended', 'lawyer.reinstated') AND a.outcome = 'SUCCESS'
   AND EXISTS (SELECT 1 FROM lawyer_profiles lp WHERE lp.id = a.resource_id);

-- ---------------------------------------------------------------------------
-- Suspension of applicants. A suspended lawyer cannot resubmit; reinstating
-- returns them to the status they had (an open review is closed as REJECTED
-- when they are suspended).
-- ---------------------------------------------------------------------------
ALTER TABLE lawyer_profiles ADD COLUMN suspended_from text;
UPDATE lawyer_profiles SET suspended_from = 'APPROVED' WHERE verification_status = 'SUSPENDED';
ALTER TABLE lawyer_profiles
    ADD CONSTRAINT ck_lawyer_profiles_suspended_from CHECK (
        (verification_status = 'SUSPENDED') = (suspended_from IS NOT NULL)
        AND (suspended_from IS NULL OR suspended_from IN ('APPROVED', 'MORE_INFORMATION_REQUIRED', 'REJECTED'))),
    DROP CONSTRAINT ck_lawyer_profiles_verified_at,
    ADD CONSTRAINT ck_lawyer_profiles_verified_at CHECK (
        verified_at IS NOT NULL
        OR NOT (verification_status = 'APPROVED' OR (verification_status = 'SUSPENDED' AND suspended_from = 'APPROVED')));

CREATE OR REPLACE FUNCTION lawyer_verification_transition_allowed(from_status text, to_status text) RETURNS boolean
LANGUAGE sql IMMUTABLE AS $$
    SELECT (from_status, to_status) IN (
        ('DRAFT', 'SUBMITTED'),
        ('MORE_INFORMATION_REQUIRED', 'SUBMITTED'),
        ('REJECTED', 'SUBMITTED'),
        ('SUBMITTED', 'UNDER_REVIEW'),
        ('UNDER_REVIEW', 'APPROVED'),
        ('UNDER_REVIEW', 'REJECTED'),
        ('UNDER_REVIEW', 'MORE_INFORMATION_REQUIRED'),
        ('APPROVED', 'SUSPENDED'),
        ('SUBMITTED', 'SUSPENDED'),
        ('UNDER_REVIEW', 'SUSPENDED'),
        ('MORE_INFORMATION_REQUIRED', 'SUSPENDED'),
        ('REJECTED', 'SUSPENDED'),
        ('SUSPENDED', 'APPROVED'),
        ('SUSPENDED', 'MORE_INFORMATION_REQUIRED'),
        ('SUSPENDED', 'REJECTED')
    );
$$;

COMMIT;
