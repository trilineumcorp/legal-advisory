-- 000015_client_profile_details: structured address and avatar metadata for
-- client profiles; a session revocation reason for account deletion requests.
-- Owning modules: users (client_profiles), auth (refresh_tokens).

BEGIN;

ALTER TABLE client_profiles
    ADD COLUMN address_line1     text,
    ADD COLUMN address_line2     text,
    ADD COLUMN postal_code       text,
    ADD COLUMN country           char(2) NOT NULL DEFAULT 'IN',
    ADD COLUMN avatar_updated_at timestamptz,
    ADD CONSTRAINT ck_client_profiles_address_line1 CHECK (address_line1 IS NULL OR length(btrim(address_line1)) BETWEEN 1 AND 200),
    ADD CONSTRAINT ck_client_profiles_address_line2 CHECK (address_line2 IS NULL OR length(address_line2) <= 200),
    ADD CONSTRAINT ck_client_profiles_country CHECK (country ~ '^[A-Z]{2}$'),
    -- Indian PIN codes are six digits and never start with 0.
    ADD CONSTRAINT ck_client_profiles_postal_code CHECK (
        postal_code IS NULL
        OR (country = 'IN' AND postal_code ~ '^[1-9][0-9]{5}$')
        OR (country <> 'IN' AND postal_code ~ '^[A-Za-z0-9 -]{3,10}$')),
    -- A street address needs a city.
    ADD CONSTRAINT ck_client_profiles_address_city CHECK (address_line1 IS NULL OR city IS NOT NULL),
    ADD CONSTRAINT ck_client_profiles_avatar CHECK ((avatar_object_key IS NULL) = (avatar_updated_at IS NULL)),
    ADD CONSTRAINT ck_client_profiles_avatar_key CHECK (
        avatar_object_key IS NULL OR avatar_object_key ~ '^avatars/[0-9]{4}/[0-9]{2}/[0-9a-f-]{36}$');

-- Signing out everywhere when a user asks to delete their account.
ALTER TABLE refresh_tokens DROP CONSTRAINT ck_refresh_tokens_revoke_reason;
ALTER TABLE refresh_tokens ADD CONSTRAINT ck_refresh_tokens_revoke_reason CHECK (
    revoke_reason IS NULL OR revoke_reason IN
    ('LOGOUT', 'LOGOUT_ALL', 'REUSE_DETECTED', 'PASSWORD_CHANGE', 'ADMIN', 'ACCOUNT_SUSPENDED',
     'ACCOUNT_DELETED', 'ACCOUNT_DELETION_REQUESTED'));

COMMIT;
