// Package refunds is the refunds module: refund requests and their processing with the payment provider.
//
// Owned tables: refunds.
//
// Planned layout (created as the module is implemented):
//
//	refunds/
//	├── module.go   constructor and route registration (this file)
//	├── api.go      public interface other modules may call
//	├── events.go   domain events this module publishes
//	├── domain/     entities, value objects and pure business rules
//	├── service/    use cases and transactions
//	├── store/      SQL queries and persistence (this module's tables only)
//	└── http/       handlers and request/response DTOs
//
// No business functionality is implemented yet.
package refunds

import (
	"github.com/go-chi/chi/v5"

	"github.com/trilineum/legaladvisory/backend/internal/module"
)

// Name is the module's stable identifier.
const Name = "refunds"

// Module is the refunds module.
type Module struct {
	deps module.Deps
}

// New constructs the module.
func New(deps module.Deps) *Module { return &Module{deps: deps} }

// Name implements module.Module.
func (m *Module) Name() string { return Name }

// RegisterRoutes implements module.Module. No routes are exposed yet.
func (m *Module) RegisterRoutes(_ chi.Router) {}

var _ module.Module = (*Module)(nil)
