package lawyers

import (
	"context"
	"errors"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/internal/availability"
)

// Public API of the lawyers module for other modules.

// Summary is the lawyer-profile information other modules may read.
type Summary struct {
	ProfileID          uuid.UUID `json:"profile_id"`
	VerificationStatus string    `json:"verification_status"`
	OnboardingStep     string    `json:"onboarding_step"`
}

// SummaryForUser returns the lawyer profile summary of a user, or nil when
// the user has no lawyer profile.
func (m *Module) SummaryForUser(ctx context.Context, userID uuid.UUID) (*Summary, error) {
	var s Summary
	err := m.store.db(ctx).QueryRow(ctx, `
		SELECT id, verification_status, onboarding_step FROM lawyer_profiles
		 WHERE user_id = $1 AND deleted_at IS NULL`, userID).Scan(&s.ProfileID, &s.VerificationStatus, &s.OnboardingStep)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, nil
	}
	return &s, err
}

// EditableProfile returns the caller's profile ID and consultation modes if
// section may be edited in the current verification status (section ""
// means read-only access). Used by the services and availability modules.
func (m *Module) EditableProfile(ctx context.Context, userID uuid.UUID, section string) (uuid.UUID, []string, error) {
	prof, err := m.store.profileByUser(ctx, userID, false)
	if err != nil {
		return uuid.Nil, nil, err
	}
	if prof == nil {
		return uuid.Nil, nil, errNoProfile()
	}
	if err := editableErr(prof.Status, section); err != nil {
		return uuid.Nil, nil, err
	}
	return prof.ID, prof.Modes, nil
}

// OnboardingChanged recomputes and stores the lawyer's current onboarding
// step. Call it inside the transaction that changed onboarding data.
func (m *Module) OnboardingChanged(ctx context.Context, profileID uuid.UUID) error {
	prof, err := m.store.profileByID(ctx, profileID, false)
	if err != nil || prof == nil {
		return err
	}
	steps, err := m.progress(ctx, prof)
	if err != nil {
		return err
	}
	return m.store.exec(ctx, `UPDATE lawyer_profiles SET onboarding_step = $2 WHERE id = $1`, profileID, currentStep(steps))
}

// GetBookingSettings implements availability.LawyerDirectory.
func (m *Module) GetBookingSettings(ctx context.Context, profileID uuid.UUID) (availability.BookingSettings, error) {
	prof, err := m.store.profileByID(ctx, profileID, false)
	if err != nil {
		return availability.BookingSettings{}, err
	}
	if prof == nil {
		return availability.BookingSettings{}, errNoProfile()
	}
	return bookingSettings(prof), nil
}

// SetBookingSettings implements availability.LawyerDirectory.
func (m *Module) SetBookingSettings(ctx context.Context, profileID uuid.UUID, s availability.BookingSettings) error {
	return m.store.exec(ctx, `
		UPDATE lawyer_profiles SET timezone = $2, min_notice_minutes = $3, booking_horizon_days = $4, buffer_minutes = $5,
		       slot_interval_minutes = $6, observe_public_holidays = $7, version = version + 1
		 WHERE id = $1`, profileID, s.Timezone, s.MinNoticeMinutes, s.BookingHorizonDays, s.BufferMinutes,
		s.SlotIntervalMinutes, s.ObservePublicHolidays)
}

// progress gathers everything the checklist needs.
func (m *Module) progress(ctx context.Context, prof *profileRecord) ([]StepState, error) {
	in := progressInput{
		Status: prof.Status, Gender: prof.Gender, Headline: prof.Headline, Bio: prof.Bio,
		ExperienceYears: prof.ExperienceYears, BarCouncil: prof.BarCouncil, EnrolmentNumber: prof.EnrolmentNumber,
		EnrolmentDate: prof.EnrolmentDate, Courts: len(prof.Courts), PracticeStates: len(prof.PracticeStates),
		HasOffice: len(prof.OfficeAddress) > 0 && string(prof.OfficeAddress) != "null", Modes: prof.Modes, Now: m.now(),
	}
	areas, err := m.store.practiceAreas(ctx, prof.ID)
	if err != nil {
		return nil, err
	}
	in.PracticeAreas = len(areas)
	for _, a := range areas {
		if a.IsPrimary {
			in.PrimaryAreas++
		}
	}
	langs, err := m.store.languages(ctx, prof.ID)
	if err != nil {
		return nil, err
	}
	in.Languages = len(langs)
	if m.services != nil {
		sum, err := m.services.Summary(ctx, prof.ID)
		if err != nil {
			return nil, err
		}
		in.ActiveServices, in.ServiceModes = sum.Count, sum.Modes
	}
	if m.availability != nil {
		if in.HasAvailability, err = m.availability.HasRules(ctx, prof.ID); err != nil {
			return nil, err
		}
	}
	docs, err := m.store.documents(ctx, prof.ID, true)
	if err != nil {
		return nil, err
	}
	for _, d := range docs {
		in.CurrentDocTypes = append(in.CurrentDocTypes, d.DocType)
	}
	return checklist(in), nil
}

// IsDiscoverable reports whether a lawyer profile is publicly bookable
// (same rule as the public directory).
func (m *Module) IsDiscoverable(ctx context.Context, profileID uuid.UUID) (bool, error) {
	var ok bool
	err := m.store.db(ctx).QueryRow(ctx, `SELECT EXISTS (SELECT 1 FROM lawyer_profiles lp WHERE lp.id = $1 AND `+publicPredicate+`)`, profileID).Scan(&ok)
	return ok, err
}

// IsApproved reports whether a lawyer is approved (not rejected, suspended or
// in review). Bookings check it before taking money for, or moving, a booking:
// a lawyer who stopped being approved after a slot was held is not bookable.
func (m *Module) IsApproved(ctx context.Context, profileID uuid.UUID) (bool, error) {
	var ok bool
	err := m.store.db(ctx).QueryRow(ctx, `SELECT EXISTS (SELECT 1 FROM lawyer_profiles
		WHERE id = $1 AND verification_status = 'APPROVED' AND deleted_at IS NULL)`, profileID).Scan(&ok)
	return ok, err
}

// ProfileIDForUser returns the lawyer profile ID of a user, or nil.
func (m *Module) ProfileIDForUser(ctx context.Context, userID uuid.UUID) (*uuid.UUID, error) {
	s, err := m.SummaryForUser(ctx, userID)
	if err != nil || s == nil {
		return nil, err
	}
	return &s.ProfileID, nil
}

// Timezone returns the IANA time zone of a lawyer profile (their working
// day for "today" figures).
func (m *Module) Timezone(ctx context.Context, profileID uuid.UUID) (string, error) {
	var tz string
	err := m.store.db(ctx).QueryRow(ctx, `SELECT timezone FROM lawyer_profiles WHERE id = $1`, profileID).Scan(&tz)
	return tz, err
}

// DisplayNames returns lawyers' public display names by profile ID.
func (m *Module) DisplayNames(ctx context.Context, profileIDs []uuid.UUID) (map[uuid.UUID]string, error) {
	out := make(map[uuid.UUID]string, len(profileIDs))
	if len(profileIDs) == 0 {
		return out, nil
	}
	rows, err := m.store.db(ctx).Query(ctx, `SELECT id, display_name FROM lawyer_profiles WHERE id = ANY ($1)`, profileIDs)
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

// UserIDsForProfiles maps lawyer profile IDs to the user accounts that own
// them (for example to address a booking's lawyer in chat).
func (m *Module) UserIDsForProfiles(ctx context.Context, profileIDs []uuid.UUID) (map[uuid.UUID]uuid.UUID, error) {
	out := make(map[uuid.UUID]uuid.UUID, len(profileIDs))
	if len(profileIDs) == 0 {
		return out, nil
	}
	rows, err := m.store.db(ctx).Query(ctx, `SELECT id, user_id FROM lawyer_profiles WHERE id = ANY ($1)`, profileIDs)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	for rows.Next() {
		var id, userID uuid.UUID
		if err := rows.Scan(&id, &userID); err != nil {
			return nil, err
		}
		out[id] = userID
	}
	return out, rows.Err()
}

// OfficeOf returns the office of a lawyer profile, for booking parties of an
// in-person consultation (nil if none). It is not part of the public profile.
func (m *Module) OfficeOf(ctx context.Context, profileID uuid.UUID) (*Office, error) {
	var addr *OfficeAddress
	var lat, lng *float64
	var tz string
	err := m.store.db(ctx).QueryRow(ctx, `
		SELECT office_address, ST_Y(office_location::geometry), ST_X(office_location::geometry), timezone
		  FROM lawyer_profiles WHERE id = $1`, profileID).Scan(&addr, &lat, &lng, &tz)
	if errors.Is(err, pgx.ErrNoRows) || (err == nil && addr == nil) {
		return nil, nil
	}
	if err != nil {
		return nil, err
	}
	o := &Office{Address: *addr, Timezone: tz}
	if lat != nil && lng != nil {
		o.Location = &GeoPoint{Lat: *lat, Lng: *lng}
	}
	return o, nil
}
