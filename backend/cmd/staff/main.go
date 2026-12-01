// Command staff creates the first super administrator of the admin console.
//
//	go run ./cmd/staff create-super-admin -email ops@example.com -name "Ops Lead"
//
// It prints a temporary password once. At first sign-in the administrator
// enrols an authenticator app and must change the password. Every later
// staff account is created in the console (Admin users). The command refuses
// to run while an active super administrator exists.
//
// The database URL comes from DATABASE_URL (read from backend/.env locally).
package main

import (
	"context"
	"crypto/rand"
	"encoding/base64"
	"errors"
	"flag"
	"fmt"
	"os"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/joho/godotenv"

	"github.com/trilineum/legaladvisory/backend/internal/config"
	"github.com/trilineum/legaladvisory/backend/pkg/password"
)

func main() {
	if err := run(os.Args[1:]); err != nil {
		fmt.Fprintln(os.Stderr, "staff:", err)
		os.Exit(1)
	}
}

func run(args []string) error {
	if len(args) == 0 || args[0] != "create-super-admin" {
		return errors.New("usage: staff create-super-admin -email <email> -name <full name>")
	}
	fs := flag.NewFlagSet("create-super-admin", flag.ContinueOnError)
	email := fs.String("email", "", "work email")
	name := fs.String("name", "", "full name")
	if err := fs.Parse(args[1:]); err != nil {
		return err
	}
	*email = strings.ToLower(strings.TrimSpace(*email))
	*name = strings.TrimSpace(*name)
	if !strings.Contains(*email, "@") || len(*name) < 2 {
		return errors.New("-email and -name are required")
	}
	_ = godotenv.Load(".env")
	url, err := config.Getenv("DATABASE_URL") // or DATABASE_URL_FILE
	if err != nil {
		return err
	}
	if url == "" {
		return errors.New("DATABASE_URL is not set")
	}
	ctx, cancel := context.WithTimeout(context.Background(), 30*time.Second)
	defer cancel()
	conn, err := pgx.Connect(ctx, url)
	if err != nil {
		return err
	}
	defer func() { _ = conn.Close(ctx) }()

	raw := make([]byte, 18)
	if _, err := rand.Read(raw); err != nil {
		return err
	}
	temp := base64.RawURLEncoding.EncodeToString(raw) + "-9a"
	hash, err := password.NewHasher(password.DefaultParams).Hash(temp)
	if err != nil {
		return err
	}
	id, err := uuid.NewV7()
	if err != nil {
		return err
	}
	err = pgx.BeginFunc(ctx, conn, func(tx pgx.Tx) error {
		var active int
		if err := tx.QueryRow(ctx, `SELECT count(*) FROM admin_users a JOIN user_roles ur ON ur.user_id = a.user_id
			JOIN roles r ON r.id = ur.role_id WHERE r.code = 'SUPER_ADMIN' AND a.deactivated_at IS NULL`).Scan(&active); err != nil {
			return err
		}
		if active > 0 {
			return errors.New("a super administrator already exists; create staff in the console")
		}
		if _, err := tx.Exec(ctx, `INSERT INTO users (id, email, email_verified_at, password_hash, password_changed_at, full_name, account_type)
			VALUES ($1, $2, now(), $3, now(), $4, 'STAFF')`, id, *email, hash, *name); err != nil {
			return err
		}
		if _, err := tx.Exec(ctx, `INSERT INTO admin_users (user_id, must_change_password) VALUES ($1, true)`, id); err != nil {
			return err
		}
		if _, err := tx.Exec(ctx, `INSERT INTO user_roles (user_id, role_id) SELECT $1, id FROM roles WHERE code = 'SUPER_ADMIN'`, id); err != nil {
			return err
		}
		_, err := tx.Exec(ctx, `INSERT INTO audit_logs (action, resource_type, resource_id, outcome, reason)
			VALUES ('admin_user.created', 'user', $1, 'SUCCESS', 'created with cmd/staff')`, id)
		return err
	})
	if err != nil {
		return err
	}
	fmt.Printf("Created super administrator %s.\nTemporary password (shown once): %s\n"+
		"Sign in to the admin console, enrol an authenticator app, then choose a new password.\n", *email, temp)
	return nil
}
