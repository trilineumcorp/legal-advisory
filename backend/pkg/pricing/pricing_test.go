package pricing

import (
	"errors"
	"testing"
)

var defaultPolicy = Policy{CommissionRateBPS: 1500, ClientFeeRateBPS: 0, TaxRateBPS: 1800, Currency: "INR"}

func TestCalculateDefaultPolicy(t *testing.T) {
	got, err := Calculate(150000, defaultPolicy)
	if err != nil {
		t.Fatal(err)
	}
	want := LawyerPrice{
		ClientPrice:       ClientPrice{ConsultationFee: 150000, PlatformFee: 0, Tax: 0, Total: 150000, Currency: "INR"},
		CommissionRateBPS: 1500, Commission: 22500, LawyerEarnings: 127500,
	}
	if got != want {
		t.Fatalf("got %+v, want %+v", got, want)
	}
}

func TestCalculateWithConvenienceFeeAndTax(t *testing.T) {
	p := Policy{CommissionRateBPS: 2000, ClientFeeRateBPS: 500, TaxRateBPS: 1800, Currency: "INR"}
	got, err := Calculate(99900, p) // ₹999
	if err != nil {
		t.Fatal(err)
	}
	// fee 99900; platform fee 5% = 4995; GST 18% of 4995 = 899.1 -> 899
	if got.PlatformFee != 4995 || got.Tax != 899 || got.Total != 99900+4995+899 {
		t.Fatalf("client price = %+v", got.ClientPrice)
	}
	if got.Commission != 19980 || got.LawyerEarnings != 79920 {
		t.Fatalf("lawyer share = %+v", got)
	}
}

func TestCalculateRoundsHalfUp(t *testing.T) {
	cases := []struct {
		fee, bps, want int64
	}{
		{1, 5000, 1}, // 0.5 -> 1
		{3, 1500, 0}, // 0.45 -> 0
		{29900, 1500, 4485},
		{33333, 1500, 5000}, // 4999.95 -> 5000
		{10, 2500, 3},       // 2.5 -> 3
	}
	for _, c := range cases {
		if got := applyBPS(c.fee, int(c.bps)); got != c.want {
			t.Errorf("applyBPS(%d, %d) = %d, want %d", c.fee, c.bps, got, c.want)
		}
	}
}

func TestCalculatePartsAlwaysAddUp(t *testing.T) {
	p := Policy{CommissionRateBPS: 1737, ClientFeeRateBPS: 333, TaxRateBPS: 1800, Currency: "INR"}
	for fee := int64(1); fee < 200000; fee += 997 {
		got, err := Calculate(fee, p)
		if err != nil {
			t.Fatal(err)
		}
		if got.Total != got.ConsultationFee+got.PlatformFee+got.Tax || got.Commission+got.LawyerEarnings != fee {
			t.Fatalf("fee %d: parts do not add up: %+v", fee, got)
		}
		if got.Commission < 0 || got.LawyerEarnings < 0 || got.PlatformFee < 0 || got.Tax < 0 {
			t.Fatalf("fee %d: negative part: %+v", fee, got)
		}
	}
	// Extremes stay exact without overflow.
	if got, err := Calculate(MaxAmount, Policy{CommissionRateBPS: 10000, ClientFeeRateBPS: 10000, TaxRateBPS: 10000, Currency: "INR"}); err != nil ||
		got.Total != 3*MaxAmount || got.LawyerEarnings != 0 {
		t.Fatalf("max amount: %+v %v", got, err)
	}
}

func TestCalculateRejectsBadInput(t *testing.T) {
	for _, fee := range []int64{0, -1, MaxAmount + 1} {
		if _, err := Calculate(fee, defaultPolicy); !errors.Is(err, ErrInvalidAmount) {
			t.Errorf("fee %d: err = %v", fee, err)
		}
	}
	for _, p := range []Policy{
		{CommissionRateBPS: -1, Currency: "INR"},
		{CommissionRateBPS: 10001, Currency: "INR"},
		{ClientFeeRateBPS: 20000, Currency: "INR"},
		{TaxRateBPS: -5, Currency: "INR"},
		{Currency: "USD"},
		{},
	} {
		if _, err := Calculate(1000, p); err == nil {
			t.Errorf("policy %+v accepted", p)
		}
	}
}
