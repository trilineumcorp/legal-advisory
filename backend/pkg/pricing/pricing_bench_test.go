package pricing

import "testing"

// BenchmarkCalculate prices one service, as search and booking do per row.
func BenchmarkCalculate(b *testing.B) {
	p := Policy{CommissionRateBPS: 1500, ClientFeeRateBPS: 500, TaxRateBPS: 1800, Currency: "INR"}
	b.ReportAllocs()
	for b.Loop() {
		if _, err := Calculate(150000, p); err != nil {
			b.Fatal(err)
		}
	}
}
