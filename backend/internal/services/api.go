package services

import (
	"context"
	"errors"
	"strconv"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/pkg/pricing"
)

// ActiveSummary is what the lawyers module needs for onboarding checks.
type ActiveSummary struct {
	Count int
	Modes []string
}

// Summary reports a lawyer's active services and the modes they use.
func (m *Module) Summary(ctx context.Context, lawyerProfileID uuid.UUID) (ActiveSummary, error) {
	var s ActiveSummary
	err := m.db(ctx).QueryRow(ctx, `
		SELECT count(*), COALESCE(array_agg(DISTINCT mode) FILTER (WHERE mode IS NOT NULL), '{}')
		  FROM lawyer_services WHERE lawyer_id = $1 AND is_active AND deleted_at IS NULL`, lawyerProfileID).Scan(&s.Count, &s.Modes)
	return s, err
}

// PublicService is a service as shown on a public lawyer profile. Pricing is
// what the client pays, calculated on the server.
type PublicService struct {
	ID              uuid.UUID           `json:"id"`
	LegalServiceID  uuid.UUID           `json:"legal_service_id"`
	Title           string              `json:"title"`
	Description     *string             `json:"description"`
	Mode            string              `json:"mode"`
	DurationMinutes int16               `json:"duration_minutes"`
	Price           Money               `json:"price"`
	Pricing         pricing.ClientPrice `json:"pricing"`
}

// PublicServices lists a lawyer's active services for public display.
func (m *Module) PublicServices(ctx context.Context, lawyerProfileID uuid.UUID) ([]PublicService, error) {
	rows, err := m.db(ctx).Query(ctx, `
		SELECT id, legal_service_id, title, description, mode, duration_minutes, price_amount, currency
		  FROM lawyer_services WHERE lawyer_id = $1 AND is_active AND deleted_at IS NULL
		 ORDER BY price_amount, duration_minutes`, lawyerProfileID)
	if err != nil {
		return nil, err
	}
	out, err := pgx.CollectRows(rows, func(r pgx.CollectableRow) (PublicService, error) {
		var s PublicService
		err := r.Scan(&s.ID, &s.LegalServiceID, &s.Title, &s.Description, &s.Mode, &s.DurationMinutes, &s.Price.Amount, &s.Price.Currency)
		return s, err
	})
	if err != nil {
		return nil, err
	}
	if len(out) == 0 {
		return []PublicService{}, nil
	}
	policy, err := m.policy(ctx)
	if err != nil {
		return nil, err
	}
	for i := range out {
		p, err := pricing.Calculate(out[i].Price.Amount, policy)
		if err != nil {
			return nil, err
		}
		out[i].Pricing = p.ClientPrice
	}
	return out, nil
}

// Quote returns the server-calculated price of one active lawyer service.
// It returns nil when the service is not active. The booking flow uses it;
// amounts sent by clients are never trusted.
func (m *Module) Quote(ctx context.Context, lawyerServiceID uuid.UUID) (*pricing.LawyerPrice, error) {
	var fee int64
	err := m.db(ctx).QueryRow(ctx, `SELECT price_amount FROM lawyer_services WHERE id = $1 AND is_active AND deleted_at IS NULL`,
		lawyerServiceID).Scan(&fee)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, nil
	}
	if err != nil {
		return nil, err
	}
	policy, err := m.policy(ctx)
	if err != nil {
		return nil, err
	}
	p, err := pricing.Calculate(fee, policy)
	return &p, err
}

// Snapshot returns the lawyer's services for a verification snapshot.
func (m *Module) Snapshot(ctx context.Context, lawyerProfileID uuid.UUID) ([]LawyerService, error) {
	return m.ownServices(ctx, lawyerProfileID)
}

func itoa(n int) string { return strconv.Itoa(n) }

// TemplateIDBySlug resolves the slug of an active service (template).
func (m *Module) TemplateIDBySlug(ctx context.Context, slug string) (*uuid.UUID, error) {
	var id uuid.UUID
	err := m.db(ctx).QueryRow(ctx, `SELECT id FROM legal_services WHERE slug = $1 AND is_active AND deleted_at IS NULL`, slug).Scan(&id)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, nil
	}
	return &id, err
}

// ClientPrices calculates what a client pays for each consultation fee.
func (m *Module) ClientPrices(ctx context.Context, fees []int64) ([]pricing.ClientPrice, error) {
	out := make([]pricing.ClientPrice, len(fees))
	if len(fees) == 0 {
		return out, nil
	}
	policy, err := m.policy(ctx)
	if err != nil {
		return nil, err
	}
	for i, fee := range fees {
		p, err := pricing.Calculate(fee, policy)
		if err != nil {
			return nil, err
		}
		out[i] = p.ClientPrice
	}
	return out, nil
}

// BookableService is what the bookings module needs to hold a slot.
type BookableService struct {
	ID              uuid.UUID
	LawyerID        uuid.UUID
	LegalServiceID  uuid.UUID
	Title           string
	Mode            string
	DurationMinutes int
}

// BookableService returns an active lawyer service, or nil.
func (m *Module) BookableService(ctx context.Context, lawyerServiceID uuid.UUID) (*BookableService, error) {
	var s BookableService
	var d int16
	err := m.db(ctx).QueryRow(ctx, `
		SELECT id, lawyer_id, legal_service_id, title, mode, duration_minutes FROM lawyer_services
		 WHERE id = $1 AND is_active AND deleted_at IS NULL`, lawyerServiceID).
		Scan(&s.ID, &s.LawyerID, &s.LegalServiceID, &s.Title, &s.Mode, &d)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, nil
	}
	s.DurationMinutes = int(d)
	return &s, err
}
