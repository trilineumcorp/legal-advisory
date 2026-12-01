BEGIN;
DROP TABLE IF EXISTS ledger_entries;
DROP FUNCTION IF EXISTS check_journal_balanced();
DROP TABLE IF EXISTS payouts;
DROP TABLE IF EXISTS lawyer_payout_accounts;
COMMIT;
