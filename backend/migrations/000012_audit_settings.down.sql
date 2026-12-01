BEGIN;
DROP TABLE IF EXISTS platform_settings;
DROP TABLE IF EXISTS audit_logs; -- drops all partitions
DROP FUNCTION IF EXISTS ensure_audit_log_partition(date);
COMMIT;
