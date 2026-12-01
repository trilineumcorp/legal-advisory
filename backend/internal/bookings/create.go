package bookings

import (
	"context"
	"crypto/rand"
	"encoding/json"
	"errors"
	"math/big"
	"net/http"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
	"github.com/trilineum/legaladvisory/backend/pkg/authz"
	"github.com/trilineum/legaladvisory/backend/pkg/database"
	"github.com/trilineum/legaladvisory/backend/pkg/notify"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
)

type createRequest struct {
	LawyerServiceID uuid.UUID `json:"lawyer_service_id" validate:"required"`
	StartAt         time.Time `json:"start_at" validate:"required"`
	// IdempotencyKey makes retries safe: the same key returns the same booking.
	IdempotencyKey string `json:"idempotency_key" validate:"required,min=8,max=128"`
}

// create places a hold on a slot (status PENDING). The server sets the price,
// the duration, the buffer and the hold expiry; the client sends only the
// service, the time and an idempotency key. See docs/AVAILABILITY.md for why
// exactly one of several concurrent requests for a time can succeed.
func (m *Module) create(w http.ResponseWriter, r *http.Request) error {
	var in createRequest
	if err := m.v.DecodeAndValidate(w, r, &in); err != nil {
		return err
	}
	p, err := authz.MustPrincipal(r.Context())
	if err != nil {
		return err
	}
	if !in.StartAt.After(m.now()) {
		return response.Validation([]response.FieldError{{Field: "start_at", Code: "future", Message: "must be in the future"}})
	}
	// A retry with the same key returns the original booking.
	if b, done, err := m.replay(r.Context(), p.UserID, in); done || err != nil {
		if err != nil {
			return err
		}
		return m.respondCreated(w, r, b, false)
	}

	var created *record
	replayed := false
	err = m.deps.Tx.WithTx(r.Context(), func(ctx context.Context) error {
		var err error
		created, replayed, err = m.hold(ctx, p, in)
		return err
	})
	switch {
	case database.IsSQLState(err, database.SQLStateExclusionViolation):
		// The database caught an overlap the application did not (defence in depth).
		return errSlotUnavailable()
	case database.IsSQLState(err, database.SQLStateUniqueViolation):
		// A concurrent request with the same idempotency key won.
		if b, done, rerr := m.replay(r.Context(), p.UserID, in); done && rerr == nil {
			return m.respondCreated(w, r, b, false)
		}
		return errSlotUnavailable()
	case err != nil:
		return err
	}
	return m.respondCreated(w, r, created, !replayed)
}

func (m *Module) respondCreated(w http.ResponseWriter, r *http.Request, b *record, created bool) error {
	views, err := m.render(r.Context(), PartyClient, b)
	if err != nil {
		return err
	}
	if !created {
		response.OK(w, views[0], "Booking already created.")
		return nil
	}
	response.Created(w, views[0], "Slot held for 15 minutes. Complete payment to confirm.")
	return nil
}

// replay finds an earlier booking of this client with the same idempotency key.
func (m *Module) replay(ctx context.Context, clientID uuid.UUID, in createRequest) (*record, bool, error) {
	b, err := scanRecord(m.deps.Tx.Conn(ctx).QueryRow(ctx, `SELECT `+recordCols+` FROM bookings WHERE client_id = $1 AND idempotency_key = $2`,
		clientID, in.IdempotencyKey))
	if err != nil || b == nil {
		return nil, false, err
	}
	if b.LawyerServiceID != in.LawyerServiceID || !b.Start.Equal(in.StartAt.UTC()) {
		return nil, true, response.NewError(http.StatusUnprocessableEntity, CodeIdempotencyKey,
			"This idempotency key was already used for a different booking.")
	}
	return b, true, nil
}

// hold runs inside the transaction:
//
//  1. resolve the service and check the lawyer is bookable;
//  2. lock the lawyer's calendar (serialises bookings and blocks per lawyer)
//     and replay an idempotent retry that raced its original;
//  3. cancel unpaid holds that have run out and overlap the requested time;
//  4. check the exact time with the slot engine (same rules as the slot list);
//  5. price it on the server and insert it. ex_bookings_no_overlap rejects
//     any overlap that still got this far.
func (m *Module) hold(ctx context.Context, p *authz.Principal, in createRequest) (*record, bool, error) {
	svc, err := m.services.BookableService(ctx, in.LawyerServiceID)
	if err != nil {
		return nil, false, err
	}
	notBookable := response.Validation([]response.FieldError{{Field: "lawyer_service_id", Code: "not_found", Message: "is not a bookable service"}})
	if svc == nil {
		return nil, false, notBookable
	}
	if ok, err := m.lawyers.IsDiscoverable(ctx, svc.LawyerID); err != nil || !ok {
		if err != nil {
			return nil, false, err
		}
		return nil, false, notBookable
	}
	db := m.deps.Tx.Conn(ctx)
	if err := database.LockLawyerCalendar(ctx, db, svc.LawyerID); err != nil {
		return nil, false, err
	}
	// Under the lock, a concurrent retry with the same key sees the booking
	// its twin just created and returns it instead of failing.
	if b, done, err := m.replay(ctx, p.UserID, in); done || err != nil {
		return b, true, err
	}
	start := in.StartAt.UTC()
	duration := time.Duration(svc.DurationMinutes) * time.Minute
	end := start.Add(duration)
	if err := m.expireStaleHolds(ctx, svc.LawyerID, start, end); err != nil {
		return nil, false, err
	}
	decision, err := m.slots.CheckSlot(ctx, svc.LawyerID, start, duration, uuid.Nil)
	if err != nil {
		return nil, false, err
	}
	if !decision.Bookable {
		return nil, false, errSlotUnavailable()
	}
	price, err := m.services.Quote(ctx, svc.ID)
	if err != nil {
		return nil, false, err
	}
	if price == nil {
		return nil, false, notBookable
	}
	policyID, policy, err := m.defaultPolicy(ctx)
	if err != nil {
		return nil, false, err
	}
	snapshot, _ := json.Marshal(map[string]any{"title": svc.Title, "mode": svc.Mode, "duration_minutes": svc.DurationMinutes,
		"legal_service_id": svc.LegalServiceID})
	id, err := uuid.NewV7()
	if err != nil {
		return nil, false, err
	}
	ref, err := newReference()
	if err != nil {
		return nil, false, err
	}
	holdUntil := m.now().Add(HoldDuration)
	if _, err := db.Exec(ctx, `
		INSERT INTO bookings (id, reference, client_id, lawyer_id, lawyer_service_id, service_snapshot, mode,
		                      scheduled_period, blocking_period, status, hold_expires_at,
		                      price_amount, platform_fee_amount, tax_amount, total_amount, currency, commission_rate_bps,
		                      cancellation_policy_id, cancellation_policy_snapshot, idempotency_key)
		VALUES ($1, $2, $3, $4, $5, $6, $7, tstzrange($8, $9, '[)'), tstzrange($8, $10, '[)'), 'PENDING', $11,
		        $12, $13, $14, $15, $16, $17, $18, $19, $20)`,
		id, ref, p.UserID, svc.LawyerID, svc.ID, snapshot, svc.Mode, start, end, end.Add(decision.Buffer), holdUntil,
		price.ConsultationFee, price.PlatformFee, price.Tax, price.Total, price.Currency, price.CommissionRateBPS,
		policyID, policy, in.IdempotencyKey); err != nil {
		return nil, false, err
	}
	historyID, err := uuid.NewV7()
	if err != nil {
		return nil, false, err
	}
	if _, err := db.Exec(ctx, `INSERT INTO booking_status_history (id, booking_id, from_status, to_status, actor_type, actor_id, created_at)
		VALUES ($1, $2, NULL, 'PENDING', 'CLIENT', $3, clock_timestamp())`, historyID, id, p.UserID); err != nil {
		return nil, false, err
	}
	if err := m.audit.Record(ctx, auditlog.Entry{Action: "booking.created", ActorID: auditlog.ID(p.UserID),
		ActorRoles: p.RoleNames(), ResourceType: "booking", ResourceID: auditlog.ID(id),
		Changes: map[string]any{"lawyer_id": svc.LawyerID, "start_at": start, "total_amount": price.Total}}); err != nil {
		return nil, false, err
	}
	if err := m.deps.Notify.Notify(ctx, notify.Event{UserID: p.UserID, Type: notify.BookingCreated, BookingID: &id}); err != nil {
		return nil, false, err
	}
	b, err := m.load(ctx, id, false)
	return b, false, err
}

// expireStaleHolds cancels unpaid holds whose time has run out when they
// overlap the requested period. The exclusion constraint counts every unpaid
// hold, so a stale one would otherwise block the slot until the next sweep.
func (m *Module) expireStaleHolds(ctx context.Context, lawyerID uuid.UUID, start, end time.Time) error {
	rows, err := m.deps.Tx.Conn(ctx).Query(ctx, `
		SELECT id FROM bookings
		 WHERE lawyer_id = $1 AND status IN ('PENDING', 'PAYMENT_PENDING') AND hold_expires_at <= now()
		   AND blocking_period && tstzrange($2, $3, '[)')`, lawyerID, start, end.Add(maxBuffer))
	if err != nil {
		return err
	}
	ids, err := pgx.CollectRows(rows, pgx.RowTo[uuid.UUID])
	if err != nil {
		return err
	}
	for _, id := range ids {
		b, err := m.load(ctx, id, true)
		if err != nil {
			return err
		}
		if err := m.expireHold(ctx, b); err != nil && !errors.Is(err, errSkip) {
			return err
		}
	}
	return nil
}

func (m *Module) defaultPolicy(ctx context.Context) (uuid.UUID, []byte, error) {
	var id uuid.UUID
	var rules []byte
	err := m.deps.Tx.Conn(ctx).QueryRow(ctx, `SELECT id, rules FROM cancellation_policies WHERE is_default`).Scan(&id, &rules)
	if errors.Is(err, pgx.ErrNoRows) {
		return id, nil, errors.New("bookings: no default cancellation policy")
	}
	return id, rules, err
}

// maxBuffer is the largest buffer a lawyer can set (ck_lawyer_profiles_buffer).
const maxBuffer = 120 * time.Minute

const referenceAlphabet = "0123456789ABCDEFGHJKLMNPQRSTUVWXYZ"

// newReference returns a human-friendly reference such as LA-BK-7K2M9QXD.
func newReference() (string, error) {
	b := make([]byte, 8)
	for i := range b {
		n, err := rand.Int(rand.Reader, big.NewInt(int64(len(referenceAlphabet))))
		if err != nil {
			return "", err
		}
		b[i] = referenceAlphabet[n.Int64()]
	}
	return "LA-BK-" + string(b), nil
}
