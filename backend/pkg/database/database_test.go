package database

import (
	"context"
	"errors"
	"strings"
	"testing"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
)

// fakeTx records commit/rollback; embedding pgx.Tx satisfies the interface
// (unused methods panic if called).
type fakeTx struct {
	pgx.Tx
	committed, rolledBack bool
}

func (t *fakeTx) Commit(context.Context) error   { t.committed = true; return nil }
func (t *fakeTx) Rollback(context.Context) error { t.rolledBack = true; return nil }

type fakeDB struct {
	DBTX
	tx     *fakeTx
	begins int
}

func (d *fakeDB) Begin(context.Context) (pgx.Tx, error) {
	d.begins++
	d.tx = &fakeTx{}
	return d.tx, nil
}

func TestWithTxCommitsAndExposesTx(t *testing.T) {
	db := &fakeDB{}
	m := NewTxManager(db)
	err := m.WithTx(context.Background(), func(ctx context.Context) error {
		if !InTx(ctx) {
			t.Fatal("ctx should carry tx")
		}
		if m.Conn(ctx) != db.tx {
			t.Fatal("Conn should return the active tx")
		}
		return nil
	})
	if err != nil || !db.tx.committed || db.tx.rolledBack {
		t.Fatalf("err=%v committed=%v rolledBack=%v", err, db.tx.committed, db.tx.rolledBack)
	}
	if m.Conn(context.Background()) != DBTX(db) {
		t.Fatal("Conn outside tx should return the pool")
	}
}

func TestWithTxRollsBackOnError(t *testing.T) {
	db := &fakeDB{}
	want := errors.New("boom")
	err := NewTxManager(db).WithTx(context.Background(), func(context.Context) error { return want })
	if !errors.Is(err, want) || !db.tx.rolledBack || db.tx.committed {
		t.Fatalf("err=%v tx=%+v", err, db.tx)
	}
}

func TestWithTxRollsBackOnPanic(t *testing.T) {
	db := &fakeDB{}
	defer func() {
		if recover() == nil {
			t.Fatal("panic should propagate")
		}
		if !db.tx.rolledBack {
			t.Fatal("tx should be rolled back on panic")
		}
	}()
	_ = NewTxManager(db).WithTx(context.Background(), func(context.Context) error { panic("x") })
}

func TestNestedWithTxJoinsOuter(t *testing.T) {
	db := &fakeDB{}
	m := NewTxManager(db)
	_ = m.WithTx(context.Background(), func(ctx context.Context) error {
		return m.WithTx(ctx, func(context.Context) error { return nil })
	})
	if db.begins != 1 {
		t.Fatalf("begins = %d, want 1", db.begins)
	}
}

func TestAfterCommitRunsOnlyAfterCommit(t *testing.T) {
	db := &fakeDB{}
	m := NewTxManager(db)
	var ran []string
	_ = m.WithTx(context.Background(), func(ctx context.Context) error {
		return m.WithTx(ctx, func(ctx context.Context) error {
			AfterCommit(ctx, func(context.Context) {
				if !db.tx.committed {
					t.Error("hook ran before commit")
				}
				ran = append(ran, "committed")
			})
			if len(ran) != 0 {
				t.Fatal("hook ran inside the transaction")
			}
			return nil
		})
	})
	_ = m.WithTx(context.Background(), func(ctx context.Context) error {
		AfterCommit(ctx, func(context.Context) { ran = append(ran, "rolled back") })
		return errors.New("boom")
	})
	AfterCommit(context.Background(), func(context.Context) { ran = append(ran, "no tx") })
	if strings.Join(ran, ",") != "committed,no tx" {
		t.Fatalf("ran = %v", ran)
	}
}

func TestPrivilegeProblems(t *testing.T) {
	if p := (PrivilegeReport{}).Problems(); len(p) != 0 {
		t.Fatalf("least-privilege role reported %v", p)
	}
	if p := (PrivilegeReport{Superuser: true, SchemaOwner: true, CanCreate: true}).Problems(); len(p) != 3 {
		t.Fatalf("problems = %v", p)
	}
}

func TestIsSQLState(t *testing.T) {
	err := &pgconn.PgError{Code: SQLStateExclusionViolation}
	if !IsSQLState(err, SQLStateExclusionViolation) || IsSQLState(errors.New("x"), SQLStateUniqueViolation) {
		t.Fatal("IsSQLState mismatch")
	}
}

func TestConnectDoesNotLeakDSN(t *testing.T) {
	_, err := Connect(context.Background(), Config{URL: "postgres://user:s3cr3t@%zz"})
	if err == nil || strings.Contains(err.Error(), "s3cr3t") {
		t.Fatalf("error must not contain password: %v", err)
	}
}
