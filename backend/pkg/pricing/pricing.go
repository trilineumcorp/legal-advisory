// Package pricing calculates consultation prices on the server.
//
// A lawyer sets a consultation fee within the template's range. Everything a
// client pays and everything a lawyer earns is derived from that fee and the
// platform's pricing policy here, never from amounts sent by a client.
// All amounts are integers in the smallest currency unit (paise).
package pricing

import (
	"errors"
	"fmt"
)

// MaxAmount bounds inputs so basis-point arithmetic cannot overflow int64.
const MaxAmount int64 = 1_000_000_000_00 // ₹1,00,00,00,000 in paise

// Policy is the platform's pricing policy. Rates are basis points (1/100 %).
type Policy struct {
	CommissionRateBPS int    // platform share of the consultation fee
	ClientFeeRateBPS  int    // convenience fee added on top of the fee (0 = none)
	TaxRateBPS        int    // tax (GST) on the convenience fee
	Currency          string // ISO 4217; INR only for now
}

// Validate rejects impossible policies so a bad setting fails closed.
func (p Policy) Validate() error {
	for name, v := range map[string]int{
		"commission_rate_bps": p.CommissionRateBPS, "client_fee_rate_bps": p.ClientFeeRateBPS, "tax_rate_bps": p.TaxRateBPS,
	} {
		if v < 0 || v > 10_000 {
			return fmt.Errorf("pricing: %s = %d is outside 0..10000", name, v)
		}
	}
	if p.Currency != "INR" {
		return fmt.Errorf("pricing: unsupported currency %q", p.Currency)
	}
	return nil
}

// ClientPrice is what a client sees and pays.
type ClientPrice struct {
	ConsultationFee int64  `json:"consultation_fee"`
	PlatformFee     int64  `json:"platform_fee"`
	Tax             int64  `json:"tax"`
	Total           int64  `json:"total"`
	Currency        string `json:"currency"`
}

// LawyerPrice adds what the lawyer earns from the consultation fee.
type LawyerPrice struct {
	ClientPrice
	CommissionRateBPS int   `json:"commission_rate_bps"`
	Commission        int64 `json:"commission"`
	LawyerEarnings    int64 `json:"lawyer_earnings"`
}

// ErrInvalidAmount is returned for non-positive or oversized fees.
var ErrInvalidAmount = errors.New("pricing: fee must be between 1 and MaxAmount")

// Calculate derives the full breakdown for a consultation fee.
//
//	platform_fee = round(fee × client_fee_rate)
//	tax          = round(platform_fee × tax_rate)
//	total        = fee + platform_fee + tax
//	commission   = round(fee × commission_rate)
//	earnings     = fee − commission
//
// Rounding is half-up on whole paise, applied once per line, so the parts
// always add up to the total exactly.
func Calculate(fee int64, p Policy) (LawyerPrice, error) {
	if err := p.Validate(); err != nil {
		return LawyerPrice{}, err
	}
	if fee <= 0 || fee > MaxAmount {
		return LawyerPrice{}, ErrInvalidAmount
	}
	platformFee := applyBPS(fee, p.ClientFeeRateBPS)
	tax := applyBPS(platformFee, p.TaxRateBPS)
	commission := applyBPS(fee, p.CommissionRateBPS)
	return LawyerPrice{
		ClientPrice: ClientPrice{
			ConsultationFee: fee, PlatformFee: platformFee, Tax: tax, Total: fee + platformFee + tax, Currency: p.Currency,
		},
		CommissionRateBPS: p.CommissionRateBPS, Commission: commission, LawyerEarnings: fee - commission,
	}, nil
}

// Commission is the platform's share of a consultation fee at a commission
// rate, rounded exactly as [Calculate] does. Used to report earnings of past
// bookings at the rate snapshotted when they were booked.
func Commission(fee int64, commissionRateBPS int) int64 {
	if fee <= 0 || commissionRateBPS <= 0 {
		return 0
	}
	if commissionRateBPS > 10_000 {
		commissionRateBPS = 10_000
	}
	return applyBPS(fee, commissionRateBPS)
}

// applyBPS returns amount × bps / 10000 rounded half-up. amount ≤ MaxAmount
// and bps ≤ 10000 keep the product far below the int64 limit.
func applyBPS(amount int64, bps int) int64 {
	return (amount*int64(bps) + 5_000) / 10_000
}
