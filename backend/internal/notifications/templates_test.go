package notifications

import (
	"slices"
	"strings"
	"testing"

	"github.com/trilineum/legaladvisory/backend/pkg/notify"
)

func TestEveryTypeHasAFixedTemplate(t *testing.T) {
	all := []notify.Type{notify.BookingCreated, notify.BookingConfirmed, notify.BookingRejected, notify.BookingRescheduled,
		notify.BookingReminder, notify.PaymentSuccess, notify.PaymentFailed, notify.ConsultationStarted, notify.ConsultationCompleted,
		notify.RefundProcessed, notify.ReviewReminder, notify.NewBooking, notify.VerificationUpdate, notify.NewReview, notify.PayoutUpdate,
		notify.SupportUpdate, notify.DisputeUpdate}
	if len(templates) != len(all) {
		t.Fatalf("%d templates for %d types", len(templates), len(all))
	}
	for _, typ := range all {
		tpl, ok := templates[typ]
		if !ok {
			t.Fatalf("%s has no template", typ)
		}
		if tpl.Title == "" || tpl.Body == "" || tpl.TTL <= 0 || !slices.Contains(Categories, tpl.Category) {
			t.Fatalf("%s: %+v", typ, tpl)
		}
		for _, text := range []string{tpl.Title, tpl.Body} {
			if strings.ContainsAny(text, "%{}$₹") {
				t.Fatalf("%s holds a placeholder or amount: %q", typ, text)
			}
		}
	}
}
