// Package payments is the payments module: Cashfree orders and payment
// sessions, server-side verification, webhooks, reconciliation and refunds.
//
// Owned tables: payments, payment_events, refunds (the refunds module will
// add admin refund endpoints on top of the same table).
//
// The backend is the source of truth. The app opens Cashfree checkout with
// the payment_session_id of an order the server created for the
// server-calculated amount. The SDK's success callback only tells the app to
// ask the server: a booking becomes paid only after the server has seen the
// payment through Cashfree itself (a signature-verified webhook, or the
// order's payments fetched from the API). See docs/PAYMENTS.md.
package payments

import (
	"context"
	"errors"
	"net/http"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/internal/bookings"
	"github.com/trilineum/legaladvisory/backend/internal/module"
	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/cashfree"
	"github.com/trilineum/legaladvisory/backend/pkg/database"
	"github.com/trilineum/legaladvisory/backend/pkg/middleware"
	"github.com/trilineum/legaladvisory/backend/pkg/ratelimit"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// Name is the module's stable identifier.
const Name = "payments"

// BookingDesk is what this module needs from the bookings module.
type BookingDesk interface {
	Payable(ctx context.Context, bookingID uuid.UUID) (*bookings.Payable, error)
	StartPayment(ctx context.Context, bookingID uuid.UUID, reference string) error
	PaymentFailed(ctx context.Context, bookingID uuid.UUID) error
	PaymentCaptured(ctx context.Context, bookingID uuid.UUID, amount int64, currency, reference string) (string, error)
	RefundCompleted(ctx context.Context, bookingID uuid.UUID) error
	RefundsDue(ctx context.Context, limit int) ([]bookings.RefundDue, error)
}

// Ledger records money movements (payouts module). Every call joins the
// transaction in ctx and is idempotent per payment or refund.
type Ledger interface {
	// BookingPaymentCaptured records a booking's payment and how it divides.
	BookingPaymentCaptured(ctx context.Context, paymentID, bookingID uuid.UUID, amount int64) error
	// BookingRefund records a refund of a booking's payment.
	BookingRefund(ctx context.Context, refundID, paymentID, bookingID uuid.UUID, amount int64) error
	// UnallocatedCapture records money that belongs to no booking (a duplicate
	// or wrong payment) and is owed back.
	UnallocatedCapture(ctx context.Context, paymentID uuid.UUID, amount int64) error
	// UnallocatedRefund records returning such money.
	UnallocatedRefund(ctx context.Context, refundID, paymentID uuid.UUID, amount int64) error
}

// Customers gives the payer's contact details, which Cashfree requires on
// every order (a 10-digit phone; email and name when known).
type Customers interface {
	PaymentContact(ctx context.Context, userID uuid.UUID) (phone, email, name string, err error)
}

// Options wires dependencies.
type Options struct {
	Bookings BookingDesk
	// Gateway is the Cashfree API; nil disables payments (503).
	Gateway   cashfree.Gateway
	Ledger    Ledger
	Customers Customers
}

// Module is the payments module.
type Module struct {
	deps     module.Deps
	bookings BookingDesk
	gateway  cashfree.Gateway
	people   Customers
	v        *validator.Validator
	audit    auditlog.Recorder
	ledger   Ledger
	now      func() time.Time
}

// New constructs the module. Without a ledger, recording money fails and
// the change it belongs to is rolled back: money never moves unrecorded.
func New(deps module.Deps, opts Options) *Module {
	rec := deps.Audit
	if rec == nil {
		rec = auditlog.Discard{}
	}
	ledger := opts.Ledger
	if ledger == nil {
		ledger = noLedger{}
	}
	return &Module{deps: deps, bookings: opts.Bookings, gateway: opts.Gateway, people: opts.Customers, v: deps.Validator, audit: rec,
		ledger: ledger, now: time.Now}
}

var errNoLedger = errors.New("payments: no ledger configured")

type noLedger struct{}

func (noLedger) BookingPaymentCaptured(context.Context, uuid.UUID, uuid.UUID, int64) error {
	return errNoLedger
}
func (noLedger) BookingRefund(context.Context, uuid.UUID, uuid.UUID, uuid.UUID, int64) error {
	return errNoLedger
}
func (noLedger) UnallocatedCapture(context.Context, uuid.UUID, int64) error { return errNoLedger }
func (noLedger) UnallocatedRefund(context.Context, uuid.UUID, uuid.UUID, int64) error {
	return errNoLedger
}

// SetNow replaces the module's clock (tests and tools only).
func (m *Module) SetNow(now func() time.Time) { m.now = now }

// Name implements module.Module.
func (m *Module) Name() string { return Name }

var (
	limitOrdersPerUser  = ratelimit.Limit{Rate: 20, Burst: 20, Period: time.Hour}
	limitVerifyPerUser  = ratelimit.Limit{Rate: 30, Burst: 30, Period: time.Hour}
	limitWebhooksPerIP  = ratelimit.Limit{Rate: 600, Burst: 600, Period: time.Minute}
	maxWebhookBodyBytes = int64(256 << 10)
)

// RegisterRoutes implements module.Module.
func (m *Module) RegisterRoutes(r chi.Router) {
	w := response.Wrap
	// Cashfree calls this; it is authenticated by its signature, not a token.
	r.With(m.limit(middleware.ByClientIP("payments-webhook", limitWebhooksPerIP), true)).Post("/webhooks/cashfree", w(m.webhook))
	if m.deps.Authenticate == nil || m.bookings == nil {
		return
	}
	r.With(m.deps.Authenticate, authz.RequirePermission("payment.read")).Get("/admin/payments", w(m.adminListPayments))
	r.With(m.deps.Authenticate, authz.RequirePermission("refund.read")).Get("/admin/refunds", w(m.adminListRefunds))
	r.Group(func(r chi.Router) {
		r.Use(m.deps.Authenticate, authz.RequireRoles(authz.RoleClient))
		r.With(m.limit(middleware.ByUser("payments-orders", limitOrdersPerUser), false)).Post("/payments/orders", w(m.createOrder))
		r.With(m.limit(middleware.ByUser("payments-verify", limitVerifyPerUser), false)).Post("/payments/verify", w(m.verify))
		r.Get("/payments/{paymentID}", w(m.get))
	})
}

func (m *Module) limit(key middleware.RateLimitPolicy, failOpen bool) func(http.Handler) http.Handler {
	if m.deps.Limiter == nil {
		return func(next http.Handler) http.Handler { return next }
	}
	return middleware.RateLimit(m.deps.Limiter, key, middleware.RateLimitOptions{FailOpen: failOpen})
}

func (m *Module) db(ctx context.Context) database.DBTX { return m.deps.Tx.Conn(ctx) }

func (m *Module) enabled() error {
	if m.gateway == nil || m.deps.Config.Payments.SecretKey == "" || m.people == nil {
		return response.Unavailable("Payments are not available right now.")
	}
	return nil
}

// Error codes owned by the payments module.
const (
	CodeProviderUnavailable = "PAYMENT_PROVIDER_UNAVAILABLE"
	CodeNotPayable          = "BOOKING_NOT_PAYABLE"
	CodeInvalidWebhook      = "INVALID_WEBHOOK_SIGNATURE"
	CodePaymentContact      = "PAYMENT_CONTACT_REQUIRED"
)

// Codes lists the module's error codes.
var Codes = []string{CodeProviderUnavailable, CodeNotPayable, CodeInvalidWebhook, CodePaymentContact}

func errProviderUnavailable() *response.Error {
	return response.NewError(http.StatusServiceUnavailable, CodeProviderUnavailable,
		"The payment provider could not be reached. Please try again in a moment.")
}

var (
	_ module.Module     = (*Module)(nil)
	_ module.Background = (*Module)(nil)
)
