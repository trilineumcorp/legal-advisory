#!/bin/sh
# Starts Redis with TLS only (no plain-text port) and a password.
#
# The password is written to a config file in the container's private tmpfs
# instead of the command line, so it does not show in the process list or in
# `docker inspect`.
set -eu

umask 077
printf 'requirepass "%s"\n' "$(cat /run/secrets/redis_password)" > /tmp/redis.conf
chown redis:redis /tmp/redis.conf

# Rate limits, OTP codes, caches and chat fan-out: every key has an expiry,
# so evicting the soonest-expiring keys under memory pressure is safe, and
# nothing needs to survive a restart (no persistence).
exec docker-entrypoint.sh redis-server /tmp/redis.conf \
  --port 0 \
  --tls-port 6379 \
  --tls-cert-file /run/secrets/redis_tls_cert \
  --tls-key-file /run/secrets/redis_tls_key \
  --tls-ca-cert-file /run/secrets/internal_ca \
  --tls-auth-clients no \
  --tls-protocols "TLSv1.2 TLSv1.3" \
  --maxmemory "${REDIS_MAXMEMORY:-256mb}" \
  --maxmemory-policy volatile-ttl \
  --appendonly no \
  --save "" \
  --rename-command FLUSHALL "" \
  --rename-command FLUSHDB "" \
  --rename-command CONFIG "" \
  --rename-command DEBUG ""
