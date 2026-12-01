package users

import (
	"context"

	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/internal/lawyers"
)

// DisplayNames returns the full names of users, for showing the other party
// of a booking. Deleted users are reported as "Former user".
func (m *Module) DisplayNames(ctx context.Context, ids []uuid.UUID) (map[uuid.UUID]string, error) {
	out := make(map[uuid.UUID]string, len(ids))
	if len(ids) == 0 {
		return out, nil
	}
	rows, err := m.deps.Tx.Conn(ctx).Query(ctx, `
		SELECT id, CASE WHEN deleted_at IS NULL THEN full_name ELSE 'Former user' END FROM users WHERE id = ANY ($1)`, ids)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	for rows.Next() {
		var id uuid.UUID
		var name string
		if err := rows.Scan(&id, &name); err != nil {
			return nil, err
		}
		out[id] = name
	}
	return out, rows.Err()
}

// AccountContacts returns the contact details and account status of users,
// for staff reviewing a lawyer. Deleted accounts are left out.
func (m *Module) AccountContacts(ctx context.Context, ids []uuid.UUID) (map[uuid.UUID]lawyers.AccountContact, error) {
	out := make(map[uuid.UUID]lawyers.AccountContact, len(ids))
	if len(ids) == 0 {
		return out, nil
	}
	rows, err := m.deps.Tx.Conn(ctx).Query(ctx, `
		SELECT id, email::text, phone_e164, status, created_at FROM users WHERE id = ANY ($1) AND deleted_at IS NULL`, ids)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	for rows.Next() {
		var id uuid.UUID
		var c lawyers.AccountContact
		if err := rows.Scan(&id, &c.Email, &c.Phone, &c.Status, &c.JoinedAt); err != nil {
			return nil, err
		}
		out[id] = c
	}
	return out, rows.Err()
}

// PaymentContact returns what the payment gateway needs about a payer: the
// phone (E.164), and the email and name when known.
func (m *Module) PaymentContact(ctx context.Context, userID uuid.UUID) (phone, email, name string, err error) {
	var p, e *string
	err = m.deps.Tx.Conn(ctx).QueryRow(ctx, `SELECT phone_e164, email::text, full_name FROM users WHERE id = $1 AND deleted_at IS NULL`,
		userID).Scan(&p, &e, &name)
	if p != nil {
		phone = *p
	}
	if e != nil {
		email = *e
	}
	return phone, email, name, err
}

// PushEnabled reports the user's master push switch (on unless turned off).
func (m *Module) PushEnabled(ctx context.Context, userID uuid.UUID) (bool, error) {
	var off bool
	err := m.deps.Tx.Conn(ctx).QueryRow(ctx, `SELECT EXISTS (SELECT 1 FROM user_settings WHERE user_id = $1 AND NOT notify_push)`, userID).Scan(&off)
	return !off, err
}
