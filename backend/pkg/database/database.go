// Package database owns the PostgreSQL connection pool and transaction
// helpers shared by all modules.
//
// Modules never hold a *pgxpool.Pool directly for writes that may need to
// participate in a transaction; they call TxManager.Conn(ctx), which returns
// the transaction in ctx when one is active and the pool otherwise.
package database

import (
	"context"
	"errors"
	"fmt"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/trilineum/legaladvisory/backend/pkg/backoff"
)

// Config configures the connection pool.
type Config struct {
	URL             string
	MaxConns        int32
	MinConns        int32
	MaxConnLifetime time.Duration
	MaxConnIdleTime time.Duration
	ConnectTimeout  time.Duration
	// HealthCheckPeriod is how often idle connections are checked and
	// broken ones replaced (pgxpool default: 1 minute).
	HealthCheckPeriod time.Duration
	// StartupWait keeps retrying the first connection this long, with
	// exponential backoff, while the database is unreachable (for example
	// still starting after a platform restart). 0: one attempt.
	StartupWait time.Duration
	// OnRetry, if set, is told about each failed start-up attempt. The
	// error never contains the connection URL.
	OnRetry func(attempt int, err error, wait time.Duration)
}

// Connect opens a pool and verifies connectivity, retrying transient
// failures for up to cfg.StartupWait. Wrong credentials or an unknown
// database fail at once.
func Connect(ctx context.Context, cfg Config) (*pgxpool.Pool, error) {
	if cfg.URL == "" {
		return nil, errors.New("database: URL is required")
	}
	pc, err := pgxpool.ParseConfig(cfg.URL)
	if err != nil {
		// The parse error may echo the DSN (including the password); do not wrap it.
		return nil, errors.New("database: invalid connection URL")
	}
	if cfg.MaxConns > 0 {
		pc.MaxConns = cfg.MaxConns
	}
	if cfg.MinConns > 0 {
		pc.MinConns = cfg.MinConns
	}
	if cfg.MaxConnLifetime > 0 {
		pc.MaxConnLifetime = cfg.MaxConnLifetime
	}
	if cfg.MaxConnIdleTime > 0 {
		pc.MaxConnIdleTime = cfg.MaxConnIdleTime
	}
	if cfg.HealthCheckPeriod > 0 {
		pc.HealthCheckPeriod = cfg.HealthCheckPeriod
	}
	timeout := cfg.ConnectTimeout
	if timeout <= 0 {
		timeout = 5 * time.Second
	}
	pc.ConnConfig.ConnectTimeout = timeout
	// The API runs short OLTP queries. JIT compilation adds ~10 ms per query
	// whenever cost estimates are high (e.g. sorting the lawyer directory by
	// fee) and never pays off at this size. A URL setting still wins.
	if _, ok := pc.ConnConfig.RuntimeParams["jit"]; !ok {
		pc.ConnConfig.RuntimeParams["jit"] = "off"
	}

	pool, err := pgxpool.NewWithConfig(ctx, pc)
	if err != nil {
		return nil, fmt.Errorf("database: create pool: %w", err)
	}
	err = backoff.Retry(ctx, backoff.Policy{MaxWait: cfg.StartupWait}, func(ctx context.Context) error {
		pingCtx, cancel := context.WithTimeout(ctx, timeout)
		defer cancel()
		err := pool.Ping(pingCtx)
		if isPermanent(err) {
			return backoff.Permanent(err)
		}
		return err
	}, cfg.OnRetry)
	if err != nil {
		pool.Close()
		return nil, fmt.Errorf("database: ping: %w", err)
	}
	return pool, nil
}

// isPermanent reports errors that retrying cannot fix: wrong password,
// unknown role or database, insufficient privilege to connect.
func isPermanent(err error) bool {
	var pgErr *pgconn.PgError
	if !errors.As(err, &pgErr) {
		return false
	}
	switch pgErr.Code {
	case "28P01", "28000", "3D000", "42501":
		return true
	}
	return false
}

// DBTX is the query surface shared by *pgxpool.Pool and pgx.Tx. It matches
// the interface sqlc generates, so generated stores accept either.
type DBTX interface {
	Exec(ctx context.Context, sql string, args ...any) (pgconn.CommandTag, error)
	Query(ctx context.Context, sql string, args ...any) (pgx.Rows, error)
	QueryRow(ctx context.Context, sql string, args ...any) pgx.Row
}

// Beginner starts transactions. *pgxpool.Pool satisfies it.
type Beginner interface {
	DBTX
	Begin(ctx context.Context) (pgx.Tx, error)
}

type txKey struct{}

// TxManager runs functions inside a transaction carried by the context.
type TxManager struct {
	db Beginner
}

// NewTxManager returns a TxManager backed by db (normally the pool).
func NewTxManager(db Beginner) *TxManager { return &TxManager{db: db} }

// Conn returns the active transaction in ctx, or the underlying pool.
func (m *TxManager) Conn(ctx context.Context) DBTX {
	if tx, ok := ctx.Value(txKey{}).(pgx.Tx); ok {
		return tx
	}
	return m.db
}

// InTx reports whether ctx carries an active transaction.
func InTx(ctx context.Context) bool {
	_, ok := ctx.Value(txKey{}).(pgx.Tx)
	return ok
}

// WithTx runs fn in a transaction. If ctx already carries one, fn joins it
// (no savepoint), so callers compose without knowing about each other.
// The transaction commits when fn returns nil and rolls back otherwise,
// including on panic.
func (m *TxManager) WithTx(ctx context.Context, fn func(ctx context.Context) error) (err error) {
	if InTx(ctx) {
		return fn(ctx)
	}
	tx, err := m.db.Begin(ctx)
	if err != nil {
		return fmt.Errorf("database: begin: %w", err)
	}
	defer func() {
		if p := recover(); p != nil {
			_ = tx.Rollback(context.WithoutCancel(ctx))
			panic(p)
		}
		if err != nil {
			_ = tx.Rollback(context.WithoutCancel(ctx))
		}
	}()
	hooks := &afterCommit{}
	txCtx := context.WithValue(context.WithValue(ctx, txKey{}, tx), afterCommitKey{}, hooks)
	if err = fn(txCtx); err != nil {
		return err
	}
	if err = tx.Commit(ctx); err != nil {
		return fmt.Errorf("database: commit: %w", err)
	}
	for _, h := range hooks.fns {
		h(context.WithoutCancel(ctx))
	}
	return nil
}

type afterCommitKey struct{}

type afterCommit struct{ fns []func(context.Context) }

// AfterCommit runs fn once the transaction in ctx has committed, or now when
// ctx carries no transaction. It is for side effects outside the database
// that must not happen before the change is visible, such as clearing a
// cache entry that a concurrent reader could otherwise refill with the old
// state. fn is not called when the transaction rolls back.
func AfterCommit(ctx context.Context, fn func(context.Context)) {
	if h, ok := ctx.Value(afterCommitKey{}).(*afterCommit); ok && InTx(ctx) {
		h.fns = append(h.fns, fn)
		return
	}
	fn(ctx)
}

// Postgres SQLSTATE codes the application reacts to.
const (
	SQLStateUniqueViolation     = "23505"
	SQLStateForeignKeyViolation = "23503"
	SQLStateCheckViolation      = "23514"
	SQLStateExclusionViolation  = "23P01" // e.g. overlapping booking periods
	SQLStateSerialization       = "40001"
)

// IsSQLState reports whether err is a Postgres error with the given code.
func IsSQLState(err error, code string) bool {
	var pgErr *pgconn.PgError
	return errors.As(err, &pgErr) && pgErr.Code == code
}

// IsNoRows reports whether err means a query returned no rows.
func IsNoRows(err error) bool { return errors.Is(err, pgx.ErrNoRows) }
