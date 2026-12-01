# syntax=docker/dockerfile:1.7
#
# Production image for the Legal Advisory API (docs/DEPLOYMENT.md).
#
#   docker build -t legaladvisory-api:<version> --build-arg VERSION=<version> backend
#
# Two stages: a Go toolchain builds static binaries; the runtime image is
# distroless (no shell, no package manager, CA certificates included) and
# runs as an unprivileged user. Base images are pinned by digest; update the
# digests deliberately (Dependabot watches this file).
#
# No configuration or secret is baked in: everything comes from the
# environment at run time, secrets preferably as files (NAME_FILE=/run/secrets/…).

ARG GO_IMAGE=golang:1.26.11-alpine@sha256:ecb67f987aa1a57794c91d19ade7ae0209f2f0f5496aaef9e6ae85ddf92d02ab
ARG RUNTIME_IMAGE=gcr.io/distroless/static-debian12:nonroot@sha256:afa5c872c891853ca7fcf1f12c3edb23f7eeef36189728842dd51042ff57f7ab

FROM ${GO_IMAGE} AS build
WORKDIR /src
COPY go.mod go.sum ./
RUN --mount=type=cache,target=/go/pkg/mod go mod download && go mod verify
COPY . .
ARG VERSION=dev
# Static binaries (no cgo), no paths or debug symbols; time zone data is
# embedded so Asia/Kolkata works without OS files.
RUN --mount=type=cache,target=/go/pkg/mod --mount=type=cache,target=/root/.cache/go-build \
    CGO_ENABLED=0 GOOS=linux go build -trimpath -tags timetzdata \
      -ldflags="-s -w -X main.version=${VERSION}" \
      -o /out/ ./cmd/api ./cmd/migrate ./cmd/staff

FROM ${RUNTIME_IMAGE}
ARG VERSION=dev
LABEL org.opencontainers.image.title="legaladvisory-api" \
      org.opencontainers.image.description="Legal Advisory API, migration tool and staff CLI" \
      org.opencontainers.image.version="${VERSION}"
WORKDIR /app
COPY --from=build /out/api /out/migrate /out/staff /app/
# Production unless the deployment says otherwise; Load() then refuses any
# development-only setting (see internal/config validateDeployed).
# The listen port is not fixed here: the server uses PORT when the platform
# sets it (Railway does), otherwise HTTP_ADDR, otherwise :8080. It listens on
# every interface (0.0.0.0 and ::).
# /app is on PATH so platform commands can name the binaries directly:
# "api", "migrate deploy" (Railway's pre-deploy command), "staff ...".
ENV APP_ENV=production \
    PATH=/app:/usr/local/bin:/usr/bin:/bin
# 65532 is distroless's "nonroot" user; numeric so runtimes can verify it is not root.
USER 65532:65532
EXPOSE 8080
# Liveness of the process (Docker only; Railway uses its own deploy-time
# health check on /ready). Readiness (database and Redis) is /ready:
# `api healthcheck -ready`, used by the production compose file.
HEALTHCHECK --interval=15s --timeout=5s --start-period=20s --retries=3 \
    CMD ["/app/api", "healthcheck"]
# CMD, not ENTRYPOINT: a platform start or pre-deploy command replaces it
# whole (exec form, no shell; the image has none).
CMD ["/app/api"]
