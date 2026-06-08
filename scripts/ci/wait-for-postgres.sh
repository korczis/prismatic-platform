#!/usr/bin/env bash
# Wait for the Postgres CI service to accept connections before ecto.create.
# The timescale/timescaledb:latest-pg17 service is slow to initialize; without
# this gate `mix ecto.create` races the service and fails with econnrefused
# (and the ecto.create subprocess gets killed mid-init). Blocks the job hard if
# Postgres never comes up — surfaces real infra problems rather than masking them.
set -euo pipefail

PG_HOST="${POSTGRES_HOST:-postgres}"
PG_PORT="${POSTGRES_PORT:-5432}"
PG_USER="${POSTGRES_USER:-postgres}"
TIMEOUT="${PG_WAIT_TIMEOUT:-120}"
INTERVAL="${PG_WAIT_INTERVAL:-2}"

echo "Waiting up to ${TIMEOUT}s for Postgres at ${PG_HOST}:${PG_PORT} (user=${PG_USER})..."

elapsed=0
while [ "${elapsed}" -lt "${TIMEOUT}" ]; do
  if pg_isready -h "${PG_HOST}" -p "${PG_PORT}" -U "${PG_USER}" >/dev/null 2>&1; then
    echo "Postgres is ready after ${elapsed}s."
    exit 0
  fi
  sleep "${INTERVAL}"
  # NOTE: elapsed=$((elapsed + INTERVAL)), NOT ((elapsed++)) — the latter returns
  # the pre-increment value and aborts under `set -e` when that value is 0.
  elapsed=$((elapsed + INTERVAL))
  echo "  ...still waiting (${elapsed}/${TIMEOUT}s)"
done

echo "ERROR: Postgres at ${PG_HOST}:${PG_PORT} not ready after ${TIMEOUT}s." >&2
exit 1
