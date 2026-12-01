-- Push notifications (docs/NOTIFICATIONS.md).
BEGIN;

-- The same event never notifies twice (webhook replays, overlapping sweeps).
ALTER TABLE notifications ADD COLUMN dedupe_key text;
ALTER TABLE notifications ADD CONSTRAINT ck_notifications_dedupe_key
    CHECK (dedupe_key IS NULL OR length(dedupe_key) BETWEEN 1 AND 200);
CREATE UNIQUE INDEX ux_notifications_dedupe ON notifications (user_id, dedupe_key) WHERE dedupe_key IS NOT NULL;
-- Inbox keyset pagination.
CREATE INDEX ix_notifications_user_page ON notifications (user_id, created_at DESC, id DESC);
DROP INDEX ix_notifications_user_created;

-- A device belongs to the session that registered it: ending that session
-- stops its pushes.
ALTER TABLE notification_devices ADD COLUMN session_id uuid;
CREATE INDEX ix_notification_devices_session ON notification_devices (session_id) WHERE revoked_at IS NULL;
CREATE INDEX ix_notification_devices_user_device ON notification_devices (user_id, device_id) WHERE revoked_at IS NULL AND device_id IS NOT NULL;

-- One delivery per device, so a retry repeats only the device that failed.
ALTER TABLE notification_deliveries ADD COLUMN device_id uuid REFERENCES notification_devices (id) ON DELETE CASCADE;
ALTER TABLE notification_deliveries ADD COLUMN next_attempt_at timestamptz NOT NULL DEFAULT now();
DROP INDEX ix_notification_deliveries_queued;
CREATE INDEX ix_notification_deliveries_queued ON notification_deliveries (next_attempt_at) WHERE status = 'QUEUED';
CREATE INDEX ix_notification_deliveries_device ON notification_deliveries (device_id) WHERE device_id IS NOT NULL;

-- Push by kind of event. No row means on. The master switch is
-- user_settings.notify_push (users module).
CREATE TABLE notification_preferences (
    user_id      uuid        NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    category     text        NOT NULL,
    push_enabled boolean     NOT NULL,
    created_at   timestamptz NOT NULL DEFAULT now(),
    updated_at   timestamptz NOT NULL DEFAULT now(),

    PRIMARY KEY (user_id, category),
    CONSTRAINT ck_notification_preferences_category
        CHECK (category IN ('BOOKINGS', 'REMINDERS', 'PAYMENTS', 'CONSULTATIONS', 'REVIEWS', 'ACCOUNT'))
);
SELECT attach_updated_at_trigger('notification_preferences');

COMMIT;
