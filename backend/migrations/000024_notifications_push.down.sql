BEGIN;

DROP TABLE notification_preferences;

DROP INDEX ix_notification_deliveries_device;
DROP INDEX ix_notification_deliveries_queued;
CREATE INDEX ix_notification_deliveries_queued ON notification_deliveries (created_at) WHERE status = 'QUEUED';
ALTER TABLE notification_deliveries DROP COLUMN next_attempt_at;
ALTER TABLE notification_deliveries DROP COLUMN device_id;

DROP INDEX ix_notification_devices_user_device;
DROP INDEX ix_notification_devices_session;
ALTER TABLE notification_devices DROP COLUMN session_id;

CREATE INDEX ix_notifications_user_created ON notifications (user_id, created_at DESC);
DROP INDEX ix_notifications_user_page;
DROP INDEX ux_notifications_dedupe;
ALTER TABLE notifications DROP CONSTRAINT ck_notifications_dedupe_key;
ALTER TABLE notifications DROP COLUMN dedupe_key;

COMMIT;
