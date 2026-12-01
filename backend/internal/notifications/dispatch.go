package notifications

import (
	"context"
	"errors"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/pkg/fcm"
	"github.com/trilineum/legaladvisory/backend/pkg/notify"
)

const (
	dispatchBatch = 50
	// claimLease is how long a claimed delivery stays hidden from other
	// instances. If an instance dies mid-send it is retried after this.
	claimLease  = 2 * time.Minute
	maxAttempts = 5
)

// DispatchResult counts one Dispatch.
type DispatchResult struct {
	Sent, Retried, Failed int
}

// queued is a claimed delivery with what is needed to send it.
type queued struct {
	ID, NotificationID, DeviceID uuid.UUID
	Attempts                     int
	Type, Title, Body            string
	Data                         map[string]string
	CreatedAt                    time.Time
	Token                        string
	// Sendable is false when the device was signed out, or its token now
	// belongs to another user. Such a push must never go out.
	Sendable bool
}

// Dispatch sends queued pushes until none are due. Rows are claimed with
// FOR UPDATE SKIP LOCKED and a lease, so several API instances can run it. A
// crash mid-send can repeat a push; it cannot lose one.
func (m *Module) Dispatch(ctx context.Context) (DispatchResult, error) {
	var res DispatchResult
	if m.sender == nil {
		return res, nil
	}
	for {
		batch, err := m.claim(ctx)
		if err != nil {
			return res, err
		}
		if len(batch) == 0 {
			return res, nil
		}
		for i := range batch {
			if err := m.deliver(ctx, &batch[i], &res); err != nil {
				return res, err
			}
		}
	}
}

func (m *Module) claim(ctx context.Context) ([]queued, error) {
	now := m.now()
	rows, err := m.deps.Tx.Conn(ctx).Query(ctx, `
		WITH claimed AS (
			UPDATE notification_deliveries SET attempts = attempts + 1, next_attempt_at = $2
			 WHERE id IN (SELECT id FROM notification_deliveries
			               WHERE status = 'QUEUED' AND channel = 'PUSH' AND next_attempt_at <= $1
			               ORDER BY next_attempt_at LIMIT $3 FOR UPDATE SKIP LOCKED)
			RETURNING id, attempts, notification_id, device_id
		)
		SELECT c.id, c.notification_id, c.device_id, c.attempts, n.type, n.title, n.body, n.data, n.created_at, d.fcm_token,
		       d.revoked_at IS NULL AND d.user_id = n.user_id
		  FROM claimed c
		  JOIN notifications n ON n.id = c.notification_id
		  JOIN notification_devices d ON d.id = c.device_id`, now, now.Add(claimLease), dispatchBatch)
	if err != nil {
		return nil, err
	}
	return pgx.CollectRows(rows, func(r pgx.CollectableRow) (queued, error) {
		var q queued
		err := r.Scan(&q.ID, &q.NotificationID, &q.DeviceID, &q.Attempts, &q.Type, &q.Title, &q.Body, &q.Data, &q.CreatedAt, &q.Token, &q.Sendable)
		return q, err
	})
}

func (m *Module) deliver(ctx context.Context, q *queued, res *DispatchResult) error {
	ttl := templates[notify.Type(q.Type)].TTL
	if !q.Sendable {
		res.Failed++
		return m.finish(ctx, q.ID, "FAILED", nil, "DEVICE_REVOKED")
	}
	left := q.CreatedAt.Add(ttl).Sub(m.now())
	if left <= 0 {
		res.Failed++
		return m.finish(ctx, q.ID, "FAILED", nil, "EXPIRED")
	}
	data := map[string]string{"type": q.Type, "notification_id": q.NotificationID.String()}
	for k, v := range q.Data {
		data[k] = v
	}
	id, err := m.sender.Send(ctx, fcm.Message{Token: q.Token, Title: q.Title, Body: q.Body, Data: data, TTL: left})
	var sendErr *fcm.SendError
	switch {
	case err == nil:
		res.Sent++
		return m.finish(ctx, q.ID, "SENT", &id, "")
	case errors.Is(err, fcm.ErrUnregistered):
		res.Failed++
		if _, err := m.deps.Tx.Conn(ctx).Exec(ctx, `UPDATE notification_devices SET revoked_at = now() WHERE id = $1 AND revoked_at IS NULL`, q.DeviceID); err != nil {
			return err
		}
		return m.finish(ctx, q.ID, "FAILED", nil, "UNREGISTERED")
	case errors.As(err, &sendErr) && sendErr.Retryable && q.Attempts < maxAttempts:
		res.Retried++
		backoff := time.Duration(q.Attempts*q.Attempts) * 30 * time.Second
		_, err := m.deps.Tx.Conn(ctx).Exec(ctx, `UPDATE notification_deliveries SET next_attempt_at = $2, error = $3 WHERE id = $1`,
			q.ID, m.now().Add(backoff), sendErr.Code)
		return err
	case errors.As(err, &sendErr):
		res.Failed++
		return m.finish(ctx, q.ID, "FAILED", nil, sendErr.Code)
	default:
		res.Failed++
		return m.finish(ctx, q.ID, "FAILED", nil, "SEND_ERROR")
	}
}

// finish closes a delivery. Only error codes are stored, never tokens or
// provider responses.
func (m *Module) finish(ctx context.Context, id uuid.UUID, status string, providerID *string, code string) error {
	var errCode *string
	if code != "" {
		errCode = &code
	}
	_, err := m.deps.Tx.Conn(ctx).Exec(ctx, `UPDATE notification_deliveries SET status = $2, provider_message_id = $3, error = $4 WHERE id = $1`,
		id, status, providerID, errCode)
	return err
}
