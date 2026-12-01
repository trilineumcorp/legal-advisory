package lawyers

import (
	"encoding/base64"
	"strings"
	"time"

	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/pkg/response"
)

// Cursors are opaque to clients: base64url of the keyset values.

func errBadCursor() *response.Error {
	return response.Validation([]response.FieldError{{Field: "cursor", Code: "invalid", Message: "is not a valid cursor"}})
}

func encodeIDCursor(id uuid.UUID) string {
	return base64.RawURLEncoding.EncodeToString([]byte(id.String()))
}

func decodeIDCursor(c string) (uuid.UUID, error) {
	raw, err := base64.RawURLEncoding.DecodeString(c)
	if err != nil {
		return uuid.Nil, errBadCursor()
	}
	id, err := uuid.ParseBytes(raw)
	if err != nil {
		return uuid.Nil, errBadCursor()
	}
	return id, nil
}

func encodeTimeCursor(t time.Time, id uuid.UUID) string {
	return base64.RawURLEncoding.EncodeToString([]byte(t.UTC().Format(time.RFC3339Nano) + "|" + id.String()))
}

func decodeTimeCursor(c string) (time.Time, uuid.UUID, error) {
	raw, err := base64.RawURLEncoding.DecodeString(c)
	if err != nil {
		return time.Time{}, uuid.Nil, errBadCursor()
	}
	ts, idPart, ok := strings.Cut(string(raw), "|")
	if !ok {
		return time.Time{}, uuid.Nil, errBadCursor()
	}
	t, err := time.Parse(time.RFC3339Nano, ts)
	if err != nil {
		return time.Time{}, uuid.Nil, errBadCursor()
	}
	id, err := uuid.Parse(idPart)
	if err != nil {
		return time.Time{}, uuid.Nil, errBadCursor()
	}
	return t, id, nil
}
