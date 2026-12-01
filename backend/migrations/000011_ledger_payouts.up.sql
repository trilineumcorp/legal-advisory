-- 000011_ledger_payouts: payout bank accounts, payouts, double-entry ledger.
-- Owning module: payouts.

BEGIN;

CREATE TABLE lawyer_payout_accounts (
    id                       uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    lawyer_id                uuid        NOT NULL REFERENCES lawyer_profiles (id) ON DELETE RESTRICT,
    account_holder_name      text        NOT NULL,
    -- Full account number, envelope-encrypted by the application.
    account_number_enc       bytea       NOT NULL,
    account_last4            text        NOT NULL,
    ifsc                     text        NOT NULL,
    bank_name                text,
    provider_fund_account_id text,
    verification_status      text        NOT NULL DEFAULT 'PENDING',
    verified_at              timestamptz,
    is_default               boolean     NOT NULL DEFAULT false,
    -- Cooling-off period after an account is added before payouts may use it.
    payouts_enabled_after    timestamptz NOT NULL,
    created_at               timestamptz NOT NULL DEFAULT now(),
    updated_at               timestamptz NOT NULL DEFAULT now(),
    deleted_at               timestamptz,

    CONSTRAINT ux_lawyer_payout_accounts_provider UNIQUE (provider_fund_account_id),
    -- Composite key target for payouts(payout_account_id, lawyer_id).
    CONSTRAINT ux_lawyer_payout_accounts_id_lawyer UNIQUE (id, lawyer_id),
    CONSTRAINT ck_lawyer_payout_accounts_holder CHECK (length(btrim(account_holder_name)) BETWEEN 1 AND 200),
    CONSTRAINT ck_lawyer_payout_accounts_last4 CHECK (account_last4 ~ '^[0-9]{4}$'),
    CONSTRAINT ck_lawyer_payout_accounts_ifsc CHECK (ifsc ~ '^[A-Z]{4}0[A-Z0-9]{6}$'),
    CONSTRAINT ck_lawyer_payout_accounts_status CHECK (verification_status IN ('PENDING', 'VERIFIED', 'FAILED')),
    CONSTRAINT ck_lawyer_payout_accounts_verified CHECK ((verification_status = 'VERIFIED') = (verified_at IS NOT NULL)),
    CONSTRAINT ck_lawyer_payout_accounts_default CHECK (NOT is_default OR deleted_at IS NULL)
);
CREATE UNIQUE INDEX ux_lawyer_payout_accounts_default ON lawyer_payout_accounts (lawyer_id) WHERE is_default;
CREATE INDEX ix_lawyer_payout_accounts_lawyer ON lawyer_payout_accounts (lawyer_id) WHERE deleted_at IS NULL;
SELECT attach_updated_at_trigger('lawyer_payout_accounts');

CREATE TABLE payouts (
    id                 uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    lawyer_id          uuid        NOT NULL REFERENCES lawyer_profiles (id) ON DELETE RESTRICT,
    payout_account_id  uuid        NOT NULL,
    batch_id           uuid        NOT NULL,
    amount             bigint      NOT NULL,
    currency           char(3)     NOT NULL DEFAULT 'INR',
    status             text        NOT NULL DEFAULT 'PENDING_APPROVAL',
    period_start       timestamptz NOT NULL,
    period_end         timestamptz NOT NULL,
    provider_payout_id text,
    utr                text,
    created_by         uuid        REFERENCES users (id) ON DELETE SET NULL,
    approved_by        uuid        REFERENCES users (id) ON DELETE SET NULL,
    approved_at        timestamptz,
    paid_at            timestamptz,
    failed_at          timestamptz,
    failure_reason     text,
    idempotency_key    text        NOT NULL,
    created_at         timestamptz NOT NULL DEFAULT now(),
    updated_at         timestamptz NOT NULL DEFAULT now(),

    -- The bank account must belong to the lawyer being paid.
    CONSTRAINT fk_payouts_account_lawyer FOREIGN KEY (payout_account_id, lawyer_id)
        REFERENCES lawyer_payout_accounts (id, lawyer_id) ON DELETE RESTRICT,
    CONSTRAINT ux_payouts_provider UNIQUE (provider_payout_id),
    CONSTRAINT ux_payouts_idempotency UNIQUE (idempotency_key),
    -- One payout per lawyer per batch.
    CONSTRAINT ux_payouts_batch_lawyer UNIQUE (batch_id, lawyer_id),
    CONSTRAINT ck_payouts_amount CHECK (amount > 0),
    CONSTRAINT ck_payouts_currency CHECK (currency = 'INR'),
    CONSTRAINT ck_payouts_status CHECK (status IN
        ('PENDING_APPROVAL', 'APPROVED', 'PROCESSING', 'PAID', 'FAILED', 'CANCELLED')),
    CONSTRAINT ck_payouts_period CHECK (period_start < period_end),
    CONSTRAINT ck_payouts_approved CHECK (
        status IN ('PENDING_APPROVAL', 'CANCELLED') OR (approved_by IS NOT NULL AND approved_at IS NOT NULL)),
    -- Separation of duties: whoever creates a payout cannot approve it.
    CONSTRAINT ck_payouts_four_eyes CHECK (approved_by IS NULL OR created_by IS NULL OR approved_by <> created_by),
    CONSTRAINT ck_payouts_paid CHECK (status <> 'PAID' OR (paid_at IS NOT NULL AND utr IS NOT NULL)),
    CONSTRAINT ck_payouts_failed CHECK (status <> 'FAILED' OR (failed_at IS NOT NULL AND failure_reason IS NOT NULL)),
    CONSTRAINT ck_payouts_idempotency_key CHECK (length(idempotency_key) BETWEEN 8 AND 128)
);
-- Lawyer payout history.
CREATE INDEX ix_payouts_lawyer ON payouts (lawyer_id, created_at DESC);
-- Admin / worker: payouts awaiting action.
CREATE INDEX ix_payouts_open ON payouts (status, created_at) WHERE status IN ('PENDING_APPROVAL', 'APPROVED', 'PROCESSING');
CREATE INDEX ix_payouts_batch ON payouts (batch_id);
CREATE INDEX ix_payouts_account ON payouts (payout_account_id);
SELECT attach_updated_at_trigger('payouts');

-- ---------------------------------------------------------------------------
-- ledger_entries: double-entry, append-only. Every financial event writes a
-- journal (journal_id) whose debits equal its credits.
--
-- Accounts:
--   LAWYER_PENDING / LAWYER_AVAILABLE / LAWYER_PAID_OUT  (per lawyer: lawyer_id set)
--   PLATFORM_CASH            money held from the payment gateway
--   PLATFORM_COMMISSION      platform commission revenue
--   PLATFORM_TAX_PAYABLE     GST collected, owed to the government
--   PLATFORM_GATEWAY_FEES    payment gateway fees (expense)
--   PLATFORM_REFUNDS         refunds paid back to clients
--   PLATFORM_ADJUSTMENTS     manual, audited corrections
-- ---------------------------------------------------------------------------
CREATE TABLE ledger_entries (
    id              uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    journal_id      uuid        NOT NULL,
    account         text        NOT NULL,
    lawyer_id       uuid        REFERENCES lawyer_profiles (id) ON DELETE RESTRICT,
    direction       text        NOT NULL,
    amount          bigint      NOT NULL,
    currency        char(3)     NOT NULL DEFAULT 'INR',
    event_type      text        NOT NULL,
    booking_id      uuid        REFERENCES bookings (id) ON DELETE RESTRICT,
    payment_id      uuid        REFERENCES payments (id) ON DELETE RESTRICT,
    refund_id       uuid        REFERENCES refunds (id) ON DELETE RESTRICT,
    payout_id       uuid        REFERENCES payouts (id) ON DELETE RESTRICT,
    idempotency_key text        NOT NULL,
    description     text,
    created_by      uuid        REFERENCES users (id) ON DELETE RESTRICT,
    created_at      timestamptz NOT NULL DEFAULT now(),

    CONSTRAINT ck_ledger_entries_account CHECK (account IN (
        'LAWYER_PENDING', 'LAWYER_AVAILABLE', 'LAWYER_PAID_OUT',
        'PLATFORM_CASH', 'PLATFORM_COMMISSION', 'PLATFORM_TAX_PAYABLE',
        'PLATFORM_GATEWAY_FEES', 'PLATFORM_REFUNDS', 'PLATFORM_ADJUSTMENTS')),
    -- Lawyer accounts belong to a lawyer; platform accounts do not.
    CONSTRAINT ck_ledger_entries_owner CHECK ((account LIKE 'LAWYER\_%') = (lawyer_id IS NOT NULL)),
    CONSTRAINT ck_ledger_entries_direction CHECK (direction IN ('DEBIT', 'CREDIT')),
    CONSTRAINT ck_ledger_entries_amount CHECK (amount > 0),
    CONSTRAINT ck_ledger_entries_currency CHECK (currency = 'INR'),
    CONSTRAINT ck_ledger_entries_event CHECK (event_type IN
        ('PAYMENT_CAPTURED', 'EARNING_RELEASED', 'REFUND', 'PAYOUT', 'PAYOUT_REVERSED', 'ADJUSTMENT')),
    CONSTRAINT ck_ledger_entries_adjustment CHECK (event_type <> 'ADJUSTMENT' OR (created_by IS NOT NULL AND description IS NOT NULL)),
    CONSTRAINT ck_ledger_entries_idempotency_key CHECK (length(idempotency_key) BETWEEN 8 AND 200),
    -- Replaying the same financial event cannot post it twice.
    CONSTRAINT ux_ledger_entries_idempotency UNIQUE NULLS NOT DISTINCT (idempotency_key, account, direction, lawyer_id)
);
-- Lawyer balances and statements.
CREATE INDEX ix_ledger_entries_lawyer_account ON ledger_entries (lawyer_id, account, created_at) WHERE lawyer_id IS NOT NULL;
CREATE INDEX ix_ledger_entries_journal ON ledger_entries (journal_id);
CREATE INDEX ix_ledger_entries_platform_account ON ledger_entries (account, created_at) WHERE lawyer_id IS NULL;
CREATE INDEX ix_ledger_entries_booking ON ledger_entries (booking_id) WHERE booking_id IS NOT NULL;
CREATE INDEX ix_ledger_entries_payment ON ledger_entries (payment_id) WHERE payment_id IS NOT NULL;
CREATE INDEX ix_ledger_entries_refund ON ledger_entries (refund_id) WHERE refund_id IS NOT NULL;
CREATE INDEX ix_ledger_entries_payout ON ledger_entries (payout_id) WHERE payout_id IS NOT NULL;
SELECT attach_append_only_trigger('ledger_entries');

-- Checked at COMMIT (deferred), after all entries of the journal are written.
CREATE FUNCTION check_journal_balanced() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
    v_imbalance bigint;
    v_currencies integer;
BEGIN
    SELECT coalesce(sum(CASE direction WHEN 'DEBIT' THEN amount ELSE -amount END), 0),
           count(DISTINCT currency)
      INTO v_imbalance, v_currencies
      FROM ledger_entries
     WHERE journal_id = NEW.journal_id;
    IF v_currencies > 1 THEN
        RAISE EXCEPTION 'journal % mixes currencies', NEW.journal_id USING ERRCODE = 'check_violation';
    END IF;
    IF v_imbalance <> 0 THEN
        RAISE EXCEPTION 'journal % is unbalanced by %', NEW.journal_id, v_imbalance USING ERRCODE = 'check_violation';
    END IF;
    RETURN NULL;
END;
$$;
CREATE CONSTRAINT TRIGGER trg_ledger_entries_balanced
    AFTER INSERT ON ledger_entries
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW EXECUTE FUNCTION check_journal_balanced();

COMMIT;
