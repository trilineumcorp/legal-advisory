package consultations

import (
	"context"
	"encoding/json"
	"io"
	"net/http"
	"time"

	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
	"github.com/trilineum/legaladvisory/backend/pkg/livekit"
	"github.com/trilineum/legaladvisory/backend/pkg/logger"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
)

// webhook receives LiveKit's signed events. They are the record of who was
// in a room, so anything unsigned is refused. Events about rooms or people
// that are not ours are acknowledged and ignored, so LiveKit does not retry.
func (m *Module) webhook(w http.ResponseWriter, r *http.Request) error {
	if m.rooms == nil {
		return response.Unavailable("Video and audio calls are not available right now.")
	}
	ctx := r.Context()
	body, err := io.ReadAll(http.MaxBytesReader(w, r.Body, maxWebhookBodyBytes))
	if err != nil {
		return response.NewError(http.StatusRequestEntityTooLarge, response.CodePayloadTooLarge, "Request body is too large.")
	}
	if err := m.rooms.VerifyWebhook(body, r.Header.Get("Authorization")); err != nil {
		// Never log the body or the header.
		logger.FromContext(ctx).WarnContext(ctx, "livekit webhook with an invalid signature rejected", "bytes", len(body))
		_ = m.audit.Record(ctx, auditlog.Entry{Action: "consultation.webhook_rejected", Outcome: auditlog.Denied,
			ResourceType: "consultation_event", Changes: map[string]any{"reason": "invalid signature"}})
		return response.NewError(http.StatusUnauthorized, CodeInvalidWebhook, "Invalid signature.")
	}
	var ev livekit.Event
	if err := json.Unmarshal(body, &ev); err != nil {
		return response.BadRequest(response.CodeMalformedJSON, "Malformed event.")
	}
	if err := m.handleEvent(ctx, ev); err != nil {
		return err // 500: LiveKit retries
	}
	response.OK(w, map[string]string{"status": "ok"}, "")
	return nil
}

func (m *Module) handleEvent(ctx context.Context, ev livekit.Event) error {
	if ev.Room == nil {
		return nil
	}
	bookingID, ok := bookingFromRoom(ev.Room.Name)
	if !ok {
		return nil
	}
	at := ev.At()
	if at.IsZero() {
		at = m.now()
	}
	switch ev.Event {
	case livekit.EventRoomFinished:
		return m.roomFinished(ctx, bookingID, at)
	case livekit.EventParticipantJoined, livekit.EventParticipantLeft, livekit.EventConnectionAborted:
	default:
		return nil
	}
	if ev.Participant == nil {
		return nil
	}
	userID, err := uuid.Parse(ev.Participant.Identity)
	if err != nil {
		return nil
	}
	role, err := m.roleOf(ctx, bookingID, userID)
	if err != nil || role == "" {
		return err // someone who is not a party is not attendance
	}
	var external *string
	if ev.ID != "" {
		external = &ev.ID
	}
	c := presenceChange{BookingID: bookingID, Role: role, UserID: userID, SID: ev.Participant.SID, Source: SourceLiveKit, ExternalID: external, At: at}
	if ev.Event == livekit.EventParticipantJoined {
		return m.markJoined(ctx, c)
	}
	return m.markLeft(ctx, c)
}

// roomFinished closes open attendance when LiveKit ends an empty room. The
// consultation itself is unaffected: joining again reopens the room.
func (m *Module) roomFinished(ctx context.Context, bookingID uuid.UUID, at time.Time) error {
	return m.deps.Tx.WithTx(ctx, func(ctx context.Context) error {
		s, err := m.sessionFor(ctx, bookingID, true)
		if err != nil || s == nil {
			return err
		}
		return m.closeBothPresences(ctx, s, at)
	})
}

// closeBothPresences records anyone still marked present as having left.
func (m *Module) closeBothPresences(ctx context.Context, s *session, at time.Time) error {
	for _, role := range []string{RoleClient, RoleLawyer} {
		if s.of(role).InSince == nil {
			continue
		}
		if _, err := m.addEvent(ctx, s.ID, EventLeft, role, nil, SourceSystem, nil, at); err != nil {
			return err
		}
		if err := m.closePresence(ctx, s, role, at); err != nil {
			return err
		}
	}
	return nil
}

// roleOf says who a user is on a booking ("" if not a party).
func (m *Module) roleOf(ctx context.Context, bookingID, userID uuid.UUID) (string, error) {
	fs, err := m.opts.Bookings.FactsFor(ctx, []uuid.UUID{bookingID})
	if err != nil {
		return "", err
	}
	b := fs[bookingID]
	if b == nil {
		return "", nil
	}
	if b.ClientID == userID {
		return RoleClient, nil
	}
	users, err := m.opts.Lawyers.UserIDsForProfiles(ctx, []uuid.UUID{b.LawyerID})
	if err != nil {
		return "", err
	}
	if users[b.LawyerID] == userID {
		return RoleLawyer, nil
	}
	return "", nil
}
