package notifications

import (
	"time"

	"github.com/trilineum/legaladvisory/backend/pkg/notify"
)

// Categories group notification types for preferences.
const (
	CategoryBookings      = "BOOKINGS"
	CategoryReminders     = "REMINDERS"
	CategoryPayments      = "PAYMENTS"
	CategoryConsultations = "CONSULTATIONS"
	CategoryReviews       = "REVIEWS"
	CategoryAccount       = "ACCOUNT"
)

// Categories lists every category.
var Categories = []string{CategoryBookings, CategoryReminders, CategoryPayments, CategoryConsultations, CategoryReviews, CategoryAccount}

const (
	defaultTTL  = 24 * time.Hour
	reminderTTL = time.Hour
)

// template is the fixed text of a notification type.
//
// This text reaches lock screens, Google and Apple. Keep it generic: no names
// of people, services or practice areas, no amounts, reasons or review text.
// The app shows the details after the user opens it. Nothing is interpolated,
// and a test checks that no template has a placeholder.
type template struct {
	Title, Body, Category string
	// TTL is how long the push is still worth delivering.
	TTL time.Duration
}

var templates = map[notify.Type]template{
	notify.BookingCreated:        {"Booking started", "Complete payment to confirm your booking.", CategoryBookings, defaultTTL},
	notify.BookingConfirmed:      {"Booking confirmed", "Your lawyer has confirmed your booking.", CategoryBookings, defaultTTL},
	notify.BookingRejected:       {"Booking update", "Your booking could not be accepted. Open the app for details.", CategoryBookings, defaultTTL},
	notify.BookingRescheduled:    {"Booking time update", "There is an update to your booking time.", CategoryBookings, defaultTTL},
	notify.NewBooking:            {"New booking", "You have a new booking to review.", CategoryBookings, defaultTTL},
	notify.BookingReminder:       {"Upcoming consultation", "You have a consultation coming up.", CategoryReminders, reminderTTL},
	notify.ReviewReminder:        {"How did it go?", "You can now review your recent consultation.", CategoryReminders, defaultTTL},
	notify.PaymentSuccess:        {"Payment received", "Your payment was successful.", CategoryPayments, defaultTTL},
	notify.PaymentFailed:         {"Payment failed", "Your payment did not go through. You can try again.", CategoryPayments, reminderTTL},
	notify.RefundProcessed:       {"Refund processed", "Your refund has been processed.", CategoryPayments, defaultTTL},
	notify.PayoutUpdate:          {"Payout update", "There is an update on a payout to you.", CategoryPayments, defaultTTL},
	notify.ConsultationStarted:   {"Consultation started", "Your consultation has started.", CategoryConsultations, reminderTTL},
	notify.ConsultationCompleted: {"Consultation completed", "Your consultation is complete.", CategoryConsultations, defaultTTL},
	notify.NewReview:             {"New review", "You have received a new review.", CategoryReviews, defaultTTL},
	notify.VerificationUpdate:    {"Verification update", "There is an update on your verification.", CategoryAccount, defaultTTL},
	notify.SupportUpdate:         {"Support update", "There is an update on your support request.", CategoryAccount, defaultTTL},
	notify.DisputeUpdate:         {"Dispute update", "There is an update on a dispute about one of your bookings.", CategoryAccount, defaultTTL},
}
