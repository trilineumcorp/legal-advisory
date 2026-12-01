BEGIN;

DROP INDEX IF EXISTS ix_reviews_visible_created;
DROP INDEX IF EXISTS ix_lawyer_status_events_action;
DROP INDEX IF EXISTS ix_refresh_tokens_issued;
DROP INDEX IF EXISTS ix_refunds_processed;
DROP INDEX IF EXISTS ix_consultation_sessions_ended;
DROP INDEX IF EXISTS ix_bookings_started_at;
DROP INDEX IF EXISTS ix_bookings_ended_early;
DROP INDEX IF EXISTS ix_bookings_completed_at;
DROP INDEX IF EXISTS ix_bookings_paid_at;

COMMIT;
