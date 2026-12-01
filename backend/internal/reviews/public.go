package reviews

import (
	"context"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
)

// PublicReview is a review as anyone may see it. The reviewer is never
// identified: consultations concern private legal matters, so reviews are
// shown as from a verified client. Moderation data is never included.
type PublicReview struct {
	ID                uuid.UUID  `json:"id"`
	Rating            int        `json:"rating"`
	Professionalism   int        `json:"professionalism"`
	Communication     int        `json:"communication"`
	Timeliness        int        `json:"timeliness"`
	Comment           *string    `json:"comment"`
	Author            string     `json:"author"`
	Edited            bool       `json:"edited"`
	LawyerResponse    *string    `json:"lawyer_response"`
	LawyerRespondedAt *time.Time `json:"lawyer_responded_at"`
	CreatedAt         time.Time  `json:"created_at"`
}

// AspectAverages are the averages of the detailed ratings (null with no reviews).
type AspectAverages struct {
	Professionalism *float64 `json:"professionalism"`
	Communication   *float64 `json:"communication"`
	Timeliness      *float64 `json:"timeliness"`
}

// Summary aggregates a lawyer's visible reviews.
type Summary struct {
	Average      *float64       `json:"average"`
	Count        int            `json:"count"`
	Distribution map[string]int `json:"distribution"` // "1".."5" -> count
	Aspects      AspectAverages `json:"aspects"`
}

// VerifiedClient is the public author label of every review.
const VerifiedClient = "Verified client"

// PublicReviews returns visible reviews of a lawyer, newest first, using
// keyset pagination on (created_at, id). after is the last item of the
// previous page (nil for the first page). It returns limit+1 rows at most so
// the caller can tell whether another page exists.
func (m *Module) PublicReviews(ctx context.Context, lawyerID uuid.UUID, afterTime *time.Time, afterID uuid.UUID, limit int) ([]PublicReview, error) {
	args := []any{lawyerID, limit + 1}
	cond := ""
	if afterTime != nil {
		cond = ` AND (created_at, id) < ($3, $4)`
		args = append(args, *afterTime, afterID)
	}
	// Served by ix_reviews_lawyer_visible (lawyer_id, created_at DESC) WHERE status = 'VISIBLE'.
	rows, err := m.deps.Tx.Conn(ctx).Query(ctx, `
		SELECT id, rating, professionalism_rating, communication_rating, timeliness_rating,
		       comment, edited_at IS NOT NULL, lawyer_response, lawyer_responded_at, created_at
		  FROM reviews
		 WHERE lawyer_id = $1 AND status = 'VISIBLE'`+cond+`
		 ORDER BY created_at DESC, id DESC LIMIT $2`, args...)
	if err != nil {
		return nil, err
	}
	out, err := pgx.CollectRows(rows, func(r pgx.CollectableRow) (PublicReview, error) {
		var x PublicReview
		var rating, prof, comm, timely int16
		err := r.Scan(&x.ID, &rating, &prof, &comm, &timely, &x.Comment, &x.Edited, &x.LawyerResponse, &x.LawyerRespondedAt, &x.CreatedAt)
		x.Rating, x.Professionalism, x.Communication, x.Timeliness = int(rating), int(prof), int(comm), int(timely)
		x.Author = VerifiedClient
		return x, err
	})
	if out == nil {
		out = []PublicReview{}
	}
	return out, err
}

// PublicSummary returns the average, count, star distribution and aspect
// averages of a lawyer's visible reviews. Hidden reviews count for nothing.
func (m *Module) PublicSummary(ctx context.Context, lawyerID uuid.UUID) (Summary, error) {
	s := Summary{Distribution: map[string]int{"1": 0, "2": 0, "3": 0, "4": 0, "5": 0}}
	rows, err := m.deps.Tx.Conn(ctx).Query(ctx, `
		SELECT rating, count(*) FROM reviews WHERE lawyer_id = $1 AND status = 'VISIBLE' GROUP BY rating`, lawyerID)
	if err != nil {
		return s, err
	}
	defer rows.Close()
	total := 0
	for rows.Next() {
		var rating int16
		var n int
		if err := rows.Scan(&rating, &n); err != nil {
			return s, err
		}
		s.Distribution[string(rune('0'+rating))] = n
		s.Count += n
		total += int(rating) * n
	}
	if err := rows.Err(); err != nil {
		return s, err
	}
	if s.Count > 0 {
		avg := round2(float64(total) / float64(s.Count))
		s.Average = &avg
		err = m.deps.Tx.Conn(ctx).QueryRow(ctx, `
			SELECT round(avg(professionalism_rating), 2)::float8, round(avg(communication_rating), 2)::float8,
			       round(avg(timeliness_rating), 2)::float8
			  FROM reviews WHERE lawyer_id = $1 AND status = 'VISIBLE'`, lawyerID).
			Scan(&s.Aspects.Professionalism, &s.Aspects.Communication, &s.Aspects.Timeliness)
	}
	return s, err
}

func round2(f float64) float64 { return float64(int(f*100+0.5)) / 100 }
