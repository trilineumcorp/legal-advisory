// Package notify is how modules ask for a user to be notified.
//
// An event carries a type and identifiers only. There is deliberately no field
// for text: titles and bodies are fixed per type by the notifications module,
// so names, services, amounts, reasons and comments cannot reach a push
// payload or a lock screen.
package notify

import (
	"context"

	"github.com/google/uuid"
)

// Type is a kind of notification.
type Type string

// Notification types.
const (
	BookingCreated        Type = "BOOKING_CREATED"
	BookingConfirmed      Type = "BOOKING_CONFIRMED"
	BookingRejected       Type = "BOOKING_REJECTED"
	BookingRescheduled    Type = "BOOKING_RESCHEDULED"
	BookingReminder       Type = "BOOKING_REMINDER"
	PaymentSuccess        Type = "PAYMENT_SUCCESS"
	PaymentFailed         Type = "PAYMENT_FAILED"
	ConsultationStarted   Type = "CONSULTATION_STARTED"
	ConsultationCompleted Type = "CONSULTATION_COMPLETED"
	RefundProcessed       Type = "REFUND_PROCESSED"
	ReviewReminder        Type = "REVIEW_REMINDER"
	NewBooking            Type = "NEW_BOOKING"
	VerificationUpdate    Type = "VERIFICATION_UPDATE"
	NewReview             Type = "NEW_REVIEW"
	PayoutUpdate          Type = "PAYOUT_UPDATE"
	SupportUpdate         Type = "SUPPORT_UPDATE"
	DisputeUpdate         Type = "DISPUTE_UPDATE"
)

// Event asks for one user to be notified.
type Event struct {
	UserID uuid.UUID
	Type   Type
	// BookingID is the booking the notification opens, if any.
	BookingID *uuid.UUID
	// TicketID is the support ticket the notification opens, if any.
	TicketID *uuid.UUID
	// DedupeKey makes the event idempotent per user. Set it when the same
	// event can arrive twice (webhook replays, overlapping sweeps).
	DedupeKey string
}

// Notifier records notifications. It joins the transaction in ctx, so a
// notification exists if and only if the change it reports was committed.
type Notifier interface {
	Notify(ctx context.Context, events ...Event) error
}

// Discard drops every event.
type Discard struct{}

// Notify implements Notifier.
func (Discard) Notify(context.Context, ...Event) error { return nil }
