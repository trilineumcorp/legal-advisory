// Command devseed creates fixed, well-known staff logins for LOCAL manual
// testing of the admin console. It refuses to run unless APP_ENV=development.
//
//	go run ./cmd/devseed          # create/reset the dev staff accounts
//	go run ./cmd/devseed totp     # print the current authenticator code per account
//
// Every account has the same password and a fixed TOTP secret, so no
// authenticator app is needed: run "devseed totp" to get the current code.
// MFA_ENCRYPTION_KEY in backend/.env must stay the same between runs of this
// command and the API, otherwise the sealed TOTP secrets cannot be opened.
package main

import (
	"context"
	"encoding/base32"
	"errors"
	"fmt"
	"os"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/joho/godotenv"

	"github.com/trilineum/legaladvisory/backend/internal/config"
	"github.com/trilineum/legaladvisory/backend/pkg/password"
	"github.com/trilineum/legaladvisory/backend/pkg/sealbox"
	"github.com/trilineum/legaladvisory/backend/pkg/totp"
)

const (
	devPassword = "Admin@12345-Dev"
	// 20-byte secret, base32. Local testing only.
	devTOTPSecret = "JBSWY3DPEHPK3PXPJBSWY3DPEHPK3PXP"
)

type account struct{ email, name, role string }

var accounts = []account{
	{"superadmin@legaladvisory.test", "Dev Super Admin", "SUPER_ADMIN"},
	{"admin@legaladvisory.test", "Dev Admin", "ADMIN"},
	{"support@legaladvisory.test", "Dev Support", "SUPPORT"},
}

func main() {
	if err := run(os.Args[1:]); err != nil {
		fmt.Fprintln(os.Stderr, "devseed:", err)
		os.Exit(1)
	}
}

func secret() ([]byte, error) {
	return base32.StdEncoding.WithPadding(base32.NoPadding).DecodeString(devTOTPSecret)
}

func run(args []string) error {
	_ = godotenv.Load(".env")
	if env := os.Getenv("APP_ENV"); env != "" && env != config.EnvDevelopment {
		return errors.New("refusing to run: APP_ENV is not development")
	}
	sec, err := secret()
	if err != nil {
		return err
	}
	if len(args) > 0 && args[0] == "totp" {
		code := totp.Code(sec, totp.Step(time.Now()))
		fmt.Printf("Current TOTP code: %s (valid ~%ds)\n", code, 30-int(time.Now().Unix()%30))
		return nil
	}

	cfg, err := config.Load()
	if err != nil {
		return err
	}
	if !cfg.IsLocal() || cfg.Auth.MFAKey == nil {
		return errors.New("set MFA_ENCRYPTION_KEY in backend/.env (development only)")
	}
	box, err := sealbox.New(sealbox.Key{ID: "mfa1", Secret: cfg.Auth.MFAKey})
	if err != nil {
		return err
	}
	hash, err := password.NewHasher(password.DefaultParams).Hash(devPassword)
	if err != nil {
		return err
	}
	url, err := config.Getenv("DATABASE_URL")
	if err != nil || url == "" {
		return errors.New("DATABASE_URL is not set")
	}
	ctx, cancel := context.WithTimeout(context.Background(), 60*time.Second)
	defer cancel()
	conn, err := pgx.Connect(ctx, url)
	if err != nil {
		return err
	}
	defer func() { _ = conn.Close(ctx) }()

	for _, a := range accounts {
		err := pgx.BeginFunc(ctx, conn, func(tx pgx.Tx) error {
			var id uuid.UUID
			err := tx.QueryRow(ctx, `SELECT id FROM users WHERE email = $1`, a.email).Scan(&id)
			if errors.Is(err, pgx.ErrNoRows) {
				if id, err = uuid.NewV7(); err != nil {
					return err
				}
				if _, err = tx.Exec(ctx, `INSERT INTO users (id, email, email_verified_at, password_hash, password_changed_at, full_name, account_type)
					VALUES ($1, $2, now(), $3, now(), $4, 'STAFF')`, id, a.email, hash, a.name); err != nil {
					return err
				}
				if _, err = tx.Exec(ctx, `INSERT INTO admin_users (user_id) VALUES ($1)`, id); err != nil {
					return err
				}
				if _, err = tx.Exec(ctx, `INSERT INTO user_roles (user_id, role_id) SELECT $1, id FROM roles WHERE code = $2`, id, a.role); err != nil {
					return err
				}
			} else if err != nil {
				return err
			} else if _, err = tx.Exec(ctx, `UPDATE users SET password_hash = $2, password_changed_at = now() WHERE id = $1`, id, hash); err != nil {
				return err
			}
			sealed, err := box.Seal(sec, []byte(id.String()))
			if err != nil {
				return err
			}
			_, err = tx.Exec(ctx, `UPDATE admin_users SET mfa_secret_enc = $2, mfa_enabled_at = coalesce(mfa_enabled_at, now()),
				activated_at = coalesce(activated_at, now()), deactivated_at = NULL, must_change_password = false, mfa_last_step = 0
				WHERE user_id = $1`, id, sealed)
			return err
		})
		if err != nil {
			return fmt.Errorf("%s: %w", a.email, err)
		}
		fmt.Printf("ready: %-32s role=%s\n", a.email, a.role)
	}
	fmt.Printf("\nPassword: %s\nTOTP secret (base32, optional for an authenticator app): %s\nCurrent code: go run ./cmd/devseed totp\n", devPassword, devTOTPSecret)
	return nil
}
