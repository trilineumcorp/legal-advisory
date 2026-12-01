package notifications

import (
	"context"
	"encoding/base64"
	"net/http"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// ---------------------------------------------------------------------------
// Devices
// ---------------------------------------------------------------------------

type deviceRequest struct {
	Platform   string  `json:"platform" validate:"required,oneof=ANDROID IOS"`
	FCMToken   string  `json:"fcm_token" validate:"required,min=20,max=4096"`
	DeviceID   *string `json:"device_id" validate:"omitempty,max=128"`
	AppVersion *string `json:"app_version" validate:"omitempty,max=32"`
}

// registerDevice registers or refreshes a push token. A token identifies one
// app install, so it moves to whoever signed in last and stops reaching the
// previous user. A new token from the same install replaces the old one. The
// token is never returned or logged.
func (m *Module) registerDevice(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	p, err := authz.MustPrincipal(ctx)
	if err != nil {
		return err
	}
	var in deviceRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	var id uuid.UUID
	err = m.deps.Tx.WithTx(ctx, func(ctx context.Context) error {
		db := m.deps.Tx.Conn(ctx)
		if err := db.QueryRow(ctx, `
			INSERT INTO notification_devices (user_id, platform, fcm_token, device_id, app_version, session_id, last_seen_at)
			VALUES ($1, $2, $3, $4, $5, $6, now())
			ON CONFLICT (fcm_token) DO UPDATE SET user_id = EXCLUDED.user_id, platform = EXCLUDED.platform,
			       device_id = EXCLUDED.device_id, app_version = EXCLUDED.app_version, session_id = EXCLUDED.session_id,
			       last_seen_at = now(), revoked_at = NULL
			RETURNING id`, p.UserID, in.Platform, in.FCMToken, in.DeviceID, in.AppVersion, p.SessionID).Scan(&id); err != nil {
			return err
		}
		if in.DeviceID == nil {
			return nil
		}
		_, err := db.Exec(ctx, `UPDATE notification_devices SET revoked_at = now()
			 WHERE user_id = $1 AND device_id = $2 AND id <> $3 AND revoked_at IS NULL`, p.UserID, *in.DeviceID, id)
		return err
	})
	if err != nil {
		return err
	}
	response.OK(w, map[string]uuid.UUID{"id": id}, "")
	return nil
}

func (m *Module) deleteDevice(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	id, err := validator.PathUUID(r, "deviceID")
	if err != nil {
		return err
	}
	p, err := authz.MustPrincipal(ctx)
	if err != nil {
		return err
	}
	tag, err := m.deps.Tx.Conn(ctx).Exec(ctx, `UPDATE notification_devices SET revoked_at = now()
		 WHERE id = $1 AND user_id = $2 AND revoked_at IS NULL`, id, p.UserID)
	if err != nil {
		return err
	}
	if tag.RowsAffected() == 0 {
		return response.NotFound()
	}
	response.OK(w, nil, "")
	return nil
}

// ---------------------------------------------------------------------------
// Inbox
// ---------------------------------------------------------------------------

// View is a notification in the inbox.
type View struct {
	ID        uuid.UUID         `json:"id"`
	Type      string            `json:"type"`
	Title     string            `json:"title"`
	Body      string            `json:"body"`
	Data      map[string]string `json:"data"`
	ReadAt    *time.Time        `json:"read_at"`
	CreatedAt time.Time         `json:"created_at"`
}

func (m *Module) list(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	p, err := authz.MustPrincipal(ctx)
	if err != nil {
		return err
	}
	page, err := validator.ParsePage(r)
	if err != nil {
		return err
	}
	args := []any{p.UserID, page.Limit + 1}
	cond := ""
	if page.Cursor != "" {
		t, id, err := decodeCursor(page.Cursor)
		if err != nil {
			return err
		}
		cond = ` AND (created_at, id) < ($3, $4)`
		args = append(args, t, id)
	}
	rows, err := m.deps.Tx.Conn(ctx).Query(ctx, `SELECT id, type, title, body, data, read_at, created_at FROM notifications
		 WHERE user_id = $1`+cond+` ORDER BY created_at DESC, id DESC LIMIT $2`, args...)
	if err != nil {
		return err
	}
	items, err := pgx.CollectRows(rows, func(r pgx.CollectableRow) (View, error) {
		var v View
		err := r.Scan(&v.ID, &v.Type, &v.Title, &v.Body, &v.Data, &v.ReadAt, &v.CreatedAt)
		return v, err
	})
	if err != nil {
		return err
	}
	var next *string
	if len(items) > page.Limit {
		items = items[:page.Limit]
		c := encodeCursor(items[len(items)-1].CreatedAt, items[len(items)-1].ID)
		next = &c
	}
	if items == nil {
		items = []View{}
	}
	response.OK(w, map[string]any{"items": items, "next_cursor": next}, "")
	return nil
}

func (m *Module) unread(ctx context.Context, userID uuid.UUID) (int, error) {
	var n int
	err := m.deps.Tx.Conn(ctx).QueryRow(ctx, `SELECT count(*) FROM notifications WHERE user_id = $1 AND read_at IS NULL`, userID).Scan(&n)
	return n, err
}

func (m *Module) unreadCount(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	p, err := authz.MustPrincipal(ctx)
	if err != nil {
		return err
	}
	n, err := m.unread(ctx, p.UserID)
	if err != nil {
		return err
	}
	response.OK(w, map[string]int{"count": n}, "")
	return nil
}

type readRequest struct {
	IDs []uuid.UUID `json:"ids" validate:"omitempty,max=100"`
	All bool        `json:"all"`
}

// markRead marks the caller's notifications as read. IDs of other users'
// notifications change nothing.
func (m *Module) markRead(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	p, err := authz.MustPrincipal(ctx)
	if err != nil {
		return err
	}
	var in readRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	if !in.All && len(in.IDs) == 0 {
		return response.Validation([]response.FieldError{{Field: "ids", Code: "required", Message: "give ids, or all"}})
	}
	db := m.deps.Tx.Conn(ctx)
	if in.All {
		_, err = db.Exec(ctx, `UPDATE notifications SET read_at = $2 WHERE user_id = $1 AND read_at IS NULL`, p.UserID, m.now())
	} else {
		_, err = db.Exec(ctx, `UPDATE notifications SET read_at = $2 WHERE user_id = $1 AND read_at IS NULL AND id = ANY ($3)`, p.UserID, m.now(), in.IDs)
	}
	if err != nil {
		return err
	}
	n, err := m.unread(ctx, p.UserID)
	if err != nil {
		return err
	}
	response.OK(w, map[string]int{"count": n}, "")
	return nil
}

// ---------------------------------------------------------------------------
// Preferences
// ---------------------------------------------------------------------------

// CategoryPreference is whether a category may send push.
type CategoryPreference struct {
	Category string `json:"category"`
	Push     bool   `json:"push"`
}

func (m *Module) preferences(ctx context.Context, userID uuid.UUID) ([]CategoryPreference, error) {
	rows, err := m.deps.Tx.Conn(ctx).Query(ctx, `SELECT category, push_enabled FROM notification_preferences WHERE user_id = $1`, userID)
	if err != nil {
		return nil, err
	}
	stored := map[string]bool{}
	var c string
	var on bool
	if _, err := pgx.ForEachRow(rows, []any{&c, &on}, func() error {
		stored[c] = on
		return nil
	}); err != nil {
		return nil, err
	}
	out := make([]CategoryPreference, 0, len(Categories))
	for _, cat := range Categories {
		push, ok := stored[cat]
		out = append(out, CategoryPreference{Category: cat, Push: push || !ok})
	}
	return out, nil
}

func (m *Module) getPreferences(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	p, err := authz.MustPrincipal(ctx)
	if err != nil {
		return err
	}
	out, err := m.preferences(ctx, p.UserID)
	if err != nil {
		return err
	}
	response.OK(w, map[string]any{"categories": out}, "")
	return nil
}

type preferencesRequest struct {
	Categories []struct {
		Category string `json:"category" validate:"required,oneof=BOOKINGS REMINDERS PAYMENTS CONSULTATIONS REVIEWS ACCOUNT"`
		Push     *bool  `json:"push" validate:"required"`
	} `json:"categories" validate:"required,min=1,max=6,dive"`
}

// putPreferences changes the categories given and leaves the others.
func (m *Module) putPreferences(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	p, err := authz.MustPrincipal(ctx)
	if err != nil {
		return err
	}
	var in preferencesRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	err = m.deps.Tx.WithTx(ctx, func(ctx context.Context) error {
		for _, c := range in.Categories {
			if _, err := m.deps.Tx.Conn(ctx).Exec(ctx, `
				INSERT INTO notification_preferences (user_id, category, push_enabled) VALUES ($1, $2, $3)
				ON CONFLICT (user_id, category) DO UPDATE SET push_enabled = EXCLUDED.push_enabled`, p.UserID, c.Category, *c.Push); err != nil {
				return err
			}
		}
		return nil
	})
	if err != nil {
		return err
	}
	out, err := m.preferences(ctx, p.UserID)
	if err != nil {
		return err
	}
	response.OK(w, map[string]any{"categories": out}, "Notification preferences updated.")
	return nil
}

func encodeCursor(t time.Time, id uuid.UUID) string {
	return base64.RawURLEncoding.EncodeToString([]byte(t.UTC().Format(time.RFC3339Nano) + "|" + id.String()))
}

func decodeCursor(c string) (time.Time, uuid.UUID, error) {
	bad := response.Validation([]response.FieldError{{Field: "cursor", Code: "invalid", Message: "is not a valid cursor"}})
	raw, err := base64.RawURLEncoding.DecodeString(c)
	if err != nil {
		return time.Time{}, uuid.Nil, bad
	}
	ts, idPart, ok := strings.Cut(string(raw), "|")
	if !ok {
		return time.Time{}, uuid.Nil, bad
	}
	t, err1 := time.Parse(time.RFC3339Nano, ts)
	id, err2 := uuid.Parse(idPart)
	if err1 != nil || err2 != nil {
		return time.Time{}, uuid.Nil, bad
	}
	return t, id, nil
}
