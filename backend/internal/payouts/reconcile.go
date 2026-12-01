package payouts

import (
	"context"
	"encoding/json"
	"net/http"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/internal/payments"
	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
)

// Issue kinds found by reconciliation.
const (
	IssuePaymentMissing    = "PAYMENT_NOT_IN_LEDGER"
	IssuePaymentAmount     = "PAYMENT_AMOUNT_DIFFERS"
	IssueRefundMissing     = "REFUND_NOT_IN_LEDGER"
	IssueRefundAmount      = "REFUND_AMOUNT_DIFFERS"
	IssueUnknownPayment    = "LEDGER_PAYMENT_UNKNOWN"
	IssueUnknownRefund     = "LEDGER_REFUND_UNKNOWN"
	IssuePayoutMismatch    = "PAYOUT_LEDGER_MISMATCH"
	IssueJournalUnbalanced = "JOURNAL_UNBALANCED"
	IssueNegativeBalance   = "LAWYER_NEGATIVE_BALANCE"
	maxIssues              = 500
	reconcileBatch         = 500
)

// Issue is one thing that does not match. It holds identifiers and amounts
// only.
type Issue struct {
	Kind     string     `json:"kind"`
	ID       *uuid.UUID `json:"id,omitempty"`
	LawyerID *uuid.UUID `json:"lawyer_id,omitempty"`
	Expected *int64     `json:"expected,omitempty"`
	Actual   *int64     `json:"actual,omitempty"`
}

// Run is one reconciliation.
type Run struct {
	ID          uuid.UUID      `json:"id"`
	StartedAt   time.Time      `json:"started_at"`
	FinishedAt  time.Time      `json:"finished_at"`
	TriggeredBy *uuid.UUID     `json:"triggered_by"`
	Checked     map[string]int `json:"checked"`
	IssueCount  int            `json:"issue_count"`
	Issues      []Issue        `json:"issues"`
}

type reconciler struct {
	issues []Issue
	count  int
}

func (r *reconciler) add(i Issue) {
	r.count++
	if len(r.issues) < maxIssues {
		r.issues = append(r.issues, i)
	}
}

func i64(v int64) *int64 { return &v }

// Reconcile compares the ledger with what happened elsewhere, and checks the
// ledger itself:
//
//   - every captured payment and processed refund appears in the ledger with
//     the same amount, and the ledger has no money for payments or refunds
//     that do not exist;
//   - every payout's ledger entries match its status: money held while
//     PENDING or PROCESSING, paid from cash once COMPLETED, returned when
//     FAILED or REVERSED;
//   - every journal balances (also enforced at commit);
//   - no lawyer's available balance is below zero (possible after a refund
//     of released earnings; recovered from later earnings).
//
// It records the run. Comparing with the payment provider itself is the
// payments module's reconciliation (docs/PAYMENTS.md).
func (m *Module) Reconcile(ctx context.Context, by *uuid.UUID) (*Run, error) {
	run := &Run{StartedAt: m.now(), TriggeredBy: by, Checked: map[string]int{}}
	rc := &reconciler{}
	db := m.deps.Tx.Conn(ctx)

	// Payments and refunds against the cash entries that record them.
	checkMoney := func(name string, list func(context.Context, uuid.UUID, int) ([]payments.Settled, error), column, direction, missing, differs string,
	) (map[uuid.UUID]bool, error) {
		seen := map[uuid.UUID]bool{}
		after := uuid.Nil
		for {
			batch, err := list(ctx, after, reconcileBatch)
			if err != nil || len(batch) == 0 {
				return seen, err
			}
			ids := make([]uuid.UUID, len(batch))
			for i, s := range batch {
				ids[i] = s.ID
				seen[s.ID] = true
			}
			rows, err := db.Query(ctx, `SELECT `+column+`, sum(amount) FROM ledger_entries
				 WHERE account = 'PLATFORM_CASH' AND direction = $2 AND `+column+` = ANY ($1) GROUP BY `+column, ids, direction)
			if err != nil {
				return seen, err
			}
			got := map[uuid.UUID]int64{}
			var k uuid.UUID
			var v int64
			if _, err := pgx.ForEachRow(rows, []any{&k, &v}, func() error { got[k] = v; return nil }); err != nil {
				return seen, err
			}
			for _, s := range batch {
				key := s.ID
				actual, ok := got[key]
				switch {
				case !ok:
					rc.add(Issue{Kind: missing, ID: &key, Expected: i64(s.Amount)})
				case actual != s.Amount:
					rc.add(Issue{Kind: differs, ID: &key, Expected: i64(s.Amount), Actual: i64(actual)})
				}
			}
			run.Checked[name] += len(batch)
			after = batch[len(batch)-1].ID
		}
	}
	paymentIDs, err := checkMoney("payments", m.payments.CapturedPayments, "payment_id", debit, IssuePaymentMissing, IssuePaymentAmount)
	if err != nil {
		return nil, err
	}
	refundIDs, err := checkMoney("refunds", m.payments.ProcessedRefunds, "refund_id", credit, IssueRefundMissing, IssueRefundAmount)
	if err != nil {
		return nil, err
	}
	// Money in the ledger for payments or refunds that did not happen.
	unknown := func(q, kind string, known map[uuid.UUID]bool) error {
		rows, err := db.Query(ctx, q)
		if err != nil {
			return err
		}
		var id uuid.UUID
		var amount int64
		_, err = pgx.ForEachRow(rows, []any{&id, &amount}, func() error {
			if !known[id] {
				x := id
				rc.add(Issue{Kind: kind, ID: &x, Actual: i64(amount)})
			}
			return nil
		})
		return err
	}
	if err := unknown(`SELECT payment_id, sum(amount) FROM ledger_entries WHERE account = 'PLATFORM_CASH' AND direction = 'DEBIT'
		AND payment_id IS NOT NULL GROUP BY payment_id`, IssueUnknownPayment, paymentIDs); err != nil {
		return nil, err
	}
	if err := unknown(`SELECT refund_id, sum(amount) FROM ledger_entries WHERE account = 'PLATFORM_CASH' AND direction = 'CREDIT'
		AND refund_id IS NOT NULL GROUP BY refund_id`, IssueUnknownRefund, refundIDs); err != nil {
		return nil, err
	}

	// Payouts: what each status means for the ledger.
	rows, err := db.Query(ctx, `
		SELECT p.id, p.lawyer_id, p.status, p.amount,
		       coalesce(sum(CASE WHEN e.account = 'LAWYER_IN_PAYOUT' THEN CASE e.direction WHEN 'CREDIT' THEN e.amount ELSE -e.amount END END), 0),
		       coalesce(sum(CASE WHEN e.account = 'PLATFORM_CASH' THEN CASE e.direction WHEN 'CREDIT' THEN e.amount ELSE -e.amount END END), 0)
		  FROM payouts p LEFT JOIN ledger_entries e ON e.payout_id = p.id
		 GROUP BY p.id`)
	if err != nil {
		return nil, err
	}
	var payoutID, lawyerID uuid.UUID
	var status string
	var amount, held, paid int64
	_, err = pgx.ForEachRow(rows, []any{&payoutID, &lawyerID, &status, &amount, &held, &paid}, func() error {
		run.Checked["payouts"]++
		var wantHeld, wantPaid int64
		switch status {
		case StatusPending, StatusProcessing:
			wantHeld = amount
		case StatusCompleted:
			wantPaid = amount
		}
		if held != wantHeld || paid != wantPaid {
			id, l := payoutID, lawyerID
			rc.add(Issue{Kind: IssuePayoutMismatch, ID: &id, LawyerID: &l, Expected: i64(wantHeld + wantPaid), Actual: i64(held + paid)})
		}
		return nil
	})
	if err != nil {
		return nil, err
	}

	// Journals that do not balance (the commit check should make this impossible).
	rows, err = db.Query(ctx, `SELECT journal_id, sum(CASE direction WHEN 'DEBIT' THEN amount ELSE -amount END) FROM ledger_entries
		 GROUP BY journal_id HAVING sum(CASE direction WHEN 'DEBIT' THEN amount ELSE -amount END) <> 0`)
	if err != nil {
		return nil, err
	}
	var journalID uuid.UUID
	var imbalance int64
	if _, err := pgx.ForEachRow(rows, []any{&journalID, &imbalance}, func() error {
		id := journalID
		rc.add(Issue{Kind: IssueJournalUnbalanced, ID: &id, Actual: i64(imbalance)})
		return nil
	}); err != nil {
		return nil, err
	}
	var journals int
	if err := db.QueryRow(ctx, `SELECT count(DISTINCT journal_id) FROM ledger_entries`).Scan(&journals); err != nil {
		return nil, err
	}
	run.Checked["journals"] = journals

	// Lawyers owing money.
	rows, err = db.Query(ctx, `SELECT lawyer_id, sum(CASE direction WHEN 'CREDIT' THEN amount ELSE -amount END) FROM ledger_entries
		 WHERE account = 'LAWYER_AVAILABLE' GROUP BY lawyer_id HAVING sum(CASE direction WHEN 'CREDIT' THEN amount ELSE -amount END) < 0`)
	if err != nil {
		return nil, err
	}
	var balance int64
	if _, err := pgx.ForEachRow(rows, []any{&lawyerID, &balance}, func() error {
		l := lawyerID
		rc.add(Issue{Kind: IssueNegativeBalance, LawyerID: &l, Actual: i64(balance)})
		return nil
	}); err != nil {
		return nil, err
	}

	run.FinishedAt = m.now()
	run.IssueCount = rc.count
	run.Issues = rc.issues
	if run.Issues == nil {
		run.Issues = []Issue{}
	}
	id, err := uuid.NewV7()
	if err != nil {
		return nil, err
	}
	run.ID = id
	checked, _ := json.Marshal(run.Checked)
	issues, _ := json.Marshal(run.Issues)
	if _, err := db.Exec(ctx, `INSERT INTO ledger_reconciliation_runs (id, started_at, finished_at, triggered_by, checked, issue_count, issues)
		VALUES ($1, $2, $3, $4, $5, $6, $7)`, run.ID, run.StartedAt, run.FinishedAt, by, checked, run.IssueCount, issues); err != nil {
		return nil, err
	}
	return run, nil
}

func (m *Module) adminReconcile(w http.ResponseWriter, r *http.Request) error {
	p, err := m.principal(r)
	if err != nil {
		return err
	}
	run, err := m.Reconcile(r.Context(), &p.UserID)
	if err != nil {
		return err
	}
	if err := m.audit.Record(r.Context(), auditlog.Entry{Action: "ledger.reconciled", ActorID: auditlog.ID(p.UserID), ActorRoles: p.RoleNames(),
		ResourceType: "ledger_reconciliation", ResourceID: auditlog.ID(run.ID), Changes: map[string]any{"issues": run.IssueCount}}); err != nil {
		return err
	}
	response.OK(w, run, "")
	return nil
}

// adminReconciliationRuns lists the latest runs, newest first.
func (m *Module) adminReconciliationRuns(w http.ResponseWriter, r *http.Request) error {
	rows, err := m.deps.Tx.Conn(r.Context()).Query(r.Context(), `SELECT id, started_at, finished_at, triggered_by, checked, issue_count, issues
		 FROM ledger_reconciliation_runs ORDER BY started_at DESC LIMIT 20`)
	if err != nil {
		return err
	}
	list, err := pgx.CollectRows(rows, pgx.RowToStructByPos[Run])
	if err != nil {
		return err
	}
	if list == nil {
		list = []Run{}
	}
	response.OK(w, map[string]any{"items": list}, "")
	return nil
}
