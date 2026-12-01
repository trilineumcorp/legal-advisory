// Command dbdoc generates docs/DATABASE_SCHEMA.md from a migrated database,
// so the schema reference always matches the migrations.
//
//	go run ./cmd/migrate up
//	go run ./cmd/dbdoc                      # writes ../docs/DATABASE_SCHEMA.md
//	go run ./cmd/dbdoc -out path/to/file.md
//
// It fails if a table has no entry in the catalogue below, so new tables
// cannot be added without documenting their owner and purpose.
package main

import (
	"context"
	"errors"
	"flag"
	"fmt"
	"io/fs"
	"os"
	"sort"
	"strings"

	"github.com/jackc/pgx/v5"
	"github.com/joho/godotenv"

	"github.com/trilineum/legaladvisory/backend/internal/dbmigrate"
)

type tableDoc struct {
	module  string
	purpose string
}

// catalogue documents every table: owning module and purpose.
var catalogue = map[string]tableDoc{
	"users":                      {"auth / users", "Every account: clients, lawyers and staff. Credentials, status, deletion lifecycle."},
	"roles":                      {"auth", "Role definitions (seeded: CLIENT, LAWYER, SUPPORT, ADMIN, SUPER_ADMIN)."},
	"permissions":                {"auth", "Staff permission codes, e.g. `refund.create`."},
	"role_permissions":           {"auth", "Permissions granted by each role."},
	"user_roles":                 {"auth", "Roles held by each user; a trigger keeps roles consistent with the account type."},
	"refresh_tokens":             {"auth", "Rotating refresh tokens (SHA-256 only) grouped into families for reuse detection."},
	"admin_users":                {"auth", "Staff extension: MFA secret (encrypted), invitation and activation state."},
	"client_profiles":            {"users", "Client profile details used before the first booking."},
	"user_settings":              {"users", "Notification and marketing preferences."},
	"legal_categories":           {"categories", "Two-level legal category tree (seeded)."},
	"legal_services":             {"services", "Service templates with allowed modes, durations and price bounds (seeded)."},
	"lawyer_profiles":            {"lawyers", "Lawyer professional profile, verification status, booking settings, rating aggregates."},
	"lawyer_verifications":       {"lawyers", "One row per verification submission; full review history."},
	"lawyer_status_events":       {"lawyers", "Append-only history of verification status changes: who, when, from, to and why."},
	"lawyer_documents":           {"lawyers", "Private verification documents (Bar Council certificate, ID, photo)."},
	"lawyer_practice_areas":      {"lawyers", "Categories a lawyer practises in; one primary."},
	"lawyer_languages":           {"lawyers", "Languages a lawyer consults in (ISO 639 codes)."},
	"lawyer_services":            {"services", "Services a lawyer offers; a trigger enforces the template's modes, durations and price bounds."},
	"lawyer_availability":        {"availability", "Weekly recurring availability in the lawyer's timezone; overlaps are excluded."},
	"lawyer_time_slots":          {"availability", "Absolute periods: BLOCKED slots or EXTRA availability."},
	"lawyer_date_overrides":      {"availability", "Per-date schedules in the lawyer's zone: CUSTOM hours or a BLOCKED date."},
	"public_holidays":            {"availability", "Admin-managed public holidays, national or per state; observed by lawyers who opt in."},
	"cancellation_policies":      {"bookings", "Versioned cancellation/refund tiers; rules are immutable."},
	"bookings":                   {"bookings", "Consultation bookings. Exclusion constraint prevents double booking; state machine and immutable terms enforced by triggers."},
	"booking_status_history":     {"bookings", "Append-only status change log with actor and reason."},
	"consultation_sessions":      {"consultations", "One per booking: room (video and audio), attendance per party, closing and no-show flags."},
	"consultation_events":        {"consultations", "Append-only record of who joined and left, and tokens issued."},
	"payments":                   {"payments", "Payment orders (Cashfree; historical rows RAZORPAY); amount must equal the booking total; status only moves forward."},
	"payment_events":             {"payments", "Signature-verified webhook events, deduplicated by provider event id; immutable."},
	"payment_extra_captures":     {"payments", "A second captured payment on an already-paid order; never kept (refunded, or flagged for a manual refund)."},
	"refunds":                    {"refunds", "Refunds; a trigger caps the total at the captured amount under concurrency."},
	"notification_preferences":   {"notifications", "Push on or off per category of notification; no row means on."},
	"reviews":                    {"reviews", "One review per completed booking, by that booking's client."},
	"review_reports":             {"reviews", "User reports against reviews for moderation."},
	"support_tickets":            {"support", "Support tickets, optionally linked to a booking."},
	"support_ticket_messages":    {"support", "Ticket thread messages and internal notes."},
	"support_ticket_attachments": {"support", "Files attached to ticket messages (documents in the SUPPORT_TICKET context)."},
	"support_ticket_events":      {"support", "Append-only ticket timeline: every action on a ticket or its dispute, with actor."},
	"booking_disputes":           {"support", "Booking disputes: the client's claim, the lawyer's response and the staff decision."},
	"documents":                  {"documents", "Metadata for private files in S3 (booking, chat or support context)."},
	"document_access_logs":       {"documents", "Append-only log of every presigned URL and privileged view."},
	"conversations":              {"chat", "One conversation per booking."},
	"conversation_participants":  {"chat", "Client and lawyer of a conversation, with read markers."},
	"messages":                   {"chat", "Chat messages (body encrypted by the application); sender must be a participant."},
	"notifications":              {"notifications", "In-app notification inbox."},
	"notification_devices":       {"notifications", "FCM push tokens per app install."},
	"notification_templates":     {"notifications", "Versioned templates per code, channel and locale (DLT ids for SMS)."},
	"notification_deliveries":    {"notifications", "Delivery attempts per channel; no recipient addresses stored."},
	"lawyer_payout_accounts":     {"payouts", "Lawyer bank accounts (number encrypted), verification and cooling-off."},
	"payouts":                    {"payouts", "Payouts to lawyers, batched, with four-eyes approval."},
	"ledger_entries":             {"payouts", "Append-only double-entry ledger; each journal must balance at commit."},
	"ledger_reconciliation_runs": {"payouts", "Append-only results of comparing the ledger with payments, refunds and payouts."},
	"audit_logs":                 {"audit", "Append-only audit trail, partitioned by month."},
	"platform_settings":          {"admin", "Runtime settings and kill switches."},
}

func main() {
	out := flag.String("out", "../docs/DATABASE_SCHEMA.md", "output file")
	flag.Parse()
	if err := run(*out); err != nil {
		fmt.Fprintln(os.Stderr, "dbdoc:", err)
		os.Exit(1)
	}
}

func run(out string) error {
	if err := godotenv.Load(); err != nil && !errors.Is(err, fs.ErrNotExist) {
		return err
	}
	ctx := context.Background()
	conn, err := pgx.Connect(ctx, os.Getenv("DATABASE_URL"))
	if err != nil {
		return errors.New("cannot connect to DATABASE_URL")
	}
	defer func() { _ = conn.Close(ctx) }()

	latest, err := dbmigrate.LatestVersion()
	if err != nil {
		return err
	}
	var version uint64
	var dirty bool
	if err := conn.QueryRow(ctx, `SELECT version, dirty FROM schema_migrations`).Scan(&version, &dirty); err != nil {
		return errors.New("database is not migrated; run `go run ./cmd/migrate up` first")
	}
	if dirty || version != uint64(latest) {
		return fmt.Errorf("database is at version %d (dirty=%v) but the latest migration is %d", version, dirty, latest)
	}

	tables, err := listTables(ctx, conn)
	if err != nil {
		return err
	}
	var missing []string
	for _, t := range tables {
		if _, ok := catalogue[t]; !ok {
			missing = append(missing, t)
		}
	}
	if len(missing) > 0 {
		return fmt.Errorf("tables missing from the dbdoc catalogue: %s", strings.Join(missing, ", "))
	}

	var b strings.Builder
	fmt.Fprintf(&b, "# Database Schema Reference\n\n")
	fmt.Fprintf(&b, "> Generated by `go run ./cmd/dbdoc` from a database migrated to version **%d**. Do not edit by hand.\n", version)
	fmt.Fprintf(&b, "> Design rationale, conventions and query patterns: [DATABASE.md](DATABASE.md).\n\n")

	fmt.Fprintf(&b, "## Tables\n\n| Table | Module | Purpose |\n|---|---|---|\n")
	for _, t := range tables {
		d := catalogue[t]
		fmt.Fprintf(&b, "| [%s](#%s) | %s | %s |\n", t, t, d.module, d.purpose)
	}
	b.WriteString("\n")

	for _, t := range tables {
		if err := writeTable(ctx, conn, &b, t); err != nil {
			return fmt.Errorf("%s: %w", t, err)
		}
	}
	if err := writeFunctions(ctx, conn, &b); err != nil {
		return err
	}

	if err := os.WriteFile(out, []byte(b.String()), 0o644); err != nil { //nolint:gosec // documentation file
		return err
	}
	fmt.Printf("wrote %s (%d tables)\n", out, len(tables))
	return nil
}

func listTables(ctx context.Context, conn *pgx.Conn) ([]string, error) {
	rows, err := conn.Query(ctx, `
		SELECT c.relname FROM pg_class c
		 WHERE c.relnamespace = 'public'::regnamespace AND c.relkind IN ('r', 'p') AND NOT c.relispartition
		   AND c.relname NOT IN ('schema_migrations', 'spatial_ref_sys')
		 ORDER BY c.oid`)
	if err != nil {
		return nil, err
	}
	return pgx.CollectRows(rows, pgx.RowTo[string])
}

func writeTable(ctx context.Context, conn *pgx.Conn, b *strings.Builder, table string) error {
	d := catalogue[table]
	fmt.Fprintf(b, "## %s\n\n**Module:** %s. %s\n\n", table, d.module, d.purpose)

	rows, err := conn.Query(ctx, `
		SELECT a.attname, format_type(a.atttypid, a.atttypmod), a.attnotnull,
		       coalesce(pg_get_expr(ad.adbin, ad.adrelid), '')
		  FROM pg_attribute a
		  LEFT JOIN pg_attrdef ad ON ad.adrelid = a.attrelid AND ad.adnum = a.attnum
		 WHERE a.attrelid = $1::regclass AND a.attnum > 0 AND NOT a.attisdropped
		 ORDER BY a.attnum`, table)
	if err != nil {
		return err
	}
	b.WriteString("| Column | Type | Null | Default |\n|---|---|---|---|\n")
	for rows.Next() {
		var name, typ, def string
		var notNull bool
		if err := rows.Scan(&name, &typ, &notNull, &def); err != nil {
			return err
		}
		null := "yes"
		if notNull {
			null = "no"
		}
		fmt.Fprintf(b, "| `%s` | %s | %s | %s |\n", name, typ, null, code(def))
	}
	if err := rows.Err(); err != nil {
		return err
	}

	cons, err := collectPairs(ctx, conn, `
		SELECT conname, pg_get_constraintdef(oid) FROM pg_constraint
		 WHERE conrelid = $1::regclass AND contype IN ('p', 'u', 'f', 'c', 'x')
		 ORDER BY CASE contype WHEN 'p' THEN 0 WHEN 'u' THEN 1 WHEN 'f' THEN 2 WHEN 'x' THEN 3 ELSE 4 END, conname`, table)
	if err != nil {
		return err
	}
	writeList(b, "Constraints", cons)

	idx, err := collectPairs(ctx, conn, `
		SELECT i.relname, pg_get_indexdef(i.oid) FROM pg_index x JOIN pg_class i ON i.oid = x.indexrelid
		 WHERE x.indrelid = $1::regclass
		   AND NOT EXISTS (SELECT 1 FROM pg_constraint c WHERE c.conindid = i.oid AND c.conrelid = x.indrelid)
		 ORDER BY i.relname`, table)
	if err != nil {
		return err
	}
	for i := range idx {
		idx[i][1] = strings.Replace(idx[i][1], " ON public."+table+" USING ", " USING ", 1)
	}
	writeList(b, "Indexes", idx)

	trg, err := collectPairs(ctx, conn, `
		SELECT t.tgname, pg_get_triggerdef(t.oid) FROM pg_trigger t
		 WHERE t.tgrelid = $1::regclass AND NOT t.tgisinternal
		 ORDER BY t.tgname`, table)
	if err != nil {
		return err
	}
	for i := range trg {
		// Keep only the part that tells the reader when and what runs.
		def := trg[i][1]
		if j := strings.Index(def, " BEFORE "); j >= 0 {
			def = def[j+1:]
		} else if j := strings.Index(def, " AFTER "); j >= 0 {
			def = def[j+1:]
		}
		trg[i][1] = strings.Replace(def, " ON public."+table, "", 1)
	}
	writeList(b, "Triggers", trg)
	b.WriteString("\n")
	return nil
}

func writeFunctions(ctx context.Context, conn *pgx.Conn, b *strings.Builder) error {
	fns, err := collectPairs(ctx, conn, `
		SELECT p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ')',
		       coalesce(obj_description(p.oid, 'pg_proc'), '')
		  FROM pg_proc p
		 WHERE p.pronamespace = 'public'::regnamespace
		   AND NOT EXISTS (SELECT 1 FROM pg_depend d WHERE d.objid = p.oid AND d.deptype = 'e')
		 ORDER BY 1`)
	if err != nil {
		return err
	}
	names := make([]string, 0, len(fns))
	for _, f := range fns {
		names = append(names, "`"+f[0]+"`")
	}
	sort.Strings(names)
	fmt.Fprintf(b, "## Database functions\n\nDefined by the migrations (bodies in `backend/migrations`):\n\n")
	for _, n := range names {
		fmt.Fprintf(b, "- %s\n", n)
	}
	return nil
}

func collectPairs(ctx context.Context, conn *pgx.Conn, sql string, args ...any) ([][2]string, error) {
	rows, err := conn.Query(ctx, sql, args...)
	if err != nil {
		return nil, err
	}
	var out [][2]string
	for rows.Next() {
		var a, c string
		if err := rows.Scan(&a, &c); err != nil {
			return nil, err
		}
		out = append(out, [2]string{a, c})
	}
	return out, rows.Err()
}

func writeList(b *strings.Builder, title string, items [][2]string) {
	if len(items) == 0 {
		return
	}
	fmt.Fprintf(b, "\n**%s**\n\n", title)
	for _, it := range items {
		fmt.Fprintf(b, "- `%s`: %s\n", it[0], code(it[1]))
	}
}

func code(s string) string {
	if s == "" {
		return ""
	}
	s = strings.Join(strings.Fields(s), " ")
	s = strings.ReplaceAll(s, "|", `\|`)
	if strings.Contains(s, "`") {
		return "`` " + s + " ``"
	}
	return "`" + s + "`"
}
