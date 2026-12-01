package consultations

import (
	"context"
	"net/http"
	"sort"
	"time"

	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/internal/bookings"
	"github.com/trilineum/legaladvisory/backend/internal/lawyers"
	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/livekit"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
	"github.com/trilineum/legaladvisory/backend/pkg/validator"
)

// ---------------------------------------------------------------------------
// Views
// ---------------------------------------------------------------------------

// ParticipantView is one party's attendance.
type ParticipantView struct {
	Role               string     `json:"role"`
	Name               string     `json:"name"`
	IsMe               bool       `json:"is_me"`
	InRoom             bool       `json:"in_room"`
	FirstJoinedAt      *time.Time `json:"first_joined_at"`
	LastLeftAt         *time.Time `json:"last_left_at"`
	TotalSeconds       int        `json:"total_seconds"`
	LateBySeconds      int        `json:"late_by_seconds"`
	LeftEarlyBySeconds int        `json:"left_early_by_seconds"`
}

// TimelineItem is one thing that happened.
type TimelineItem struct {
	Type string    `json:"type"` // SCHEDULED, STARTED, PARTICIPANT_JOINED, PARTICIPANT_LEFT, COMPLETED, CANCELLED, NO_SHOW
	Role *string   `json:"role"`
	At   time.Time `json:"at"`
}

// Location is where an in-person consultation happens. Only the booking's
// parties see it.
type Location struct {
	Address lawyers.OfficeAddress `json:"address"`
	Point   *lawyers.GeoPoint     `json:"point"`
}

// View is a consultation as one party sees it.
type View struct {
	BookingID uuid.UUID `json:"booking_id"`
	Reference string    `json:"reference"`
	Mode      string    `json:"mode"`
	// Status is SCHEDULED, STARTED, COMPLETED, CANCELLED or NO_SHOW.
	Status       string    `json:"status"`
	ServiceTitle string    `json:"service_title"`
	StartAt      time.Time `json:"start_at"`
	EndAt        time.Time `json:"end_at"`
	OpensAt      time.Time `json:"opens_at"`
	ClosesAt     time.Time `json:"closes_at"`
	CanJoin      bool      `json:"can_join"`
	// JoinBlockedReason is NOT_ACCEPTED, TOO_EARLY, TIME_PASSED or FINISHED.
	JoinBlockedReason *string           `json:"join_blocked_reason"`
	CanEnd            bool              `json:"can_end"`
	MyRole            string            `json:"my_role"`
	Participants      []ParticipantView `json:"participants"`
	Timeline          []TimelineItem    `json:"timeline"`
	Location          *Location         `json:"location"`
	// UnderReview means attendance was incomplete and staff will decide.
	UnderReview bool      `json:"under_review"`
	ServerTime  time.Time `json:"server_time"`
}

// LiveKitAccess is what the app needs to join a room. It holds a token for
// one room; the API key and secret never leave the server.
type LiveKitAccess struct {
	URL          string    `json:"url"`
	Token        string    `json:"token"`
	Room         string    `json:"room"`
	Identity     string    `json:"identity"`
	ExpiresAt    time.Time `json:"expires_at"`
	PublishVideo bool      `json:"publish_video"`
}

// JoinResult answers POST /consultation/join.
type JoinResult struct {
	// Kind says how to proceed: LIVEKIT (connect), CHAT (open the booking's
	// chat) or IN_PERSON (checked in).
	Kind         string         `json:"kind"`
	LiveKit      *LiveKitAccess `json:"livekit"`
	Consultation *View          `json:"consultation"`
}

// ---------------------------------------------------------------------------
// Access
// ---------------------------------------------------------------------------

type party struct {
	p      *authz.Principal
	role   string
	b      *bookings.Facts
	lawyer uuid.UUID // the lawyer's user ID
}

// partyOf authorizes the caller: only the booking's client and lawyer get
// past this, checked against the booking on every request. Anyone else gets
// 404, like an unknown booking.
func (m *Module) partyOf(ctx context.Context, bookingID uuid.UUID) (*party, error) {
	p, err := authz.MustPrincipal(ctx)
	if err != nil {
		return nil, err
	}
	fs, err := m.opts.Bookings.FactsFor(ctx, []uuid.UUID{bookingID})
	if err != nil {
		return nil, err
	}
	b := fs[bookingID]
	if b == nil {
		return nil, response.NotFound()
	}
	users, err := m.opts.Lawyers.UserIDsForProfiles(ctx, []uuid.UUID{b.LawyerID})
	if err != nil {
		return nil, err
	}
	pt := &party{p: p, b: b, lawyer: users[b.LawyerID]}
	switch {
	case p.HasRole(authz.RoleClient) && b.ClientID == p.UserID:
		pt.role = RoleClient
	case p.HasRole(authz.RoleLawyer) && pt.lawyer == p.UserID:
		pt.role = RoleLawyer
	default:
		return nil, response.NotFound()
	}
	if b.PaidAt == nil {
		return nil, response.Conflict(CodeNotAvailable, "The consultation opens once the booking is paid.")
	}
	return pt, nil
}

// ---------------------------------------------------------------------------
// Rendering
// ---------------------------------------------------------------------------

func (m *Module) render(ctx context.Context, pt *party, s *session) (*View, error) {
	now := m.now()
	b := pt.b
	j := m.window.joinState(b, now)
	v := &View{BookingID: b.ID, Reference: b.Reference, Mode: b.Mode, Status: statusOf(b), ServiceTitle: b.ServiceTitle,
		StartAt: b.StartAt, EndAt: b.EndAt, OpensAt: j.OpensAt, ClosesAt: j.ClosesAt, CanJoin: j.Open(), MyRole: pt.role,
		CanEnd: pt.role == RoleLawyer && b.Status == bookings.StatusInProgress, ServerTime: now,
		UnderReview: s != nil && s.ReviewReason != nil}
	if !j.Open() {
		reason := j.Blocked
		v.JoinBlockedReason = &reason
	}
	clients, err := m.opts.People.DisplayNames(ctx, []uuid.UUID{b.ClientID})
	if err != nil {
		return nil, err
	}
	names, err := m.opts.Lawyers.DisplayNames(ctx, []uuid.UUID{b.LawyerID})
	if err != nil {
		return nil, err
	}
	var cp, lp presence
	if s != nil {
		cp, lp = s.Client, s.Lawyer
	}
	v.Participants = []ParticipantView{
		participantView(RoleClient, clients[b.ClientID], pt.role, cp, b, now),
		participantView(RoleLawyer, names[b.LawyerID], pt.role, lp, b, now),
	}
	var events []timelineEvent
	if s != nil {
		if events, err = m.events(ctx, s.ID); err != nil {
			return nil, err
		}
	}
	v.Timeline = timeline(b, events)
	if b.Mode == ModeInPerson {
		office, err := m.opts.Lawyers.OfficeOf(ctx, b.LawyerID)
		if err != nil {
			return nil, err
		}
		if office != nil {
			v.Location = &Location{Address: office.Address, Point: office.Location}
		}
	}
	return v, nil
}

func participantView(role, name, me string, p presence, b *bookings.Facts, now time.Time) ParticipantView {
	inRoom := p.InSince != nil
	return ParticipantView{Role: role, Name: name, IsMe: role == me, InRoom: inRoom, FirstJoinedAt: p.JoinedAt, LastLeftAt: p.LeftAt,
		TotalSeconds:       p.totalAt(now),
		LateBySeconds:      int(lateBy(b, p.JoinedAt) / time.Second),
		LeftEarlyBySeconds: int(leftEarlyBy(b, inRoom, p.LeftAt) / time.Second)}
}

// timeline merges what the booking recorded with who attended.
func timeline(b *bookings.Facts, events []timelineEvent) []TimelineItem {
	out := make([]TimelineItem, 0, len(events)+3)
	add := func(typ string, at *time.Time) {
		if at != nil {
			out = append(out, TimelineItem{Type: typ, At: *at})
		}
	}
	add("SCHEDULED", b.PaidAt)
	add("STARTED", b.StartedAt)
	add("COMPLETED", b.CompletedAt)
	add("CANCELLED", b.CancelledAt)
	add("CANCELLED", b.RejectedAt)
	for _, e := range events {
		role := e.Role
		out = append(out, TimelineItem{Type: e.Type, Role: &role, At: e.At})
	}
	sort.SliceStable(out, func(i, j int) bool { return out[i].At.Before(out[j].At) })
	return out
}

// ---------------------------------------------------------------------------
// Handlers
// ---------------------------------------------------------------------------

func (m *Module) get(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	id, err := validator.PathUUID(r, "bookingID")
	if err != nil {
		return err
	}
	pt, err := m.partyOf(ctx, id)
	if err != nil {
		return err
	}
	s, err := m.sessionFor(ctx, id, false)
	if err != nil {
		return err
	}
	v, err := m.render(ctx, pt, s)
	if err != nil {
		return err
	}
	response.OK(w, v, "")
	return nil
}

// join lets a party into the consultation, within the join window. A lawyer
// joining starts it. Calling it again (reconnecting) is always safe.
func (m *Module) join(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	id, err := validator.PathUUID(r, "bookingID")
	if err != nil {
		return err
	}
	pt, err := m.partyOf(ctx, id)
	if err != nil {
		return err
	}
	now := m.now()
	j := m.window.joinState(pt.b, now)
	switch j.Blocked {
	case BlockedNone:
	case BlockedNotAccepted:
		return response.Conflict(CodeNotOpen, "The consultation opens once the lawyer accepts the booking.")
	case BlockedTooEarly:
		return response.Conflict(CodeNotOpen, "The consultation is not open yet.").WithDetails("opens_at", j.OpensAt)
	case BlockedTimePassed:
		return errEnded("The time for this consultation has passed.")
	default:
		return errEnded("This consultation has ended.")
	}
	provider := providerFor(pt.b.Mode)
	if provider == ProviderLiveKit && m.rooms == nil {
		return response.Unavailable("Video and audio calls are not available right now.")
	}
	s, err := m.ensureSession(ctx, id, pt.b.Mode)
	if err != nil {
		return err
	}
	if pt.role == RoleLawyer {
		if err := m.opts.Bookings.StartConsultation(ctx, id, pt.p.UserID); err != nil {
			return err
		}
	}
	res := &JoinResult{Kind: provider}
	if provider == ProviderLiveKit {
		access, err := m.issueToken(ctx, pt, s, j.ClosesAt.Sub(now))
		if err != nil {
			return err
		}
		res.LiveKit = access
	} else if err := m.markJoined(ctx, presenceChange{BookingID: id, Role: pt.role, UserID: pt.p.UserID,
		SID: appSID, Source: SourceApp, At: now}); err != nil {
		return err
	}
	if pt, err = m.partyOf(ctx, id); err != nil { // the start above changed the booking
		return err
	}
	if s, err = m.sessionFor(ctx, id, false); err != nil {
		return err
	}
	if res.Consultation, err = m.render(ctx, pt, s); err != nil {
		return err
	}
	response.OK(w, res, "")
	return nil
}

// maxTokenTTL bounds a token whatever the window says.
const maxTokenTTL = 2 * time.Hour

// issueToken returns a token for this booking's room only. It lasts until
// the room closes; audio consultations can publish the microphone only.
func (m *Module) issueToken(ctx context.Context, pt *party, s *session, remaining time.Duration) (*LiveKitAccess, error) {
	ttl := min(remaining, maxTokenTTL)
	if ttl < time.Minute {
		ttl = time.Minute
	}
	sources := []string{livekit.SourceMicrophone}
	video := pt.b.Mode == ModeVideo
	if video {
		sources = append(sources, livekit.SourceCamera)
	}
	names, err := m.nameOf(ctx, pt)
	if err != nil {
		return nil, err
	}
	token, exp, err := m.rooms.JoinToken(livekit.Grant{Room: *s.RoomName, Identity: pt.p.UserID.String(), Name: names, Sources: sources, TTL: ttl})
	if err != nil {
		return nil, err
	}
	if _, err := m.addEvent(ctx, s.ID, EventTokenIssued, pt.role, &pt.p.UserID, SourceSystem, nil, m.now()); err != nil {
		return nil, err
	}
	// The token itself is never logged or audited.
	if err := m.audit.Record(ctx, auditlog.Entry{Action: "consultation.token_issued", ActorID: auditlog.ID(pt.p.UserID),
		ActorRoles: pt.p.RoleNames(), ResourceType: "booking", ResourceID: auditlog.ID(pt.b.ID),
		Changes: map[string]any{"mode": pt.b.Mode, "expires_at": exp}}); err != nil {
		return nil, err
	}
	return &LiveKitAccess{URL: m.rooms.URL(), Token: token, Room: *s.RoomName, Identity: pt.p.UserID.String(), ExpiresAt: exp, PublishVideo: video}, nil
}

func (m *Module) nameOf(ctx context.Context, pt *party) (string, error) {
	if pt.role == RoleLawyer {
		names, err := m.opts.Lawyers.DisplayNames(ctx, []uuid.UUID{pt.b.LawyerID})
		return names[pt.b.LawyerID], err
	}
	names, err := m.opts.People.DisplayNames(ctx, []uuid.UUID{pt.b.ClientID})
	return names[pt.b.ClientID], err
}

// leave records that a party left a chat or in-person consultation. In a
// LiveKit room LiveKit reports departures, so this only returns the state.
func (m *Module) leave(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	id, err := validator.PathUUID(r, "bookingID")
	if err != nil {
		return err
	}
	pt, err := m.partyOf(ctx, id)
	if err != nil {
		return err
	}
	if providerFor(pt.b.Mode) != ProviderLiveKit {
		if err := m.markLeft(ctx, presenceChange{BookingID: id, Role: pt.role, UserID: pt.p.UserID, Source: SourceApp, At: m.now()}); err != nil {
			return err
		}
	}
	s, err := m.sessionFor(ctx, id, false)
	if err != nil {
		return err
	}
	v, err := m.render(ctx, pt, s)
	if err != nil {
		return err
	}
	response.OK(w, v, "")
	return nil
}

// end lets the lawyer finish the consultation: the booking completes and the
// room closes for everyone.
func (m *Module) end(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	id, err := validator.PathUUID(r, "bookingID")
	if err != nil {
		return err
	}
	pt, err := m.partyOf(ctx, id)
	if err != nil {
		return err
	}
	if pt.role != RoleLawyer {
		return response.NewError(http.StatusForbidden, response.CodeForbidden, "Only the lawyer can end the consultation.")
	}
	if err := m.opts.Bookings.CompleteConsultation(ctx, id, pt.p.UserID); err != nil {
		return err
	}
	s, err := m.sessionFor(ctx, id, false)
	if err != nil {
		return err
	}
	if s != nil {
		// If the room cannot be closed now, the sweep tries again.
		if err := m.closeSession(ctx, s); err != nil {
			m.log.WarnContext(ctx, "consultation room not closed", "booking_id", id.String(), "error", err)
		}
	}
	if pt, err = m.partyOf(ctx, id); err != nil {
		return err
	}
	if s, err = m.sessionFor(ctx, id, false); err != nil {
		return err
	}
	v, err := m.render(ctx, pt, s)
	if err != nil {
		return err
	}
	response.OK(w, v, "Consultation completed.")
	return nil
}
