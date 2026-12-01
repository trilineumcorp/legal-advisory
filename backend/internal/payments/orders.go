package payments

import (
	"context"
	"errors"
	"net/http"
	"strings"
	"time"
	"unicode"

	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/cashfree"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// Checkout is what the app needs to open Cashfree checkout: the order and
// its payment session. The amount comes from the booking total on the
// server; the app only displays it. No key or secret is ever included.
type Checkout struct {
	Provider         string `json:"provider"` // CASHFREE
	OrderID          string `json:"order_id"`
	PaymentSessionID string `json:"payment_session_id"`
	Environment      string `json:"environment"` // SANDBOX or PRODUCTION (the SDK's CFEnvironment)
	Amount           int64  `json:"amount"`
	Currency         string `json:"currency"`
}

// PaymentView is a payment as its payer sees it.
type PaymentView struct {
	ID             uuid.UUID  `json:"id"`
	BookingID      uuid.UUID  `json:"booking_id"`
	Status         string     `json:"status"`
	Amount         int64      `json:"amount"`
	RefundedAmount int64      `json:"refunded_amount"`
	Currency       string     `json:"currency"`
	Method         *string    `json:"method"`
	FailedAttempts int        `json:"failed_attempts"`
	CapturedAt     *time.Time `json:"captured_at"`
	CreatedAt      time.Time  `json:"created_at"`
	Checkout       *Checkout  `json:"checkout,omitempty"`
}

func (m *Module) view(p *payment, withCheckout bool) PaymentView {
	v := PaymentView{ID: p.ID, BookingID: p.BookingID, Status: p.Status, Amount: p.Amount, RefundedAmount: p.RefundedAmount,
		Currency: p.Currency, Method: p.Method, FailedAttempts: p.FailedAttempts, CapturedAt: p.CapturedAt, CreatedAt: p.CreatedAt.UTC()}
	if withCheckout && p.SessionID != nil {
		v.Checkout = &Checkout{Provider: ProviderCashfree, OrderID: p.OrderID, PaymentSessionID: *p.SessionID,
			Environment: strings.ToUpper(m.gateway.Environment()), Amount: p.Amount, Currency: p.Currency}
	}
	return v
}

type orderRequest struct {
	BookingID uuid.UUID `json:"booking_id" validate:"required"`
}

// cashfreePhone turns an E.164 Indian number into the 10 digits Cashfree
// requires ("" when the number cannot be one).
func cashfreePhone(e164 string) string {
	digits := strings.Map(func(r rune) rune {
		if unicode.IsDigit(r) {
			return r
		}
		return -1
	}, e164)
	if len(digits) == 12 && strings.HasPrefix(digits, "91") {
		digits = digits[2:]
	}
	if len(digits) != 10 {
		return ""
	}
	return digits
}

// orderExpiry ends checkout with the booking hold, and never sooner than
// 16 minutes from now (Cashfree needs a short minimum). A payment made after
// the hold ended is refunded, never kept (docs/PAYMENTS.md).
func (m *Module) orderExpiry(hold *time.Time) *time.Time {
	t := m.now().Add(16 * time.Minute)
	if hold != nil && hold.After(t) {
		t = *hold
	}
	t = t.UTC().Truncate(time.Second)
	return &t
}

// createOrder is POST /payments/orders. The client names a booking; the
// server charges that booking's total. Repeating the request returns the
// same open order and payment session (one per booking), so a double tap or
// a retry after a network drop never creates two charges.
func (m *Module) createOrder(w http.ResponseWriter, r *http.Request) error {
	if err := m.enabled(); err != nil {
		return err
	}
	var in orderRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	p, err := authz.MustPrincipal(r.Context())
	if err != nil {
		return err
	}
	var row *payment
	created := false
	err = m.deps.Tx.WithTx(r.Context(), func(ctx context.Context) error {
		// One order creation per booking at a time.
		if _, err := m.db(ctx).Exec(ctx, `SELECT pg_advisory_xact_lock(hashtextextended('payment-order:' || $1::text, 0))`, in.BookingID); err != nil {
			return err
		}
		bk, err := m.bookings.Payable(ctx, in.BookingID)
		if err != nil {
			return err
		}
		if bk == nil || bk.ClientID != p.UserID {
			return response.NotFound()
		}
		if !bk.IsPayable(m.now()) {
			return response.Conflict(CodeNotPayable, "This booking cannot be paid now (it is already paid, cancelled or its hold has expired).")
		}
		if !bk.LawyerApproved {
			return response.Conflict(CodeNotPayable, "This lawyer is not taking bookings at the moment, so this booking cannot be paid. Nothing has been charged.")
		}
		if row, err = scanPayment(m.db(ctx).QueryRow(ctx, `SELECT `+paymentCols+` FROM payments
			WHERE booking_id = $1 AND provider = 'CASHFREE' AND status = 'CREATED' FOR UPDATE`, in.BookingID)); err != nil {
			return err
		}
		if row == nil {
			if row, err = m.newOrder(ctx, p, in.BookingID); err != nil {
				return err
			}
			created = true
		}
		// PENDING -> PAYMENT_PENDING (a no-op when already started with this order).
		return m.bookings.StartPayment(ctx, row.BookingID, row.OrderID)
	})
	if err != nil {
		return err
	}
	if created {
		response.Created(w, m.view(row, true), "Open checkout with this payment session.")
	} else {
		response.OK(w, m.view(row, true), "Open checkout with this payment session.")
	}
	return nil
}

// newOrder creates the Cashfree order for a payable booking and records it.
func (m *Module) newOrder(ctx context.Context, p *authz.Principal, bookingID uuid.UUID) (*payment, error) {
	bk, err := m.bookings.Payable(ctx, bookingID)
	if err != nil {
		return nil, err
	}
	phone, email, name, err := m.people.PaymentContact(ctx, p.UserID)
	if err != nil {
		return nil, err
	}
	if phone = cashfreePhone(phone); phone == "" {
		return nil, response.Conflict(CodePaymentContact, "Add an Indian mobile number to your account to pay.")
	}
	id, err := uuid.NewV7()
	if err != nil {
		return nil, err
	}
	// The amount is the booking total. Cashfree is called inside the
	// transaction; if it fails nothing is written.
	order, err := m.createProviderOrder(ctx, cashfree.OrderInput{OrderID: orderIDFor(id), Amount: cashfree.Amount(bk.Total),
		Currency: bk.Currency, Customer: cashfree.Customer{ID: strings.ReplaceAll(p.UserID.String(), "-", ""), Phone: phone,
			Email: email, Name: name}, ExpiryTime: m.orderExpiry(bk.HoldExpiresAt), Note: truncate("Booking "+bk.Reference, 200),
		Tags:      map[string]string{"booking_id": bk.ID.String(), "booking_reference": bk.Reference},
		NotifyURL: m.deps.Config.Payments.NotifyURL, Idempotency: id.String()})
	if err != nil {
		return nil, err
	}
	if int64(order.OrderAmount) != bk.Total || order.PaymentSessionID == "" || order.OrderStatus != cashfree.OrderActive {
		m.warn(ctx, "cashfree order does not match the booking", "booking_id", bk.ID, "order_status", order.OrderStatus)
		return nil, errProviderUnavailable()
	}
	if _, err := m.db(ctx).Exec(ctx, `INSERT INTO payments (id, booking_id, payer_id, provider, provider_order_id, provider_session_id,
		amount, currency) VALUES ($1, $2, $3, 'CASHFREE', $4, $5, $6, $7)`,
		id, bk.ID, p.UserID, order.OrderID, order.PaymentSessionID, bk.Total, bk.Currency); err != nil {
		return nil, err
	}
	if err := m.audit.Record(ctx, auditlog.Entry{Action: "payment.order_created", ActorID: auditlog.ID(p.UserID),
		ActorRoles: p.RoleNames(), ResourceType: "payment", ResourceID: auditlog.ID(id),
		Changes: map[string]any{"booking_id": bk.ID, "amount": bk.Total, "provider": ProviderCashfree}}); err != nil {
		return nil, err
	}
	return m.paymentByID(ctx, id, false)
}

// createProviderOrder creates the Cashfree order. If the call timed out or
// the connection dropped, Cashfree may have created the order anyway: it is
// looked up once by its order_id before giving up, so it is adopted rather
// than duplicated.
func (m *Module) createProviderOrder(ctx context.Context, in cashfree.OrderInput) (*cashfree.Order, error) {
	order, err := m.gateway.CreateOrder(ctx, in)
	if errors.Is(err, cashfree.ErrUnavailable) {
		if found, gerr := m.gateway.GetOrder(ctx, in.OrderID); gerr == nil {
			return found, nil
		}
		m.warn(ctx, "cashfree unavailable while creating an order", "error", err)
		return nil, errProviderUnavailable()
	}
	var apiErr *cashfree.APIError
	if errors.As(err, &apiErr) {
		// Cashfree refused the order (bad data or credentials): logged with
		// its code, never the request.
		m.warn(ctx, "cashfree refused an order", "status", apiErr.Status, "code", apiErr.Code, "type", apiErr.Type)
		return nil, errProviderUnavailable()
	}
	return order, err
}

type verifyRequest struct {
	OrderID string `json:"order_id" validate:"required,min=3,max=45"`
}

// verify is POST /payments/verify, called by the app when checkout returns
// (the SDK's success callback, or after an error or cancellation). The app's
// report is never taken as proof: the server fetches the order's payments
// from Cashfree and applies what Cashfree says. While the bank is still
// processing, or if Cashfree cannot be reached, it answers 202 and the
// webhook or reconciliation finishes the job.
func (m *Module) verify(w http.ResponseWriter, r *http.Request) error {
	if err := m.enabled(); err != nil {
		return err
	}
	var in verifyRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	p, err := authz.MustPrincipal(r.Context())
	if err != nil {
		return err
	}
	row, err := m.paymentByOrder(r.Context(), in.OrderID, false)
	if err != nil {
		return err
	}
	if row == nil || row.PayerID != p.UserID {
		return response.NotFound()
	}
	pending, err := m.syncOrder(r.Context(), row.OrderID, "checkout")
	if errors.Is(err, cashfree.ErrUnavailable) {
		response.JSON(w, http.StatusAccepted, m.view(row, false), "Confirming your payment with the bank. This can take a minute.")
		return nil
	}
	if err != nil {
		return err
	}
	if row, err = m.paymentByID(r.Context(), row.ID, false); err != nil {
		return err
	}
	if pending && row.Status == StatusCreated {
		response.JSON(w, http.StatusAccepted, m.view(row, false), "Confirming your payment with the bank. This can take a minute.")
		return nil
	}
	response.OK(w, m.view(row, false), "")
	return nil
}

// syncOrder fetches an order's payment attempts from Cashfree and applies
// them, successful ones first so a failure never hides a capture. It reports
// whether the latest attempt is still pending (or none was made yet).
func (m *Module) syncOrder(ctx context.Context, orderID, source string) (pending bool, err error) {
	attempts, err := m.gateway.GetOrderPayments(ctx, orderID)
	if err != nil {
		return false, err
	}
	if len(attempts) == 0 {
		return true, nil
	}
	for _, success := range []bool{true, false} {
		for i := range attempts {
			if (attempts[i].PaymentStatus == cashfree.PaymentSuccess) != success {
				continue
			}
			if attempts[i].OrderID == "" {
				attempts[i].OrderID = orderID
			}
			out, err := m.applyAndFollowUp(ctx, &attempts[i], source)
			if err != nil {
				return false, err
			}
			if i == len(attempts)-1 && out != nil {
				pending = out.pending
			}
		}
	}
	return pending, nil
}

// applyAndFollowUp applies a provider payment in its own transaction, then
// sends any refunds it caused.
func (m *Module) applyAndFollowUp(ctx context.Context, cp *cashfree.Payment, source string) (*outcome, error) {
	var out *outcome
	err := m.deps.Tx.WithTx(ctx, func(ctx context.Context) error {
		var err error
		out, err = m.applyProviderPayment(ctx, cp, source)
		return err
	})
	if err != nil {
		return nil, err
	}
	m.followUp(ctx, out)
	return out, nil
}

// followUp performs provider calls that must not run inside a transaction
// that holds locks for long. Failures are retried by reconciliation.
func (m *Module) followUp(ctx context.Context, out *outcome) {
	if out == nil {
		return
	}
	for _, id := range out.sendRefunds {
		if err := m.sendRefund(ctx, id); err != nil {
			m.warn(ctx, "refund not sent; reconciliation will retry", "refund_id", id, "error", err)
		}
	}
}

func (m *Module) get(w http.ResponseWriter, r *http.Request) error {
	id, err := validator.PathUUID(r, "paymentID")
	if err != nil {
		return err
	}
	p, err := authz.MustPrincipal(r.Context())
	if err != nil {
		return err
	}
	row, err := m.paymentByID(r.Context(), id, false)
	if err != nil {
		return err
	}
	if row == nil || row.PayerID != p.UserID {
		return response.NotFound()
	}
	response.OK(w, m.view(row, false), "")
	return nil
}

// warn logs without request bodies, signatures or secrets.
func (m *Module) warn(ctx context.Context, msg string, args ...any) {
	if m.deps.Logger != nil {
		m.deps.Logger.WarnContext(ctx, msg, args...)
	}
}
