package cashfree_test

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync/atomic"
	"testing"
	"time"

	"github.com/trilineum/legaladvisory/backend/pkg/cashfree"
	"github.com/trilineum/legaladvisory/backend/pkg/cashfree/cashfreetest"
)

func TestAmountsAreExact(t *testing.T) {
	for in, want := range map[string]cashfree.Amount{
		"500.00": 50000, "500": 50000, "10.15": 1015, "0.5": 50, "1559.9": 155990, `"170.00"`: 17000, "1.5e2": 15000,
	} {
		var a cashfree.Amount
		if err := json.Unmarshal([]byte(in), &a); err != nil || a != want {
			t.Errorf("%s -> %d (%v), want %d", in, a, err, want)
		}
	}
	for _, bad := range []string{"10.155", "abc", "1.2.3", `""x`} {
		var a cashfree.Amount
		if err := json.Unmarshal([]byte(bad), &a); err == nil {
			t.Errorf("%s accepted", bad)
		}
	}
	if got, _ := json.Marshal(cashfree.Amount(155900)); string(got) != "1559.00" {
		t.Fatalf("marshal = %s", got)
	}
	if got, _ := json.Marshal(cashfree.Amount(5)); string(got) != "0.05" {
		t.Fatalf("marshal = %s", got)
	}
}

func TestIDsAcceptNumbersAndStrings(t *testing.T) {
	var v struct {
		A cashfree.ID `json:"a"`
		B cashfree.ID `json:"b"`
	}
	if err := json.Unmarshal([]byte(`{"a": 5114910812345, "b": "5114910812346"}`), &v); err != nil || v.A != "5114910812345" || v.B != "5114910812346" {
		t.Fatalf("%+v %v", v, err)
	}
}

func TestWebhookSignature(t *testing.T) {
	body := []byte(`{"data":{"order":{"order_id":"la_1","order_amount":170.00}},"type":"PAYMENT_SUCCESS_WEBHOOK"}`)
	ts := "1785401067911"
	sig := cashfree.Sign(ts, body, "secret-key")
	if !cashfree.VerifyWebhook(body, ts, sig, "secret-key") {
		t.Fatal("valid signature rejected")
	}
	// A previous key listed during a rotation also verifies.
	if !cashfree.VerifyWebhook(body, ts, sig, "new-key", "secret-key") {
		t.Fatal("rotation key not tried")
	}
	reencoded := []byte(strings.Replace(string(body), "170.00", "170", 1))
	for name, ok := range map[string]bool{
		"other key":       cashfree.VerifyWebhook(body, ts, sig, "another-key"),
		"other timestamp": cashfree.VerifyWebhook(body, "1785401067912", sig, "secret-key"),
		"re-encoded body": cashfree.VerifyWebhook(reencoded, ts, sig, "secret-key"),
		"no timestamp":    cashfree.VerifyWebhook(body, "", sig, "secret-key"),
		"no signature":    cashfree.VerifyWebhook(body, ts, "", "secret-key"),
		"not base64":      cashfree.VerifyWebhook(body, ts, "%%%", "secret-key"),
		"empty key":       cashfree.VerifyWebhook(body, ts, sig, ""),
		"dot separator":   cashfree.VerifyWebhook(body, ts, cashfree.Sign(ts+".", body, "secret-key"), "secret-key"),
	} {
		if ok {
			t.Errorf("%s: accepted", name)
		}
	}
}

func client(s *cashfreetest.Server, timeout time.Duration) *cashfree.Client {
	return cashfree.New(cashfree.Config{AppID: s.AppID, SecretKey: s.SecretKey, Environment: cashfree.EnvSandbox,
		BaseURL: s.URL + "/pg", Timeout: timeout})
}

func TestClientAgainstFake(t *testing.T) {
	s := cashfreetest.New()
	defer s.Close()
	c := client(s, 2*time.Second)
	ctx := context.Background()
	in := cashfree.OrderInput{OrderID: "la_0192f5a6aa", Amount: 155900, Currency: "INR",
		Customer: cashfree.Customer{ID: "client0192", Phone: "9876543210"}, Idempotency: "0192f5a6-0000-7000-8000-000000000001"}
	o, err := c.CreateOrder(ctx, in)
	if err != nil || o.OrderStatus != cashfree.OrderActive || o.OrderAmount != 155900 || !strings.HasPrefix(o.PaymentSessionID, "session_") {
		t.Fatalf("order = %+v, %v", o, err)
	}
	// A retry with the same order ID (after a timeout) returns the same order.
	again, err := c.CreateOrder(ctx, in)
	if err != nil || again.PaymentSessionID != o.PaymentSessionID {
		t.Fatalf("retry = %+v, %v", again, err)
	}
	if pays, err := c.GetOrderPayments(ctx, o.OrderID); err != nil || len(pays) != 0 {
		t.Fatalf("payments = %+v, %v", pays, err)
	}
	s.Fail(o.OrderID)
	p := s.Pay(o.OrderID, "upi")
	pays, err := c.GetOrderPayments(ctx, o.OrderID)
	if err != nil || len(pays) != 2 || pays[1].CFPaymentID != p.CFPaymentID || pays[1].PaymentStatus != cashfree.PaymentSuccess ||
		pays[0].ErrorDetails == nil || pays[1].PaymentAmount != 155900 {
		t.Fatalf("payments = %+v, %v", pays, err)
	}
	if got, _ := c.GetOrder(ctx, o.OrderID); got.OrderStatus != cashfree.OrderPaid {
		t.Fatalf("order status = %s", got.OrderStatus)
	}
	// Refunds are keyed by the merchant's refund_id: a retry returns the same refund.
	if _, err := c.GetRefund(ctx, o.OrderID, "RF1"); !errors.Is(err, cashfree.ErrNotFound) {
		t.Fatalf("missing refund: %v", err)
	}
	rin := cashfree.RefundInput{RefundID: "RF1", Amount: 50000, Note: "Booking cancelled"}
	rf, err := c.CreateRefund(ctx, o.OrderID, rin)
	if err != nil || rf.RefundStatus != cashfree.RefundSuccess || rf.RefundAmount != 50000 {
		t.Fatalf("refund = %+v, %v", rf, err)
	}
	rf2, err := c.CreateRefund(ctx, o.OrderID, rin)
	if err != nil || rf2.CFRefundID != rf.CFRefundID || len(s.Refunds(o.OrderID)) != 1 {
		t.Fatalf("retried refund = %+v, %v", rf2, err)
	}
	var apiErr *cashfree.APIError
	if _, err := c.CreateRefund(ctx, o.OrderID, cashfree.RefundInput{RefundID: "RF2", Amount: 200000}); !errors.As(err, &apiErr) || apiErr.Status != 400 {
		t.Fatalf("over-refund: %v", err)
	}
	if _, err := c.GetOrder(ctx, "la_missing"); !errors.Is(err, cashfree.ErrNotFound) {
		t.Fatalf("missing order: %v", err)
	}
	// Wrong credentials are an API error, never an outage.
	bad := cashfree.New(cashfree.Config{AppID: s.AppID, SecretKey: "wrong", BaseURL: s.URL + "/pg"})
	if _, err := bad.GetOrder(ctx, o.OrderID); !errors.As(err, &apiErr) || apiErr.Status != 401 || strings.Contains(err.Error(), "wrong") {
		t.Fatalf("bad credentials: %v", err)
	}
}

func TestClientOutagesAndTimeouts(t *testing.T) {
	s := cashfreetest.New()
	defer s.Close()
	ctx := context.Background()
	s.SetDown(true)
	if _, err := client(s, time.Second).GetOrder(ctx, "la_x"); !errors.Is(err, cashfree.ErrUnavailable) {
		t.Fatalf("503: %v", err)
	}
	s.SetDown(false)
	s.SetDelay(300 * time.Millisecond)
	_, err := client(s, 50*time.Millisecond).GetOrder(ctx, "la_x")
	if !errors.Is(err, cashfree.ErrUnavailable) || strings.Contains(err.Error(), s.SecretKey) {
		t.Fatalf("timeout: %v", err)
	}
	s.SetDelay(0)
}

func TestClientSendsHeaders(t *testing.T) {
	var seen atomic.Value
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		seen.Store(r.Header.Clone())
		w.WriteHeader(http.StatusOK)
		_, _ = w.Write([]byte(`{"order_id":"la_1","order_status":"ACTIVE","order_amount":10.00}`))
	}))
	defer srv.Close()
	c := cashfree.New(cashfree.Config{AppID: "app", SecretKey: "sec", APIVersion: "2026-01-01", BaseURL: srv.URL})
	if _, err := c.CreateOrder(context.Background(), cashfree.OrderInput{OrderID: "la_1", Amount: 1000, Currency: "INR", Idempotency: "idem-1"}); err != nil {
		t.Fatal(err)
	}
	h := seen.Load().(http.Header)
	for k, want := range map[string]string{"X-Client-Id": "app", "X-Client-Secret": "sec", "X-Api-Version": "2026-01-01", "X-Idempotency-Key": "idem-1"} {
		if h.Get(k) != want {
			t.Errorf("%s = %q", k, h.Get(k))
		}
	}
	if cashfree.BaseURL(cashfree.EnvProduction) != "https://api.cashfree.com/pg" || cashfree.BaseURL(cashfree.EnvSandbox) != "https://sandbox.cashfree.com/pg" {
		t.Fatal("base URLs")
	}
}

func TestFakeWebhooksVerify(t *testing.T) {
	s := cashfreetest.New()
	defer s.Close()
	c := client(s, time.Second)
	o, _ := c.CreateOrder(context.Background(), cashfree.OrderInput{OrderID: "la_hook", Amount: 17000, Currency: "INR",
		Customer: cashfree.Customer{ID: "client1", Phone: "9876543210"}})
	d := s.PaymentWebhook(cashfree.EventPaymentSuccess, s.Pay(o.OrderID, "upi"))
	if !cashfree.VerifyWebhook(d.Body, d.Headers["x-webhook-timestamp"], d.Headers["x-webhook-signature"], s.SecretKey) {
		t.Fatal("fake webhook does not verify")
	}
	if !strings.Contains(string(d.Body), `"payment_amount":170.00`) {
		t.Fatalf("amount not written like Cashfree: %s", d.Body)
	}
	var w cashfree.Webhook
	if err := json.Unmarshal(d.Body, &w); err != nil || w.PaymentFromWebhook().OrderID != "la_hook" || w.PaymentFromWebhook().PaymentAmount != 17000 {
		t.Fatalf("decode: %+v %v", w, err)
	}
}
