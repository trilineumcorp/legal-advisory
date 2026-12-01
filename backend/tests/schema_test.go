//go:build integration

package tests

import (
	"context"
	"sync"
	"testing"
	"time"

	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/internal/dbmigrate"
)

func TestMigrationsReachLatestAndRoundTrip(t *testing.T) {
	requireDB(t)
	mg, err := dbmigrate.New(testDBURL)
	if err != nil {
		t.Fatal(err)
	}
	defer func() { _ = mg.Close() }()

	st, err := mg.Status()
	if err != nil {
		t.Fatal(err)
	}
	if st.Dirty || st.Version != st.Latest {
		t.Fatalf("expected clean latest version, got %+v", st)
	}
	// Roll back the newest migration and re-apply it (other tests share this DB,
	// so a full down/up round trip is covered by CI on a separate database).
	if err := mg.Down(1, false); err != nil {
		t.Fatalf("down 1: %v", err)
	}
	if err := mg.Up(0); err != nil {
		t.Fatalf("up: %v", err)
	}
}

func TestSeededReferenceData(t *testing.T) {
	db := requireDB(t)
	ctx := context.Background()

	rows, err := db.Query(ctx, `SELECT code, is_staff FROM roles ORDER BY code`)
	if err != nil {
		t.Fatal(err)
	}
	roles := map[string]bool{}
	for rows.Next() {
		var code string
		var staff bool
		if err := rows.Scan(&code, &staff); err != nil {
			t.Fatal(err)
		}
		roles[code] = staff
	}
	want := map[string]bool{"CLIENT": false, "LAWYER": false, "ADMIN": true, "SUPER_ADMIN": true, "SUPPORT": true}
	for code, staff := range want {
		if got, ok := roles[code]; !ok || got != staff {
			t.Errorf("role %s: present=%v staff=%v, want staff=%v", code, ok, got, staff)
		}
	}

	var top, sub, services, badServices int
	if err := db.QueryRow(ctx, `SELECT count(*) FILTER (WHERE parent_id IS NULL), count(*) FILTER (WHERE parent_id IS NOT NULL) FROM legal_categories`).Scan(&top, &sub); err != nil {
		t.Fatal(err)
	}
	if top < 10 || sub < 20 {
		t.Errorf("unexpected category counts: top=%d sub=%d", top, sub)
	}
	if err := db.QueryRow(ctx, `SELECT count(*), count(*) FILTER (WHERE NOT is_active OR min_price_amount <= 0) FROM legal_services`).Scan(&services, &badServices); err != nil {
		t.Fatal(err)
	}
	if services == 0 || badServices != 0 {
		t.Errorf("services=%d invalid=%d", services, badServices)
	}
}

func TestUsersConstraints(t *testing.T) {
	db := requireDB(t)
	ctx := context.Background()

	_, err := db.Exec(ctx, `INSERT INTO users (phone_e164, full_name, account_type) VALUES ('98765', 'X', 'CLIENT')`)
	expectSQLState(t, err, stateCheck, "invalid phone")

	_, err = db.Exec(ctx, `INSERT INTO users (email, full_name, account_type) VALUES ('nophone@example.test', 'X', 'CLIENT')`)
	expectSQLState(t, err, stateCheck, "client without phone")

	_, err = db.Exec(ctx, `INSERT INTO users (phone_e164, full_name, account_type) VALUES ($1, 'X', 'STAFF')`, randomPhone())
	expectSQLState(t, err, stateCheck, "staff without email")

	phone := randomPhone()
	mustExec(t, db, `INSERT INTO users (phone_e164, full_name, account_type) VALUES ($1, 'A', 'CLIENT')`, phone)
	_, err = db.Exec(ctx, `INSERT INTO users (phone_e164, full_name, account_type) VALUES ($1, 'B', 'CLIENT')`, phone)
	expectSQLState(t, err, stateUnique, "duplicate active phone")

	_, err = db.Exec(ctx, `INSERT INTO users (phone_e164, full_name, account_type, password_hash) VALUES ($1, 'C', 'CLIENT', 'plaintext')`, randomPhone())
	expectSQLState(t, err, stateCheck, "non-argon2id password hash")

	// updated_at is maintained by trigger.
	id := newUser(t, db, "CLIENT")
	var before, after time.Time
	_ = db.QueryRow(ctx, `SELECT updated_at FROM users WHERE id = $1`, id).Scan(&before)
	time.Sleep(10 * time.Millisecond)
	mustExec(t, db, `UPDATE users SET full_name = 'Renamed' WHERE id = $1`, id)
	_ = db.QueryRow(ctx, `SELECT updated_at FROM users WHERE id = $1`, id).Scan(&after)
	if !after.After(before) {
		t.Fatalf("updated_at not maintained: before=%v after=%v", before, after)
	}
}

func TestRolesMustMatchAccountType(t *testing.T) {
	db := requireDB(t)
	ctx := context.Background()
	client := newUser(t, db, "CLIENT")
	staff := newUser(t, db, "STAFF")

	mustExec(t, db, `INSERT INTO user_roles (user_id, role_id) SELECT $1, id FROM roles WHERE code = 'CLIENT'`, client)
	_, err := db.Exec(ctx, `INSERT INTO user_roles (user_id, role_id) SELECT $1, id FROM roles WHERE code = 'ADMIN'`, client)
	expectSQLState(t, err, stateCheck, "staff role on client account")
	_, err = db.Exec(ctx, `INSERT INTO user_roles (user_id, role_id) SELECT $1, id FROM roles WHERE code = 'LAWYER'`, client)
	expectSQLState(t, err, stateCheck, "lawyer role on client account")
	mustExec(t, db, `INSERT INTO user_roles (user_id, role_id) SELECT $1, id FROM roles WHERE code = 'SUPPORT'`, staff)

	_, err = db.Exec(ctx, `INSERT INTO admin_users (user_id) VALUES ($1)`, client)
	expectSQLState(t, err, stateCheck, "admin_users row for a client")
	_, err = db.Exec(ctx, `INSERT INTO admin_users (user_id, activated_at) VALUES ($1, now())`, staff)
	expectSQLState(t, err, stateCheck, "active admin without MFA")
}

func TestCategoryDepthIsLimited(t *testing.T) {
	db := requireDB(t)
	_, err := db.Exec(context.Background(), `
		INSERT INTO legal_categories (parent_id, slug, name)
		SELECT id, 'too-deep-'||lower(substr(md5(random()::text), 1, 8)), 'Too deep' FROM legal_categories WHERE slug = 'divorce'`)
	expectSQLState(t, err, stateCheck, "third-level category")
}

func TestLawyerServiceMustRespectTemplate(t *testing.T) {
	db := requireDB(t)
	ctx := context.Background()
	l := newLawyer(t, db)

	insert := func(mode string, minutes int, price int64) error {
		_, err := db.Exec(ctx, `
			INSERT INTO lawyer_services (lawyer_id, legal_service_id, title, mode, duration_minutes, price_amount)
			SELECT $1, id, 'Svc', $2, $3, $4 FROM legal_services WHERE slug = 'divorce-consultation'`,
			l.lawyerID, mode, minutes, price)
		return err
	}
	expectSQLState(t, insert("VIDEO", 30, 100), stateCheck, "price below template minimum")
	expectSQLState(t, insert("VIDEO", 30, 99_999_999), stateCheck, "price above template maximum")
	expectSQLState(t, insert("CHAT", 30, 100000), stateCheck, "mode not allowed by template")
	expectSQLState(t, insert("VIDEO", 15, 100000), stateCheck, "duration not allowed by template")
	if err := insert("VIDEO", 45, 150000); err != nil {
		t.Fatalf("valid service rejected: %v", err)
	}
}

func TestAvailabilityRulesCannotOverlap(t *testing.T) {
	db := requireDB(t)
	ctx := context.Background()
	l := newLawyer(t, db)
	add := func(day, start, end int) error {
		_, err := db.Exec(ctx, `INSERT INTO lawyer_availability (lawyer_id, weekday, start_minute, end_minute, timezone)
			VALUES ($1, $2, $3, $4, 'Asia/Kolkata')`, l.lawyerID, day, start, end)
		return err
	}
	if err := add(1, 9*60, 13*60); err != nil {
		t.Fatal(err)
	}
	expectSQLState(t, add(1, 12*60, 14*60), stateExclusion, "overlapping weekly rule")
	if err := add(1, 13*60, 17*60); err != nil {
		t.Fatalf("adjacent rule rejected: %v", err)
	}
	if err := add(2, 9*60, 13*60); err != nil {
		t.Fatalf("other weekday rejected: %v", err)
	}
}

func TestDoubleBookingIsImpossibleUnderConcurrency(t *testing.T) {
	db := requireDB(t)
	ctx := context.Background()
	l := newLawyer(t, db)
	start := slot(t)

	const attempts = 12
	clients := make([]uuid.UUID, attempts)
	for i := range clients {
		clients[i] = newUser(t, db, "CLIENT")
	}

	var wg sync.WaitGroup
	results := make(chan error, attempts)
	begin := make(chan struct{})
	for i := 0; i < attempts; i++ {
		wg.Add(1)
		go func(client uuid.UUID, offset time.Duration) {
			defer wg.Done()
			<-begin
			tx, err := db.Begin(ctx)
			if err != nil {
				results <- err
				return
			}
			defer func() { _ = tx.Rollback(ctx) }()
			// Overlapping requests: same start, or shifted by 15 minutes.
			if _, err := insertBooking(ctx, tx, bookingInput{clientID: client, lawyerID: l.lawyerID, serviceID: l.serviceID, start: start.Add(offset)}); err != nil {
				results <- err
				return
			}
			results <- tx.Commit(ctx)
		}(clients[i], time.Duration(i%2)*15*time.Minute)
	}
	close(begin)
	wg.Wait()
	close(results)

	var ok, conflicts int
	for err := range results {
		switch {
		case err == nil:
			ok++
		case rejectedOverlap(err):
			conflicts++
		default:
			t.Fatalf("unexpected error: %v", err)
		}
	}
	if ok != 1 || conflicts != attempts-1 {
		t.Fatalf("expected exactly 1 booking and %d conflicts, got %d and %d", attempts-1, ok, conflicts)
	}
}

func TestBookingSlotRules(t *testing.T) {
	db := requireDB(t)
	ctx := context.Background()
	l := newLawyer(t, db)
	client := newUser(t, db, "CLIENT")
	start := slot(t)

	first := newBooking(t, db, bookingInput{clientID: client, lawyerID: l.lawyerID, serviceID: l.serviceID, start: start})

	// Back-to-back bookings are allowed ([) ranges).
	newBooking(t, db, bookingInput{clientID: client, lawyerID: l.lawyerID, serviceID: l.serviceID, start: start.Add(30 * time.Minute)})

	// A cancelled booking frees its slot.
	_, err := insertBooking(ctx, db, bookingInput{clientID: client, lawyerID: l.lawyerID, serviceID: l.serviceID, start: start})
	expectSQLState(t, err, stateExclusion, "overlap with pending booking")
	mustExec(t, db, `UPDATE bookings SET status = 'CANCELLED', cancelled_at = now(), cancelled_by_role = 'CLIENT' WHERE id = $1`, first)
	newBooking(t, db, bookingInput{clientID: client, lawyerID: l.lawyerID, serviceID: l.serviceID, start: start})

	// A different lawyer's calendar is independent.
	other := newLawyer(t, db)
	newBooking(t, db, bookingInput{clientID: client, lawyerID: other.lawyerID, serviceID: other.serviceID, start: start})

	// The service must belong to the booked lawyer.
	_, err = insertBooking(ctx, db, bookingInput{clientID: client, lawyerID: l.lawyerID, serviceID: other.serviceID, start: slot(t)})
	expectSQLState(t, err, stateFK, "service of another lawyer")

	// Only client accounts can book.
	_, err = insertBooking(ctx, db, bookingInput{clientID: l.userID, lawyerID: other.lawyerID, serviceID: other.serviceID, start: slot(t)})
	expectSQLState(t, err, stateCheck, "lawyer account as client")
}

func TestBookingMoneyAndStateMachine(t *testing.T) {
	db := requireDB(t)
	ctx := context.Background()
	l := newLawyer(t, db)
	client := newUser(t, db, "CLIENT")

	_, err := insertBooking(ctx, db, bookingInput{clientID: client, lawyerID: l.lawyerID, serviceID: l.serviceID, start: slot(t),
		price: 100000, fee: 2000, tax: 360, total: 100000})
	expectSQLState(t, err, stateCheck, "total != price + fee + tax")

	id := newBooking(t, db, bookingInput{clientID: client, lawyerID: l.lawyerID, serviceID: l.serviceID, start: slot(t)})

	_, err = db.Exec(ctx, `UPDATE bookings SET status = 'COMPLETED', completed_at = now() WHERE id = $1`, id)
	expectSQLState(t, err, stateCheck, "PENDING -> COMPLETED")

	_, err = db.Exec(ctx, `UPDATE bookings SET price_amount = 1, total_amount = 1 WHERE id = $1`, id)
	expectSQLState(t, err, stateForbidden, "changing the price after creation")

	completeBooking(t, db, id)
	_, err = db.Exec(ctx, `UPDATE bookings SET status = 'CONFIRMED' WHERE id = $1`, id)
	expectSQLState(t, err, stateCheck, "COMPLETED -> CONFIRMED")
	_, err = db.Exec(ctx, `UPDATE bookings SET status = 'CANCELLED', cancelled_at = now(), cancelled_by_role = 'CLIENT' WHERE id = $1`, id)
	expectSQLState(t, err, stateCheck, "COMPLETED -> CANCELLED")
	// COMPLETED -> REFUND_PENDING is allowed (a dispute refund; TestBookingDisputeWorkflow).

	// History rows are append-only.
	mustExec(t, db, `INSERT INTO booking_status_history (booking_id, from_status, to_status, actor_type) VALUES ($1, 'ACCEPTED', 'IN_PROGRESS', 'SYSTEM')`, id)
	_, err = db.Exec(ctx, `UPDATE booking_status_history SET to_status = 'COMPLETED' WHERE booking_id = $1`, id)
	expectSQLState(t, err, stateForbidden, "editing status history")
	_, err = db.Exec(ctx, `DELETE FROM booking_status_history WHERE booking_id = $1`, id)
	expectSQLState(t, err, stateForbidden, "deleting status history")
}

func TestPaymentsIntegrity(t *testing.T) {
	db := requireDB(t)
	ctx := context.Background()
	l := newLawyer(t, db)
	client := newUser(t, db, "CLIENT")
	stranger := newUser(t, db, "CLIENT")
	booking := newBooking(t, db, bookingInput{clientID: client, lawyerID: l.lawyerID, serviceID: l.serviceID, start: slot(t)})

	pay := func(payer uuid.UUID, amount int64) error {
		_, err := db.Exec(ctx, `INSERT INTO payments (booking_id, payer_id, provider_order_id, amount) VALUES ($1, $2, $3, $4)`,
			booking, payer, "order_"+randomCode(14), amount)
		return err
	}
	expectSQLState(t, pay(client, 1), stateCheck, "amount differs from booking total")
	expectSQLState(t, pay(stranger, 100000), stateFK, "payer is not the booking's client")

	if err := pay(client, 100000); err != nil {
		t.Fatal(err)
	}
	expectSQLState(t, pay(client, 100000), stateUnique, "second open order for a booking")
	mustExec(t, db, `UPDATE payments SET status = 'FAILED', failure_code = 'ABANDONED' WHERE booking_id = $1 AND status = 'CREATED'`, booking)
	paymentID := capturedPayment(t, db, booking, client, 100000)

	_, err := db.Exec(ctx, `UPDATE payments SET status = 'CREATED' WHERE id = $1`, paymentID)
	expectSQLState(t, err, stateCheck, "payment status moving backwards")

	// Webhook events are deduplicated and immutable.
	mustExec(t, db, `INSERT INTO payment_events (provider_event_id, event_type, payment_id, payload) VALUES ('evt_dup_1', 'payment.captured', $1, '{}')`, paymentID)
	_, err = db.Exec(ctx, `INSERT INTO payment_events (provider_event_id, event_type, payload) VALUES ('evt_dup_1', 'payment.captured', '{}')`)
	expectSQLState(t, err, stateUnique, "duplicate webhook event")
	_, err = db.Exec(ctx, `UPDATE payment_events SET event_type = 'payment.failed' WHERE provider_event_id = 'evt_dup_1'`)
	expectSQLState(t, err, stateForbidden, "rewriting a webhook event")
	mustExec(t, db, `UPDATE payment_events SET processed_at = now(), payload = NULL WHERE provider_event_id = 'evt_dup_1'`)
}

func TestRefundsCannotExceedCapturedAmount(t *testing.T) {
	db := requireDB(t)
	ctx := context.Background()
	l := newLawyer(t, db)
	client := newUser(t, db, "CLIENT")
	booking := newBooking(t, db, bookingInput{clientID: client, lawyerID: l.lawyerID, serviceID: l.serviceID, start: slot(t)})
	paymentID := capturedPayment(t, db, booking, client, 100000)

	refund := func(amount int64) error {
		_, err := db.Exec(ctx, `INSERT INTO refunds (payment_id, booking_id, amount, reason_code, idempotency_key)
			VALUES ($1, $2, $3, 'CLIENT_CANCEL', $4)`, paymentID, booking, amount, uuid.NewString())
		return err
	}
	if err := refund(60000); err != nil {
		t.Fatal(err)
	}
	expectSQLState(t, refund(50000), stateCheck, "refunds above captured amount")

	// Concurrent refunds that individually fit but together exceed the remainder: one must fail.
	var wg sync.WaitGroup
	errs := make(chan error, 2)
	for i := 0; i < 2; i++ {
		wg.Add(1)
		go func() { defer wg.Done(); errs <- refund(30000) }()
	}
	wg.Wait()
	close(errs)
	var failed int
	for err := range errs {
		if err != nil {
			if sqlState(err) != stateCheck {
				t.Fatalf("unexpected error: %v", err)
			}
			failed++
		}
	}
	if failed != 1 {
		t.Fatalf("expected exactly one concurrent refund to fail, got %d", failed)
	}

	// A refund's booking must be the payment's booking.
	other := newBooking(t, db, bookingInput{clientID: client, lawyerID: l.lawyerID, serviceID: l.serviceID, start: slot(t)})
	_, err := db.Exec(ctx, `INSERT INTO refunds (payment_id, booking_id, amount, reason_code, idempotency_key)
		VALUES ($1, $2, 100, 'CLIENT_CANCEL', $3)`, paymentID, other, uuid.NewString())
	expectSQLState(t, err, stateFK, "refund booking mismatch")
}

func TestReviewsRequireCompletedBookingAndAreUnique(t *testing.T) {
	db := requireDB(t)
	ctx := context.Background()
	l := newLawyer(t, db)
	client := newUser(t, db, "CLIENT")
	stranger := newUser(t, db, "CLIENT")
	booking := newBooking(t, db, bookingInput{clientID: client, lawyerID: l.lawyerID, serviceID: l.serviceID, start: slot(t)})

	review := func(reviewer uuid.UUID) error {
		_, err := db.Exec(ctx, `INSERT INTO reviews (booking_id, client_id, lawyer_id, rating, professionalism_rating, communication_rating, timeliness_rating, editable_until)
			VALUES ($1, $2, $3, 5, 5, 5, 5, now() + interval '7 days')`, booking, reviewer, l.lawyerID)
		return err
	}
	expectSQLState(t, review(client), stateCheck, "review of an unfinished booking")

	completeBooking(t, db, booking)
	expectSQLState(t, review(stranger), stateFK, "review by someone who was not the client")
	if err := review(client); err != nil {
		t.Fatalf("valid review rejected: %v", err)
	}
	expectSQLState(t, review(client), stateUnique, "second review for the same booking")

	_, err := db.Exec(ctx, `UPDATE reviews SET rating = 6 WHERE booking_id = $1`, booking)
	expectSQLState(t, err, stateCheck, "rating out of range")
}

func TestChatSenderMustBeParticipant(t *testing.T) {
	db := requireDB(t)
	ctx := context.Background()
	l := newLawyer(t, db)
	client := newUser(t, db, "CLIENT")
	outsider := newUser(t, db, "CLIENT")
	booking := newBooking(t, db, bookingInput{clientID: client, lawyerID: l.lawyerID, serviceID: l.serviceID, start: slot(t)})

	conv := uuid.New()
	mustExec(t, db, `INSERT INTO conversations (id, booking_id) VALUES ($1, $2)`, conv, booking)
	mustExec(t, db, `INSERT INTO conversation_participants (conversation_id, user_id, role) VALUES ($1, $2, 'CLIENT'), ($1, $3, 'LAWYER')`,
		conv, client, l.userID)

	send := func(sender uuid.UUID, clientMsgID string) error {
		_, err := db.Exec(ctx, `INSERT INTO messages (conversation_id, sender_id, kind, body_enc, client_message_id)
			VALUES ($1, $2, 'TEXT', '\x00'::bytea, $3)`, conv, sender, clientMsgID)
		return err
	}
	if err := send(client, "msg-0000001"); err != nil {
		t.Fatal(err)
	}
	expectSQLState(t, send(client, "msg-0000001"), stateUnique, "duplicate client message id")
	expectSQLState(t, send(outsider, "msg-0000002"), stateFK, "message from a non-participant")
}

func TestLedgerJournalsMustBalance(t *testing.T) {
	db := requireDB(t)
	ctx := context.Background()
	l := newLawyer(t, db)

	post := func(entries [][3]any) error {
		tx, err := db.Begin(ctx)
		if err != nil {
			return err
		}
		defer func() { _ = tx.Rollback(ctx) }()
		journal := uuid.New()
		key := uuid.NewString()
		for _, e := range entries {
			var lawyer any
			if acct := e[0].(string); len(acct) > 7 && acct[:7] == "LAWYER_" {
				lawyer = l.lawyerID
			}
			if _, err := tx.Exec(ctx, `INSERT INTO ledger_entries (journal_id, account, lawyer_id, direction, amount, event_type, idempotency_key)
				VALUES ($1, $2, $3, $4, $5, 'PAYMENT_CAPTURED', $6)`, journal, e[0], lawyer, e[1], e[2], key); err != nil {
				return err
			}
		}
		return tx.Commit(ctx)
	}

	balanced := [][3]any{
		{"PLATFORM_CASH", "DEBIT", int64(100000)},
		{"LAWYER_PENDING", "CREDIT", int64(85000)},
		{"PLATFORM_COMMISSION", "CREDIT", int64(15000)},
	}
	if err := post(balanced); err != nil {
		t.Fatalf("balanced journal rejected: %v", err)
	}
	unbalanced := [][3]any{
		{"PLATFORM_CASH", "DEBIT", int64(100000)},
		{"LAWYER_PENDING", "CREDIT", int64(90000)},
	}
	expectSQLState(t, post(unbalanced), stateCheck, "unbalanced journal")

	_, err := db.Exec(ctx, `UPDATE ledger_entries SET amount = 1 WHERE lawyer_id = $1`, l.lawyerID)
	expectSQLState(t, err, stateForbidden, "editing a ledger entry")

	_, err = db.Exec(ctx, `INSERT INTO ledger_entries (journal_id, account, direction, amount, event_type, idempotency_key)
		VALUES ($1, 'LAWYER_PENDING', 'CREDIT', 10, 'ADJUSTMENT', $2)`, uuid.New(), uuid.NewString())
	expectSQLState(t, err, stateCheck, "lawyer account without lawyer")
}

func TestAuditLogsArePartitionedAndAppendOnly(t *testing.T) {
	db := requireDB(t)
	ctx := context.Background()

	id := uuid.New()
	mustExec(t, db, `INSERT INTO audit_logs (id, action, outcome, resource_type, resource_id) VALUES ($1, 'lawyer.verification.approved', 'SUCCESS', 'lawyer', $1)`, id)

	var partition string
	if err := db.QueryRow(ctx, `SELECT tableoid::regclass::text FROM audit_logs WHERE id = $1`, id).Scan(&partition); err != nil {
		t.Fatal(err)
	}
	if partition == "audit_logs_default" {
		t.Fatal("current-month row landed in the default partition; monthly partitions are missing")
	}
	_, err := db.Exec(ctx, `UPDATE audit_logs SET outcome = 'DENIED' WHERE id = $1`, id)
	expectSQLState(t, err, stateForbidden, "editing an audit log")
	_, err = db.Exec(ctx, `DELETE FROM audit_logs WHERE id = $1`, id)
	expectSQLState(t, err, stateForbidden, "deleting an audit log")
}

func TestPayoutSeparationOfDuties(t *testing.T) {
	db := requireDB(t)
	ctx := context.Background()
	l := newLawyer(t, db)
	admin := newUser(t, db, "STAFF")

	account := uuid.New()
	mustExec(t, db, `INSERT INTO lawyer_payout_accounts (id, lawyer_id, account_holder_name, account_number_enc, account_last4, ifsc, payouts_enabled_after)
		VALUES ($1, $2, 'Test Lawyer', '\x01'::bytea, '1234', 'HDFC0001234', now())`, account, l.lawyerID)

	_, err := db.Exec(ctx, `INSERT INTO payouts (lawyer_id, payout_account_id, amount, status, created_by, approved_by, approved_at,
			processing_at, idempotency_key)
		VALUES ($1, $2, 1000, 'PROCESSING', $3, $3, now(), now(), $4)`, l.lawyerID, account, admin, uuid.NewString())
	expectSQLState(t, err, stateCheck, "creator sending own payout")

	_, err = db.Exec(ctx, `INSERT INTO payouts (lawyer_id, amount, idempotency_key) VALUES ($1, 1000, $2)`, l.lawyerID, uuid.NewString())
	expectSQLState(t, err, stateCheck, "payout nobody created")

	otherLawyer := newLawyer(t, db)
	_, err = db.Exec(ctx, `INSERT INTO payouts (lawyer_id, payout_account_id, amount, created_by, idempotency_key)
		VALUES ($1, $2, 1000, $3, $4)`, otherLawyer.lawyerID, account, admin, uuid.NewString())
	expectSQLState(t, err, stateFK, "payout to another lawyer's bank account")
}
