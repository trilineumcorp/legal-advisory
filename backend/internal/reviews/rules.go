package reviews

import (
	"strings"
	"time"
	"unicode"

	"github.com/trilineum/legaladvisory/backend/internal/bookings"
)

const (
	// ReviewWindow is how long after completion a booking can be reviewed.
	ReviewWindow = 30 * 24 * time.Hour
	// EditWindow is how long after creation a review can be edited.
	EditWindow = 7 * 24 * time.Hour
	// AutoHideReports hides a review for moderation at this many open
	// reports from different people.
	AutoHideReports = 3
	// MaxCommentRunes is the longest comment.
	MaxCommentRunes = 2000
)

// Review statuses.
const (
	StatusVisible       = "VISIBLE"
	StatusPendingReview = "HIDDEN_PENDING_REVIEW"
	StatusHidden        = "HIDDEN"
	StatusDeleted       = "DELETED"
)

// Why a booking cannot be reviewed.
const (
	BlockedNotCompleted = "NOT_COMPLETED"
	BlockedWindowClosed = "WINDOW_CLOSED"
)

// reviewability says whether a booking can be reviewed now, and until when.
func reviewability(b *bookings.Facts, now time.Time) (blocked string, until *time.Time) {
	if b.Status != bookings.StatusCompleted || b.PaidAt == nil {
		return BlockedNotCompleted, nil
	}
	done := b.EndAt
	if b.CompletedAt != nil {
		done = *b.CompletedAt
	}
	end := done.Add(ReviewWindow)
	if !now.Before(end) {
		return BlockedWindowClosed, &end
	}
	return "", &end
}

// cleanComment trims a comment and removes control and invisible formatting
// characters other than line breaks. An empty result means no comment.
func cleanComment(s string) *string {
	s = strings.Map(func(r rune) rune {
		switch {
		case r == '\n':
			return r
		case r == '\t':
			return ' '
		case unicode.IsControl(r), unicode.Is(unicode.Cf, r):
			return -1
		}
		return r
	}, s)
	s = strings.TrimSpace(s)
	if s == "" {
		return nil
	}
	return &s
}
