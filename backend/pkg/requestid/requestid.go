// Package requestid carries the per-request correlation ID through a context.
package requestid

import "context"

// Header is the HTTP header used to propagate request IDs.
const Header = "X-Request-Id"

type ctxKey struct{}

// WithID returns a copy of ctx that carries id.
func WithID(ctx context.Context, id string) context.Context {
	return context.WithValue(ctx, ctxKey{}, id)
}

// FromContext returns the request ID stored in ctx, or "" when none is set.
func FromContext(ctx context.Context) string {
	id, _ := ctx.Value(ctxKey{}).(string)
	return id
}
