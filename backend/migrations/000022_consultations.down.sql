BEGIN;

DROP TABLE consultation_events;
DROP FUNCTION forbid_consultation_event_edits();

DROP INDEX ix_consultation_sessions_review;
DROP INDEX ix_consultation_sessions_open;
DELETE FROM consultation_sessions WHERE provider <> 'LIVEKIT';
ALTER TABLE consultation_sessions
    DROP CONSTRAINT ck_consultation_sessions_review,
    DROP CONSTRAINT ck_consultation_sessions_review_reason,
    DROP CONSTRAINT ck_consultation_sessions_room_required,
    DROP CONSTRAINT ck_consultation_sessions_provider,
    DROP COLUMN review_flagged_at,
    DROP COLUMN review_reason,
    DROP COLUMN lawyer_participant_sid,
    DROP COLUMN client_participant_sid,
    DROP COLUMN lawyer_in_since,
    DROP COLUMN client_in_since;
ALTER TABLE consultation_sessions ALTER COLUMN room_name SET NOT NULL;
ALTER TABLE consultation_sessions ADD CONSTRAINT ck_consultation_sessions_provider CHECK (provider = 'LIVEKIT');

COMMIT;
