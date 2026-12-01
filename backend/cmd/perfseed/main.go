// Command perfseed fills a dedicated performance database with realistic
// volume, so query plans and endpoint timings can be measured (see
// docs/PERFORMANCE.md). Everything it writes is synthetic test data.
//
//	PERF_DATABASE_URL=postgres://…/legaladvisory_perf go run ./cmd/perfseed [-scale 1]
//
// At scale 1: 20,000 lawyers, 100,000 clients, 300,000 bookings with their
// payments and ledger entries, 120,000 reviews, 500,000 notifications,
// 20,000 support tickets and 1,000,000 audit log entries.
//
// Safety: it refuses any database whose name does not end in "_perf", and
// any APP_ENV other than development or test. It migrates the database,
// then loads data with set-based SQL. Row triggers are switched off for the
// load (session_replication_role = replica, which needs a superuser, so only
// a local database) and the denormalised figures they maintain (ratings,
// counts) are computed directly. Constraints and indexes stay on.
package main

import (
	"context"
	"errors"
	"flag"
	"fmt"
	"net/url"
	"os"
	"strings"
	"time"

	"github.com/jackc/pgx/v5"

	"github.com/trilineum/legaladvisory/backend/internal/dbmigrate"
)

func main() {
	if err := run(); err != nil {
		fmt.Fprintln(os.Stderr, "perfseed:", err)
		os.Exit(1)
	}
}

func run() error {
	scale := flag.Int("scale", 1, "volume multiplier")
	flag.Parse()
	if env := os.Getenv("APP_ENV"); env != "" && env != "development" && env != "test" {
		return errors.New("refusing to run outside development or test")
	}
	raw := os.Getenv("PERF_DATABASE_URL")
	u, err := url.Parse(strings.Replace(raw, "pgx5://", "postgres://", 1))
	if raw == "" || err != nil {
		return errors.New("PERF_DATABASE_URL must be set to a postgres:// URL")
	}
	if name := strings.TrimPrefix(u.Path, "/"); !strings.HasSuffix(name, "_perf") {
		return fmt.Errorf("refusing database %q: its name must end in _perf", name)
	}
	ctx := context.Background()

	mg, err := dbmigrate.New(u.String())
	if err != nil {
		return err
	}
	if err := mg.Up(0); err != nil {
		_ = mg.Close()
		return fmt.Errorf("migrate: %w", err)
	}
	_ = mg.Close()

	conn, err := pgx.Connect(ctx, u.String())
	if err != nil {
		return err
	}
	defer func() { _ = conn.Close(ctx) }()
	var n int
	if err := conn.QueryRow(ctx, `SELECT count(*) FROM bookings`).Scan(&n); err != nil {
		return err
	}
	if n > 0 {
		return fmt.Errorf("the database already has %d bookings; drop and recreate it to reseed", n)
	}

	s := *scale
	steps := []struct{ name, sql string }{
		{"settings", `SET session_replication_role = replica; SET synchronous_commit = off; SET work_mem = '256MB'`},
		{"numbers", fmt.Sprintf(`
			CREATE TEMP TABLE pl AS SELECT n, gen_random_uuid() AS user_id, gen_random_uuid() AS lawyer_id FROM generate_series(1, %d) n;
			CREATE TEMP TABLE pc AS SELECT n, gen_random_uuid() AS user_id FROM generate_series(1, %d) n;
			CREATE UNIQUE INDEX ON pl (n); CREATE UNIQUE INDEX ON pc (n);
			CREATE TEMP TABLE cities (i int, city text, state text, code text, lat float8, lng float8);
			INSERT INTO cities VALUES (0,'Mumbai','Maharashtra','IN-MH',19.07,72.88),(1,'Delhi','Delhi','IN-DL',28.61,77.21),
			  (2,'Bengaluru','Karnataka','IN-KA',12.97,77.59),(3,'Chennai','Tamil Nadu','IN-TN',13.08,80.27),
			  (4,'Kolkata','West Bengal','IN-WB',22.57,88.36),(5,'Pune','Maharashtra','IN-MH',18.52,73.86),
			  (6,'Hyderabad','Telangana','IN-TG',17.39,78.49),(7,'Ahmedabad','Gujarat','IN-GJ',23.02,72.57),
			  (8,'Jaipur','Rajasthan','IN-RJ',26.91,75.79),(9,'Lucknow','Uttar Pradesh','IN-UP',26.85,80.95);
			CREATE TEMP TABLE cats AS SELECT row_number() OVER (ORDER BY slug) - 1 AS i, id FROM legal_categories WHERE parent_id IS NULL;
			CREATE TEMP TABLE tmpl AS SELECT row_number() OVER (ORDER BY slug) - 1 AS i, id, name FROM legal_services;`,
			20000*s, 100000*s)},
		{"users", `
			INSERT INTO users (id, phone_e164, phone_verified_at, full_name, account_type, created_at)
			SELECT user_id, '+917' || lpad(n::text, 9, '0'), now(), 'Perf Lawyer ' || n, 'LAWYER', now() - (n % 700) * interval '1 day' FROM pl;
			INSERT INTO users (id, phone_e164, phone_verified_at, full_name, account_type, created_at)
			SELECT user_id, '+918' || lpad(n::text, 9, '0'), now(), 'Perf Client ' || n, 'CLIENT', now() - (n % 400) * interval '1 day' FROM pc;
			INSERT INTO user_roles (user_id, role_id) SELECT user_id, (SELECT id FROM roles WHERE code = 'LAWYER') FROM pl;
			INSERT INTO user_roles (user_id, role_id) SELECT user_id, (SELECT id FROM roles WHERE code = 'CLIENT') FROM pc;
			INSERT INTO client_profiles (user_id, city, state) SELECT pc.user_id, c.city, c.state FROM pc JOIN cities c ON c.i = pc.n % 10;`},
		{"lawyers", `
			INSERT INTO lawyer_profiles (id, user_id, display_name, slug, headline, bio, city, state, experience_years, practice_states,
			       office_address, office_location, timezone, consultation_modes, bar_council_state, enrolment_number, enrolment_date,
			       verification_status, verified_at, onboarding_step, is_featured, rating_avg, rating_count, completed_bookings_count,
			       education, created_at)
			SELECT pl.lawyer_id, pl.user_id, 'Adv. Perf Lawyer ' || n, 'perf-lawyer-' || n,
			       (ARRAY['Family law and divorce','Property and real estate','Criminal defence','Corporate and contracts','Consumer disputes'])[n % 5 + 1],
			       'Advocate practising ' || (ARRAY['family law, custody and maintenance','property disputes and title checks','bail and criminal trials','company law and contracts','consumer complaints'])[n % 5 + 1] || ' for ' || (n % 35) || ' years.',
			       c.city, c.state, n % 35, ARRAY[c.code], '{"line1":"Perf Chambers","postal_code":"400001"}',
			       ST_SetSRID(ST_MakePoint(c.lng + ((n % 100) - 50) / 500.0, c.lat + ((n % 77) - 38) / 500.0), 4326)::geography,
			       'Asia/Kolkata', ARRAY['VIDEO','AUDIO'], 'MAHARASHTRA', 'PERF/' || n, DATE '2010-01-01' + (n % 4000),
			       'APPROVED', now() - (n % 600) * interval '1 day', 'COMPLETE', n % 97 = 0,
			       3 + (n % 21) / 10.0, 0, 0, '[]', now() - (n % 700) * interval '1 day'
			  FROM pl JOIN cities c ON c.i = pl.n % 10;
			INSERT INTO lawyer_practice_areas (lawyer_id, category_id, is_primary, years_experience)
			SELECT pl.lawyer_id, cats.id, true, pl.n % 30 FROM pl JOIN cats ON cats.i = pl.n % (SELECT count(*) FROM cats);
			INSERT INTO lawyer_languages (lawyer_id, language_code) SELECT lawyer_id, 'en' FROM pl;
			INSERT INTO lawyer_languages (lawyer_id, language_code)
			SELECT lawyer_id, (ARRAY['hi','ta','mr','kn','bn','te'])[n % 6 + 1] FROM pl;
			CREATE TEMP TABLE ps AS
			SELECT pl.n, pl.lawyer_id, v.k, gen_random_uuid() AS service_id, v.mode, v.minutes, 50000 + (pl.n % 30) * 10000 * v.k AS price
			  FROM pl CROSS JOIN (VALUES (1, 'VIDEO', 30), (2, 'AUDIO', 60)) v(k, mode, minutes);
			INSERT INTO lawyer_services (id, lawyer_id, legal_service_id, title, mode, duration_minutes, price_amount)
			SELECT ps.service_id, ps.lawyer_id, t.id, t.name, ps.mode, ps.minutes, ps.price
			  FROM ps JOIN tmpl t ON t.i = (ps.n + ps.k) % (SELECT count(*) FROM tmpl);
			INSERT INTO lawyer_availability (lawyer_id, weekday, start_minute, end_minute, timezone)
			SELECT lawyer_id, d, 540, 1080, 'Asia/Kolkata' FROM pl CROSS JOIN generate_series(1, 6) d;`},
		{"bookings", fmt.Sprintf(`
			-- 15 bookings per lawyer, 23 days apart (never overlapping), from ~11 months ago to next week.
			CREATE TEMP TABLE pb AS
			SELECT b.n, gen_random_uuid() AS id, pl.lawyer_id, pc.user_id AS client_id, ps.service_id, ps.price, ps.minutes, ps.mode,
			       date_trunc('day', now()) - interval '330 days' + (b.n / %[1]d) * interval '24 days' + interval '4 hours 30 minutes' AS start_at
			  FROM generate_series(0, %[2]d - 1) b(n)
			  JOIN pl ON pl.n = b.n %% %[1]d + 1
			  JOIN pc ON pc.n = ((b.n::bigint * 7919) %% %[3]d + 1)::int
			  JOIN ps ON ps.lawyer_id = pl.lawyer_id AND ps.k = b.n %% 2 + 1;
			ALTER TABLE pb ADD COLUMN status text;
			UPDATE pb SET status = CASE
			    WHEN start_at > now() THEN (ARRAY['ACCEPTED','ACCEPTED','ACCEPTED','CONFIRMED'])[n %% 4 + 1]
			    WHEN n %% 20 = 0 THEN 'CANCELLED' WHEN n %% 33 = 0 THEN 'NO_SHOW' WHEN n %% 41 = 0 THEN 'REFUNDED'
			    ELSE 'COMPLETED' END;
			INSERT INTO bookings (id, reference, client_id, lawyer_id, lawyer_service_id, service_snapshot, mode, scheduled_period,
			       blocking_period, status, price_amount, platform_fee_amount, tax_amount, total_amount, commission_rate_bps,
			       cancellation_policy_snapshot, idempotency_key, paid_at, payment_reference, accepted_at, started_at, completed_at,
			       cancelled_at, cancelled_by_role, refund_amount, refunded_at, created_at, updated_at)
			SELECT id, 'LA-BK-P' || lpad(upper(to_hex(n)), 8, '0'), client_id, lawyer_id, service_id, '{"title":"Consultation"}', mode,
			       tstzrange(start_at, start_at + minutes * interval '1 minute', '[)'),
			       tstzrange(start_at, start_at + minutes * interval '1 minute', '[)'),
			       status, price, 5000, 900, price + 5900, 1500, '[{"min_hours_before":24,"refund_bps":10000}]', 'perf-booking-' || n,
			       CASE WHEN status <> 'CANCELLED' THEN start_at - interval '3 days' END,
			       CASE WHEN status <> 'CANCELLED' THEN 'pay_perf_' || n END,
			       CASE WHEN status IN ('ACCEPTED','COMPLETED','NO_SHOW','REFUNDED') THEN start_at - interval '2 days' END,
			       CASE WHEN status = 'COMPLETED' THEN start_at END,
			       CASE WHEN status = 'COMPLETED' THEN start_at + minutes * interval '1 minute' END,
			       CASE WHEN status = 'CANCELLED' THEN start_at - interval '2 days' END,
			       CASE WHEN status = 'CANCELLED' THEN 'CLIENT' END,
			       CASE WHEN status = 'REFUNDED' THEN price + 5900 ELSE 0 END,
			       CASE WHEN status = 'REFUNDED' THEN start_at + interval '1 day' END,
			       start_at - interval '3 days', start_at
			  FROM pb;`, 20000*s, 300000*s, 100000*s)},
		{"payments", `
			INSERT INTO payments (booking_id, payer_id, provider_order_id, provider_payment_id, amount, status, method, captured_at,
			       refunded_amount, gateway_fee_amount, created_at, updated_at)
			SELECT id, client_id, 'order_perf_' || n, 'pay_perf_' || n, price + 5900,
			       CASE WHEN status = 'REFUNDED' THEN 'REFUNDED' ELSE 'CAPTURED' END,
			       (ARRAY['UPI','CARD','NETBANKING'])[n % 3 + 1], start_at - interval '3 days',
			       CASE WHEN status = 'REFUNDED' THEN price + 5900 ELSE 0 END, (price + 5900) / 50,
			       start_at - interval '3 days', start_at - interval '3 days'
			  FROM pb WHERE status <> 'CANCELLED';`},
		{"ledger", `
			-- Capture: cash in; the lawyer's share pending; commission and tax to the platform. Then released when completed.
			INSERT INTO ledger_entries (journal_id, account, lawyer_id, direction, amount, event_type, booking_id, idempotency_key, created_at)
			SELECT pb.j, a.account, CASE WHEN a.account LIKE 'LAWYER%' THEN pb.lawyer_id END, a.dir, a.amount, a.ev, pb.id,
			       'perf:' || pb.n || ':' || a.k, pb.start_at - interval '3 days' + a.k * interval '1 second'
			  FROM (SELECT pb.*, gen_random_uuid() AS j FROM pb WHERE status IN ('COMPLETED','NO_SHOW','ACCEPTED','CONFIRMED')) pb
			  CROSS JOIN LATERAL (VALUES
			    (1, 'PLATFORM_CASH', 'DEBIT', pb.price + 5900, 'PAYMENT_CAPTURED'),
			    (2, 'LAWYER_PENDING', 'CREDIT', pb.price * 85 / 100, 'BOOKING_AMOUNT'),
			    (3, 'PLATFORM_COMMISSION', 'CREDIT', pb.price - pb.price * 85 / 100 + 5000, 'PLATFORM_FEE'),
			    (4, 'PLATFORM_TAX_PAYABLE', 'CREDIT', 900, 'PLATFORM_FEE')) a(k, account, dir, amount, ev);
			INSERT INTO ledger_entries (journal_id, account, lawyer_id, direction, amount, event_type, booking_id, idempotency_key, created_at)
			SELECT pb.j2, a.account, pb.lawyer_id, a.dir, pb.price * 85 / 100, 'EARNING_RELEASED', pb.id, 'perf:' || pb.n || ':r' || a.k,
			       pb.start_at + interval '7 days'
			  FROM (SELECT pb.*, gen_random_uuid() AS j2 FROM pb WHERE status = 'COMPLETED' AND start_at < now() - interval '8 days') pb
			  CROSS JOIN (VALUES (1, 'LAWYER_PENDING', 'DEBIT'), (2, 'LAWYER_AVAILABLE', 'CREDIT')) a(k, account, dir);`},
		{"reviews", `
			INSERT INTO reviews (booking_id, client_id, lawyer_id, rating, professionalism_rating, communication_rating, timeliness_rating,
			       comment, editable_until, created_at)
			SELECT id, client_id, lawyer_id, 3 + n % 3, 3 + n % 3, 2 + n % 4, 3 + (n / 3) % 3,
			       CASE WHEN n % 3 = 0 THEN 'Clear and practical advice on the matter.' END,
			       start_at + interval '2 days', start_at + interval '1 day'
			  FROM pb WHERE status = 'COMPLETED' AND n % 2 = 0;
			UPDATE lawyer_profiles lp SET rating_avg = s.avg, rating_count = s.cnt, completed_bookings_count = s.done
			  FROM (SELECT b.lawyer_id, round(avg(r.rating), 2) AS avg, count(r.id) AS cnt, count(*) FILTER (WHERE b.status = 'COMPLETED') AS done
			          FROM bookings b LEFT JOIN reviews r ON r.booking_id = b.id GROUP BY b.lawyer_id) s
			 WHERE lp.id = s.lawyer_id AND s.cnt > 0;`},
		{"notifications", `
			INSERT INTO notifications (user_id, type, title, body, data, channels, read_at, created_at)
			SELECT client_id, (ARRAY['BOOKING_CONFIRMED','BOOKING_REMINDER','PAYMENT_SUCCESS','REVIEW_REMINDER'])[g % 4 + 1],
			       'Booking update', 'There is an update on your booking.', jsonb_build_object('booking_id', id), ARRAY['IN_APP','PUSH'],
			       CASE WHEN start_at < now() - interval '2 days' THEN start_at END, start_at - interval '3 days' + g * interval '1 hour'
			  FROM pb CROSS JOIN generate_series(0, 1) g
			 WHERE pb.n % 6 <> 0;`},
		{"support", fmt.Sprintf(`
			INSERT INTO support_tickets (reference, requester_id, requester_type, booking_id, category, subject, status, priority,
			       sla_due_at, resolved_at, closed_at, created_at, last_activity_at)
			SELECT 'LA-ST-P' || lpad(upper(to_hex(pb.n)), 8, '0'), client_id, 'CLIENT', id,
			       (ARRAY['BOOKING','PAYMENT','REFUND','LAWYER','TECHNICAL','OTHER'])[pb.n %% 6 + 1], 'Help with my booking',
			       (ARRAY['OPEN','IN_PROGRESS','WAITING_FOR_USER','RESOLVED','CLOSED','CLOSED'])[pb.n %% 6 + 1],
			       (ARRAY['LOW','NORMAL','NORMAL','HIGH'])[pb.n %% 4 + 1], start_at + interval '1 day',
			       CASE WHEN pb.n %% 6 >= 3 THEN start_at + interval '2 days' END,
			       CASE WHEN pb.n %% 6 >= 4 THEN start_at + interval '9 days' END, start_at, start_at + interval '1 day'
			  FROM pb WHERE pb.n %% 15 = 0 LIMIT %d;
			INSERT INTO support_ticket_messages (ticket_id, author_id, author_type, body, created_at)
			SELECT t.id, t.requester_id, 'REQUESTER', 'Please help me with this booking.', t.created_at + g * interval '1 hour'
			  FROM support_tickets t CROSS JOIN generate_series(0, 2) g;`, 20000*s)},
		{"audit", fmt.Sprintf(`
			INSERT INTO audit_logs (occurred_at, actor_id, actor_roles, action, resource_type, resource_id, outcome, changes)
			-- Spread over 45 days; the action is independent of the time.
			SELECT now() - (g %% 45) * interval '1 day' - ((g::bigint * 7919) %% 86400) * interval '1 second', pb.client_id, ARRAY['CLIENT'],
			       (ARRAY['booking.created','payment.captured','booking.accepted','auth.login','review.created'])[(g / 7) %% 5 + 1],
			       'booking', pb.id, 'SUCCESS', '{}'
			  FROM generate_series(1, %d) g JOIN pb ON pb.n = g %% (SELECT count(*) FROM pb);`, 1000000*s)},
		{"analyze", `SET session_replication_role = origin; ANALYZE;`},
	}
	for _, st := range steps {
		start := time.Now()
		if _, err := conn.Exec(ctx, st.sql); err != nil {
			return fmt.Errorf("%s: %w", st.name, err)
		}
		fmt.Printf("%-14s %6.1fs\n", st.name, time.Since(start).Seconds())
	}
	for _, t := range []string{"users", "lawyer_profiles", "lawyer_services", "bookings", "payments", "ledger_entries", "reviews",
		"notifications", "support_tickets", "audit_logs"} {
		var c int64
		if err := conn.QueryRow(ctx, `SELECT count(*) FROM `+t).Scan(&c); err != nil {
			return err
		}
		fmt.Printf("%-18s %10d rows\n", t, c)
	}
	return nil
}
