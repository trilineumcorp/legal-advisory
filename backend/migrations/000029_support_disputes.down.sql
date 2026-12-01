BEGIN;

-- Bookings refunded after a dispute keep their status (REFUND_PENDING and
-- REFUNDED exist before this migration); only the new transition goes.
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
        ('REJECTED', 'REFUND_PENDING'),
        ('CANCELLED', 'REFUND_PENDING'),
        ('NO_SHOW', 'REFUND_PENDING'),
        ('REFUND_PENDING', 'REFUNDED')
    );
$$;

DROP TABLE booking_disputes;
DROP FUNCTION booking_dispute_transition();
DROP TABLE support_ticket_events;
DROP TABLE support_ticket_attachments;

ALTER TABLE support_ticket_messages
    DROP CONSTRAINT ck_support_ticket_messages_internal,
    DROP CONSTRAINT ck_support_ticket_messages_author_type,
    DROP CONSTRAINT ck_support_ticket_messages_body,
    DROP COLUMN author_type;
UPDATE support_ticket_messages SET body = '(attachment)' WHERE length(btrim(body)) = 0;
ALTER TABLE support_ticket_messages
    ADD CONSTRAINT ck_support_ticket_messages_body CHECK (length(btrim(body)) >= 1 AND length(btrim(body)) <= 10000);

DROP INDEX ix_support_tickets_resolved;
DROP INDEX ix_support_tickets_assignee;
DROP INDEX ix_support_tickets_queue;
ALTER TABLE support_tickets
    DROP CONSTRAINT ck_support_tickets_requester_type,
    DROP CONSTRAINT ck_support_tickets_status,
    DROP CONSTRAINT ck_support_tickets_category,
    DROP COLUMN requester_type,
    DROP COLUMN last_activity_at;
UPDATE support_tickets SET status = CASE status
    WHEN 'WAITING_FOR_USER' THEN 'PENDING_CUSTOMER'
    WHEN 'IN_PROGRESS' THEN 'PENDING_INTERNAL'
    ELSE status END;
UPDATE support_tickets SET category = CASE category WHEN 'LAWYER' THEN 'LAWYER_CONDUCT' ELSE category END;
ALTER TABLE support_tickets
    ADD CONSTRAINT ck_support_tickets_status CHECK (status IN ('OPEN', 'PENDING_CUSTOMER', 'PENDING_INTERNAL', 'RESOLVED', 'CLOSED')),
    ADD CONSTRAINT ck_support_tickets_category CHECK (category IN
        ('BOOKING', 'PAYMENT', 'REFUND', 'ACCOUNT', 'LAWYER_CONDUCT', 'VERIFICATION', 'TECHNICAL', 'DISPUTE', 'OTHER'));
CREATE INDEX ix_support_tickets_assignee ON support_tickets (assigned_to, updated_at DESC)
    WHERE status IN ('OPEN', 'PENDING_CUSTOMER', 'PENDING_INTERNAL');
CREATE INDEX ix_support_tickets_queue ON support_tickets (priority, sla_due_at)
    WHERE status IN ('OPEN', 'PENDING_CUSTOMER', 'PENDING_INTERNAL');

COMMIT;
