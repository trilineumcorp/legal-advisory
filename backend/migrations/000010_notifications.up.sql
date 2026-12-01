-- 000010_notifications: in-app notifications, push devices, templates, deliveries.
-- Owning module: notifications.

BEGIN;

CREATE TABLE notifications (
    id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id    uuid        NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    type       text        NOT NULL,
    title      text        NOT NULL,
    body       text        NOT NULL,
    -- Deep-link parameters only; never sensitive content.
    data       jsonb       NOT NULL DEFAULT '{}',
    channels   text[]      NOT NULL DEFAULT '{IN_APP}',
    read_at    timestamptz,
    created_at timestamptz NOT NULL DEFAULT now(),

    CONSTRAINT ck_notifications_type CHECK (type ~ '^[A-Z][A-Z_]{2,63}$'),
    CONSTRAINT ck_notifications_title CHECK (length(btrim(title)) BETWEEN 1 AND 200),
    CONSTRAINT ck_notifications_body CHECK (length(body) <= 1000),
    CONSTRAINT ck_notifications_data CHECK (jsonb_typeof(data) = 'object'),
    CONSTRAINT ck_notifications_channels CHECK (
        cardinality(channels) > 0 AND channels <@ ARRAY['IN_APP', 'PUSH', 'EMAIL', 'SMS']::text[])
);
-- Inbox (newest first), unread badge, retention purge.
CREATE INDEX ix_notifications_user_created ON notifications (user_id, created_at DESC);
CREATE INDEX ix_notifications_user_unread ON notifications (user_id) WHERE read_at IS NULL;
CREATE INDEX ix_notifications_created ON notifications (created_at);

CREATE TABLE notification_devices (
    id           uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id      uuid        NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    platform     text        NOT NULL,
    fcm_token    text        NOT NULL,
    device_id    text,
    app_version  text,
    last_seen_at timestamptz NOT NULL DEFAULT now(),
    revoked_at   timestamptz,
    created_at   timestamptz NOT NULL DEFAULT now(),
    updated_at   timestamptz NOT NULL DEFAULT now(),

    -- A token identifies one app install; re-registration moves it to the new user.
    CONSTRAINT ux_notification_devices_token UNIQUE (fcm_token),
    CONSTRAINT ck_notification_devices_platform CHECK (platform IN ('ANDROID', 'IOS')),
    CONSTRAINT ck_notification_devices_token CHECK (length(fcm_token) BETWEEN 20 AND 4096),
    CONSTRAINT ck_notification_devices_device CHECK (device_id IS NULL OR length(device_id) <= 128),
    CONSTRAINT ck_notification_devices_app_version CHECK (app_version IS NULL OR length(app_version) <= 32)
);
-- Push fan-out to a user's active devices.
CREATE INDEX ix_notification_devices_user_active ON notification_devices (user_id) WHERE revoked_at IS NULL;
SELECT attach_updated_at_trigger('notification_devices');

CREATE TABLE notification_templates (
    id              uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    code            text        NOT NULL,
    channel         text        NOT NULL,
    locale          text        NOT NULL DEFAULT 'en-IN',
    subject         text,
    body            text        NOT NULL,
    -- Indian SMS regulations (DLT) require pre-registered template IDs.
    dlt_template_id text,
    version         integer     NOT NULL DEFAULT 1,
    is_active       boolean     NOT NULL DEFAULT true,
    created_at      timestamptz NOT NULL DEFAULT now(),
    updated_at      timestamptz NOT NULL DEFAULT now(),

    CONSTRAINT ux_notification_templates_version UNIQUE (code, channel, locale, version),
    CONSTRAINT ck_notification_templates_code CHECK (code ~ '^[A-Z][A-Z_]{2,63}$'),
    CONSTRAINT ck_notification_templates_channel CHECK (channel IN ('PUSH', 'EMAIL', 'SMS', 'IN_APP')),
    CONSTRAINT ck_notification_templates_locale CHECK (locale ~ '^[a-z]{2,3}(-[A-Z]{2})?$'),
    CONSTRAINT ck_notification_templates_subject CHECK (channel <> 'EMAIL' OR subject IS NOT NULL),
    CONSTRAINT ck_notification_templates_body CHECK (length(body) BETWEEN 1 AND 20000),
    CONSTRAINT ck_notification_templates_version CHECK (version >= 1)
);
-- Exactly one active version per code/channel/locale.
CREATE UNIQUE INDEX ux_notification_templates_active ON notification_templates (code, channel, locale) WHERE is_active;
SELECT attach_updated_at_trigger('notification_templates');

-- Delivery log. The recipient address is not stored, only the user.
CREATE TABLE notification_deliveries (
    id                  uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    notification_id     uuid        REFERENCES notifications (id) ON DELETE SET NULL,
    user_id             uuid        REFERENCES users (id) ON DELETE SET NULL,
    channel             text        NOT NULL,
    template_code       text,
    provider_message_id text,
    status              text        NOT NULL DEFAULT 'QUEUED',
    error               text,
    attempts            integer     NOT NULL DEFAULT 0,
    created_at          timestamptz NOT NULL DEFAULT now(),
    updated_at          timestamptz NOT NULL DEFAULT now(),

    CONSTRAINT ck_notification_deliveries_channel CHECK (channel IN ('PUSH', 'EMAIL', 'SMS')),
    CONSTRAINT ck_notification_deliveries_status CHECK (status IN ('QUEUED', 'SENT', 'DELIVERED', 'FAILED')),
    CONSTRAINT ck_notification_deliveries_attempts CHECK (attempts >= 0),
    CONSTRAINT ck_notification_deliveries_error CHECK (error IS NULL OR length(error) <= 2000)
);
CREATE INDEX ix_notification_deliveries_queued ON notification_deliveries (created_at) WHERE status = 'QUEUED';
CREATE INDEX ix_notification_deliveries_user ON notification_deliveries (user_id, created_at DESC);
-- Provider delivery receipts look up by provider id.
CREATE INDEX ix_notification_deliveries_provider ON notification_deliveries (provider_message_id) WHERE provider_message_id IS NOT NULL;
CREATE INDEX ix_notification_deliveries_notification ON notification_deliveries (notification_id) WHERE notification_id IS NOT NULL;
SELECT attach_updated_at_trigger('notification_deliveries');

COMMIT;
