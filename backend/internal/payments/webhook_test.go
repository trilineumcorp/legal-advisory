package payments

import (
	"encoding/json"
	"regexp"
	"strings"
	"testing"

	"github.com/google/uuid"
)

func TestSanitizeDropsPersonalAndPaymentMethodData(t *testing.T) {
	body := []byte(`{"data":{"order":{"order_id":"la_1","order_amount":500.00,"order_currency":"INR","order_tags":{"note":"x"}},
		"payment":{"cf_payment_id":5114910812345,"payment_status":"SUCCESS","payment_amount":500.00,"payment_currency":"INR",
		"payment_message":"Transaction successful","payment_time":"2026-11-19T10:00:00+05:30","bank_reference":"1234567890",
		"auth_id":"A1","payment_group":"credit_card","payment_method":{"card":{"card_number":"XXXXXXXXXXXX1111","card_network":"visa",
		"card_bank_name":"HDFC"}}},
		"customer_details":{"customer_name":"A Person","customer_id":"c1","customer_email":"a@example.test","customer_phone":"9999999999"},
		"payment_gateway_details":{"gateway_name":"CASHFREE","gateway_order_id":"go_1"},
		"refund":{"cf_refund_id":77,"refund_id":"RF1","refund_amount":250.50,"refund_status":"SUCCESS","refund_arn":"ARN123"}},
		"event_time":"2026-11-19T10:00:01+05:30","type":"PAYMENT_SUCCESS_WEBHOOK"}`)
	out := string(sanitize(body))
	for _, gone := range []string{"a@example.test", "9999999999", "A Person", "1111", "visa", "HDFC", "1234567890", "ARN123",
		"go_1", "auth_id", "customer", "payment_method", `"card":`} {
		if strings.Contains(out, gone) {
			t.Errorf("sanitized payload still contains %q: %s", gone, out)
		}
	}
	for _, kept := range []string{`"order_id":"la_1"`, `"payment_amount":500.00`, `"cf_payment_id":5114910812345`,
		`"payment_status":"SUCCESS"`, `"payment_group":"credit_card"`, `"refund_amount":250.50`, `"type":"PAYMENT_SUCCESS_WEBHOOK"`} {
		if !strings.Contains(out, kept) {
			t.Errorf("sanitized payload lost %s: %s", kept, out)
		}
	}
	var v map[string]any
	if err := json.Unmarshal([]byte(out), &v); err != nil {
		t.Fatal(err)
	}
	if string(sanitize([]byte("not json"))) != "{}" {
		t.Fatal("invalid JSON must sanitize to {}")
	}
}

func TestMethodMapping(t *testing.T) {
	for in, want := range map[string]string{"upi": "UPI", "upi_credit_card": "UPI", "upi_ppi": "UPI", "credit_card": "CARD",
		"debit_card": "CARD", "prepaid_card": "CARD", "net_banking": "NETBANKING", "wallet": "WALLET", "credit_card_emi": "EMI",
		"debit_card_emi": "EMI", "cardless_emi": "EMI", "pay_later": "OTHER", "bank_transfer": "OTHER", "paypal": "OTHER"} {
		if got := method(in); got == nil || *got != want {
			t.Errorf("method(%q) = %v, want %s", in, got, want)
		}
	}
	if method("") != nil {
		t.Error("an empty method must stay unset")
	}
}

func TestCashfreePhone(t *testing.T) {
	for in, want := range map[string]string{"+919876543210": "9876543210", "919876543210": "9876543210", "9876543210": "9876543210",
		"+14155550100": "", "+91987654321": "", "": ""} {
		if got := cashfreePhone(in); got != want {
			t.Errorf("cashfreePhone(%q) = %q, want %q", in, got, want)
		}
	}
}

func TestProviderIdentifiers(t *testing.T) {
	id := uuid.Must(uuid.NewV7())
	// Cashfree: order_id 3-45 characters of letters, digits, _ and -.
	if o := orderIDFor(id); !regexp.MustCompile(`^[A-Za-z0-9_-]{3,45}$`).MatchString(o) {
		t.Fatalf("order ID %q", o)
	}
	// refund_id: 3-40 alphanumeric characters, and it maps back to the refund.
	ref := refundRef(id)
	if !regexp.MustCompile(`^[A-Za-z0-9]{3,40}$`).MatchString(ref) {
		t.Fatalf("refund ref %q", ref)
	}
	if back, ok := refundIDFromRef(ref); !ok || back != id {
		t.Fatalf("round trip: %v %v", back, ok)
	}
	for _, bad := range []string{"", "RF", "RFxyz", "XX" + ref[2:], ref + "00"} {
		if _, ok := refundIDFromRef(bad); ok {
			t.Errorf("%q accepted", bad)
		}
	}
	if n := refundNote("DUPLICATE_PAYMENT"); len(n) < 3 || len(n) > 100 || n != "Legal Advisory refund: duplicate payment" {
		t.Fatalf("note %q", n)
	}
}
