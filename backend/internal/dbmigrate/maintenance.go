package dbmigrate

import (
	"context"
	"errors"
	"fmt"
	"time"

	"github.com/jackc/pgx/v5"
)

// AuditPartitionMonths is how many months ahead `migrate deploy` keeps
// audit_logs partitions (the current month plus this many).
const AuditPartitionMonths = 12

// EnsureAuditPartitions creates the monthly audit_logs partitions from the
// month of now through months ahead, as the schema owner (the API's role
// cannot create tables). Existing partitions are left alone, so it is safe
// to run on every deploy; rows that would fall outside every partition
// land in audit_logs_default, never lost. Each new partition is append-only
// for the API (migration 000030).
func EnsureAuditPartitions(ctx context.Context, ownerURL string, now time.Time, months int) (int, error) {
	cfg, err := pgx.ParseConfig(ownerURL)
	if err != nil {
		return 0, errors.New("dbmigrate: MIGRATE_DATABASE_URL is not a valid PostgreSQL URL")
	}
	conn, err := pgx.ConnectConfig(ctx, cfg)
	if err != nil {
		return 0, errors.New("dbmigrate: could not connect with MIGRATE_DATABASE_URL")
	}
	defer func() { _ = conn.Close(context.WithoutCancel(ctx)) }()
	first := time.Date(now.Year(), now.Month(), 1, 0, 0, 0, 0, time.UTC)
	for m := 0; m <= months; m++ {
		month := first.AddDate(0, m, 0)
		if _, err := conn.Exec(ctx, `SELECT ensure_audit_log_partition($1::date)`, month.Format(time.DateOnly)); err != nil {
			return m, fmt.Errorf("dbmigrate: audit partition %s: %w", month.Format("2006-01"), err)
		}
	}
	return months + 1, nil
}
