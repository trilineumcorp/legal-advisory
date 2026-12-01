-- 000028_analytics_indexes: indexes for the admin analytics queries
-- (internal/analytics). Each analytics query filters one of these columns by
-- a date range and aggregates in the database; the partial indexes cover only
-- the rows that can match, and INCLUDE columns let most queries run as
-- index-only scans.
--
-- On a large production database, create these with CREATE INDEX
-- CONCURRENTLY before deploying (one statement at a time, outside a
-- transaction); this migration then finds them (IF NOT EXISTS).

BEGIN;

-- Bookings by payment time (bookings, revenue by booking, categories, lawyers).
CREATE INDEX IF NOT EXISTS ix_bookings_paid_at ON bookings (paid_at)
    INCLUDE (lawyer_id, lawyer_service_id, total_amount, completed_at)
    WHERE paid_at IS NOT NULL;

-- Completed consultations by completion time (completions, lawyer activity).
CREATE INDEX IF NOT EXISTS ix_bookings_completed_at ON bookings (completed_at)
    INCLUDE (lawyer_id) WHERE completed_at IS NOT NULL;

-- Paid bookings that ended early (cancelled or rejected), by when they ended.
CREATE INDEX IF NOT EXISTS ix_bookings_ended_early ON bookings ((COALESCE(cancelled_at, rejected_at)))
    INCLUDE (lawyer_id, cancelled_by_role)
    WHERE paid_at IS NOT NULL AND (cancelled_at IS NOT NULL OR rejected_at IS NOT NULL);

-- Consultations by start time.
CREATE INDEX IF NOT EXISTS ix_bookings_started_at ON bookings (started_at)
    INCLUDE (mode) WHERE started_at IS NOT NULL;

-- Video and audio sessions by end time (average length).
CREATE INDEX IF NOT EXISTS ix_consultation_sessions_ended ON consultation_sessions (ended_at)
    INCLUDE (total_client_seconds, total_lawyer_seconds)
    WHERE ended_at IS NOT NULL AND client_joined_at IS NOT NULL AND lawyer_joined_at IS NOT NULL;

-- Processed refunds by processing time.
CREATE INDEX IF NOT EXISTS ix_refunds_processed ON refunds (processed_at)
    INCLUDE (amount) WHERE status = 'PROCESSED';

-- Active users: sessions issued (sign-ins and token refreshes) by time.
CREATE INDEX IF NOT EXISTS ix_refresh_tokens_issued ON refresh_tokens (issued_at) INCLUDE (user_id);

-- Lawyers approved in a period.
CREATE INDEX IF NOT EXISTS ix_lawyer_status_events_action ON lawyer_status_events (action, occurred_at)
    INCLUDE (lawyer_id);

-- Reviews by creation time, visible ones only (average rating).
CREATE INDEX IF NOT EXISTS ix_reviews_visible_created ON reviews (created_at)
    INCLUDE (rating) WHERE status = 'VISIBLE';

COMMIT;
