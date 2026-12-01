-- 000009_support_documents_chat: support tickets, private documents, chat.
-- Owning modules: support (support_tickets, support_ticket_messages),
--                 documents (documents, document_access_logs),
--                 chat (conversations, conversation_participants, messages).
-- Grouped in one migration because documents and support reference each other.

BEGIN;

-- ---------------------------------------------------------------------------
-- support_tickets
-- ---------------------------------------------------------------------------
CREATE TABLE support_tickets (
    id                uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    reference         text        NOT NULL,
    requester_id      uuid        NOT NULL REFERENCES users (id) ON DELETE RESTRICT,
    booking_id        uuid        REFERENCES bookings (id) ON DELETE RESTRICT,
    category          text        NOT NULL,
    subject           text        NOT NULL,
    status            text        NOT NULL DEFAULT 'OPEN',
    priority          text        NOT NULL DEFAULT 'NORMAL',
    assigned_to       uuid        REFERENCES users (id) ON DELETE SET NULL,
    first_response_at timestamptz,
    sla_due_at        timestamptz,
    resolved_at       timestamptz,
    closed_at         timestamptz,
    created_at        timestamptz NOT NULL DEFAULT now(),
    updated_at        timestamptz NOT NULL DEFAULT now(),

    CONSTRAINT ux_support_tickets_reference UNIQUE (reference),
    CONSTRAINT ck_support_tickets_reference CHECK (reference ~ '^LA-ST-[0-9A-Z]{6,12}$'),
    CONSTRAINT ck_support_tickets_category CHECK (category IN
        ('BOOKING', 'PAYMENT', 'REFUND', 'ACCOUNT', 'LAWYER_CONDUCT', 'VERIFICATION', 'TECHNICAL', 'DISPUTE', 'OTHER')),
    CONSTRAINT ck_support_tickets_subject CHECK (length(btrim(subject)) BETWEEN 1 AND 200),
    CONSTRAINT ck_support_tickets_status CHECK (status IN ('OPEN', 'PENDING_CUSTOMER', 'PENDING_INTERNAL', 'RESOLVED', 'CLOSED')),
    CONSTRAINT ck_support_tickets_priority CHECK (priority IN ('LOW', 'NORMAL', 'HIGH', 'URGENT')),
    CONSTRAINT ck_support_tickets_resolved CHECK (status NOT IN ('RESOLVED', 'CLOSED') OR resolved_at IS NOT NULL),
    CONSTRAINT ck_support_tickets_closed CHECK (status <> 'CLOSED' OR closed_at IS NOT NULL)
);
-- "My tickets" in the app.
CREATE INDEX ix_support_tickets_requester ON support_tickets (requester_id, created_at DESC);
-- Support queue: open tickets by priority and SLA.
CREATE INDEX ix_support_tickets_queue ON support_tickets (priority, sla_due_at)
    WHERE status IN ('OPEN', 'PENDING_CUSTOMER', 'PENDING_INTERNAL');
CREATE INDEX ix_support_tickets_assignee ON support_tickets (assigned_to, updated_at DESC)
    WHERE status IN ('OPEN', 'PENDING_CUSTOMER', 'PENDING_INTERNAL');
CREATE INDEX ix_support_tickets_booking ON support_tickets (booking_id) WHERE booking_id IS NOT NULL;
SELECT attach_updated_at_trigger('support_tickets');

-- ---------------------------------------------------------------------------
-- documents: private files in S3; only metadata lives here.
-- ---------------------------------------------------------------------------
CREATE TABLE documents (
    id                uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    owner_id          uuid        NOT NULL REFERENCES users (id) ON DELETE RESTRICT,
    context           text        NOT NULL,
    booking_id        uuid        REFERENCES bookings (id) ON DELETE RESTRICT,
    support_ticket_id uuid        REFERENCES support_tickets (id) ON DELETE RESTRICT,
    object_key        text        NOT NULL,
    original_filename text        NOT NULL,
    mime_type         text        NOT NULL,
    size_bytes        bigint      NOT NULL,
    sha256            bytea,
    status            text        NOT NULL DEFAULT 'PENDING_UPLOAD',
    scan_result       text,
    retention_until   timestamptz,
    created_at        timestamptz NOT NULL DEFAULT now(),
    updated_at        timestamptz NOT NULL DEFAULT now(),
    deleted_at        timestamptz,

    CONSTRAINT ux_documents_object_key UNIQUE (object_key),
    CONSTRAINT ck_documents_object_key CHECK (object_key ~ '^[a-z0-9][a-z0-9/_-]*[a-z0-9]$'),
    CONSTRAINT ck_documents_context CHECK (context IN ('BOOKING', 'MESSAGE', 'SUPPORT_TICKET')),
    -- Every document belongs to exactly the context it declares.
    CONSTRAINT ck_documents_context_ref CHECK (
        (context IN ('BOOKING', 'MESSAGE') AND booking_id IS NOT NULL AND support_ticket_id IS NULL)
        OR (context = 'SUPPORT_TICKET' AND support_ticket_id IS NOT NULL)),
    CONSTRAINT ck_documents_filename CHECK (length(original_filename) BETWEEN 1 AND 255 AND original_filename !~ '[/\\]'),
    CONSTRAINT ck_documents_mime CHECK (mime_type IN (
        'application/pdf', 'image/jpeg', 'image/png',
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document')),
    CONSTRAINT ck_documents_size CHECK (size_bytes BETWEEN 1 AND 20971520),
    CONSTRAINT ck_documents_sha256 CHECK (sha256 IS NULL OR octet_length(sha256) = 32),
    CONSTRAINT ck_documents_status CHECK (status IN
        ('PENDING_UPLOAD', 'UPLOADED', 'SCANNING', 'AVAILABLE', 'QUARANTINED', 'DELETED')),
    CONSTRAINT ck_documents_deleted CHECK ((status = 'DELETED') = (deleted_at IS NOT NULL))
);
-- Booking document list.
CREATE INDEX ix_documents_booking ON documents (booking_id, created_at DESC) WHERE deleted_at IS NULL;
CREATE INDEX ix_documents_ticket ON documents (support_ticket_id) WHERE support_ticket_id IS NOT NULL;
CREATE INDEX ix_documents_owner ON documents (owner_id, created_at DESC);
-- Cleanup of abandoned uploads and stuck scans.
CREATE INDEX ix_documents_pending ON documents (created_at) WHERE status IN ('PENDING_UPLOAD', 'UPLOADED', 'SCANNING');
-- Retention job.
CREATE INDEX ix_documents_retention ON documents (retention_until) WHERE deleted_at IS NULL AND retention_until IS NOT NULL;
SELECT attach_updated_at_trigger('documents');

-- Append-only log of every presigned URL issued and every privileged view.
CREATE TABLE document_access_logs (
    id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    document_id uuid        NOT NULL REFERENCES documents (id) ON DELETE RESTRICT,
    actor_id    uuid        REFERENCES users (id) ON DELETE SET NULL,
    actor_role  text        NOT NULL,
    action      text        NOT NULL,
    reason      text,
    ip          inet,
    user_agent  text,
    created_at  timestamptz NOT NULL DEFAULT now(),

    CONSTRAINT ck_document_access_logs_role CHECK (actor_role IN ('CLIENT', 'LAWYER', 'ADMIN', 'SUPER_ADMIN', 'SUPPORT', 'SYSTEM')),
    CONSTRAINT ck_document_access_logs_action CHECK (action IN
        ('UPLOAD_URL_ISSUED', 'DOWNLOAD_URL_ISSUED', 'DELETED', 'ADMIN_VIEW', 'QUARANTINED')),
    -- Staff access to private documents always needs a justification.
    CONSTRAINT ck_document_access_logs_reason CHECK (
        actor_role NOT IN ('ADMIN', 'SUPER_ADMIN', 'SUPPORT') OR reason IS NOT NULL),
    CONSTRAINT ck_document_access_logs_reason_len CHECK (reason IS NULL OR length(reason) <= 1000),
    CONSTRAINT ck_document_access_logs_user_agent CHECK (user_agent IS NULL OR length(user_agent) <= 512)
);
CREATE INDEX ix_document_access_logs_document ON document_access_logs (document_id, created_at DESC);
CREATE INDEX ix_document_access_logs_actor ON document_access_logs (actor_id, created_at DESC);

-- Only actor_id may change (to NULL, when a user is anonymised); nothing may be deleted.
CREATE FUNCTION forbid_access_log_edits() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    IF TG_OP = 'DELETE'
       OR (NEW.id, NEW.document_id, NEW.actor_role, NEW.action, NEW.reason, NEW.ip, NEW.user_agent, NEW.created_at)
          IS DISTINCT FROM
          (OLD.id, OLD.document_id, OLD.actor_role, OLD.action, OLD.reason, OLD.ip, OLD.user_agent, OLD.created_at)
       OR (NEW.actor_id IS NOT NULL AND NEW.actor_id IS DISTINCT FROM OLD.actor_id) THEN
        RAISE EXCEPTION '% is append-only', TG_TABLE_NAME USING ERRCODE = 'insufficient_privilege';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_document_access_logs_append_only
    BEFORE UPDATE OR DELETE ON document_access_logs
    FOR EACH ROW EXECUTE FUNCTION forbid_access_log_edits();

CREATE TABLE support_ticket_messages (
    id               uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    ticket_id        uuid        NOT NULL REFERENCES support_tickets (id) ON DELETE RESTRICT,
    author_id        uuid        REFERENCES users (id) ON DELETE SET NULL,
    is_internal_note boolean     NOT NULL DEFAULT false,
    body             text        NOT NULL,
    document_id      uuid        REFERENCES documents (id) ON DELETE RESTRICT,
    created_at       timestamptz NOT NULL DEFAULT now(),

    CONSTRAINT ck_support_ticket_messages_body CHECK (length(btrim(body)) BETWEEN 1 AND 10000)
);
CREATE INDEX ix_support_ticket_messages_ticket ON support_ticket_messages (ticket_id, created_at);

-- ---------------------------------------------------------------------------
-- chat
-- ---------------------------------------------------------------------------
CREATE TABLE conversations (
    id              uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    booking_id      uuid        NOT NULL REFERENCES bookings (id) ON DELETE RESTRICT,
    type            text        NOT NULL DEFAULT 'BOOKING',
    status          text        NOT NULL DEFAULT 'OPEN',
    closes_at       timestamptz,
    last_message_at timestamptz,
    created_at      timestamptz NOT NULL DEFAULT now(),
    updated_at      timestamptz NOT NULL DEFAULT now(),

    CONSTRAINT ux_conversations_booking UNIQUE (booking_id),
    CONSTRAINT ck_conversations_type CHECK (type = 'BOOKING'),
    CONSTRAINT ck_conversations_status CHECK (status IN ('OPEN', 'READ_ONLY', 'CLOSED'))
);
-- Job that makes conversations read-only after the chat window.
CREATE INDEX ix_conversations_closing ON conversations (closes_at) WHERE status = 'OPEN' AND closes_at IS NOT NULL;
SELECT attach_updated_at_trigger('conversations');

CREATE TABLE conversation_participants (
    conversation_id      uuid        NOT NULL REFERENCES conversations (id) ON DELETE CASCADE,
    user_id              uuid        NOT NULL REFERENCES users (id) ON DELETE RESTRICT,
    role                 text        NOT NULL,
    last_read_message_id uuid,
    muted                boolean     NOT NULL DEFAULT false,
    joined_at            timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (conversation_id, user_id),
    CONSTRAINT ck_conversation_participants_role CHECK (role IN ('CLIENT', 'LAWYER'))
);
CREATE UNIQUE INDEX ux_conversation_participants_role ON conversation_participants (conversation_id, role);
-- Inbox: a user's conversations.
CREATE INDEX ix_conversation_participants_user ON conversation_participants (user_id);

CREATE TABLE messages (
    id                uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    conversation_id   uuid        NOT NULL REFERENCES conversations (id) ON DELETE RESTRICT,
    sender_id         uuid,
    kind              text        NOT NULL,
    -- Message text, envelope-encrypted by the application.
    body_enc          bytea,
    document_id       uuid        REFERENCES documents (id) ON DELETE RESTRICT,
    client_message_id text,
    edited_at         timestamptz,
    deleted_at        timestamptz,
    created_at        timestamptz NOT NULL DEFAULT now(),

    -- The sender must be a participant of the conversation.
    CONSTRAINT fk_messages_participant FOREIGN KEY (conversation_id, sender_id)
        REFERENCES conversation_participants (conversation_id, user_id) ON DELETE RESTRICT,
    CONSTRAINT ck_messages_kind CHECK (kind IN ('TEXT', 'DOCUMENT', 'SYSTEM')),
    CONSTRAINT ck_messages_sender CHECK ((kind = 'SYSTEM') = (sender_id IS NULL)),
    CONSTRAINT ck_messages_content CHECK (
        deleted_at IS NOT NULL
        OR (kind IN ('TEXT', 'SYSTEM') AND body_enc IS NOT NULL)
        OR (kind = 'DOCUMENT' AND document_id IS NOT NULL)),
    CONSTRAINT ck_messages_body_size CHECK (body_enc IS NULL OR octet_length(body_enc) <= 16384),
    CONSTRAINT ck_messages_client_id CHECK (
        client_message_id IS NULL OR length(client_message_id) BETWEEN 8 AND 64),
    CONSTRAINT ck_messages_client_id_required CHECK (kind = 'SYSTEM' OR client_message_id IS NOT NULL)
);
-- Idempotent sends.
CREATE UNIQUE INDEX ux_messages_client_message ON messages (conversation_id, sender_id, client_message_id)
    WHERE client_message_id IS NOT NULL;
-- Conversation history, newest first; UUIDv7 ids are time-ordered and serve as cursors.
CREATE INDEX ix_messages_conversation ON messages (conversation_id, created_at DESC, id DESC);
CREATE INDEX ix_messages_document ON messages (document_id) WHERE document_id IS NOT NULL;

COMMIT;
