-- Lawyer earnings: ledger postings, payouts and reconciliation (docs/EARNINGS.md).
BEGIN;

-- ---------------------------------------------------------------------------
-- Ledger: what each entry records, and an account for money held for a payout.
-- ---------------------------------------------------------------------------
ALTER TABLE ledger_entries DROP CONSTRAINT ck_ledger_entries_account;
ALTER TABLE ledger_entries ADD CONSTRAINT ck_ledger_entries_account CHECK (account IN (
    'LAWYER_PENDING', 'LAWYER_AVAILABLE', 'LAWYER_IN_PAYOUT', 'LAWYER_PAID_OUT',
    'PLATFORM_CASH', 'PLATFORM_COMMISSION', 'PLATFORM_TAX_PAYABLE',
    'PLATFORM_GATEWAY_FEES', 'PLATFORM_REFUNDS', 'PLATFORM_ADJUSTMENTS'));

ALTER TABLE ledger_entries DROP CONSTRAINT ck_ledger_entries_event;
ALTER TABLE ledger_entries ADD CONSTRAINT ck_ledger_entries_event CHECK (event_type IN (
    'PAYMENT_CAPTURED', 'BOOKING_AMOUNT', 'PLATFORM_FEE', 'EARNING_RELEASED', 'REFUND',
    'ADJUSTMENT', 'PAYOUT', 'PAYOUT_FAILED', 'PAYOUT_REVERSED'));

-- Lawyer statements read by lawyer and time.
CREATE INDEX ix_ledger_entries_lawyer_time ON ledger_entries (lawyer_id, created_at DESC, id DESC) WHERE lawyer_id IS NOT NULL;
CREATE INDEX ix_ledger_entries_idempotency ON ledger_entries (idempotency_key);

-- Money can be held for a payout only if the lawyer has it: checked at
-- COMMIT, after the whole journal is written.
CREATE FUNCTION check_payout_covered() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
    v_available bigint;
BEGIN
    SELECT coalesce(sum(CASE direction WHEN 'CREDIT' THEN amount ELSE -amount END), 0)
      INTO v_available
      FROM ledger_entries
     WHERE lawyer_id = NEW.lawyer_id AND account = 'LAWYER_AVAILABLE';
    IF v_available < 0 THEN
        RAISE EXCEPTION 'payout exceeds the available balance of lawyer %', NEW.lawyer_id USING ERRCODE = 'check_violation';
    END IF;
    RETURN NULL;
END;
$$;
CREATE CONSTRAINT TRIGGER trg_ledger_entries_payout_covered
    AFTER INSERT ON ledger_entries
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW
    WHEN (NEW.event_type = 'PAYOUT' AND NEW.account = 'LAWYER_AVAILABLE' AND NEW.direction = 'DEBIT')
    EXECUTE FUNCTION check_payout_covered();

-- ---------------------------------------------------------------------------
-- Payouts: PENDING -> PROCESSING -> COMPLETED -> REVERSED, or FAILED.
-- Bank accounts and batches are not used yet (decision D-06).
-- ---------------------------------------------------------------------------
ALTER TABLE payouts DROP CONSTRAINT ck_payouts_status;
ALTER TABLE payouts DROP CONSTRAINT ck_payouts_approved;
ALTER TABLE payouts DROP CONSTRAINT ck_payouts_paid;
ALTER TABLE payouts DROP CONSTRAINT ck_payouts_failed;
DROP INDEX ix_payouts_open;
ALTER TABLE payouts ALTER COLUMN status SET DEFAULT 'PENDING';
ALTER TABLE payouts ALTER COLUMN payout_account_id DROP NOT NULL;
ALTER TABLE payouts ALTER COLUMN batch_id DROP NOT NULL;
ALTER TABLE payouts ALTER COLUMN period_start DROP NOT NULL;
ALTER TABLE payouts ALTER COLUMN period_end DROP NOT NULL;
ALTER TABLE payouts ADD COLUMN processing_at timestamptz;
ALTER TABLE payouts ADD COLUMN reversed_at timestamptz;
ALTER TABLE payouts ADD COLUMN reversal_reason text;
ALTER TABLE payouts ADD COLUMN note text;
-- Rows in the old states (none in production; a rolled-back development
-- database may have some) move to the new ones.
UPDATE payouts SET status = CASE status
        WHEN 'PENDING_APPROVAL' THEN 'PENDING'
        WHEN 'APPROVED' THEN 'PENDING'
        WHEN 'PAID' THEN 'COMPLETED'
        WHEN 'CANCELLED' THEN 'FAILED'
        ELSE status END,
    failed_at = CASE WHEN status = 'CANCELLED' THEN coalesce(failed_at, updated_at) ELSE failed_at END,
    failure_reason = CASE WHEN status = 'CANCELLED' THEN coalesce(failure_reason, 'Cancelled') ELSE failure_reason END;
UPDATE payouts SET processing_at = approved_at WHERE status IN ('PROCESSING', 'COMPLETED');

ALTER TABLE payouts ADD CONSTRAINT ck_payouts_status CHECK (status IN ('PENDING', 'PROCESSING', 'COMPLETED', 'FAILED', 'REVERSED'));
ALTER TABLE payouts ADD CONSTRAINT ck_payouts_created_by CHECK (created_by IS NOT NULL OR status <> 'PENDING');
-- A second person sends it: approved_by is whoever moved it to PROCESSING.
ALTER TABLE payouts ADD CONSTRAINT ck_payouts_approved CHECK (
    status IN ('PENDING', 'FAILED') OR (approved_by IS NOT NULL AND approved_at IS NOT NULL AND processing_at IS NOT NULL));
ALTER TABLE payouts ADD CONSTRAINT ck_payouts_paid CHECK (
    status NOT IN ('COMPLETED', 'REVERSED') OR (paid_at IS NOT NULL AND utr IS NOT NULL));
ALTER TABLE payouts ADD CONSTRAINT ck_payouts_failed CHECK (
    status <> 'FAILED' OR (failed_at IS NOT NULL AND failure_reason IS NOT NULL));
ALTER TABLE payouts ADD CONSTRAINT ck_payouts_reversed CHECK (
    (status = 'REVERSED') = (reversed_at IS NOT NULL AND reversal_reason IS NOT NULL));
ALTER TABLE payouts ADD CONSTRAINT ck_payouts_utr CHECK (utr IS NULL OR utr ~ '^[A-Za-z0-9]{6,40}$');
ALTER TABLE payouts ADD CONSTRAINT ck_payouts_texts CHECK (
    (note IS NULL OR length(note) <= 1000) AND (failure_reason IS NULL OR length(failure_reason) <= 1000)
    AND (reversal_reason IS NULL OR length(reversal_reason) <= 1000));
CREATE INDEX ix_payouts_open ON payouts (status, created_at) WHERE status IN ('PENDING', 'PROCESSING');

CREATE FUNCTION payout_transition_allowed() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    IF NEW.lawyer_id <> OLD.lawyer_id OR NEW.amount <> OLD.amount OR NEW.currency <> OLD.currency
       OR NEW.created_by IS DISTINCT FROM OLD.created_by OR NEW.created_at <> OLD.created_at THEN
        RAISE EXCEPTION 'a payout''s lawyer, amount and creator cannot change' USING ERRCODE = 'insufficient_privilege';
    END IF;
    IF NEW.status <> OLD.status AND NOT (
           (OLD.status = 'PENDING' AND NEW.status IN ('PROCESSING', 'FAILED'))
        OR (OLD.status = 'PROCESSING' AND NEW.status IN ('COMPLETED', 'FAILED'))
        OR (OLD.status = 'COMPLETED' AND NEW.status = 'REVERSED')) THEN
        RAISE EXCEPTION 'payout cannot move from % to %', OLD.status, NEW.status USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_payouts_transition BEFORE UPDATE ON payouts
    FOR EACH ROW EXECUTE FUNCTION payout_transition_allowed();

-- ---------------------------------------------------------------------------
-- Reconciliation runs: what was compared and what did not match.
-- ---------------------------------------------------------------------------
CREATE TABLE ledger_reconciliation_runs (
    id           uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    started_at   timestamptz NOT NULL,
    finished_at  timestamptz NOT NULL,
    triggered_by uuid        REFERENCES users (id) ON DELETE SET NULL,
    checked      jsonb       NOT NULL,
    issue_count  integer     NOT NULL,
    issues       jsonb       NOT NULL,

    CONSTRAINT ck_ledger_reconciliation_runs_time CHECK (started_at <= finished_at),
    CONSTRAINT ck_ledger_reconciliation_runs_issues CHECK (issue_count >= 0 AND jsonb_typeof(issues) = 'array'),
    CONSTRAINT ck_ledger_reconciliation_runs_checked CHECK (jsonb_typeof(checked) = 'object')
);
CREATE INDEX ix_ledger_reconciliation_runs_started ON ledger_reconciliation_runs (started_at DESC);
SELECT attach_append_only_trigger('ledger_reconciliation_runs');

COMMIT;
