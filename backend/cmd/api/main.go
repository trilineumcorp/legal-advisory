// Command api runs the Legal Advisory HTTP API.
//
//	api                     serve (the default)
//	api check-config        validate the environment and exit (0 = valid)
//	api healthcheck [-ready] GET /health (or /ready) on this container; for
//	                        Docker HEALTHCHECK, as the image has no shell or curl
//	api version             print the build version
package main

import (
	"context"
	"errors"
	"flag"
	"fmt"
	"io"
	"io/fs"
	"net"
	"net/http"
	"os"
	"os/signal"
	"strconv"
	"strings"
	"syscall"
	"time"

	"github.com/joho/godotenv"

	"github.com/trilineum/legaladvisory/backend/internal/app"
	"github.com/trilineum/legaladvisory/backend/internal/config"
)

// version is set at build time (-ldflags "-X main.version=…").
var version = "dev"

func main() {
	var err error
	switch cmd := firstArg(); cmd {
	case "", "serve":
		err = run()
	case "check-config":
		err = checkConfig()
	case "healthcheck":
		err = healthcheck(os.Args[2:])
	case "version":
		fmt.Println(version)
	default:
		err = fmt.Errorf("unknown command %q (serve, check-config, healthcheck, version)", cmd)
	}
	if err != nil {
		fmt.Fprintln(os.Stderr, "fatal:", err)
		os.Exit(1)
	}
}

func firstArg() string {
	if len(os.Args) < 2 {
		return ""
	}
	return os.Args[1]
}

func loadConfig() (config.Config, error) {
	// Local development convenience: load backend/.env if present. Existing
	// environment variables always win, and deployed environments never ship
	// a .env file (secrets come from the orchestrator, as variables or as
	// files named by NAME_FILE).
	if os.Getenv("APP_ENV") != config.EnvProduction {
		if err := godotenv.Load(); err != nil && !errors.Is(err, fs.ErrNotExist) {
			return config.Config{}, fmt.Errorf("load .env: %w", err)
		}
	}
	cfg, err := config.Load()
	if err != nil {
		return config.Config{}, fmt.Errorf("invalid configuration:\n%w", err)
	}
	return cfg, nil
}

func run() error {
	cfg, err := loadConfig()
	if err != nil {
		return err
	}
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	return app.Run(ctx, cfg)
}

// checkConfig validates every setting the API would start with, without
// connecting anywhere; it prints only which settings are wrong, never values.
func checkConfig() error {
	cfg, err := loadConfig()
	if err != nil {
		return err
	}
	fmt.Printf("configuration is valid (APP_ENV=%s)\n", cfg.AppEnv)
	return nil
}

// healthcheck calls this container's own endpoint. It reads only PORT and
// HTTP_ADDR, so it works without the secrets the server needs.
func healthcheck(args []string) error {
	fs := flag.NewFlagSet("healthcheck", flag.ContinueOnError)
	ready := fs.Bool("ready", false, "check /ready (database and Redis) instead of /health")
	timeout := fs.Duration("timeout", 3*time.Second, "request timeout")
	if err := fs.Parse(args); err != nil {
		return err
	}
	// The same precedence as the server: PORT (set by the platform), then
	// the port in HTTP_ADDR, then 8080.
	port := 8080
	p := os.Getenv("PORT")
	if p == "" {
		if addr := os.Getenv("HTTP_ADDR"); addr != "" {
			if _, ap, err := net.SplitHostPort(addr); err == nil {
				p = ap
			}
		}
	}
	if p != "" {
		n, err := strconv.Atoi(p)
		if err != nil || n < 1 || n > 65535 {
			return fmt.Errorf("port %q is not a port number", p)
		}
		port = n
	}
	path := "/health"
	if *ready {
		path = "/ready"
	}
	ctx, cancel := context.WithTimeout(context.Background(), *timeout)
	defer cancel()
	// Always this container's loopback; only the validated port varies.
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, fmt.Sprintf("http://127.0.0.1:%d%s", port, path), nil) //nolint:gosec // fixed host, numeric port
	if err != nil {
		return err
	}
	resp, err := http.DefaultClient.Do(req) //nolint:gosec // as above

	if err != nil {
		return fmt.Errorf("%s: %w", path, err)
	}
	defer func() { _ = resp.Body.Close() }()
	body, _ := io.ReadAll(io.LimitReader(resp.Body, 4096))
	if resp.StatusCode != http.StatusOK {
		return fmt.Errorf("%s: status %d: %s", path, resp.StatusCode, strings.TrimSpace(string(body)))
	}
	return nil
}
