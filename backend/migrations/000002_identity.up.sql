-- 000002_identity: accounts, roles, permissions, sessions, staff and client profiles.
-- Owning modules: auth (users credentials, roles, permissions, refresh_tokens, admin_users),
--                 users (client_profiles, user_settings).

BEGIN;

-- Attaches the set_updated_at() trigger (from 000001) to a table.
CREATE OR REPLACE FUNCTION attach_updated_at_trigger(tbl regclass) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
    EXECUTE format(
        'CREATE TRIGGER trg_updated_at BEFORE UPDATE ON %s FOR EACH ROW EXECUTE FUNCTION set_updated_at()',
        tbl);
END;
$$;

-- Attaches the forbid_mutation() trigger (from 000001) to an append-only table.
CREATE OR REPLACE FUNCTION attach_append_only_trigger(tbl regclass) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
    EXECUTE format(
        'CREATE TRIGGER trg_append_only BEFORE UPDATE OR DELETE ON %s FOR EACH ROW EXECUTE FUNCTION forbid_mutation()',
        tbl);
END;
$$;

-- ---------------------------------------------------------------------------
-- users: every account (clients, lawyers, staff).
-- ---------------------------------------------------------------------------
CREATE TABLE users (
    id                     uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    phone_e164             text,
    phone_verified_at      timestamptz,
    email                  citext,
    email_verified_at      timestamptz,
    password_hash          text,
    password_changed_at    timestamptz,
    full_name              text        NOT NULL,
    account_type           text        NOT NULL,
    status                 text        NOT NULL DEFAULT 'ACTIVE',
    locale                 text        NOT NULL DEFAULT 'en-IN',
    timezone               text        NOT NULL DEFAULT 'Asia/Kolkata',
    last_login_at          timestamptz,
    failed_login_count     integer     NOT NULL DEFAULT 0,
    locked_until           timestamptz,
    terms_version          text,
    terms_accepted_at      timestamptz,
    deletion_requested_at  timestamptz,
    created_at             timestamptz NOT NULL DEFAULT now(),
    updated_at             timestamptz NOT NULL DEFAULT now(),
    deleted_at             timestamptz,
    version                integer     NOT NULL DEFAULT 1,

    CONSTRAINT ck_users_account_type CHECK (account_type IN ('CLIENT', 'LAWYER', 'STAFF')),
    CONSTRAINT ck_users_status CHECK (status IN ('ACTIVE', 'SUSPENDED', 'PENDING_DELETION', 'DELETED')),
    CONSTRAINT ck_users_phone_format CHECK (phone_e164 IS NULL OR phone_e164 ~ '^\+[1-9][0-9]{7,14}$'),
    CONSTRAINT ck_users_email_format CHECK (email IS NULL OR (length(email) <= 254 AND email ~ '^[^@\s]+@[^@\s]+\.[^@\s]+$')),
    CONSTRAINT ck_users_full_name CHECK (length(btrim(full_name)) BETWEEN 1 AND 200),
    CONSTRAINT ck_users_password_hash CHECK (password_hash IS NULL OR password_hash LIKE '$argon2id$%'),
    CONSTRAINT ck_users_failed_logins CHECK (failed_login_count >= 0),
    CONSTRAINT ck_users_locale CHECK (locale ~ '^[a-z]{2,3}(-[A-Z]{2})?$'),
    CONSTRAINT ck_users_timezone CHECK (timezone ~ '^[A-Za-z_]+(/[A-Za-z0-9_+-]+)*$'),
    -- Clients and lawyers sign in with their phone; staff with email. Deleted
    -- (anonymised) accounts keep neither.
    CONSTRAINT ck_users_login_identifier CHECK (
        status = 'DELETED'
        OR (account_type = 'STAFF' AND email IS NOT NULL)
        OR (account_type <> 'STAFF' AND phone_e164 IS NOT NULL)),
    CONSTRAINT ck_users_deleted CHECK ((status = 'DELETED') = (deleted_at IS NOT NULL)),
    CONSTRAINT ck_users_pending_deletion CHECK (status <> 'PENDING_DELETION' OR deletion_requested_at IS NOT NULL),
    CONSTRAINT ck_users_verified_phone CHECK (phone_verified_at IS NULL OR phone_e164 IS NOT NULL),
    CONSTRAINT ck_users_verified_email CHECK (email_verified_at IS NULL OR email IS NOT NULL),
    CONSTRAINT ck_users_version CHECK (version >= 1)
);

-- Login lookups; identifiers become reusable once an account is deleted.
CREATE UNIQUE INDEX ux_users_phone ON users (phone_e164) WHERE deleted_at IS NULL AND phone_e164 IS NOT NULL;
CREATE UNIQUE INDEX ux_users_email ON users (email) WHERE deleted_at IS NULL AND email IS NOT NULL;
-- Admin user list: filter by type/status, newest first.
CREATE INDEX ix_users_type_status_created ON users (account_type, status, created_at DESC);
-- Admin search by name.
CREATE INDEX ix_users_full_name_trgm ON users USING gin (full_name gin_trgm_ops);
-- Account deletion job: accounts whose grace period has elapsed.
CREATE INDEX ix_users_pending_deletion ON users (deletion_requested_at) WHERE status = 'PENDING_DELETION';

SELECT attach_updated_at_trigger('users');

-- ---------------------------------------------------------------------------
-- roles / permissions
-- ---------------------------------------------------------------------------
CREATE TABLE roles (
    id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    code        text        NOT NULL,
    name        text        NOT NULL,
    description text,
    is_system   boolean     NOT NULL DEFAULT false,
    is_staff    boolean     NOT NULL,
    created_at  timestamptz NOT NULL DEFAULT now(),
    updated_at  timestamptz NOT NULL DEFAULT now(),

    CONSTRAINT ux_roles_code UNIQUE (code),
    CONSTRAINT ck_roles_code CHECK (code ~ '^[A-Z][A-Z_]{1,49}$'),
    CONSTRAINT ck_roles_name CHECK (length(btrim(name)) BETWEEN 1 AND 100)
);
SELECT attach_updated_at_trigger('roles');

CREATE TABLE permissions (
    id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    code        text        NOT NULL,
    description text,
    created_at  timestamptz NOT NULL DEFAULT now(),

    CONSTRAINT ux_permissions_code UNIQUE (code),
    CONSTRAINT ck_permissions_code CHECK (code ~ '^[a-z][a-z_]*(\.[a-z][a-z_]*)+$')
);

CREATE TABLE role_permissions (
    role_id       uuid        NOT NULL REFERENCES roles (id) ON DELETE CASCADE,
    permission_id uuid        NOT NULL REFERENCES permissions (id) ON DELETE CASCADE,
    created_at    timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (role_id, permission_id)
);
-- "Which roles grant permission X" (permission admin screen).
CREATE INDEX ix_role_permissions_permission ON role_permissions (permission_id);

CREATE TABLE user_roles (
    user_id    uuid        NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    role_id    uuid        NOT NULL REFERENCES roles (id) ON DELETE RESTRICT,
    granted_by uuid        REFERENCES users (id) ON DELETE SET NULL,
    granted_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (user_id, role_id)
);
-- "All users with role X" (admin user list filtered by role).
CREATE INDEX ix_user_roles_role ON user_roles (role_id);

-- A role must match the account type: staff roles only on STAFF accounts,
-- CLIENT/LAWYER roles only on the matching account type.
CREATE FUNCTION check_user_role_matches_account() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
    v_account_type text;
    v_role_code    text;
    v_is_staff     boolean;
BEGIN
    SELECT account_type INTO v_account_type FROM users WHERE id = NEW.user_id;
    SELECT code, is_staff INTO v_role_code, v_is_staff FROM roles WHERE id = NEW.role_id;

    IF v_is_staff AND v_account_type <> 'STAFF' THEN
        RAISE EXCEPTION 'staff role % cannot be granted to a % account', v_role_code, v_account_type
            USING ERRCODE = 'check_violation';
    END IF;
    IF NOT v_is_staff AND v_role_code <> v_account_type THEN
        RAISE EXCEPTION 'role % cannot be granted to a % account', v_role_code, v_account_type
            USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_user_roles_match_account
    BEFORE INSERT OR UPDATE ON user_roles
    FOR EACH ROW EXECUTE FUNCTION check_user_role_matches_account();

-- ---------------------------------------------------------------------------
-- refresh_tokens: opaque rotating refresh tokens (only the SHA-256 is stored).
-- ---------------------------------------------------------------------------
CREATE TABLE refresh_tokens (
    id            uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id       uuid        NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    family_id     uuid        NOT NULL,
    parent_id     uuid        REFERENCES refresh_tokens (id) ON DELETE SET NULL,
    token_hash    bytea       NOT NULL,
    device_id     text,
    user_agent    text,
    ip            inet,
    issued_at     timestamptz NOT NULL DEFAULT now(),
    expires_at    timestamptz NOT NULL,
    used_at       timestamptz,
    revoked_at    timestamptz,
    revoke_reason text,
    created_at    timestamptz NOT NULL DEFAULT now(),

    CONSTRAINT ux_refresh_tokens_hash UNIQUE (token_hash),
    CONSTRAINT ck_refresh_tokens_hash_len CHECK (octet_length(token_hash) = 32),
    CONSTRAINT ck_refresh_tokens_expiry CHECK (expires_at > issued_at),
    CONSTRAINT ck_refresh_tokens_device CHECK (device_id IS NULL OR length(device_id) <= 128),
    CONSTRAINT ck_refresh_tokens_user_agent CHECK (user_agent IS NULL OR length(user_agent) <= 512),
    CONSTRAINT ck_refresh_tokens_revoke_reason CHECK (
        revoke_reason IS NULL OR revoke_reason IN
        ('LOGOUT', 'LOGOUT_ALL', 'REUSE_DETECTED', 'PASSWORD_CHANGE', 'ADMIN', 'ACCOUNT_SUSPENDED', 'ACCOUNT_DELETED')),
    CONSTRAINT ck_refresh_tokens_revoked CHECK ((revoked_at IS NULL) = (revoke_reason IS NULL))
);
-- Revoke all active sessions of a user (logout-all, suspension).
CREATE INDEX ix_refresh_tokens_user_active ON refresh_tokens (user_id) WHERE revoked_at IS NULL;
-- Reuse detection revokes a whole family.
CREATE INDEX ix_refresh_tokens_family ON refresh_tokens (family_id);
-- Purge job.
CREATE INDEX ix_refresh_tokens_expires ON refresh_tokens (expires_at);
CREATE INDEX ix_refresh_tokens_parent ON refresh_tokens (parent_id) WHERE parent_id IS NOT NULL;

-- ---------------------------------------------------------------------------
-- admin_users: staff extension of users (1:1).
-- ---------------------------------------------------------------------------
CREATE TABLE admin_users (
    user_id                 uuid PRIMARY KEY REFERENCES users (id) ON DELETE CASCADE,
    employee_code           text,
    mfa_secret_enc          bytea,
    mfa_enabled_at          timestamptz,
    mfa_recovery_codes_hash text[]      NOT NULL DEFAULT '{}',
    ip_allowlist            cidr[],
    invited_by              uuid        REFERENCES users (id) ON DELETE SET NULL,
    invited_at              timestamptz NOT NULL DEFAULT now(),
    activated_at            timestamptz,
    deactivated_at          timestamptz,
    created_at              timestamptz NOT NULL DEFAULT now(),
    updated_at              timestamptz NOT NULL DEFAULT now(),

    CONSTRAINT ux_admin_users_employee_code UNIQUE (employee_code),
    CONSTRAINT ck_admin_users_mfa CHECK (mfa_enabled_at IS NULL OR mfa_secret_enc IS NOT NULL),
    -- An admin cannot be active without MFA.
    CONSTRAINT ck_admin_users_active_requires_mfa CHECK (activated_at IS NULL OR mfa_enabled_at IS NOT NULL),
    CONSTRAINT ck_admin_users_not_self_invited CHECK (invited_by IS NULL OR invited_by <> user_id)
);
SELECT attach_updated_at_trigger('admin_users');

CREATE FUNCTION check_user_account_type() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
    v_expected text := TG_ARGV[0];
    v_column   text := TG_ARGV[1];
    v_user_id  uuid;
    v_actual   text;
BEGIN
    EXECUTE format('SELECT ($1).%I', v_column) INTO v_user_id USING NEW;
    SELECT account_type INTO v_actual FROM users WHERE id = v_user_id;
    IF v_actual IS DISTINCT FROM v_expected THEN
        RAISE EXCEPTION '% requires a % account (got %)', TG_TABLE_NAME, v_expected, coalesce(v_actual, 'none')
            USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_admin_users_staff_only
    BEFORE INSERT OR UPDATE OF user_id ON admin_users
    FOR EACH ROW EXECUTE FUNCTION check_user_account_type('STAFF', 'user_id');

-- ---------------------------------------------------------------------------
-- client_profiles / user_settings
-- ---------------------------------------------------------------------------
CREATE TABLE client_profiles (
    user_id              uuid PRIMARY KEY REFERENCES users (id) ON DELETE CASCADE,
    avatar_object_key    text,
    city                 text,
    state                text,
    preferred_languages  text[]      NOT NULL DEFAULT '{}',
    date_of_birth        date,
    gender               text,
    profile_completed_at timestamptz,
    created_at           timestamptz NOT NULL DEFAULT now(),
    updated_at           timestamptz NOT NULL DEFAULT now(),
    version              integer     NOT NULL DEFAULT 1,

    CONSTRAINT ck_client_profiles_gender CHECK (gender IS NULL OR gender IN ('FEMALE', 'MALE', 'NON_BINARY', 'UNDISCLOSED')),
    CONSTRAINT ck_client_profiles_dob CHECK (date_of_birth IS NULL OR date_of_birth > DATE '1900-01-01'),
    CONSTRAINT ck_client_profiles_city CHECK (city IS NULL OR length(city) <= 100),
    CONSTRAINT ck_client_profiles_state CHECK (state IS NULL OR length(state) <= 100),
    CONSTRAINT ck_client_profiles_languages CHECK (cardinality(preferred_languages) <= 10)
);
SELECT attach_updated_at_trigger('client_profiles');
CREATE TRIGGER trg_client_profiles_client_only
    BEFORE INSERT OR UPDATE OF user_id ON client_profiles
    FOR EACH ROW EXECUTE FUNCTION check_user_account_type('CLIENT', 'user_id');

CREATE TABLE user_settings (
    user_id             uuid PRIMARY KEY REFERENCES users (id) ON DELETE CASCADE,
    notify_push         boolean     NOT NULL DEFAULT true,
    notify_email        boolean     NOT NULL DEFAULT true,
    notify_sms          boolean     NOT NULL DEFAULT true,
    marketing_opt_in    boolean     NOT NULL DEFAULT false,
    marketing_opt_in_at timestamptz,
    created_at          timestamptz NOT NULL DEFAULT now(),
    updated_at          timestamptz NOT NULL DEFAULT now(),

    CONSTRAINT ck_user_settings_marketing CHECK (NOT marketing_opt_in OR marketing_opt_in_at IS NOT NULL)
);
SELECT attach_updated_at_trigger('user_settings');

COMMIT;
