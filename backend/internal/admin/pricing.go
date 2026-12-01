package admin

import (
	"context"
	"encoding/json"
	"fmt"

	"github.com/trilineum/legaladvisory/backend/pkg/pricing"
)

// Platform setting keys of the pricing policy (seeded by migration 000017).
const (
	settingCommission = "pricing.commission_rate_bps"
	settingClientFee  = "pricing.client_fee_rate_bps"
	settingTax        = "pricing.tax_rate_bps"
)

// PricingPolicy returns the current pricing policy from platform settings.
// A missing or invalid setting is an error: prices are never computed from
// guessed defaults.
func (m *Module) PricingPolicy(ctx context.Context) (pricing.Policy, error) {
	rows, err := m.deps.Tx.Conn(ctx).Query(ctx,
		`SELECT key, value FROM platform_settings WHERE key = ANY($1)`, []string{settingCommission, settingClientFee, settingTax})
	if err != nil {
		return pricing.Policy{}, err
	}
	defer rows.Close()
	values := map[string]int{}
	for rows.Next() {
		var key string
		var raw []byte
		if err := rows.Scan(&key, &raw); err != nil {
			return pricing.Policy{}, err
		}
		var v int
		if err := json.Unmarshal(raw, &v); err != nil {
			return pricing.Policy{}, fmt.Errorf("admin: setting %s is not an integer: %w", key, err)
		}
		values[key] = v
	}
	if err := rows.Err(); err != nil {
		return pricing.Policy{}, err
	}
	for _, k := range []string{settingCommission, settingClientFee, settingTax} {
		if _, ok := values[k]; !ok {
			return pricing.Policy{}, fmt.Errorf("admin: pricing setting %s is missing", k)
		}
	}
	p := pricing.Policy{
		CommissionRateBPS: values[settingCommission], ClientFeeRateBPS: values[settingClientFee],
		TaxRateBPS: values[settingTax], Currency: "INR",
	}
	return p, p.Validate()
}
