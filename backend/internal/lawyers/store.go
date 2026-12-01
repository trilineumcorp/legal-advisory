package lawyers

import (
	"context"
	"encoding/json"
	"errors"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/pkg/database"
)

// store holds the lawyers module's SQL. It only touches lawyer_profiles,
// lawyer_practice_areas, lawyer_languages, lawyer_documents and
// lawyer_verifications.
type store struct {
	tx *database.TxManager
}

func (s *store) db(ctx context.Context) database.DBTX { return s.tx.Conn(ctx) }

// profileRecord is the full private profile row.
type profileRecord struct {
	ID                 uuid.UUID
	UserID             uuid.UUID
	Slug               string
	DisplayName        string
	Headline, Bio      *string
	Gender             *string
	BarCouncil         *string
	EnrolmentNumber    *string
	EnrolmentDate      *time.Time
	ExperienceYears    int
	Courts             []string
	PracticeStates     []string
	Education          json.RawMessage
	OfficeAddress      json.RawMessage
	Lat, Lng           *float64
	City, State        *string
	Timezone           string
	Modes              []string
	OnboardingStep     string
	Status             string
	VerifiedAt         *time.Time
	AcceptingBookings  bool
	MinNoticeMinutes   int
	BookingHorizonDays int
	BufferMinutes      int
	RatingAvg          *float64
	RatingCount        int
	CreatedAt          time.Time
	SlotInterval       int
	ObserveHolidays    bool
	// SuspendedFrom is the status a suspended lawyer returns to when reinstated.
	SuspendedFrom *string
}

const profileCols = `id, user_id, slug::text, display_name, headline, bio, gender, bar_council_state, enrolment_number,
	enrolment_date, experience_years, courts, practice_states, education, office_address,
	ST_Y(office_location::geometry), ST_X(office_location::geometry), city, state, timezone, consultation_modes,
	onboarding_step, verification_status, verified_at, is_accepting_bookings, min_notice_minutes,
	booking_horizon_days, buffer_minutes, rating_avg::float8, rating_count, created_at, slot_interval_minutes,
	observe_public_holidays, suspended_from`

func scanProfile(row pgx.Row) (*profileRecord, error) {
	var p profileRecord
	err := row.Scan(&p.ID, &p.UserID, &p.Slug, &p.DisplayName, &p.Headline, &p.Bio, &p.Gender, &p.BarCouncil,
		&p.EnrolmentNumber, &p.EnrolmentDate, &p.ExperienceYears, &p.Courts, &p.PracticeStates, &p.Education,
		&p.OfficeAddress, &p.Lat, &p.Lng, &p.City, &p.State, &p.Timezone, &p.Modes, &p.OnboardingStep, &p.Status,
		&p.VerifiedAt, &p.AcceptingBookings, &p.MinNoticeMinutes, &p.BookingHorizonDays, &p.BufferMinutes,
		&p.RatingAvg, &p.RatingCount, &p.CreatedAt, &p.SlotInterval, &p.ObserveHolidays, &p.SuspendedFrom)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, nil
	}
	return &p, err
}

func (s *store) profileByUser(ctx context.Context, userID uuid.UUID, lock bool) (*profileRecord, error) {
	q := `SELECT ` + profileCols + ` FROM lawyer_profiles WHERE user_id = $1 AND deleted_at IS NULL`
	if lock {
		q += ` FOR UPDATE`
	}
	return scanProfile(s.db(ctx).QueryRow(ctx, q, userID))
}

func (s *store) profileByID(ctx context.Context, id uuid.UUID, lock bool) (*profileRecord, error) {
	q := `SELECT ` + profileCols + ` FROM lawyer_profiles WHERE id = $1 AND deleted_at IS NULL`
	if lock {
		q += ` FOR UPDATE`
	}
	return scanProfile(s.db(ctx).QueryRow(ctx, q, id))
}

func (s *store) exec(ctx context.Context, sql string, args ...any) error {
	_, err := s.db(ctx).Exec(ctx, sql, args...)
	return err
}

// ---------------------------------------------------------------------------
// Practice areas and languages
// ---------------------------------------------------------------------------

type practiceArea struct {
	CategoryID      uuid.UUID
	IsPrimary       bool
	YearsExperience *int16
}

func (s *store) practiceAreas(ctx context.Context, profileID uuid.UUID) ([]practiceArea, error) {
	rows, err := s.db(ctx).Query(ctx, `
		SELECT category_id, is_primary, years_experience FROM lawyer_practice_areas
		 WHERE lawyer_id = $1 ORDER BY is_primary DESC, created_at`, profileID)
	if err != nil {
		return nil, err
	}
	return pgx.CollectRows(rows, func(r pgx.CollectableRow) (practiceArea, error) {
		var a practiceArea
		err := r.Scan(&a.CategoryID, &a.IsPrimary, &a.YearsExperience)
		return a, err
	})
}

func (s *store) replacePracticeAreas(ctx context.Context, profileID uuid.UUID, areas []practiceArea) error {
	if err := s.exec(ctx, `DELETE FROM lawyer_practice_areas WHERE lawyer_id = $1`, profileID); err != nil {
		return err
	}
	for _, a := range areas {
		if err := s.exec(ctx, `INSERT INTO lawyer_practice_areas (lawyer_id, category_id, is_primary, years_experience)
			VALUES ($1, $2, $3, $4)`, profileID, a.CategoryID, a.IsPrimary, a.YearsExperience); err != nil {
			return err
		}
	}
	return nil
}

// Language is a language the lawyer consults in.
type Language struct {
	Code        string  `json:"code"`
	Proficiency *string `json:"proficiency"`
}

func (s *store) languages(ctx context.Context, profileID uuid.UUID) ([]Language, error) {
	rows, err := s.db(ctx).Query(ctx, `SELECT language_code, proficiency FROM lawyer_languages WHERE lawyer_id = $1 ORDER BY created_at, language_code`, profileID)
	if err != nil {
		return nil, err
	}
	return pgx.CollectRows(rows, func(r pgx.CollectableRow) (Language, error) {
		var l Language
		err := r.Scan(&l.Code, &l.Proficiency)
		return l, err
	})
}

func (s *store) replaceLanguages(ctx context.Context, profileID uuid.UUID, langs []Language) error {
	if err := s.exec(ctx, `DELETE FROM lawyer_languages WHERE lawyer_id = $1`, profileID); err != nil {
		return err
	}
	for _, l := range langs {
		if err := s.exec(ctx, `INSERT INTO lawyer_languages (lawyer_id, language_code, proficiency) VALUES ($1, $2, $3)`,
			profileID, l.Code, l.Proficiency); err != nil {
			return err
		}
	}
	return nil
}

// ---------------------------------------------------------------------------
// Documents (metadata only; contents live in object storage)
// ---------------------------------------------------------------------------

// Document is verification document metadata.
type Document struct {
	ID               uuid.UUID  `json:"id"`
	DocType          string     `json:"doc_type"`
	Status           string     `json:"status"`
	MimeType         string     `json:"mime_type"`
	SizeBytes        int64      `json:"size_bytes"`
	SHA256           string     `json:"sha256"`
	OriginalFilename *string    `json:"original_filename"`
	VerificationID   *uuid.UUID `json:"verification_id"`
	CreatedAt        time.Time  `json:"created_at"`
	objectKey        string
}

const docCols = `id, doc_type, status, mime_type, size_bytes, COALESCE(encode(sha256, 'hex'), ''), original_filename,
	verification_id, created_at, object_key`

func scanDoc(r pgx.Row) (Document, error) {
	var d Document
	err := r.Scan(&d.ID, &d.DocType, &d.Status, &d.MimeType, &d.SizeBytes, &d.SHA256, &d.OriginalFilename,
		&d.VerificationID, &d.CreatedAt, &d.objectKey)
	return d, err
}

func (s *store) documents(ctx context.Context, profileID uuid.UUID, currentOnly bool) ([]Document, error) {
	q := `SELECT ` + docCols + ` FROM lawyer_documents WHERE lawyer_id = $1 AND status <> 'DELETED'`
	if currentOnly {
		q += ` AND status = 'AVAILABLE'`
	}
	rows, err := s.db(ctx).Query(ctx, q+` ORDER BY created_at DESC`, profileID)
	if err != nil {
		return nil, err
	}
	return pgx.CollectRows(rows, func(r pgx.CollectableRow) (Document, error) { return scanDoc(r) })
}

func (s *store) documentsForVerification(ctx context.Context, verificationID uuid.UUID) ([]Document, error) {
	rows, err := s.db(ctx).Query(ctx, `SELECT `+docCols+` FROM lawyer_documents WHERE verification_id = $1 ORDER BY doc_type, created_at`, verificationID)
	if err != nil {
		return nil, err
	}
	return pgx.CollectRows(rows, func(r pgx.CollectableRow) (Document, error) { return scanDoc(r) })
}

// document loads one document of the given lawyer; others are not found.
func (s *store) document(ctx context.Context, profileID, docID uuid.UUID, lock bool) (*Document, error) {
	q := `SELECT ` + docCols + ` FROM lawyer_documents WHERE id = $1 AND lawyer_id = $2 AND status <> 'DELETED'`
	if lock {
		q += ` FOR UPDATE`
	}
	d, err := scanDoc(s.db(ctx).QueryRow(ctx, q, docID, profileID))
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, nil
	}
	return &d, err
}

// ---------------------------------------------------------------------------
// Verifications
// ---------------------------------------------------------------------------

type verificationRecord struct {
	ID              uuid.UUID
	LawyerID        uuid.UUID
	AttemptNo       int
	Status          string
	Snapshot        json.RawMessage
	AssignedTo      *uuid.UUID
	Checklist       json.RawMessage
	DecisionReason  *string
	InternalNotes   *string
	SubmittedAt     time.Time
	ReviewStartedAt *time.Time
	DecidedAt       *time.Time
	DecidedBy       *uuid.UUID
}

const verificationCols = `id, lawyer_id, attempt_no, status, submitted_snapshot, assigned_to, checklist, decision_reason,
	internal_notes, submitted_at, review_started_at, decided_at, decided_by`

func scanVerification(r pgx.Row) (*verificationRecord, error) {
	var v verificationRecord
	err := r.Scan(&v.ID, &v.LawyerID, &v.AttemptNo, &v.Status, &v.Snapshot, &v.AssignedTo, &v.Checklist,
		&v.DecisionReason, &v.InternalNotes, &v.SubmittedAt, &v.ReviewStartedAt, &v.DecidedAt, &v.DecidedBy)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, nil
	}
	return &v, err
}

func (s *store) verification(ctx context.Context, id uuid.UUID, lock bool) (*verificationRecord, error) {
	q := `SELECT ` + verificationCols + ` FROM lawyer_verifications WHERE id = $1`
	if lock {
		q += ` FOR UPDATE`
	}
	return scanVerification(s.db(ctx).QueryRow(ctx, q, id))
}

func (s *store) verificationsOf(ctx context.Context, profileID uuid.UUID) ([]verificationRecord, error) {
	rows, err := s.db(ctx).Query(ctx, `SELECT `+verificationCols+` FROM lawyer_verifications WHERE lawyer_id = $1 ORDER BY attempt_no DESC`, profileID)
	if err != nil {
		return nil, err
	}
	return pgx.CollectRows(rows, func(r pgx.CollectableRow) (verificationRecord, error) {
		v, err := scanVerification(r)
		if v == nil {
			return verificationRecord{}, err
		}
		return *v, err
	})
}

// ---------------------------------------------------------------------------
// Batch loads for directory pages (one query per kind, not per lawyer)
// ---------------------------------------------------------------------------

func (s *store) profilesByIDs(ctx context.Context, ids []uuid.UUID) (map[uuid.UUID]*profileRecord, error) {
	out := make(map[uuid.UUID]*profileRecord, len(ids))
	if len(ids) == 0 {
		return out, nil
	}
	rows, err := s.db(ctx).Query(ctx, `SELECT `+profileCols+` FROM lawyer_profiles WHERE id = ANY ($1)`, ids)
	if err != nil {
		return nil, err
	}
	list, err := pgx.CollectRows(rows, func(r pgx.CollectableRow) (*profileRecord, error) { return scanProfile(r) })
	for _, p := range list {
		out[p.ID] = p
	}
	return out, err
}

func (s *store) practiceAreasOf(ctx context.Context, ids []uuid.UUID) (map[uuid.UUID][]practiceArea, error) {
	out := map[uuid.UUID][]practiceArea{}
	rows, err := s.db(ctx).Query(ctx, `
		SELECT lawyer_id, category_id, is_primary, years_experience FROM lawyer_practice_areas
		 WHERE lawyer_id = ANY ($1) ORDER BY lawyer_id, is_primary DESC, created_at`, ids)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	for rows.Next() {
		var id uuid.UUID
		var a practiceArea
		if err := rows.Scan(&id, &a.CategoryID, &a.IsPrimary, &a.YearsExperience); err != nil {
			return nil, err
		}
		out[id] = append(out[id], a)
	}
	return out, rows.Err()
}

func (s *store) languagesOf(ctx context.Context, ids []uuid.UUID) (map[uuid.UUID][]Language, error) {
	out := map[uuid.UUID][]Language{}
	rows, err := s.db(ctx).Query(ctx, `
		SELECT lawyer_id, language_code, proficiency FROM lawyer_languages
		 WHERE lawyer_id = ANY ($1) ORDER BY lawyer_id, created_at, language_code`, ids)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	for rows.Next() {
		var id uuid.UUID
		var l Language
		if err := rows.Scan(&id, &l.Code, &l.Proficiency); err != nil {
			return nil, err
		}
		out[id] = append(out[id], l)
	}
	return out, rows.Err()
}
