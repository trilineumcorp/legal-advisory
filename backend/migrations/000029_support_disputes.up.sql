-- 000029_support_disputes: support tickets for clients and lawyers (new
-- categories and statuses, attachments, an activity timeline) and booking
-- disputes. Owning module: support. Also lets a completed booking be
-- refunded after a dispute (bookings).

BEGIN;

-- ---------------------------------------------------------------------------
-- Ticket categories and statuses.
-- ---------------------------------------------------------------------------
DROP INDEX ix_support_tickets_assignee;
DROP INDEX ix_support_tickets_queue;
ALTER TABLE support_tickets
    DROP CONSTRAINT ck_support_tickets_status,
    DROP CONSTRAINT ck_support_tickets_category;
UPDATE support_tickets SET status = CASE status
    WHEN 'PENDING_CUSTOMER' THEN 'WAITING_FOR_USER'
    WHEN 'PENDING_INTERNAL' THEN 'IN_PROGRESS'
    ELSE status END;
UPDATE support_tickets SET category = CASE category
    WHEN 'ACCOUNT' THEN 'OTHER'
    WHEN 'LAWYER_CONDUCT' THEN 'LAWYER'
    WHEN 'VERIFICATION' THEN 'LAWYER'
    WHEN 'DISPUTE' THEN 'BOOKING'
    ELSE category END;
ALTER TABLE support_tickets
    ADD CONSTRAINT ck_support_tickets_status CHECK (status IN ('OPEN', 'IN_PROGRESS', 'WAITING_FOR_USER', 'RESOLVED', 'CLOSED')),
    ADD CONSTRAINT ck_support_tickets_category CHECK (category IN ('BOOKING', 'PAYMENT', 'REFUND', 'LAWYER', 'TECHNICAL', 'OTHER')),
    -- The requester's side of the marketplace when the ticket was opened.
    ADD COLUMN requester_type text NOT NULL DEFAULT 'CLIENT',
    -- Last message or status change; used to close resolved tickets.
    ADD COLUMN last_activity_at timestamptz NOT NULL DEFAULT now(),
    ADD CONSTRAINT ck_support_tickets_requester_type CHECK (requester_type IN ('CLIENT', 'LAWYER'));
UPDATE support_tickets t SET requester_type = 'LAWYER'
  FROM users u WHERE u.id = t.requester_id AND u.account_type = 'LAWYER';
UPDATE support_tickets SET last_activity_at = updated_at;

CREATE INDEX ix_support_tickets_assignee ON support_tickets (assigned_to, updated_at DESC)
    WHERE status IN ('OPEN', 'IN_PROGRESS', 'WAITING_FOR_USER');
CREATE INDEX ix_support_tickets_queue ON support_tickets (priority, sla_due_at)
    WHERE status IN ('OPEN', 'IN_PROGRESS', 'WAITING_FOR_USER');
CREATE INDEX ix_support_tickets_resolved ON support_tickets (last_activity_at) WHERE status = 'RESOLVED';

-- ---------------------------------------------------------------------------
-- Messages: who wrote them, and attachments. A message may be only files.
-- ---------------------------------------------------------------------------
ALTER TABLE support_ticket_messages
    ADD COLUMN author_type text NOT NULL DEFAULT 'STAFF',
    DROP CONSTRAINT ck_support_ticket_messages_body,
    ADD CONSTRAINT ck_support_ticket_messages_body CHECK (length(body) <= 10000),
    ADD CONSTRAINT ck_support_ticket_messages_author_type CHECK (author_type IN ('REQUESTER', 'STAFF', 'SYSTEM')),
    ADD CONSTRAINT ck_support_ticket_messages_internal CHECK (NOT is_internal_note OR author_type = 'STAFF');
UPDATE support_ticket_messages m SET author_type = 'REQUESTER'
  FROM support_tickets t WHERE t.id = m.ticket_id AND m.author_id = t.requester_id;

CREATE TABLE support_ticket_attachments (
    message_id  uuid NOT NULL REFERENCES support_ticket_messages (id) ON DELETE RESTRICT,
    document_id uuid NOT NULL REFERENCES documents (id) ON DELETE RESTRICT,
    PRIMARY KEY (message_id, document_id),
    CONSTRAINT ux_support_ticket_attachments_document UNIQUE (document_id)
);

-- ---------------------------------------------------------------------------
-- Activity timeline: every action on a ticket or its dispute. Append-only.
-- ---------------------------------------------------------------------------
CREATE TABLE support_ticket_events (
    id          uuid        PRIMARY KEY,
    ticket_id   uuid        NOT NULL REFERENCES support_tickets (id) ON DELETE RESTRICT,
    actor_type  text        NOT NULL,
    actor_id    uuid        REFERENCES users (id) ON DELETE SET NULL,
    action      text        NOT NULL,
    from_value  text,
    to_value    text,
    -- Internal events (notes, assignment) are shown to staff only.
    internal    boolean     NOT NULL DEFAULT false,
    created_at  timestamptz NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT ck_support_ticket_events_actor CHECK (
        actor_type IN ('REQUESTER', 'LAWYER', 'STAFF', 'SYSTEM') AND (actor_type = 'SYSTEM' OR actor_id IS NOT NULL)),
    CONSTRAINT ck_support_ticket_events_action CHECK (action IN (
        'CREATED', 'REPLIED', 'NOTE_ADDED', 'FILE_ATTACHED', 'STATUS_CHANGED', 'ASSIGNED', 'PRIORITY_CHANGED',
        'DISPUTE_OPENED', 'DISPUTE_LAWYER_RESPONDED', 'DISPUTE_REVIEW_STARTED', 'DISPUTE_RESOLVED', 'DISPUTE_WITHDRAWN')),
    CONSTRAINT ck_support_ticket_events_values CHECK (
        (from_value IS NULL OR length(from_value) <= 200) AND (to_value IS NULL OR length(to_value) <= 200))
);
CREATE INDEX ix_support_ticket_events_ticket ON support_ticket_events (ticket_id, created_at, id);
SELECT attach_append_only_trigger('support_ticket_events');

INSERT INTO support_ticket_events (id, ticket_id, actor_type, actor_id, action, to_value, created_at)
SELECT gen_random_uuid(), t.id, 'REQUESTER', t.requester_id, 'CREATED', t.status, t.created_at FROM support_tickets t;

-- ---------------------------------------------------------------------------
-- Booking disputes. One per booking, each with its support ticket.
-- ---------------------------------------------------------------------------
CREATE TABLE booking_disputes (
    id                  uuid        PRIMARY KEY,
    booking_id          uuid        NOT NULL REFERENCES bookings (id) ON DELETE RESTRICT,
    ticket_id           uuid        NOT NULL REFERENCES support_tickets (id) ON DELETE RESTRICT,
    raised_by           uuid        NOT NULL REFERENCES users (id) ON DELETE RESTRICT,
    reason              text        NOT NULL,
    description         text        NOT NULL,
    requested_outcome   text        NOT NULL,
    status              text        NOT NULL DEFAULT 'OPEN',
    lawyer_response     text,
    lawyer_responded_at timestamptz,
    outcome             text,
    refund_amount       bigint      NOT NULL DEFAULT 0,
    resolution          text,
    decided_by          uuid        REFERENCES users (id) ON DELETE RESTRICT,
    decided_at          timestamptz,
    created_at          timestamptz NOT NULL DEFAULT now(),
    updated_at          timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT ux_booking_disputes_booking UNIQUE (booking_id),
    CONSTRAINT ux_booking_disputes_ticket UNIQUE (ticket_id),
    CONSTRAINT ck_booking_disputes_reason CHECK (reason IN (
        'LAWYER_NO_SHOW', 'CONSULTATION_NOT_DELIVERED', 'QUALITY', 'TECHNICAL_PROBLEM', 'BILLING', 'CONDUCT', 'OTHER')),
    CONSTRAINT ck_booking_disputes_description CHECK (length(btrim(description)) BETWEEN 20 AND 5000),
    CONSTRAINT ck_booking_disputes_requested CHECK (requested_outcome IN ('FULL_REFUND', 'PARTIAL_REFUND', 'OTHER')),
    CONSTRAINT ck_booking_disputes_status CHECK (status IN ('OPEN', 'UNDER_REVIEW', 'RESOLVED', 'WITHDRAWN')),
    CONSTRAINT ck_booking_disputes_outcome CHECK (outcome IS NULL OR outcome IN ('REFUND_FULL', 'REFUND_PARTIAL', 'NO_REFUND')),
    CONSTRAINT ck_booking_disputes_decided CHECK (
        (status = 'RESOLVED') = (outcome IS NOT NULL AND decided_at IS NOT NULL AND decided_by IS NOT NULL AND resolution IS NOT NULL)),
    CONSTRAINT ck_booking_disputes_refund CHECK (
        refund_amount >= 0 AND (outcome IS NOT NULL OR refund_amount = 0)
        AND (outcome IS NULL OR (outcome = 'NO_REFUND') = (refund_amount = 0))),
    CONSTRAINT ck_booking_disputes_resolution CHECK (resolution IS NULL OR length(btrim(resolution)) BETWEEN 10 AND 2000),
    CONSTRAINT ck_booking_disputes_response CHECK (
        (lawyer_response IS NULL) = (lawyer_responded_at IS NULL)
        AND (lawyer_response IS NULL OR length(btrim(lawyer_response)) BETWEEN 10 AND 5000))
);
CREATE INDEX ix_booking_disputes_open ON booking_disputes (created_at) WHERE status IN ('OPEN', 'UNDER_REVIEW');
CREATE TRIGGER trg_updated_at BEFORE UPDATE ON booking_disputes FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE FUNCTION booking_dispute_transition() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    IF NEW.status IS DISTINCT FROM OLD.status AND NOT ((OLD.status, NEW.status) IN (
        ('OPEN', 'UNDER_REVIEW'), ('OPEN', 'RESOLVED'), ('OPEN', 'WITHDRAWN'),
        ('UNDER_REVIEW', 'RESOLVED'), ('UNDER_REVIEW', 'WITHDRAWN'))) THEN
        RAISE EXCEPTION 'invalid dispute transition % -> %', OLD.status, NEW.status USING ERRCODE = 'check_violation';
    END IF;
    IF OLD.status IN ('RESOLVED', 'WITHDRAWN') AND ROW(NEW.*) IS DISTINCT FROM ROW(OLD.*) THEN
        RAISE EXCEPTION 'a closed dispute cannot change' USING ERRCODE = 'check_violation';
    END IF;
    IF (NEW.booking_id, NEW.ticket_id, NEW.raised_by, NEW.reason, NEW.description, NEW.requested_outcome, NEW.created_at)
       IS DISTINCT FROM
       (OLD.booking_id, OLD.ticket_id, OLD.raised_by, OLD.reason, OLD.description, OLD.requested_outcome, OLD.created_at) THEN
        RAISE EXCEPTION 'a dispute''s claim cannot change' USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_booking_disputes_transition BEFORE UPDATE ON booking_disputes
    FOR EACH ROW EXECUTE FUNCTION booking_dispute_transition();

-- ---------------------------------------------------------------------------
-- Bookings: a completed booking can be refunded when a dispute decides so.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION booking_transition_allowed(from_status text, to_status text) RETURNS boolean
LANGUAGE sql IMMUTABLE AS $$
    SELECT (from_status, to_status) IN (
        ('PENDING', 'PAYMENT_PENDING'),
        ('PENDING', 'CONFIRMED'),
        ('PENDING', 'CANCELLED'),
        ('PENDING', 'REJECTED'),
        ('PAYMENT_PENDING', 'CONFIRMED'),
        ('PAYMENT_PENDING', 'PENDING'),
        ('PAYMENT_PENDING', 'CANCELLED'),
        ('PAYMENT_PENDING', 'REJECTED'),
        ('CONFIRMED', 'ACCEPTED'),
        ('CONFIRMED', 'REJECTED'),
        ('CONFIRMED', 'CANCELLED'),
        ('CONFIRMED', 'RESCHEDULE_REQUESTED'),
        ('ACCEPTED', 'IN_PROGRESS'),
        ('ACCEPTED', 'CANCELLED'),
        ('ACCEPTED', 'RESCHEDULE_REQUESTED'),
        ('ACCEPTED', 'NO_SHOW'),
        ('RESCHEDULE_REQUESTED', 'CONFIRMED'),
        ('RESCHEDULE_REQUESTED', 'ACCEPTED'),
        ('RESCHEDULE_REQUESTED', 'CANCELLED'),
        ('IN_PROGRESS', 'COMPLETED'),
        ('IN_PROGRESS', 'NO_SHOW'),
        ('COMPLETED', 'REFUND_PENDING'),
        ('REJECTED', 'REFUND_PENDING'),
        ('CANCELLED', 'REFUND_PENDING'),
        ('NO_SHOW', 'REFUND_PENDING'),
        ('REFUND_PENDING', 'REFUNDED')
    );
$$;

COMMIT;
