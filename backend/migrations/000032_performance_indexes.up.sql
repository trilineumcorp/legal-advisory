BEGIN;

-- 000032_performance_indexes: indexes for the slow admin searches found by
-- the performance pass (docs/PERFORMANCE.md), measured on 300,000 bookings,
-- 120,000 users and 1,000,000 audit entries.

-- Booking search by reference (`reference ILIKE '%…%'`): 283 ms -> ~1 ms.
CREATE INDEX ix_bookings_reference_trgm ON bookings USING gin (reference gin_trgm_ops);

-- User search matches name, email or phone (ILIKE '%…%'). The name already
-- had a trigram index; without the other two the OR scanned every user.
CREATE INDEX ix_users_email_trgm ON users USING gin ((email::text) gin_trgm_ops);
CREATE INDEX ix_users_phone_trgm ON users USING gin (phone_e164 gin_trgm_ops);

-- The audit log filters by an action or its prefix (`action LIKE 'booking.%'`).
-- A btree in the database's linguistic collation cannot serve a prefix
-- LIKE; in the "C" collation it can (the query uses the same collation).
DROP INDEX ix_audit_logs_action;
CREATE INDEX ix_audit_logs_action ON audit_logs ((action COLLATE "C"), occurred_at DESC);

COMMIT;
