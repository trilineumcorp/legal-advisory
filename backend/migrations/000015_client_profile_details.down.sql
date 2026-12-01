BEGIN;

UPDATE refresh_tokens SET revoke_reason = 'LOGOUT_ALL' WHERE revoke_reason = 'ACCOUNT_DELETION_REQUESTED';
ALTER TABLE refresh_tokens DROP CONSTRAINT ck_refresh_tokens_revoke_reason;
ALTER TABLE refresh_tokens ADD CONSTRAINT ck_refresh_tokens_revoke_reason CHECK (
    revoke_reason IS NULL OR revoke_reason IN
    ('LOGOUT', 'LOGOUT_ALL', 'REUSE_DETECTED', 'PASSWORD_CHANGE', 'ADMIN', 'ACCOUNT_SUSPENDED', 'ACCOUNT_DELETED'));

ALTER TABLE client_profiles
    DROP CONSTRAINT ck_client_profiles_avatar_key,
    DROP CONSTRAINT ck_client_profiles_avatar,
    DROP CONSTRAINT ck_client_profiles_address_city,
    DROP CONSTRAINT ck_client_profiles_postal_code,
    DROP CONSTRAINT ck_client_profiles_country,
    DROP CONSTRAINT ck_client_profiles_address_line2,
    DROP CONSTRAINT ck_client_profiles_address_line1,
    DROP COLUMN avatar_updated_at,
    DROP COLUMN country,
    DROP COLUMN postal_code,
    DROP COLUMN address_line2,
    DROP COLUMN address_line1;

COMMIT;
