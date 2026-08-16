#!/usr/bin/env bash
# Wait for the Postgres CI service to be USABLE before ecto.create.
#
# The service (postgres:17-alpine; it was timescale/timescaledb when this file
# was written) is slow to initialize; without this gate `mix ecto.create` races
# it and fails with econnrefused. Blocks the job hard if Postgres never becomes
# usable — surfaces real infra problems rather than masking them.
#
# "Usable" means an AUTHENTICATED connection, not a listening socket. Measured
# against a live server:
#
#     pg_isready -U definitely_no_such_role_xyz   -> exit 0   FALSE GREEN
#     pg_isready -d definitely_no_such_db_xyz     -> exit 0   FALSE GREEN
#     psql -U definitely_no_such_role_xyz -c 'select 1'  -> non-zero
#
# `pg_isready` accepts -U/-d and ignores them for its verdict: it reports only
# that something is listening. This script used it alone and then printed
# "Postgres is ready (user=...)", which read as though the user had been
# checked. It had not been. The loop below still uses the cheap probe to answer
# "is the service up", and a real connect answers "can we actually use it".
set -euo pipefail

PG_HOST="${POSTGRES_HOST:-postgres}"
PG_PORT="${POSTGRES_PORT:-5432}"
PG_USER="${POSTGRES_USER:-postgres}"
TIMEOUT="${PG_WAIT_TIMEOUT:-120}"
INTERVAL="${PG_WAIT_INTERVAL:-2}"

# Prefer pg_isready (postgresql-client) when present, but fall back to a pure-bash
# TCP probe via /dev/tcp so the wait works even on images without postgresql-client
# installed — never abort the job just because the client tooling is missing.
if command -v pg_isready >/dev/null 2>&1; then
  probe() { pg_isready -h "${PG_HOST}" -p "${PG_PORT}" -U "${PG_USER}" >/dev/null 2>&1; }
  echo "Using pg_isready to probe Postgres."
else
  probe() { (exec 3<>"/dev/tcp/${PG_HOST}/${PG_PORT}") >/dev/null 2>&1; }
  echo "pg_isready not found; falling back to /dev/tcp TCP probe."
fi

echo "Waiting up to ${TIMEOUT}s for Postgres at ${PG_HOST}:${PG_PORT} (user=${PG_USER})..."

elapsed=0
while [ "${elapsed}" -lt "${TIMEOUT}" ]; do
  if probe; then
    echo "Postgres is accepting connections after ${elapsed}s."
    break
  fi
  sleep "${INTERVAL}"
  # NOTE: elapsed=$((elapsed + INTERVAL)), NOT ((elapsed++)) — the latter returns
  # the pre-increment value and aborts under `set -e` when that value is 0.
  elapsed=$((elapsed + INTERVAL))
  echo "  ...still waiting (${elapsed}/${TIMEOUT}s)"
done

if ! probe; then
  echo "ERROR: Postgres at ${PG_HOST}:${PG_PORT} not accepting connections after ${TIMEOUT}s." >&2
  exit 1
fi

# --------------------------------------------------------------------------
# Authentication assertion. A listening socket is not a usable database.
#
# Probed against the maintenance database, not the target one: the target is
# what `ecto.create` is about to create, so requiring it here would be circular.
# `-w` is load-bearing — without it psql prompts for a password on a
# password-auth server and the job hangs instead of failing. PGCONNECT_TIMEOUT
# bounds an unreachable host the same way.
# --------------------------------------------------------------------------
PG_PROBE_DB="${PG_PROBE_DB:-postgres}"

# The password must be handed to libpq explicitly.
#
# 🇨🇿 Tohle je load-bearing a málem to shodilo celou CI: `postgres:17-alpine`
# vyžaduje na TCP spojení heslo, protože `POSTGRES_HOST_AUTH_METHOD` se nikde
# nenastavuje (ověřeno grepem přes .gitlab-ci*). Aplikace se přihlásí, protože
# heslo má v konfiguraci Ecta — ale `psql` ho odjinud nevezme. S `-w` (žádný
# interaktivní dotaz) a bez `PGPASSWORD` by tahle sonda selhala na KAŽDÉM běhu
# a zablokovala všechny DB joby ještě před `ecto.create`. Falešná červená pro
# všechny je horší než falešná zelená, kterou tenhle skript odstraňuje.
#
# Prázdné PGPASSWORD je v pořádku tam, kde běží trust auth (lokální vývoj):
# libpq ho pak ignoruje.
if [ -n "${POSTGRES_PASSWORD:-}" ]; then
  export PGPASSWORD="${POSTGRES_PASSWORD}"
fi

if command -v psql >/dev/null 2>&1; then
  if PGCONNECT_TIMEOUT="${PGCONNECT_TIMEOUT:-10}" \
     psql -w -h "${PG_HOST}" -p "${PG_PORT}" -U "${PG_USER}" -d "${PG_PROBE_DB}" \
          -tAc 'select 1' >/dev/null 2>&1; then
    echo "Postgres is usable: ${PG_USER} authenticated against ${PG_PROBE_DB}."
    exit 0
  fi
  echo "ERROR: Postgres is listening at ${PG_HOST}:${PG_PORT}, but user '${PG_USER}' could not" >&2
  echo "       connect to database '${PG_PROBE_DB}'. ecto.create would fail against this." >&2
  if [ -z "${POSTGRES_PASSWORD:-}" ]; then
    echo "       POSTGRES_PASSWORD is not set. If this server uses password auth, that is" >&2
    echo "       the reason — the probe cannot authenticate without it." >&2
  fi
  echo "       Re-run showing the reason (password from POSTGRES_PASSWORD, not printed here):" >&2
  echo "         PGPASSWORD=\$POSTGRES_PASSWORD psql -w -h ${PG_HOST} -p ${PG_PORT} \\" >&2
  echo "           -U ${PG_USER} -d ${PG_PROBE_DB} -c 'select 1'" >&2
  exit 1
fi

# psql absent: say what was NOT checked rather than reporting readiness. A check
# that could not run must not be reported as a check that passed.
echo "WARNING: psql not found — authentication was NOT verified." >&2
echo "         Only 'something is listening on ${PG_HOST}:${PG_PORT}' was confirmed." >&2
echo "         Install postgresql-client for this job to assert a usable database." >&2
exit 0
