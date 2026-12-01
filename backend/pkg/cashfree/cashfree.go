// Package cashfree is a minimal client for the Cashfree Payment Gateway API
// (https://www.cashfree.com/docs/api-reference/payments/latest/overview) and
// its webhook signature check.
//
// Only what the platform needs is implemented: orders, the payments of an
// order, and refunds. The secret key is sent only in the x-client-secret
// header; it is never logged or put into an error. Card, UPI and bank
// details never pass through this package: checkout runs in Cashfree's SDK
// on the device, and payment-method details in responses are not decoded.
package cashfree

import (
	"bytes"
	"context"
	"crypto/hmac"
	"crypto/sha256"
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"strconv"
	"strings"
	"time"
)

// Environments and their API base URLs.
const (
	EnvSandbox    = "sandbox"
	EnvProduction = "production"

	SandboxURL    = "https://sandbox.cashfree.com/pg"
	ProductionURL = "https://api.cashfree.com/pg"

	// APIVersion is the x-api-version this package is written for (the
	// latest Cashfree version when it was written).
	APIVersion = "2026-01-01"
)

// BaseURL returns the API base URL of an environment.
func BaseURL(environment string) string {
	if environment == EnvProduction {
		return ProductionURL
	}
	return SandboxURL
}

// Order statuses (order_status).
const (
	OrderActive               = "ACTIVE" // no successful payment yet; more attempts allowed
	OrderPaid                 = "PAID"
	OrderExpired              = "EXPIRED"
	OrderTerminated           = "TERMINATED"
	OrderTerminationRequested = "TERMINATION_REQUESTED"
)

// Payment statuses (payment_status). Each attempt on an order is a payment.
const (
	PaymentSuccess      = "SUCCESS"
	PaymentFailed       = "FAILED"
	PaymentUserDropped  = "USER_DROPPED"
	PaymentPending      = "PENDING"
	PaymentNotAttempted = "NOT_ATTEMPTED"
	PaymentCancelled    = "CANCELLED"
	PaymentVoid         = "VOID"
	PaymentFlagged      = "FLAGGED" // held for review by Cashfree
)

// Refund statuses (refund_status).
const (
	RefundSuccess         = "SUCCESS"
	RefundPending         = "PENDING"
	RefundPendingApproval = "PENDING_APPROVAL"
	RefundOnHold          = "ONHOLD"
	RefundCancelled       = "CANCELLED"
	RefundRejected        = "REJECTED"
)

// Amount is a sum of money in paise. Cashfree writes rupees with up to two
// decimals (500.00, 10.15); Amount converts exactly, never through floats.
type Amount int64

// MarshalJSON writes rupees with two decimals.
func (a Amount) MarshalJSON() ([]byte, error) {
	return []byte(a.Rupees()), nil
}

// Rupees formats the amount as "123.45".
func (a Amount) Rupees() string {
	sign, v := "", int64(a)
	if v < 0 {
		sign, v = "-", -v
	}
	return fmt.Sprintf("%s%d.%02d", sign, v/100, v%100)
}

// UnmarshalJSON reads a JSON number or numeric string of rupees.
func (a *Amount) UnmarshalJSON(b []byte) error {
	s := strings.Trim(strings.TrimSpace(string(b)), `"`)
	if s == "" || s == "null" {
		*a = 0
		return nil
	}
	v, err := ParseRupees(s)
	if err != nil {
		return err
	}
	*a = v
	return nil
}

// ParseRupees converts "123", "123.4" or "123.45" (also 1.2e2) to paise. More
// than two significant decimals is an error: money is never rounded silently.
func ParseRupees(s string) (Amount, error) {
	if strings.ContainsAny(s, "eE") {
		f, err := strconv.ParseFloat(s, 64)
		if err != nil {
			return 0, fmt.Errorf("cashfree: invalid amount %q", s)
		}
		s = strconv.FormatFloat(f, 'f', -1, 64)
	}
	neg := strings.HasPrefix(s, "-")
	s = strings.TrimPrefix(s, "-")
	whole, frac, _ := strings.Cut(s, ".")
	frac = strings.TrimRight(frac, "0")
	if whole == "" || len(frac) > 2 {
		return 0, fmt.Errorf("cashfree: invalid amount %q", s)
	}
	for len(frac) < 2 {
		frac += "0"
	}
	w, err1 := strconv.ParseInt(whole, 10, 64)
	f, err2 := strconv.ParseInt(frac, 10, 64)
	if err1 != nil || err2 != nil || w > (1<<62)/100 {
		return 0, fmt.Errorf("cashfree: invalid amount %q", s)
	}
	v := w*100 + f
	if neg {
		v = -v
	}
	return Amount(v), nil
}

// ID is an identifier Cashfree sends as a string in API responses and as a
// number in some webhooks (cf_payment_id, cf_refund_id, cf_order_id).
type ID string

// UnmarshalJSON accepts a string or a number.
func (i *ID) UnmarshalJSON(b []byte) error {
	s := strings.TrimSpace(string(b))
	if s == "null" {
		*i = ""
		return nil
	}
	if strings.HasPrefix(s, `"`) {
		var v string
		if err := json.Unmarshal(b, &v); err != nil {
			return err
		}
		*i = ID(v)
		return nil
	}
	*i = ID(s)
	return nil
}

// Order is a Cashfree order.
type Order struct {
	CFOrderID        ID        `json:"cf_order_id"`
	OrderID          string    `json:"order_id"`
	OrderAmount      Amount    `json:"order_amount"`
	OrderCurrency    string    `json:"order_currency"`
	OrderStatus      string    `json:"order_status"`
	PaymentSessionID string    `json:"payment_session_id"`
	OrderExpiryTime  time.Time `json:"order_expiry_time"`
}

// ErrorDetails explains a failed payment.
type ErrorDetails struct {
	ErrorCode        string `json:"error_code"`
	ErrorDescription string `json:"error_description"`
	ErrorReason      string `json:"error_reason"`
	ErrorSource      string `json:"error_source"`
}

// Payment is one payment attempt on an order. Payment-method details (card,
// UPI ID, bank) are deliberately not decoded.
type Payment struct {
	CFPaymentID      ID            `json:"cf_payment_id"`
	OrderID          string        `json:"order_id"`
	PaymentStatus    string        `json:"payment_status"`
	PaymentAmount    Amount        `json:"payment_amount"`
	PaymentCurrency  string        `json:"payment_currency"`
	PaymentMessage   string        `json:"payment_message"`
	PaymentGroup     string        `json:"payment_group"`
	IsCaptured       *bool         `json:"is_captured"`
	PaymentTime      string        `json:"payment_time"`
	ErrorDetails     *ErrorDetails `json:"error_details"`
	PaymentCompleted string        `json:"payment_completion_time"`
}

// Refund is a refund of an order.
type Refund struct {
	CFRefundID        ID     `json:"cf_refund_id"`
	CFPaymentID       ID     `json:"cf_payment_id"`
	RefundID          string `json:"refund_id"`
	OrderID           string `json:"order_id"`
	RefundAmount      Amount `json:"refund_amount"`
	RefundCurrency    string `json:"refund_currency"`
	RefundStatus      string `json:"refund_status"`
	StatusDescription string `json:"status_description"`
}

// Customer identifies the payer. Cashfree requires an ID and a 10-digit phone.
type Customer struct {
	ID    string `json:"customer_id"`
	Phone string `json:"customer_phone"`
	Email string `json:"customer_email,omitempty"`
	Name  string `json:"customer_name,omitempty"`
}

// OrderInput creates an order. OrderID must be unique (3-45 characters:
// letters, digits, _ and -); repeating it makes the request idempotent.
type OrderInput struct {
	OrderID     string            `json:"order_id"`
	Amount      Amount            `json:"order_amount"`
	Currency    string            `json:"order_currency"`
	Customer    Customer          `json:"customer_details"`
	ExpiryTime  *time.Time        `json:"order_expiry_time,omitempty"`
	Note        string            `json:"order_note,omitempty"`
	Tags        map[string]string `json:"order_tags,omitempty"`
	NotifyURL   string            `json:"-"`
	ReturnURL   string            `json:"-"`
	Idempotency string            `json:"-"` // x-idempotency-key (a UUID)
}

// RefundInput refunds part or all of an order's payment. RefundID is the
// platform's own ID (3-40 characters), so a retry finds the same refund.
type RefundInput struct {
	RefundID    string `json:"refund_id"`
	Amount      Amount `json:"refund_amount"`
	Note        string `json:"refund_note,omitempty"`
	Speed       string `json:"refund_speed,omitempty"`
	Idempotency string `json:"-"`
}

// Gateway is the API the payments module uses (faked in tests).
type Gateway interface {
	// CreateOrder creates an order, or returns the existing one if an order
	// with the same ID was created before (a retried request).
	CreateOrder(ctx context.Context, in OrderInput) (*Order, error)
	GetOrder(ctx context.Context, orderID string) (*Order, error)
	GetOrderPayments(ctx context.Context, orderID string) ([]Payment, error)
	// CreateRefund creates a refund, or returns the existing one with the
	// same refund ID.
	CreateRefund(ctx context.Context, orderID string, in RefundInput) (*Refund, error)
	// GetRefund returns a refund, or ErrNotFound.
	GetRefund(ctx context.Context, orderID, refundID string) (*Refund, error)
	Environment() string
}

// ErrUnavailable means Cashfree could not be reached, timed out, rate
// limited the call or failed with a server error; retry later.
var ErrUnavailable = errors.New("cashfree: provider unavailable")

// ErrNotFound is a 404 from Cashfree.
var ErrNotFound = errors.New("cashfree: not found")

// APIError is a 4xx error from Cashfree ({message, code, type}).
type APIError struct {
	Status  int
	Message string `json:"message"`
	Code    string `json:"code"`
	Type    string `json:"type"`
}

func (e *APIError) Error() string {
	return fmt.Sprintf("cashfree: %d %s: %s", e.Status, e.Code, e.Message)
}

// Client calls the Cashfree API.
type Client struct {
	baseURL, appID, secret, version, environment string
	http                                         *http.Client
}

// Config configures a client.
type Config struct {
	AppID, SecretKey, Environment, APIVersion string
	BaseURL                                   string        // empty: the environment's URL (tests use a fake)
	Timeout                                   time.Duration // per request; default 10s
}

// New returns a client.
func New(c Config) *Client {
	base := c.BaseURL
	if base == "" {
		base = BaseURL(c.Environment)
	}
	version := c.APIVersion
	if version == "" {
		version = APIVersion
	}
	timeout := c.Timeout
	if timeout <= 0 {
		timeout = 10 * time.Second
	}
	return &Client{baseURL: strings.TrimRight(base, "/"), appID: c.AppID, secret: c.SecretKey, version: version,
		environment: c.Environment, http: &http.Client{Timeout: timeout}}
}

// Environment reports "sandbox" or "production".
func (c *Client) Environment() string { return c.environment }

func (c *Client) do(ctx context.Context, method, path, idempotency string, body, out any) error {
	var rdr io.Reader
	if body != nil {
		b, err := json.Marshal(body)
		if err != nil {
			return err
		}
		rdr = bytes.NewReader(b)
	}
	req, err := http.NewRequestWithContext(ctx, method, c.baseURL+path, rdr)
	if err != nil {
		return err
	}
	req.Header.Set("x-client-id", c.appID)
	req.Header.Set("x-client-secret", c.secret)
	req.Header.Set("x-api-version", c.version)
	req.Header.Set("Accept", "application/json")
	if body != nil {
		req.Header.Set("Content-Type", "application/json")
	}
	if idempotency != "" {
		req.Header.Set("x-idempotency-key", idempotency)
	}
	resp, err := c.http.Do(req)
	if err != nil {
		// Network errors and timeouts name the path, never the credentials.
		return fmt.Errorf("%w: %s %s: %w", ErrUnavailable, method, path, unwrapNet(err))
	}
	defer func() { _ = resp.Body.Close() }()
	raw, err := io.ReadAll(io.LimitReader(resp.Body, 2<<20))
	if err != nil {
		return fmt.Errorf("%w: reading response: %w", ErrUnavailable, err)
	}
	switch {
	case resp.StatusCode >= 500 || resp.StatusCode == http.StatusTooManyRequests:
		return fmt.Errorf("%w: %s %s returned %d", ErrUnavailable, method, path, resp.StatusCode)
	case resp.StatusCode == http.StatusNotFound:
		return ErrNotFound
	case resp.StatusCode >= 400:
		e := &APIError{Status: resp.StatusCode}
		_ = json.Unmarshal(raw, e)
		return e
	}
	if out == nil {
		return nil
	}
	if err := json.Unmarshal(raw, out); err != nil {
		return fmt.Errorf("cashfree: unexpected response to %s %s: %w", method, path, err)
	}
	return nil
}

func unwrapNet(err error) error {
	var ue *url.Error
	if errors.As(err, &ue) {
		return ue.Err
	}
	return err
}

func isConflict(err error) bool {
	var ae *APIError
	return errors.As(err, &ae) && ae.Status == http.StatusConflict
}

type orderRequest struct {
	OrderInput
	Meta *orderMeta `json:"order_meta,omitempty"`
}

type orderMeta struct {
	NotifyURL string `json:"notify_url,omitempty"`
	ReturnURL string `json:"return_url,omitempty"`
}

// CreateOrder implements Gateway. POST /orders; on 409 (order_already_exists,
// a retry after a timeout) the existing order is returned.
func (c *Client) CreateOrder(ctx context.Context, in OrderInput) (*Order, error) {
	req := orderRequest{OrderInput: in}
	if in.NotifyURL != "" || in.ReturnURL != "" {
		req.Meta = &orderMeta{NotifyURL: in.NotifyURL, ReturnURL: in.ReturnURL}
	}
	var o Order
	err := c.do(ctx, http.MethodPost, "/orders", in.Idempotency, req, &o)
	if isConflict(err) {
		return c.GetOrder(ctx, in.OrderID)
	}
	return &o, err
}

// GetOrder implements Gateway. GET /orders/{order_id}.
func (c *Client) GetOrder(ctx context.Context, orderID string) (*Order, error) {
	var o Order
	return &o, c.do(ctx, http.MethodGet, "/orders/"+url.PathEscape(orderID), "", nil, &o)
}

// GetOrderPayments implements Gateway. GET /orders/{order_id}/payments.
func (c *Client) GetOrderPayments(ctx context.Context, orderID string) ([]Payment, error) {
	var out []Payment
	err := c.do(ctx, http.MethodGet, "/orders/"+url.PathEscape(orderID)+"/payments", "", nil, &out)
	if errors.Is(err, ErrNotFound) {
		return nil, nil
	}
	return out, err
}

// CreateRefund implements Gateway. POST /orders/{order_id}/refunds; a
// refund ID already used returns that refund.
func (c *Client) CreateRefund(ctx context.Context, orderID string, in RefundInput) (*Refund, error) {
	var r Refund
	err := c.do(ctx, http.MethodPost, "/orders/"+url.PathEscape(orderID)+"/refunds", in.Idempotency, in, &r)
	if isConflict(err) {
		return c.GetRefund(ctx, orderID, in.RefundID)
	}
	return &r, err
}

// GetRefund implements Gateway. GET /orders/{order_id}/refunds/{refund_id}.
func (c *Client) GetRefund(ctx context.Context, orderID, refundID string) (*Refund, error) {
	var r Refund
	return &r, c.do(ctx, http.MethodGet, "/orders/"+url.PathEscape(orderID)+"/refunds/"+url.PathEscape(refundID), "", nil, &r)
}

// ---------------------------------------------------------------------------
// Webhook signatures
// ---------------------------------------------------------------------------

// Sign returns Base64(HMAC-SHA256(timestamp + rawBody, key)), the value of
// the x-webhook-signature header Cashfree sends.
func Sign(timestamp string, rawBody []byte, key string) string {
	mac := hmac.New(sha256.New, []byte(key))
	mac.Write([]byte(timestamp))
	mac.Write(rawBody)
	return base64.StdEncoding.EncodeToString(mac.Sum(nil))
}

// VerifyWebhook checks x-webhook-signature against the raw request body and
// x-webhook-timestamp, in constant time, with each key in turn (Cashfree
// signs with the client secret that was active when the event was sent, so
// a previous secret may be listed during a rotation). The body must be the
// exact bytes received: re-encoding parsed JSON changes amounts like 170.00.
func VerifyWebhook(rawBody []byte, timestamp, signature string, keys ...string) bool {
	if timestamp == "" || signature == "" || len(rawBody) == 0 {
		return false
	}
	got, err := base64.StdEncoding.DecodeString(strings.TrimSpace(signature))
	if err != nil {
		return false
	}
	ok := false
	for _, k := range keys {
		if k == "" {
			continue
		}
		mac := hmac.New(sha256.New, []byte(k))
		mac.Write([]byte(timestamp))
		mac.Write(rawBody)
		if hmac.Equal(got, mac.Sum(nil)) {
			ok = true
		}
	}
	return ok
}

// Webhook is a Cashfree webhook (payment and refund events).
type Webhook struct {
	Type      string `json:"type"`
	EventTime string `json:"event_time"`
	Data      struct {
		Order *struct {
			OrderID       string `json:"order_id"`
			OrderAmount   Amount `json:"order_amount"`
			OrderCurrency string `json:"order_currency"`
		} `json:"order"`
		Payment      *Payment      `json:"payment"`
		ErrorDetails *ErrorDetails `json:"error_details"`
		Refund       *Refund       `json:"refund"`
		Charges      *struct {
			ServiceCharge Amount `json:"service_charge"`
			ServiceTax    Amount `json:"service_tax"`
		} `json:"charges_details"`
	} `json:"data"`
}

// Webhook types handled by the platform.
const (
	EventPaymentSuccess     = "PAYMENT_SUCCESS_WEBHOOK"
	EventPaymentFailed      = "PAYMENT_FAILED_WEBHOOK"
	EventPaymentUserDropped = "PAYMENT_USER_DROPPED_WEBHOOK"
	EventPaymentCharges     = "PAYMENT_CHARGES_WEBHOOK"
	EventRefundStatus       = "REFUND_STATUS_WEBHOOK"
	EventAutoRefundStatus   = "AUTO_REFUND_STATUS_WEBHOOK"
)

// PaymentFromWebhook returns the payment a payment webhook describes, with
// its order ID and error details filled in.
func (w *Webhook) PaymentFromWebhook() *Payment {
	if w.Data.Payment == nil {
		return nil
	}
	p := *w.Data.Payment
	if p.OrderID == "" && w.Data.Order != nil {
		p.OrderID = w.Data.Order.OrderID
	}
	if p.ErrorDetails == nil {
		p.ErrorDetails = w.Data.ErrorDetails
	}
	return &p
}
