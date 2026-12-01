package payouts

import (
	"testing"

	"github.com/trilineum/legaladvisory/backend/pkg/pricing"
)

func TestSplitRefund(t *testing.T) {
	// ₹1,000 fee at 15%, ₹50 platform fee, 18% GST on the platform fee.
	c := &bookingsCharges{ConsultationFee: 100000, PlatformFee: 5000, Tax: 900, Total: 105900, CommissionRateBPS: 1500}
	c.Commission = pricing.Commission(c.ConsultationFee, c.CommissionRateBPS)

	full := splitRefund(c, c.Total)
	if full != (refundSplit{Tax: 900, PlatformFee: 5000, Fee: 100000, Commission: 15000}) {
		t.Fatalf("full refund: %+v", full)
	}

	half := splitRefund(c, 52950)
	if half.Tax+half.PlatformFee+half.Fee != 52950 {
		t.Fatalf("half refund does not add up: %+v", half)
	}
	if half != (refundSplit{Tax: 450, PlatformFee: 2500, Fee: 50000, Commission: 7500}) {
		t.Fatalf("half refund: %+v", half)
	}

	// Rounding never makes the parts exceed the refund.
	for _, amount := range []int64{1, 3, 999, 33333, 105899} {
		s := splitRefund(c, amount)
		if s.Tax+s.PlatformFee+s.Fee != amount || s.Fee < 0 || s.Commission > s.Fee {
			t.Fatalf("refund %d: %+v", amount, s)
		}
	}
}

func TestShareRoundsHalfUp(t *testing.T) {
	for _, tc := range []struct{ amount, part, whole, want int64 }{
		{100, 1, 3, 33}, {200, 1, 3, 67}, {1, 1, 2, 1}, {5, 0, 10, 0}, {7, 3, 0, 0},
	} {
		if got := share(tc.amount, tc.part, tc.whole); got != tc.want {
			t.Errorf("share(%d, %d, %d) = %d, want %d", tc.amount, tc.part, tc.whole, got, tc.want)
		}
	}
}
