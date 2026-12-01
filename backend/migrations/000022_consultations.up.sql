-- 000022_consultations: consultation tracking for every mode.
-- Owning module: consultations (consultation_sessions, consultation_events).
-- Video and audio use a LiveKit room; chat and in-person consultations have no
-- room. Presence comes from signed LiveKit webhooks (rooms) or from the app
-- (chat, in-person check-in). docs/CONSULTATIONS.md.

BEGIN;

ALTER TABLE consultation_sessions DROP CONSTRAINT ck_consultation_sessions_provider;
ALTER TABLE consultation_sessions ALTER COLUMN room_name DROP NOT NULL;
ALTER TABLE consultation_sessions
    ADD COLUMN client_in_since        timestamptz,
    ADD COLUMN lawyer_in_since        timestamptz,
    ADD COLUMN client_participant_sid text,
    ADD COLUMN lawyer_participant_sid text,
    ADD COLUMN review_reason          text,
    ADD COLUMN review_flagged_at      timestamptz,
    ADD CONSTRAINT ck_consultation_sessions_provider CHECK (provider IN ('LIVEKIT', 'CHAT', 'IN_PERSON')),
    ADD CONSTRAINT ck_consultation_sessions_room_required CHECK ((provider = 'LIVEKIT') = (room_name IS NOT NULL)),
    ADD CONSTRAINT ck_consultation_sessions_review_reason CHECK (
        review_reason IS NULL OR review_reason IN ('CLIENT_ABSENT', 'LAWYER_ABSENT', 'BOTH_ABSENT')),
    ADD CONSTRAINT ck_consultation_sessions_review CHECK ((review_reason IS NULL) = (review_flagged_at IS NULL));
-- Sessions still to be closed by the sweep.
CREATE INDEX ix_consultation_sessions_open ON consultation_sessions (created_at) WHERE ended_at IS NULL;
-- Staff queue of consultations flagged for no-show handling.
CREATE INDEX ix_consultation_sessions_review ON consultation_sessions (review_flagged_at) WHERE review_reason IS NOT NULL;

-- What happened in a consultation, in order. Scheduled, started, completed and
-- cancelled come from the booking (booking_status_history); this records who
-- was there.
CREATE TABLE consultation_events (
    id          uuid PRIMARY KEY,
    session_id  uuid        NOT NULL REFERENCES consultation_sessions (id) ON DELETE RESTRICT,
    type        text        NOT NULL,
    role        text        NOT NULL,
    user_id     uuid        REFERENCES users (id) ON DELETE SET NULL,
    source      text        NOT NULL,
    -- LiveKit's event ID: a redelivered webhook is ignored.
    external_id text,
    occurred_at timestamptz NOT NULL,
    created_at  timestamptz NOT NULL DEFAULT now(),

    CONSTRAINT ck_consultation_events_type CHECK (type IN ('PARTICIPANT_JOINED', 'PARTICIPANT_LEFT', 'TOKEN_ISSUED')),
    CONSTRAINT ck_consultation_events_role CHECK (role IN ('CLIENT', 'LAWYER')),
    CONSTRAINT ck_consultation_events_source CHECK (source IN ('LIVEKIT', 'APP', 'SYSTEM'))
);
CREATE UNIQUE INDEX ux_consultation_events_external ON consultation_events (external_id) WHERE external_id IS NOT NULL;
CREATE INDEX ix_consultation_events_session ON consultation_events (session_id, occurred_at, id);

-- Attendance decides refunds, so the record is append-only: only user_id may
-- change, to NULL, when a user is anonymised.
CREATE FUNCTION forbid_consultation_event_edits() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    IF TG_OP = 'DELETE'
       OR (NEW.id, NEW.session_id, NEW.type, NEW.role, NEW.source, NEW.external_id, NEW.occurred_at, NEW.created_at)
          IS DISTINCT FROM
          (OLD.id, OLD.session_id, OLD.type, OLD.role, OLD.source, OLD.external_id, OLD.occurred_at, OLD.created_at)
       OR (NEW.user_id IS NOT NULL AND NEW.user_id IS DISTINCT FROM OLD.user_id) THEN
        RAISE EXCEPTION '% is append-only', TG_TABLE_NAME USING ERRCODE = 'insufficient_privilege';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_consultation_events_append_only
    BEFORE UPDATE OR DELETE ON consultation_events
    FOR EACH ROW EXECUTE FUNCTION forbid_consultation_event_edits();

COMMIT;
