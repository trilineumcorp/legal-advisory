package payouts

import (
	"context"
	"errors"
	"fmt"

	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/pkg/pricing"
)

// Accounts. Lawyer accounts are what the platform owes a lawyer; their
// balance is credits minus debits.
const (
	AccountLawyerPending   = "LAWYER_PENDING"   // earned, not yet released
	AccountLawyerAvailable = "LAWYER_AVAILABLE" // can be paid out
	AccountLawyerInPayout  = "LAWYER_IN_PAYOUT" // held for an open payout
	AccountCash            = "PLATFORM_CASH"
	AccountCommission      = "PLATFORM_COMMISSION"
	AccountTaxPayable      = "PLATFORM_TAX_PAYABLE"
	AccountRefundsOwed     = "PLATFORM_REFUNDS"
	AccountAdjustments     = "PLATFORM_ADJUSTMENTS"
)

// Entry kinds (ledger_entries.event_type).
const (
	EventPaymentCaptured = "PAYMENT_CAPTURED"
	EventBookingAmount   = "BOOKING_AMOUNT"
	EventPlatformFee     = "PLATFORM_FEE"
	EventReleased        = "EARNING_RELEASED"
	EventRefund          = "REFUND"
	EventAdjustment      = "ADJUSTMENT"
	EventPayout          = "PAYOUT"
	EventPayoutFailed    = "PAYOUT_FAILED"
	EventPayoutReversed  = "PAYOUT_REVERSED"
)

const (
	debit  = "DEBIT"
	credit = "CREDIT"
)

// line is one ledger entry of a journal.
type line struct {
	Account   string
	Lawyer    *uuid.UUID
	Direction string
	Amount    int64
	Event     string
}

// journal is a set of entries that balance, posted together.
type journal struct {
	// Key makes the journal idempotent: posting the same key twice posts once.
	Key                              string
	Booking, Payment, Refund, Payout *uuid.UUID
	Description                      *string
	CreatedBy                        *uuid.UUID
	Lines                            []line
}

var errUnbalanced = errors.New("ledger: journal does not balance")

// post writes a journal in the transaction in ctx. It returns false if a
// journal with the same key already exists. Zero lines are dropped. The
// database checks the balance again at commit and refuses any UPDATE or
// DELETE of an entry.
func (m *Module) post(ctx context.Context, j journal) (bool, error) {
	var lines []line
	var balance int64
	for _, l := range j.Lines {
		if l.Amount < 0 {
			return false, fmt.Errorf("ledger: negative amount on %s", l.Account)
		}
		if l.Amount == 0 {
			continue
		}
		if l.Direction == debit {
			balance += l.Amount
		} else {
			balance -= l.Amount
		}
		lines = append(lines, l)
	}
	if balance != 0 {
		return false, errUnbalanced
	}
	if len(lines) == 0 {
		return false, nil
	}
	db := m.deps.Tx.Conn(ctx)
	var exists bool
	if err := db.QueryRow(ctx, `SELECT EXISTS (SELECT 1 FROM ledger_entries WHERE idempotency_key = $1)`, j.Key).Scan(&exists); err != nil || exists {
		return false, err
	}
	journalID, err := uuid.NewV7()
	if err != nil {
		return false, err
	}
	for _, l := range lines {
		id, err := uuid.NewV7()
		if err != nil {
			return false, err
		}
		if _, err := db.Exec(ctx, `
			INSERT INTO ledger_entries (id, journal_id, account, lawyer_id, direction, amount, event_type, booking_id, payment_id, refund_id,
			                            payout_id, idempotency_key, description, created_by)
			VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14)`,
			id, journalID, l.Account, l.Lawyer, l.Direction, l.Amount, l.Event, j.Booking, j.Payment, j.Refund, j.Payout,
			j.Key, j.Description, j.CreatedBy); err != nil {
			return false, err
		}
	}
	return true, nil
}

// share returns amount × part / whole, rounded half-up.
func share(amount, part, whole int64) int64 {
	if whole == 0 {
		return 0
	}
	return (2*amount*part + whole) / (2 * whole)
}

// BookingPaymentCaptured implements payments.Ledger. The client paid the
// booking total; the lawyer is owed the consultation fee less the platform's
// commission, held as pending until the booking settles:
//
//	DEBIT  PLATFORM_CASH         total
//	CREDIT LAWYER_PENDING        consultation fee         (BOOKING_AMOUNT)
//	DEBIT  LAWYER_PENDING        commission               (PLATFORM_FEE)
//	CREDIT PLATFORM_COMMISSION   commission + platform fee
//	CREDIT PLATFORM_TAX_PAYABLE  tax
func (m *Module) BookingPaymentCaptured(ctx context.Context, paymentID, bookingID uuid.UUID, amount int64) error {
	c, err := m.bookings.ChargesFor(ctx, bookingID)
	if err != nil {
		return err
	}
	if c == nil || c.Total != amount {
		return fmt.Errorf("ledger: payment %s does not match booking %s", paymentID, bookingID)
	}
	lawyer := c.LawyerID
	_, err = m.post(ctx, journal{Key: "capture:" + paymentID.String(), Booking: &bookingID, Payment: &paymentID, Lines: []line{
		{AccountCash, nil, debit, c.Total, EventPaymentCaptured},
		{AccountLawyerPending, &lawyer, credit, c.ConsultationFee, EventBookingAmount},
		{AccountLawyerPending, &lawyer, debit, c.Commission, EventPlatformFee},
		{AccountCommission, nil, credit, c.Commission + c.PlatformFee, EventPlatformFee},
		{AccountTaxPayable, nil, credit, c.Tax, EventPaymentCaptured},
	}})
	return err
}

// refundSplit divides a refund across the parts of the booking total in
// proportion: tax and the client's platform fee by their share of the total,
// the rest from the consultation fee, and the lawyer's commission on that
// part back to the lawyer. A full refund reverses the payment exactly.
type refundSplit struct {
	Tax, PlatformFee, Fee, Commission int64
}

func splitRefund(c *bookingsCharges, amount int64) refundSplit {
	if amount == c.Total {
		return refundSplit{Tax: c.Tax, PlatformFee: c.PlatformFee, Fee: c.ConsultationFee, Commission: c.Commission}
	}
	s := refundSplit{Tax: share(amount, c.Tax, c.Total), PlatformFee: share(amount, c.PlatformFee, c.Total)}
	s.Fee = amount - s.Tax - s.PlatformFee
	s.Commission = pricing.Commission(s.Fee, c.CommissionRateBPS)
	return s
}

// bookingsCharges keeps splitRefund testable without the bookings module.
type bookingsCharges struct {
	ConsultationFee, PlatformFee, Tax, Total, Commission int64
	CommissionRateBPS                                    int
}

// BookingRefund implements payments.Ledger. The lawyer gives back the
// refunded part of the fee less its commission, from pending earnings if the
// booking has not been released, otherwise from the available balance (which
// may then go below zero and is recovered from later earnings).
func (m *Module) BookingRefund(ctx context.Context, refundID, paymentID, bookingID uuid.UUID, amount int64) error {
	c, err := m.bookings.ChargesFor(ctx, bookingID)
	if err != nil {
		return err
	}
	if c == nil || amount <= 0 || amount > c.Total {
		return fmt.Errorf("ledger: refund %s does not fit booking %s", refundID, bookingID)
	}
	s := splitRefund(&bookingsCharges{ConsultationFee: c.ConsultationFee, PlatformFee: c.PlatformFee, Tax: c.Tax, Total: c.Total,
		Commission: c.Commission, CommissionRateBPS: c.CommissionRateBPS}, amount)
	var released bool
	if err := m.deps.Tx.Conn(ctx).QueryRow(ctx, `SELECT EXISTS (SELECT 1 FROM ledger_entries WHERE booking_id = $1 AND event_type = 'EARNING_RELEASED')`,
		bookingID).Scan(&released); err != nil {
		return err
	}
	from := AccountLawyerPending
	if released {
		from = AccountLawyerAvailable
	}
	lawyer := c.LawyerID
	_, err = m.post(ctx, journal{Key: "refund:" + refundID.String(), Booking: &bookingID, Payment: &paymentID, Refund: &refundID, Lines: []line{
		{AccountCash, nil, credit, amount, EventRefund},
		{from, &lawyer, debit, s.Fee, EventRefund},
		{from, &lawyer, credit, s.Commission, EventPlatformFee},
		{AccountCommission, nil, debit, s.Commission + s.PlatformFee, EventRefund},
		{AccountTaxPayable, nil, debit, s.Tax, EventRefund},
	}})
	return err
}

// UnallocatedCapture implements payments.Ledger.
func (m *Module) UnallocatedCapture(ctx context.Context, paymentID uuid.UUID, amount int64) error {
	_, err := m.post(ctx, journal{Key: "capture:" + paymentID.String(), Payment: &paymentID, Lines: []line{
		{AccountCash, nil, debit, amount, EventPaymentCaptured},
		{AccountRefundsOwed, nil, credit, amount, EventPaymentCaptured},
	}})
	return err
}

// UnallocatedRefund implements payments.Ledger.
func (m *Module) UnallocatedRefund(ctx context.Context, refundID, paymentID uuid.UUID, amount int64) error {
	_, err := m.post(ctx, journal{Key: "refund:" + refundID.String(), Payment: &paymentID, Refund: &refundID, Lines: []line{
		{AccountRefundsOwed, nil, debit, amount, EventRefund},
		{AccountCash, nil, credit, amount, EventRefund},
	}})
	return err
}

// Balances is what the platform owes a lawyer, by account.
type Balances struct {
	Pending   int64 `json:"pending"`
	Available int64 `json:"available"`
	InPayout  int64 `json:"in_payout"`
	// Total is all three: earned and not yet paid out.
	Total int64 `json:"total"`
}

func (m *Module) balances(ctx context.Context, lawyerID uuid.UUID) (Balances, error) {
	var b Balances
	err := m.deps.Tx.Conn(ctx).QueryRow(ctx, `
		SELECT coalesce(sum(CASE WHEN account = 'LAWYER_PENDING' THEN signed END), 0),
		       coalesce(sum(CASE WHEN account = 'LAWYER_AVAILABLE' THEN signed END), 0),
		       coalesce(sum(CASE WHEN account = 'LAWYER_IN_PAYOUT' THEN signed END), 0)
		  FROM (SELECT account, CASE direction WHEN 'CREDIT' THEN amount ELSE -amount END AS signed
		          FROM ledger_entries WHERE lawyer_id = $1) e`, lawyerID).Scan(&b.Pending, &b.Available, &b.InPayout)
	b.Total = b.Pending + b.Available + b.InPayout
	return b, err
}

// HasUnsettledBalance reports whether the lawyer is still owed money or has
// a payout under way. Used to block account deletion until money is settled.
func (m *Module) HasUnsettledBalance(ctx context.Context, lawyerProfileID uuid.UUID) (bool, error) {
	b, err := m.balances(ctx, lawyerProfileID)
	return b.Total != 0, err
}
