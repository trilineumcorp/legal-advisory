BEGIN;

-- 000031_payment_extra_captures: a second successful Razorpay payment on an
-- order that is already paid (for example a bank confirming an earlier,
-- timed-out attempt late). payments has one row per order, so the extra
-- payment is tracked here until it is refunded in full. Owning module:
-- payments. Found by the end-to-end tests (Phase 27 testing).

CREATE TABLE payment_extra_captures (
    provider_payment_id text PRIMARY KEY,
    payment_id          uuid NOT NULL REFERENCES payments (id) ON DELETE RESTRICT,
    amount              bigint NOT NULL,
    currency            char(3) NOT NULL DEFAULT 'INR',
    status              text NOT NULL DEFAULT 'REFUND_REQUESTED',
    provider_refund_id  text,
    failure_reason      text,
    created_at          timestamptz NOT NULL DEFAULT now(),
    updated_at          timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT ck_payment_extra_captures_amount CHECK (amount > 0),
    CONSTRAINT ck_payment_extra_captures_currency CHECK (currency = 'INR'),
    CONSTRAINT ck_payment_extra_captures_status CHECK (status IN ('REFUND_REQUESTED', 'REFUND_INITIATED', 'REFUNDED', 'REFUND_FAILED')),
    CONSTRAINT ck_payment_extra_captures_sent CHECK (status IN ('REFUND_REQUESTED', 'REFUND_FAILED') OR provider_refund_id IS NOT NULL),
    CONSTRAINT ck_payment_extra_captures_failed CHECK (status <> 'REFUND_FAILED' OR failure_reason IS NOT NULL),
    CONSTRAINT ux_payment_extra_captures_refund UNIQUE (provider_refund_id)
);

COMMENT ON TABLE payment_extra_captures IS
    'Extra captured payments on an already-paid order; each is refunded in full (payments module).';

CREATE INDEX ix_payment_extra_captures_payment ON payment_extra_captures (payment_id);
CREATE INDEX ix_payment_extra_captures_open ON payment_extra_captures (updated_at)
    WHERE status IN ('REFUND_REQUESTED', 'REFUND_INITIATED');

CREATE TRIGGER trg_updated_at BEFORE UPDATE ON payment_extra_captures
    FOR EACH ROW EXECUTE FUNCTION set_updated_at();

COMMIT;
