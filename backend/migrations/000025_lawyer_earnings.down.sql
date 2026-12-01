BEGIN;

DROP TABLE ledger_reconciliation_runs;

-- Payouts keep their rows: financial records are never deleted. Their states
-- map to the old ones (a reversal becomes a failure with its reason), and the
-- old checks come back NOT VALID because new columns may be empty.
DROP TRIGGER trg_payouts_transition ON payouts;
DROP FUNCTION payout_transition_allowed();
DROP INDEX ix_payouts_open;
ALTER TABLE payouts DROP CONSTRAINT ck_payouts_texts;
ALTER TABLE payouts DROP CONSTRAINT ck_payouts_utr;
ALTER TABLE payouts DROP CONSTRAINT ck_payouts_reversed;
ALTER TABLE payouts DROP CONSTRAINT ck_payouts_failed;
ALTER TABLE payouts DROP CONSTRAINT ck_payouts_paid;
ALTER TABLE payouts DROP CONSTRAINT ck_payouts_approved;
ALTER TABLE payouts DROP CONSTRAINT ck_payouts_created_by;
ALTER TABLE payouts DROP CONSTRAINT ck_payouts_status;
UPDATE payouts SET status = CASE status
        WHEN 'PENDING' THEN 'PENDING_APPROVAL'
        WHEN 'COMPLETED' THEN 'PAID'
        WHEN 'REVERSED' THEN 'FAILED'
        ELSE status END,
    failed_at = CASE WHEN status = 'REVERSED' THEN reversed_at ELSE failed_at END,
    failure_reason = CASE WHEN status = 'REVERSED' THEN 'Reversed: ' || reversal_reason ELSE failure_reason END;
ALTER TABLE payouts DROP COLUMN note;
ALTER TABLE payouts DROP COLUMN reversal_reason;
ALTER TABLE payouts DROP COLUMN reversed_at;
ALTER TABLE payouts DROP COLUMN processing_at;
ALTER TABLE payouts ALTER COLUMN status SET DEFAULT 'PENDING_APPROVAL';
ALTER TABLE payouts ADD CONSTRAINT ck_payouts_status CHECK (status IN
    ('PENDING_APPROVAL', 'APPROVED', 'PROCESSING', 'PAID', 'FAILED', 'CANCELLED'));
ALTER TABLE payouts ADD CONSTRAINT ck_payouts_approved CHECK (
    status IN ('PENDING_APPROVAL', 'CANCELLED') OR (approved_by IS NOT NULL AND approved_at IS NOT NULL)) NOT VALID;
ALTER TABLE payouts ADD CONSTRAINT ck_payouts_paid CHECK (status <> 'PAID' OR (paid_at IS NOT NULL AND utr IS NOT NULL));
ALTER TABLE payouts ADD CONSTRAINT ck_payouts_failed CHECK (status <> 'FAILED' OR (failed_at IS NOT NULL AND failure_reason IS NOT NULL));
CREATE INDEX ix_payouts_open ON payouts (status, created_at) WHERE status IN ('PENDING_APPROVAL', 'APPROVED', 'PROCESSING');
-- payout_account_id, batch_id and the period stay nullable: payouts made
-- without them exist.

DROP TRIGGER trg_ledger_entries_payout_covered ON ledger_entries;
DROP FUNCTION check_payout_covered();
DROP INDEX ix_ledger_entries_idempotency;
DROP INDEX ix_ledger_entries_lawyer_time;
-- The ledger is append-only: entries using the new names stay, so the old
-- checks come back NOT VALID rather than failing.
ALTER TABLE ledger_entries DROP CONSTRAINT ck_ledger_entries_event;
ALTER TABLE ledger_entries ADD CONSTRAINT ck_ledger_entries_event CHECK (event_type IN
    ('PAYMENT_CAPTURED', 'EARNING_RELEASED', 'REFUND', 'PAYOUT', 'PAYOUT_REVERSED', 'ADJUSTMENT')) NOT VALID;
ALTER TABLE ledger_entries DROP CONSTRAINT ck_ledger_entries_account;
ALTER TABLE ledger_entries ADD CONSTRAINT ck_ledger_entries_account CHECK (account IN (
    'LAWYER_PENDING', 'LAWYER_AVAILABLE', 'LAWYER_PAID_OUT',
    'PLATFORM_CASH', 'PLATFORM_COMMISSION', 'PLATFORM_TAX_PAYABLE',
    'PLATFORM_GATEWAY_FEES', 'PLATFORM_REFUNDS', 'PLATFORM_ADJUSTMENTS')) NOT VALID;

COMMIT;
