package payments

import (
	"context"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"errors"
	"io"
	"net/http"
	"regexp"
	"strings"

	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/pkg/auditlog"
	"github.com/trilineum/legaladvisory/backend/pkg/cashfree"
	"github.com/trilineum/legaladvisory/backend/pkg/response"
)

var (
	idempotencyKeyPattern = regexp.MustCompile(`^[A-Za-z0-9_\-:.]{8,200}$`)
	eventTypePattern      = regexp.MustCompile(`^[A-Z][A-Z_]{2,63}$`)
)

// webhook is POST /webhooks/cashfree.
//
//  1. x-webhook-signature must be Base64(HMAC-SHA256(x-webhook-timestamp +
//     raw body)) with the client secret key (constant-time compare, on the
//     exact bytes received); otherwise 400 and nothing is stored or changed.
//  2. The event is stored once, keyed by x-idempotency-key (unique per
//     payload; a hash of the body for older webhook versions). A duplicate
//     delivery is acknowledged with 200 and not processed again.
//  3. Storing and processing happen in one transaction. A transient failure
//     rolls both back and returns 500, so Cashfree retries; events about
//     orders this platform did not create are stored and acknowledged.
func (m *Module) webhook(w http.ResponseWriter, r *http.Request) error {
	keys := m.deps.Config.Payments.WebhookKeys()
	if m.gateway == nil || len(keys) == 0 || keys[0] == "" {
		return response.Unavailable("Payments are not available right now.")
	}
	body, err := io.ReadAll(http.MaxBytesReader(w, r.Body, maxWebhookBodyBytes))
	if err != nil {
		return response.NewError(http.StatusRequestEntityTooLarge, response.CodePayloadTooLarge, "Request body is too large.")
	}
	if !cashfree.VerifyWebhook(body, r.Header.Get("x-webhook-timestamp"), r.Header.Get("x-webhook-signature"), keys...) {
		// Never log the body or the signature.
		m.warn(r.Context(), "cashfree webhook with an invalid signature rejected", "bytes", len(body))
		_ = m.audit.Record(r.Context(), auditlog.Entry{Action: "payment.webhook_rejected", Outcome: auditlog.Denied,
			ResourceType: "payment_event", Changes: map[string]any{"reason": "invalid signature", "provider": ProviderCashfree}})
		return response.NewError(http.StatusBadRequest, CodeInvalidWebhook, "Invalid signature.")
	}
	var ev cashfree.Webhook
	if err := json.Unmarshal(body, &ev); err != nil || !eventTypePattern.MatchString(ev.Type) {
		return response.BadRequest(response.CodeMalformedJSON, "Malformed event.")
	}
	eventID := r.Header.Get("x-idempotency-key")
	if !idempotencyKeyPattern.MatchString(eventID) {
		// Webhook versions before 2025-01-01 have no idempotency key: the
		// payload itself identifies the delivery.
		sum := sha256.Sum256(body)
		eventID = "sha256_" + hex.EncodeToString(sum[:])
	}
	var out *outcome
	duplicate := false
	err = m.deps.Tx.WithTx(r.Context(), func(ctx context.Context) error {
		id, inserted, err := m.storeEvent(ctx, eventID, &ev, body)
		if err != nil || !inserted {
			duplicate = !inserted
			return err
		}
		out, err = m.processEvent(ctx, &ev)
		switch {
		case errors.Is(err, errUnknownOrder):
			return m.markEvent(ctx, id, nil, "unknown order")
		case err != nil:
			return err // rolled back: Cashfree will deliver it again
		}
		return m.markEvent(ctx, id, m.paymentIDFor(ctx, &ev), "")
	})
	if err != nil {
		m.warn(r.Context(), "cashfree webhook processing failed; Cashfree will retry", "type", ev.Type, "error", err)
		return err
	}
	m.followUp(r.Context(), out)
	status := "processed"
	if duplicate {
		status = "duplicate"
	}
	response.OK(w, map[string]any{"status": status}, "")
	return nil
}

func eventOrderID(ev *cashfree.Webhook) string {
	switch {
	case ev.Data.Order != nil && ev.Data.Order.OrderID != "":
		return ev.Data.Order.OrderID
	case ev.Data.Payment != nil:
		return ev.Data.Payment.OrderID
	case ev.Data.Refund != nil:
		return ev.Data.Refund.OrderID
	}
	return ""
}

// storeEvent inserts the event once; inserted is false for a duplicate.
func (m *Module) storeEvent(ctx context.Context, eventID string, ev *cashfree.Webhook, body []byte) (uuid.UUID, bool, error) {
	var paymentID, orderID, refundID *string
	if o := eventOrderID(ev); o != "" {
		orderID = &o
	}
	if ev.Data.Payment != nil && ev.Data.Payment.CFPaymentID != "" {
		v := string(ev.Data.Payment.CFPaymentID)
		paymentID = &v
	}
	if rf := ev.Data.Refund; rf != nil {
		v := string(rf.CFRefundID)
		refundID = &v
		if paymentID == nil && rf.CFPaymentID != "" {
			p := string(rf.CFPaymentID)
			paymentID = &p
		}
	}
	id, err := uuid.NewV7()
	if err != nil {
		return uuid.Nil, false, err
	}
	tag, err := m.db(ctx).Exec(ctx, `
		INSERT INTO payment_events (id, provider, provider_event_id, event_type, payload, provider_payment_id, provider_order_id, provider_refund_id, attempts)
		VALUES ($1, 'CASHFREE', $2, $3, $4, $5, $6, $7, 1)
		ON CONFLICT (provider, provider_event_id) DO NOTHING`,
		id, eventID, "cashfree."+strings.ToLower(ev.Type), sanitize(body), paymentID, orderID, refundID)
	if err != nil {
		return uuid.Nil, false, err
	}
	return id, tag.RowsAffected() == 1, nil
}

func (m *Module) markEvent(ctx context.Context, id uuid.UUID, paymentID *uuid.UUID, processingError string) error {
	var perr *string
	if processingError != "" {
		perr = &processingError
	}
	_, err := m.db(ctx).Exec(ctx, `UPDATE payment_events SET processed_at = now(), processing_error = $2,
		payment_id = coalesce(payment_id, $3) WHERE id = $1`, id, perr, paymentID)
	return err
}

func (m *Module) paymentIDFor(ctx context.Context, ev *cashfree.Webhook) *uuid.UUID {
	row, err := m.paymentByOrder(ctx, eventOrderID(ev), false)
	if err != nil || row == nil {
		return nil
	}
	return &row.ID
}

// processEvent applies an event. Unknown event types are stored and ignored.
func (m *Module) processEvent(ctx context.Context, ev *cashfree.Webhook) (*outcome, error) {
	switch ev.Type {
	case cashfree.EventPaymentSuccess, cashfree.EventPaymentFailed, cashfree.EventPaymentUserDropped:
		p := ev.PaymentFromWebhook()
		if p == nil || p.OrderID == "" {
			return nil, nil
		}
		return m.applyProviderPayment(ctx, p, "webhook")
	case cashfree.EventPaymentCharges:
		return nil, m.applyCharges(ctx, ev)
	case cashfree.EventRefundStatus, cashfree.EventAutoRefundStatus:
		if ev.Data.Refund == nil {
			return nil, nil
		}
		return nil, m.applyProviderRefund(ctx, ev.Data.Refund, "webhook")
	}
	return nil, nil
}

// applyCharges stores Cashfree's fee and tax for a captured payment
// (PAYMENT_CHARGES_WEBHOOK), for accounting.
func (m *Module) applyCharges(ctx context.Context, ev *cashfree.Webhook) error {
	p := ev.PaymentFromWebhook()
	if p == nil || ev.Data.Charges == nil {
		return nil
	}
	row, err := m.paymentByOrder(ctx, p.OrderID, true)
	if err != nil {
		return err
	}
	if row == nil {
		return errUnknownOrder
	}
	_, err = m.db(ctx).Exec(ctx, `UPDATE payments SET gateway_fee_amount = $2, gateway_tax_amount = $3 WHERE id = $1`,
		row.ID, int64(ev.Data.Charges.ServiceCharge), int64(ev.Data.Charges.ServiceTax))
	return err
}

// sanitize keeps only what support and audits need. Customer details, card,
// UPI, bank and wallet information are dropped before storage.
func sanitize(body []byte) []byte {
	dec := json.NewDecoder(strings.NewReader(string(body)))
	dec.UseNumber() // keep amounts exactly as sent
	var raw map[string]any
	if dec.Decode(&raw) != nil {
		return []byte(`{}`)
	}
	keep := func(entity any, fields ...string) map[string]any {
		src, _ := entity.(map[string]any)
		out := map[string]any{}
		for _, f := range fields {
			if v, ok := src[f]; ok {
				out[f] = v
			}
		}
		return out
	}
	data, _ := raw["data"].(map[string]any)
	clean := map[string]any{}
	if o, ok := data["order"]; ok {
		clean["order"] = keep(o, "order_id", "order_amount", "order_currency")
	}
	if p, ok := data["payment"]; ok {
		clean["payment"] = keep(p, "cf_payment_id", "payment_status", "payment_amount", "payment_currency", "payment_message",
			"payment_time", "payment_group")
	}
	if e, ok := data["error_details"]; ok {
		clean["error_details"] = keep(e, "error_code", "error_description", "error_reason", "error_source")
	}
	if rf, ok := data["refund"]; ok {
		clean["refund"] = keep(rf, "cf_refund_id", "cf_payment_id", "refund_id", "order_id", "refund_amount", "refund_currency",
			"refund_status", "refund_type", "status_description", "created_at", "processed_at")
	}
	if c, ok := data["charges_details"]; ok {
		clean["charges_details"] = keep(c, "service_charge", "service_tax", "settlement_amount", "settlement_currency")
	}
	out, _ := json.Marshal(map[string]any{"type": raw["type"], "event_time": raw["event_time"], "data": clean})
	return out
}
