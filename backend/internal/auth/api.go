package auth

import (
	"context"
	"errors"
	"net/http"
	"time"

	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
	"github.com/trilineum/legaladvisory/backend/pkg/password"
	"github.com/trilineum/legaladvisory/backend/pkg/ratelimit"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
)

// Public API of the auth module for other modules (imported through the
// root package only, per the module boundary rules).

var limitReauthPerUser = ratelimit.Limit{Rate: lockThreshold, Burst: lockThreshold, Period: 15 * time.Minute}

// CodeIncorrectPassword is returned when re-authentication fails.
const CodeIncorrectPassword = "INCORRECT_PASSWORD"

// VerifyPassword re-authenticates a signed-in user before a sensitive action
// (e.g. account deletion). Failures count toward the account lockout and are
// rate limited per user.
func (m *Module) VerifyPassword(ctx context.Context, userID uuid.UUID, plain string) error {
	s := m.svc
	if err := s.allow(ctx, "reauth:"+userID.String(), limitReauthPerUser); err != nil {
		return err
	}
	u, err := s.store.userByID(ctx, userID)
	if err != nil {
		return err
	}
	if u == nil || u.PasswordHash == nil {
		s.hasher.VerifyDummy(plain)
		return errIncorrectPassword()
	}
	if u.LockedUntil != nil && u.LockedUntil.After(s.now()) {
		return errTooManyAttempts(u.LockedUntil.Sub(s.now()))
	}
	if _, err := s.hasher.Verify(plain, *u.PasswordHash); err != nil {
		if errors.Is(err, password.ErrMismatch) || errors.Is(err, password.ErrInvalidHash) {
			if ferr := s.store.recordLoginFailure(ctx, userID); ferr != nil {
				return ferr
			}
			s.record(ctx, auditlog.Entry{Action: "auth.reauth.failed", Outcome: auditlog.Failure,
				ActorID: auditlog.ID(userID), ResourceType: "user", ResourceID: auditlog.ID(userID)})
			return errIncorrectPassword()
		}
		return err
	}
	return nil
}

// RevokeAllSessions signs the user out everywhere. reason must be one of the
// refresh_tokens revoke reasons (e.g. "ACCOUNT_DELETION_REQUESTED").
func (m *Module) RevokeAllSessions(ctx context.Context, userID uuid.UUID, reason string) (int, error) {
	ids, err := m.svc.store.revokeAllForUser(ctx, userID, reason)
	if err != nil {
		return 0, err
	}
	m.svc.invalidatePrincipal(ctx, ids...)
	return len(ids), nil
}

func errIncorrectPassword() *response.Error {
	e := response.NewError(http.StatusForbidden, CodeIncorrectPassword, "The password is incorrect.")
	return e
}

// SessionListener hears about ended sessions, inside the same transaction.
type SessionListener interface {
	SessionEnded(ctx context.Context, userID, sessionID uuid.UUID) error
	AllSessionsEnded(ctx context.Context, userID uuid.UUID) error
}

// SetSessionListener attaches the notifications module, so a signed-out device
// stops receiving pushes.
func (m *Module) SetSessionListener(l SessionListener) { m.svc.store.sessions = l }
