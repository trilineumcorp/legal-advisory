# Legal Advisory backend tasks. Requires GNU make (on Windows: Git Bash +
# `choco install make`, or run the commands below directly).

MIGRATE := go run ./cmd/migrate
GOLANGCI_VERSION ?= v2.14.0

# Load .env when present so test targets see TEST_DATABASE_URL etc.
# (cmd/migrate and cmd/dbdoc also read .env themselves.)
ifneq (,$(wildcard .env))
include .env
export
endif

.PHONY: help run build test test-integration test-race fmt fmt-check vet lint tidy \
        migrate-up migrate-down migrate-status migrate-new db-doc db-reset docker-build

help: ## Show targets
	@grep -E '^[a-zA-Z_-]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  %-18s %s\n", $$1, $$2}'

run: ## Run the API locally (reads .env)
	go run ./cmd/api

build: ## Build the API binary into bin/
	CGO_ENABLED=0 go build -trimpath -ldflags="-s -w" -o bin/api ./cmd/api

test: ## Unit tests
	go test ./...

test-race: ## Unit tests with the race detector (needs cgo)
	go test -race ./...

test-integration: ## Integration + database tests (throwaway DB on TEST_DATABASE_URL's server)
	go test -tags integration -count=1 ./tests/...

fmt: ## Format code
	gofmt -w .

fmt-check: ## Fail if code is not formatted
	@test -z "$$(gofmt -l .)" || (echo "gofmt needed:"; gofmt -l .; exit 1)

vet: ## go vet
	go vet ./...

lint: ## golangci-lint
	go run github.com/golangci/golangci-lint/v2/cmd/golangci-lint@$(GOLANGCI_VERSION) run ./...

tidy: ## go mod tidy
	go mod tidy

migrate-up: ## Apply all pending migrations
	$(MIGRATE) up

migrate-down: ## Roll back the last migration
	$(MIGRATE) down 1

migrate-status: ## Show current and latest migration version
	$(MIGRATE) status

migrate-new: ## Create a migration: make migrate-new name=add_x_to_y
	@test -n "$(name)" || (echo "usage: make migrate-new name=<snake_case_name>"; exit 1)
	$(MIGRATE) create $(name)

db-doc: ## Regenerate docs/DATABASE_SCHEMA.md from the migrated local database
	go run ./cmd/dbdoc

db-reset: ## Local only: roll back everything and re-apply (destroys local data)
	$(MIGRATE) down all
	$(MIGRATE) up

docker-build: ## Build the API image
	docker build -t legaladvisory-api:local .
