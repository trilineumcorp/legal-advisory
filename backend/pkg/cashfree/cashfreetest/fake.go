// Package cashfreetest is an in-memory fake of the Cashfree Payment Gateway
// endpoints the platform uses, for tests. It never talks to Cashfree. It
// follows the documented behaviour: unique order IDs (409 on reuse), several
// payment attempts per order until one succeeds, refunds identified by the
// merchant's refund_id, and webhooks signed with the client secret.
package cashfreetest

import (
	"crypto/rand"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"math/big"
	"net/http"
	"net/http/httptest"
	"regexp"
	"strconv"
	"strings"
	"sync"
	"time"

	"github.com/trilineum/legaladvisory/backend/pkg/cashfree"
)

// Server is a fake Cashfree API.
type Server struct {
	*httptest.Server
	AppID, SecretKey string

	mu       sync.Mutex
	orders   map[string]*order
	payments map[string]*cashfree.Payment // by cf_payment_id
	// Down makes every call fail with 503 (an outage or network interruption).
	Down bool
	// Delay holds every response this long (to make client timeouts happen).
	Delay time.Duration
	// delayNext limits Delay to the next n requests (0: all of them);
	// delayOnly, when set, to requests with that key (e.g. "POST /orders/*/refunds").
	delayNext int
	delayOnly string
	// RefundStatus is the status new refunds get (SUCCESS by default).
	RefundStatus string
	// Calls counts requests by "METHOD /path" with IDs replaced by *.
	Calls map[string]int
	seq   int64
}

type order struct {
	cashfree.Order
	Customer cashfree.Customer
	Tags     map[string]string
	payments []string // cf_payment_ids, in order
	refunds  map[string]*cashfree.Refund
}

// New starts a fake server.
func New() *Server {
	//nolint:gosec // G101: fixed fake credentials for the in-memory test server, not a real key
	s := &Server{AppID: "TEST_APP_ID_FAKE", SecretKey: "cfsk_test_fake_secret_key", orders: map[string]*order{},
		payments: map[string]*cashfree.Payment{}, RefundStatus: cashfree.RefundSuccess, Calls: map[string]int{}, seq: randomBase()}
	s.Server = httptest.NewServer(http.HandlerFunc(s.handle))
	return s
}

var orderIDPattern = regexp.MustCompile(`^[A-Za-z0-9_-]{3,45}$`)

// randomBase starts each fake's IDs somewhere different, so payments made in
// separate tests sharing one database never collide (Cashfree IDs are unique).
func randomBase() int64 {
	n, _ := rand.Int(rand.Reader, big.NewInt(1<<40))
	return 5_000_000_000_000 + n.Int64()*1000
}

func (s *Server) nextID() string {
	s.seq++
	return strconv.FormatInt(s.seq, 10)
}

func token(n int) string {
	const alphabet = "abcdefghijklmnopqrstuvwxyz0123456789"
	b := make([]byte, n)
	for i := range b {
		v, _ := rand.Int(rand.Reader, big.NewInt(int64(len(alphabet))))
		b[i] = alphabet[v.Int64()]
	}
	return string(b)
}

// callKey is "METHOD /path" with the IDs replaced by *.
func callKey(r *http.Request) string {
	parts := strings.Split(strings.Trim(strings.TrimPrefix(r.URL.Path, "/pg"), "/"), "/")
	key := r.Method + " /" + parts[0]
	for i, p := range parts[1:] {
		if i%2 == 0 {
			key += "/*"
		} else {
			key += "/" + p
		}
	}
	return key
}

func (s *Server) handle(w http.ResponseWriter, r *http.Request) {
	if d := s.delay(callKey(r)); d > 0 {
		// Carry the request out, then hold the answer: like Cashfree acting
		// on a call whose response is lost to a timeout.
		rec := httptest.NewRecorder()
		s.serve(rec, r)
		time.Sleep(d)
		for k, v := range rec.Header() {
			w.Header()[k] = v
		}
		w.WriteHeader(rec.Code)
		_, _ = w.Write(rec.Body.Bytes())
		return
	}
	s.serve(w, r)
}

func (s *Server) serve(w http.ResponseWriter, r *http.Request) {
	s.mu.Lock()
	defer s.mu.Unlock()
	parts := strings.Split(strings.Trim(strings.TrimPrefix(r.URL.Path, "/pg"), "/"), "/")
	s.Calls[callKey(r)]++
	if s.Down {
		writeErr(w, http.StatusServiceUnavailable, "api_error", "internal_error", "service unavailable")
		return
	}
	if r.Header.Get("x-client-id") != s.AppID || r.Header.Get("x-client-secret") != s.SecretKey {
		writeErr(w, http.StatusUnauthorized, "authentication_error", "authentication_failed", "authentication Failed")
		return
	}
	if r.Header.Get("x-api-version") == "" {
		writeErr(w, http.StatusBadRequest, "invalid_request_error", "x-api-version_missing", "x-api-version is missing in the request")
		return
	}
	switch {
	case r.Method == http.MethodPost && len(parts) == 1 && parts[0] == "orders":
		s.createOrder(w, r)
	case r.Method == http.MethodGet && len(parts) == 2 && parts[0] == "orders":
		o, ok := s.orders[parts[1]]
		if !ok {
			writeErr(w, http.StatusNotFound, "invalid_request_error", "order_not_found", "order not found")
			return
		}
		writeJSON(w, http.StatusOK, o.Order)
	case r.Method == http.MethodGet && len(parts) == 3 && parts[0] == "orders" && parts[2] == "payments":
		o, ok := s.orders[parts[1]]
		if !ok {
			writeErr(w, http.StatusNotFound, "invalid_request_error", "order_not_found", "order not found")
			return
		}
		out := []cashfree.Payment{}
		for _, id := range o.payments {
			out = append(out, *s.payments[id])
		}
		writeJSON(w, http.StatusOK, out)
	case r.Method == http.MethodPost && len(parts) == 3 && parts[0] == "orders" && parts[2] == "refunds":
		s.createRefund(w, r, parts[1])
	case r.Method == http.MethodGet && len(parts) == 4 && parts[0] == "orders" && parts[2] == "refunds":
		o, ok := s.orders[parts[1]]
		if !ok || o.refunds[parts[3]] == nil {
			writeErr(w, http.StatusNotFound, "invalid_request_error", "refund_not_found", "refund not found")
			return
		}
		writeJSON(w, http.StatusOK, o.refunds[parts[3]])
	default:
		writeErr(w, http.StatusNotFound, "invalid_request_error", "url_not_found", "not found")
	}
}

func (s *Server) delay(key string) time.Duration {
	s.mu.Lock()
	defer s.mu.Unlock()
	if s.delayOnly != "" && key != s.delayOnly {
		return 0
	}
	d := s.Delay
	if s.delayNext > 0 {
		if s.delayNext--; s.delayNext == 0 {
			s.Delay, s.delayOnly = 0, ""
		}
	}
	return d
}

func (s *Server) createOrder(w http.ResponseWriter, r *http.Request) {
	var in struct {
		OrderID  string            `json:"order_id"`
		Amount   cashfree.Amount   `json:"order_amount"`
		Currency string            `json:"order_currency"`
		Customer cashfree.Customer `json:"customer_details"`
		Expiry   *time.Time        `json:"order_expiry_time"`
		Tags     map[string]string `json:"order_tags"`
	}
	if err := json.NewDecoder(r.Body).Decode(&in); err != nil {
		writeErr(w, http.StatusBadRequest, "invalid_request_error", "request_invalid", "invalid request")
		return
	}
	switch {
	case !orderIDPattern.MatchString(in.OrderID):
		writeErr(w, http.StatusBadRequest, "invalid_request_error", "order_id_invalid", "order_id is invalid")
		return
	case in.Amount < 100:
		writeErr(w, http.StatusBadRequest, "invalid_request_error", "order_amount_invalid", "order_amount should be at least 1")
		return
	case in.Currency != "INR":
		writeErr(w, http.StatusBadRequest, "invalid_request_error", "order_currency_invalid", "order_currency is invalid")
		return
	case len(in.Customer.ID) < 3 || !regexp.MustCompile(`^\d{10}$`).MatchString(in.Customer.Phone):
		writeErr(w, http.StatusBadRequest, "invalid_request_error", "customer_details_invalid", "customer_details are invalid")
		return
	}
	if _, exists := s.orders[in.OrderID]; exists {
		writeErr(w, http.StatusConflict, "invalid_request_error", "order_already_exists", "order with same id is already present")
		return
	}
	o := &order{Order: cashfree.Order{CFOrderID: cashfree.ID(s.nextID()), OrderID: in.OrderID, OrderAmount: in.Amount,
		OrderCurrency: in.Currency, OrderStatus: cashfree.OrderActive, PaymentSessionID: "session_" + token(40)},
		Customer: in.Customer, Tags: in.Tags, refunds: map[string]*cashfree.Refund{}}
	if in.Expiry != nil {
		o.OrderExpiryTime = *in.Expiry
	} else {
		o.OrderExpiryTime = time.Now().Add(30 * 24 * time.Hour)
	}
	s.orders[in.OrderID] = o
	writeJSON(w, http.StatusOK, o.Order)
}

func (s *Server) createRefund(w http.ResponseWriter, r *http.Request, orderID string) {
	o, ok := s.orders[orderID]
	if !ok {
		writeErr(w, http.StatusNotFound, "invalid_request_error", "order_not_found", "order not found")
		return
	}
	var in cashfree.RefundInput
	_ = json.NewDecoder(r.Body).Decode(&in)
	if len(in.RefundID) < 3 || len(in.RefundID) > 40 {
		writeErr(w, http.StatusBadRequest, "invalid_request_error", "refund_id_invalid", "refund_id is invalid")
		return
	}
	if _, exists := o.refunds[in.RefundID]; exists {
		writeErr(w, http.StatusConflict, "invalid_request_error", "refund_already_exists", "Resource already present")
		return
	}
	paid := s.successful(o)
	if paid == nil {
		writeErr(w, http.StatusBadRequest, "invalid_request_error", "refund_invalid", "order is not paid")
		return
	}
	var refunded cashfree.Amount
	for _, rf := range o.refunds {
		if rf.RefundStatus != cashfree.RefundCancelled {
			refunded += rf.RefundAmount
		}
	}
	if in.Amount <= 0 || refunded+in.Amount > paid.PaymentAmount {
		writeErr(w, http.StatusBadRequest, "invalid_request_error", "refund_amount_invalid", "refund amount is greater than refundable amount")
		return
	}
	rf := &cashfree.Refund{CFRefundID: cashfree.ID(s.nextID()), CFPaymentID: paid.CFPaymentID, RefundID: in.RefundID, OrderID: orderID,
		RefundAmount: in.Amount, RefundCurrency: "INR", RefundStatus: s.RefundStatus}
	o.refunds[in.RefundID] = rf
	writeJSON(w, http.StatusOK, rf)
}

func (s *Server) successful(o *order) *cashfree.Payment {
	for _, id := range o.payments {
		if p := s.payments[id]; p.PaymentStatus == cashfree.PaymentSuccess {
			return p
		}
	}
	return nil
}

func writeJSON(w http.ResponseWriter, status int, v any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(v)
}

func writeErr(w http.ResponseWriter, status int, typ, code, msg string) {
	writeJSON(w, status, map[string]string{"message": msg, "code": code, "type": typ})
}

// ---------------------------------------------------------------------------
// Simulating the customer
// ---------------------------------------------------------------------------

func (s *Server) attempt(orderID, status, group string) cashfree.Payment {
	s.mu.Lock()
	defer s.mu.Unlock()
	o := s.orders[orderID]
	if o == nil {
		panic("cashfreetest: unknown order " + orderID)
	}
	p := &cashfree.Payment{CFPaymentID: cashfree.ID(s.nextID()), OrderID: orderID, PaymentStatus: status, PaymentAmount: o.OrderAmount,
		PaymentCurrency: o.OrderCurrency, PaymentGroup: group, PaymentTime: time.Now().Format(time.RFC3339)}
	captured := status == cashfree.PaymentSuccess
	p.IsCaptured = &captured
	switch status {
	case cashfree.PaymentSuccess:
		p.PaymentMessage = "Transaction successful"
		o.OrderStatus = cashfree.OrderPaid
	case cashfree.PaymentFailed:
		p.PaymentMessage = "Payment declined by the bank"
		p.ErrorDetails = &cashfree.ErrorDetails{ErrorCode: "TRANSACTION_DECLINED", ErrorDescription: "issuer bank or payment service provider declined the transaction",
			ErrorReason: "auth_declined", ErrorSource: "customer"}
	case cashfree.PaymentUserDropped:
		p.PaymentMessage = "User dropped and did not complete the two factor authentication"
		p.ErrorDetails = &cashfree.ErrorDetails{ErrorCode: "TRANSACTION_DROPPED", ErrorDescription: "user dropped", ErrorReason: "user_dropped", ErrorSource: "customer"}
	case cashfree.PaymentPending:
		p.PaymentMessage = "Payment is pending with the bank"
	}
	s.payments[string(p.CFPaymentID)] = p
	o.payments = append(o.payments, string(p.CFPaymentID))
	return *p
}

// Pay simulates a successful payment of the order (the order becomes PAID).
func (s *Server) Pay(orderID, group string) cashfree.Payment {
	return s.attempt(orderID, cashfree.PaymentSuccess, group)
}

// Fail simulates a declined attempt; the order stays ACTIVE for a retry.
func (s *Server) Fail(orderID string) cashfree.Payment {
	return s.attempt(orderID, cashfree.PaymentFailed, "credit_card")
}

// Drop simulates the customer leaving checkout during an attempt.
func (s *Server) Drop(orderID string) cashfree.Payment {
	return s.attempt(orderID, cashfree.PaymentUserDropped, "upi")
}

// Pending simulates an attempt the bank has not confirmed yet.
func (s *Server) Pending(orderID string) cashfree.Payment {
	return s.attempt(orderID, cashfree.PaymentPending, "upi")
}

// Settle moves a pending attempt to its final status (SUCCESS or FAILED).
func (s *Server) Settle(cfPaymentID cashfree.ID, status string) cashfree.Payment {
	s.mu.Lock()
	defer s.mu.Unlock()
	p := s.payments[string(cfPaymentID)]
	p.PaymentStatus = status
	captured := status == cashfree.PaymentSuccess
	p.IsCaptured = &captured
	if status == cashfree.PaymentSuccess {
		s.orders[p.OrderID].OrderStatus = cashfree.OrderPaid
	} else {
		p.ErrorDetails = &cashfree.ErrorDetails{ErrorCode: "TRANSACTION_DECLINED", ErrorDescription: "declined", ErrorReason: "auth_declined"}
	}
	return *p
}

// Order returns an order as Cashfree holds it.
func (s *Server) Order(orderID string) (cashfree.Order, cashfree.Customer, map[string]string, bool) {
	s.mu.Lock()
	defer s.mu.Unlock()
	o, ok := s.orders[orderID]
	if !ok {
		return cashfree.Order{}, cashfree.Customer{}, nil, false
	}
	return o.Order, o.Customer, o.Tags, true
}

// Refunds returns the refunds of an order.
func (s *Server) Refunds(orderID string) []cashfree.Refund {
	s.mu.Lock()
	defer s.mu.Unlock()
	var out []cashfree.Refund
	if o := s.orders[orderID]; o != nil {
		for _, r := range o.refunds {
			out = append(out, *r)
		}
	}
	return out
}

// SetRefundStatus changes a refund's status (e.g. PENDING -> SUCCESS).
func (s *Server) SetRefundStatus(orderID, refundID, status string) cashfree.Refund {
	s.mu.Lock()
	defer s.mu.Unlock()
	rf := s.orders[orderID].refunds[refundID]
	rf.RefundStatus = status
	return *rf
}

// SetDown simulates an outage or network interruption.
func (s *Server) SetDown(down bool) { s.mu.Lock(); s.Down = down; s.mu.Unlock() }

// SetDelay holds every response (to provoke client timeouts).
func (s *Server) SetDelay(d time.Duration) {
	s.mu.Lock()
	s.Delay, s.delayNext, s.delayOnly = d, 0, ""
	s.mu.Unlock()
}

// DelayNext holds only the next n responses: the request is still carried
// out, as when Cashfree acts on a call whose answer never arrives.
func (s *Server) DelayNext(n int, d time.Duration) {
	s.mu.Lock()
	s.Delay, s.delayNext, s.delayOnly = d, n, ""
	s.mu.Unlock()
}

// DelayNextOf holds the next n responses to requests with this key, such as
// "POST /orders/*/refunds" (the request is still carried out).
func (s *Server) DelayNextOf(key string, n int, d time.Duration) {
	s.mu.Lock()
	s.Delay, s.delayNext, s.delayOnly = d, n, key
	s.mu.Unlock()
}

// ---------------------------------------------------------------------------
// Webhooks
// ---------------------------------------------------------------------------

// Delivery is a webhook as Cashfree posts it: the raw body and its headers.
type Delivery struct {
	Body    []byte
	Headers map[string]string
}

// IdempotencyKey is the x-idempotency-key header of the delivery.
func (d Delivery) IdempotencyKey() string { return d.Headers["x-idempotency-key"] }

// PaymentWebhook builds a signed payment webhook (PAYMENT_SUCCESS_WEBHOOK,
// PAYMENT_FAILED_WEBHOOK or PAYMENT_USER_DROPPED_WEBHOOK) for p, in the
// 2025-01-01+ shape. Like real webhooks it carries customer and
// payment-method details, which the platform must not store.
func (s *Server) PaymentWebhook(eventType string, p cashfree.Payment) Delivery {
	payment := map[string]any{"cf_payment_id": json.Number(string(p.CFPaymentID)), "payment_status": p.PaymentStatus,
		"payment_amount": p.PaymentAmount, "payment_currency": p.PaymentCurrency, "payment_message": p.PaymentMessage,
		"payment_time": p.PaymentTime, "bank_reference": "1234567890", "auth_id": nil, "payment_group": p.PaymentGroup,
		"payment_method": map[string]any{"card": map[string]any{"channel": "link", "card_number": "XXXXXXXXXXXX1111",
			"card_network": "visa", "card_type": "credit_card", "card_bank_name": "Test Bank"}}}
	data := map[string]any{
		"order":            map[string]any{"order_id": p.OrderID, "order_amount": p.PaymentAmount, "order_currency": p.PaymentCurrency, "order_tags": nil},
		"payment":          payment,
		"customer_details": map[string]any{"customer_name": "Test Client", "customer_id": "client1", "customer_email": "client@example.test", "customer_phone": "9999999999"},
	}
	if p.ErrorDetails != nil {
		data["error_details"] = p.ErrorDetails
	}
	return s.sign(map[string]any{"data": data, "event_time": time.Now().Format(time.RFC3339), "type": eventType})
}

// ChargesWebhook builds a signed PAYMENT_CHARGES_WEBHOOK (gateway fees).
func (s *Server) ChargesWebhook(p cashfree.Payment, charge, tax cashfree.Amount) Delivery {
	data := map[string]any{
		"order":           map[string]any{"order_id": p.OrderID, "order_amount": p.PaymentAmount, "order_currency": "INR"},
		"payment":         map[string]any{"cf_payment_id": json.Number(string(p.CFPaymentID)), "payment_status": p.PaymentStatus, "payment_amount": p.PaymentAmount, "payment_currency": "INR"},
		"charges_details": map[string]any{"service_charge": charge, "service_tax": tax, "settlement_amount": p.PaymentAmount - charge - tax, "settlement_currency": "INR"},
	}
	return s.sign(map[string]any{"data": data, "event_time": time.Now().Format(time.RFC3339), "type": cashfree.EventPaymentCharges})
}

// RefundWebhook builds a signed REFUND_STATUS_WEBHOOK for rf.
func (s *Server) RefundWebhook(rf cashfree.Refund) Delivery {
	refund := map[string]any{"cf_refund_id": json.Number(string(rf.CFRefundID)), "cf_payment_id": json.Number(string(rf.CFPaymentID)),
		"refund_id": rf.RefundID, "order_id": rf.OrderID, "refund_amount": rf.RefundAmount, "refund_currency": "INR", "entity": "Refund",
		"refund_type": "MERCHANT_INITIATED", "refund_arn": "ARN" + token(8), "refund_status": rf.RefundStatus,
		"status_description": "Refund processed successfully"}
	return s.sign(map[string]any{"data": map[string]any{"refund": refund}, "event_time": time.Now().Format(time.RFC3339),
		"type": cashfree.EventRefundStatus})
}

func (s *Server) sign(payload map[string]any) Delivery {
	body, err := json.Marshal(payload)
	if err != nil {
		panic(fmt.Sprintf("cashfreetest: %v", err))
	}
	ts := strconv.FormatInt(time.Now().UnixMilli(), 10)
	sum := sha256.Sum256(body)
	return Delivery{Body: body, Headers: map[string]string{
		"x-webhook-signature": cashfree.Sign(ts, body, s.SecretKey),
		"x-webhook-timestamp": ts,
		"x-webhook-version":   cashfree.APIVersion,
		"x-webhook-attempt":   "1",
		"x-idempotency-key":   hex.EncodeToString(sum[:]),
		"Content-Type":        "application/json",
	}}
}
