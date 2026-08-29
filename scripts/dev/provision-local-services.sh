#!/usr/bin/env bash
# ============================================================================
# provision-local-services.sh
#
# Provisions the local backing services the Prismatic umbrella needs in dev:
#   - PostgreSQL 18 (Homebrew, keg-only) + TimescaleDB 2.x
#   - Meilisearch
# Both registered as auto-starting `brew services`.
#
# Idempotent: safe to re-run. It will NOT destroy an existing cluster unless
# you pass --recreate-cluster (which is irreversible - see the guard below).
#
# Usage:
#   scripts/dev/provision-local-services.sh              # provision / repair
#   scripts/dev/provision-local-services.sh --check      # report only, no writes
#   scripts/dev/provision-local-services.sh --recreate-cluster  # DESTRUCTIVE
#
# Doctrine: ZERO (explicit failure, no silent fallback), SEAL (localhost-only
# binding), PERF (tuned for the dev loop budget).
# ============================================================================
set -euo pipefail

PG_MAJOR=18
PG_FORMULA="postgresql@${PG_MAJOR}"
BREW_PREFIX="${HOMEBREW_PREFIX:-/opt/homebrew}"
PG_BIN="${BREW_PREFIX}/opt/${PG_FORMULA}/bin"
PG_DATA="${BREW_PREFIX}/var/${PG_FORMULA}"
MEILI_DATA="${BREW_PREFIX}/var/meilisearch"
MEILI_CONF="${BREW_PREFIX}/var/config.toml"

CHECK_ONLY=0
RECREATE=0
for arg in "$@"; do
  case "$arg" in
    --check)             CHECK_ONLY=1 ;;
    --recreate-cluster)  RECREATE=1 ;;
    -h|--help)           sed -n '2,20p' "$0"; exit 0 ;;
    *) echo "unknown flag: $arg" >&2; exit 2 ;;
  esac
done

log()  { printf '\033[36m[provision]\033[0m %s\n' "$*"; }
ok()   { printf '\033[32m[ok]\033[0m %s\n' "$*"; }
fail() { printf '\033[31m[fail]\033[0m %s\n' "$*" >&2; exit 1; }

command -v brew >/dev/null 2>&1 || fail "Homebrew is required but not on PATH."

# ---------------------------------------------------------------------------
# 1. Packages
# ---------------------------------------------------------------------------
if [[ $CHECK_ONLY -eq 0 ]]; then
  brew list --versions "$PG_FORMULA" >/dev/null 2>&1 || {
    log "installing ${PG_FORMULA}"
    HOMEBREW_NO_AUTO_UPDATE=1 brew install "$PG_FORMULA"
  }
  # TimescaleDB lives in the vendor tap, which Homebrew requires you to trust.
  brew tap | grep -q '^timescale/tap$' || { log "tapping timescale/tap"; brew tap timescale/tap; }
  brew list --versions timescaledb >/dev/null 2>&1 || {
    log "installing timescaledb (compiles from source, ~1 min)"
    brew trust timescale/tap >/dev/null 2>&1 || true
    HOMEBREW_NO_AUTO_UPDATE=1 brew install timescale/tap/timescaledb
  }
  brew list --versions meilisearch >/dev/null 2>&1 || {
    log "installing meilisearch"
    HOMEBREW_NO_AUTO_UPDATE=1 brew install meilisearch
  }
fi

# ---------------------------------------------------------------------------
# 2. Cluster
# ---------------------------------------------------------------------------
if [[ $RECREATE -eq 1 ]]; then
  [[ $CHECK_ONLY -eq 1 ]] && fail "--check and --recreate-cluster are mutually exclusive."
  log "!! --recreate-cluster: destroying ${PG_DATA} in 5s (Ctrl-C to abort)"
  sleep 5
  brew services stop "$PG_FORMULA" >/dev/null 2>&1 || true
  rm -rf "$PG_DATA"
fi

if [[ ! -f "${PG_DATA}/PG_VERSION" ]]; then
  [[ $CHECK_ONLY -eq 1 ]] && fail "no cluster at ${PG_DATA}"
  log "initialising cluster at ${PG_DATA}"
  # Bootstrap superuser is `postgres` so it matches config/dev.exs verbatim.
  pwfile="$(mktemp)"; chmod 600 "$pwfile"; printf 'postgres' > "$pwfile"
  LC_ALL="en_US.UTF-8" "${PG_BIN}/initdb" \
    -D "$PG_DATA" \
    --username=postgres \
    --pwfile="$pwfile" \
    --auth-local=trust \
    --auth-host=scram-sha-256 \
    --encoding=UTF8 \
    --locale-provider=icu \
    --icu-locale=en-US >/dev/null
  rm -f "$pwfile"
  ok "cluster initialised"
fi

# TimescaleDB ships its .dylib in the Cellar; this copies it into the PG tree.
# A library version change is as restart-required as a conf change (the running
# postmaster keeps the old one mapped), so the copy is fingerprinted and feeds
# the same restart decision in section 4.
PG_LIB_CHANGED=0
if [[ $CHECK_ONLY -eq 0 ]] && command -v timescaledb_move.sh >/dev/null 2>&1; then
  # Content digest, not metadata: timescaledb_move.sh uses `install -c`, which
  # rewrites mtime on every run, so an `ls -l`-based fingerprint would always
  # look changed and restart Postgres on every invocation — the exact
  # behaviour this section exists to avoid.
  # Must never fail. On a fresh machine the target .dylib does not exist yet,
  # so `cat` exits non-zero; under `set -euo pipefail` that status propagates
  # through the pipeline to the command substitution and kills the script
  # before anything is provisioned. The inner `|| true` makes a missing
  # library an empty digest instead of a fatal error.
  _ts_lib_fingerprint() {
    { cat "${BREW_PREFIX}/lib/${PG_FORMULA}"/timescaledb*.dylib 2>/dev/null || true; } |
      shasum | cut -d' ' -f1
  }
  ts_lib_before="$(_ts_lib_fingerprint)"
  timescaledb_move.sh >/dev/null && ok "timescaledb libraries in place"
  [[ "$(_ts_lib_fingerprint)" != "$ts_lib_before" ]] && PG_LIB_CHANGED=1
fi

# ---------------------------------------------------------------------------
# 3. Config
#
# Two files are written here, and BOTH are load-bearing for the steps below:
#
#   pg_hba.conf          — initdb sets --auth-host=scram-sha-256, which would
#                          make every `psql -h localhost` call in section 5
#                          prompt for a password (and hang, or fail under
#                          `set -u`). The cluster binds to localhost only, so
#                          local connections are switched to `trust`.
#   conf.d/prismatic.conf — carries `shared_preload_libraries`. Without it
#                          `CREATE EXTENSION pg_stat_statements` in section 5
#                          fails outright.
#
# Tuning lives in conf.d rather than postgresql.conf so `timescaledb-tune`
# stays re-runnable without clobbering it (include_dir wins over the main file).
# ---------------------------------------------------------------------------
if [[ $CHECK_ONLY -eq 0 ]]; then
  # --- pg_hba.conf ---------------------------------------------------------
  # Preserve the pristine initdb version once, so the scram posture can be
  # restored if this cluster is ever exposed beyond localhost.
  if [[ ! -f "${PG_DATA}/pg_hba.conf.initdb-orig" ]]; then
    cp "${PG_DATA}/pg_hba.conf" "${PG_DATA}/pg_hba.conf.initdb-orig"
  fi

  # Config is staged to a temp file and installed only when it differs from
  # what is already on disk. The change flags drive the restart decision in
  # section 4 — without them a re-run would bounce services that other
  # worktree sessions are actively connected to.
  PG_CONFIG_CHANGED=0
  MEILI_CONFIG_CHANGED=0

  install_if_changed() {
    local src="$1" dst="$2" flag_name="$3"
    if [[ -f "$dst" ]] && cmp -s "$src" "$dst"; then
      rm -f "$src"
      return 1
    fi
    # `set -e` is suspended inside an `if` condition, so an unchecked `mv`
    # failure here would fall through and report the file as installed —
    # triggering a restart for config that was never written. Check it.
    mv "$src" "$dst" || fail "could not install ${dst} (from ${src})"
    printf -v "$flag_name" '%s' 1
    return 0
  }

  hba_tmp="$(mktemp)"
  cat > "$hba_tmp" <<'HBA'
# ============================================================================
# Prismatic Platform — pg_hba.conf (LOCAL DEVELOPMENT WORKSTATION)
# GENERATED by scripts/dev/provision-local-services.sh — edits will be lost.
#
# The cluster listens on localhost only (conf.d/prismatic.conf), so this trades
# credential hygiene for zero auth friction. `trust` means the password is
# IGNORED, not required: the `password: "postgres"` in config/dev.exs still
# works verbatim, Postgres simply does not check it.
#
# !! NEVER ship this file to staging/production. !!
# Pristine initdb version: pg_hba.conf.initdb-orig
# ============================================================================

# TYPE  DATABASE        USER            ADDRESS                 METHOD

# Unix domain socket: local CLI (psql, pg_dump, mix tasks)
local   all             all                                     trust

# Loopback: Ecto/Postgrex, every umbrella repo
host    all             all             127.0.0.1/32            trust
host    all             all             ::1/128                 trust

# Replication (unused in dev, kept consistent)
local   replication     all                                     trust
host    replication     all             127.0.0.1/32            trust
host    replication     all             ::1/128                 trust

# Defence in depth: if listen_addresses is ever widened by accident, non-local
# connections are refused here rather than falling through to a weaker rule.
host    all             all             0.0.0.0/0               reject
host    all             all             ::/0                    reject
HBA
  if install_if_changed "$hba_tmp" "${PG_DATA}/pg_hba.conf" PG_CONFIG_CHANGED; then
    ok "pg_hba.conf written (local trust, non-local reject)"
  else
    log "pg_hba.conf already current"
  fi

  # --- postgresql.conf include --------------------------------------------
  # Anchored: an unanchored match would also hit a commented-out
  # `#include_dir = 'conf.d'` example line, skip appending the real directive,
  # and silently leave every conf.d setting — shared_preload_libraries
  # included — unloaded.
  if ! grep -qE "^[[:space:]]*include_dir[[:space:]]*=[[:space:]]*'conf\.d'" "${PG_DATA}/postgresql.conf"; then
    printf "\n# Prismatic Platform: project-managed overrides (must stay last)\ninclude_dir = 'conf.d'\n" \
      >> "${PG_DATA}/postgresql.conf"
    PG_CONFIG_CHANGED=1
  fi
  mkdir -p "${PG_DATA}/conf.d"

  pgconf_tmp="$(mktemp)"
  cat > "$pgconf_tmp" <<'PGCONF'
# ============================================================================
# Prismatic Platform - development tuning
# GENERATED by scripts/dev/provision-local-services.sh — edits will be lost.
# Loaded via include_dir 'conf.d'; settings here WIN over postgresql.conf.
# ============================================================================

# --- Connectivity -----------------------------------------------------------
listen_addresses = 'localhost'
port = 5432

# --- Preloaded libraries ----------------------------------------------------
# timescaledb: hypertables/continuous aggregates.
# pg_stat_statements: MUST be preloaded or CREATE EXTENSION fails.
shared_preload_libraries = 'timescaledb,pg_stat_statements'

pg_stat_statements.max = 10000
pg_stat_statements.track = all
pg_stat_statements.track_utility = off

# --- Dev durability trade-off ----------------------------------------------
# Dev data is disposable and recreated via `mix ecto.reset`. Relaxing commit
# durability is a large win for the umbrella's transactional test churn.
# fsync stays ON: synchronous_commit=off risks losing the last few
# transactions, fsync=off risks an unrecoverable corrupt cluster.
synchronous_commit = off
fsync = on
full_page_writes = on
wal_compression = on

# --- Observability ----------------------------------------------------------
log_min_duration_statement = 500ms
log_line_prefix = '%m [%p] %q%u@%d '
log_checkpoints = on
log_lock_waits = on
log_temp_files = 0
log_autovacuum_min_duration = 1s

# --- Timezone ---------------------------------------------------------------
timezone = 'Europe/Prague'
log_timezone = 'Europe/Prague'
PGCONF
  if install_if_changed "$pgconf_tmp" "${PG_DATA}/conf.d/prismatic.conf" PG_CONFIG_CHANGED; then
    ok "conf.d/prismatic.conf written"
  else
    log "conf.d/prismatic.conf already current"
  fi

  # --- Sizing ---------------------------------------------------------------
  # Deliberately understated against real hardware: this cluster shares the box
  # with the BEAM and umbrella compiles, so handing Postgres a quarter of real
  # RAM would starve the dev loop this tuning exists to protect.
  #
  # Run at most once per cluster. Observed behaviour of timescaledb-tune 0.19.0
  # is to rewrite settings in place (two runs left a single shared_buffers and a
  # single last_tuned marker), but it also rewrites the whole conf and takes a
  # backup each time, and that in-place behaviour is not a documented guarantee
  # to rely on across versions. Skipping a redundant rewrite is the cheap,
  # version-independent choice.
  #
  # The guard is a stamp file this script owns. timescaledb-tune does write its
  # own `timescaledb.last_tuned` marker into postgresql.conf, but keying off that
  # couples this script to another tool's internal format; the stamp does not.
  TUNE_STAMP="${PG_DATA}/conf.d/.timescaledb-tuned"
  if command -v timescaledb-tune >/dev/null 2>&1 && [[ ! -f "$TUNE_STAMP" ]]; then
    if timescaledb-tune --quiet --yes \
         --conf-path="${PG_DATA}/postgresql.conf" \
         --pg-config="${PG_BIN}/pg_config" \
         --memory=8GB --cpus=8 --max-conns=300 >/dev/null 2>&1; then
      printf 'tuned by provision-local-services.sh (memory=8GB cpus=8 max-conns=300)\n' > "$TUNE_STAMP"
      # Every setting it writes (shared_buffers, max_connections,
      # effective_cache_size, ...) is restart-required. Without this flag a
      # run where only the tune applied would skip the restart in section 4
      # AND write the stamp above, so the tuning would never be loaded and
      # never be retried.
      PG_CONFIG_CHANGED=1
      ok "timescaledb-tune applied (8GB/8cpu budget)"
    else
      log "timescaledb-tune failed; cluster runs with defaults + conf.d overrides"
    fi
  fi

  # Adopt an already-tuned cluster (tuned before this stamp existed) so the
  # first run after upgrading this script does not append a second block.
  if [[ ! -f "$TUNE_STAMP" ]] && grep -q 'timescaledb.last_tuned' "${PG_DATA}/postgresql.conf"; then
    printf 'pre-existing tune adopted by provision-local-services.sh\n' > "$TUNE_STAMP"
  fi
fi

# ---------------------------------------------------------------------------
# 4. Services
# ---------------------------------------------------------------------------
if [[ $CHECK_ONLY -eq 0 ]]; then
  mkdir -p "${MEILI_DATA}/dumps" "${MEILI_DATA}/snapshots"

  # Meilisearch reads ./config.toml from its cwd, and the Homebrew LaunchAgent
  # sets WorkingDirectory to $BREW_PREFIX/var. The tuning MUST live here rather
  # than in the plist: `brew services` regenerates the plist on every restart,
  # silently discarding anything added to it.
  # A master key already provisioned into config.toml is the source of truth for
  # every local client (curl, MEILI_MASTER_KEY in the user's shell, the umbrella's
  # :meilisearch api_key). Regenerating the file without it silently disables
  # authentication on a keyed instance and invalidates those clients, so carry
  # the existing key forward instead of dropping it.
  MEILI_EXISTING_KEY=""
  if [[ -f "$MEILI_CONF" ]]; then
    MEILI_EXISTING_KEY="$(sed -nE 's/^[[:space:]]*master_key[[:space:]]*=[[:space:]]*"?([^"]*)"?[[:space:]]*$/\1/p' "$MEILI_CONF" | head -1)"
  fi

  meiliconf_tmp="$(mktemp)"
  cat > "$meiliconf_tmp" <<MEILICONF
# ============================================================================
# Meilisearch — Prismatic Platform LOCAL DEVELOPMENT config
# GENERATED by scripts/dev/provision-local-services.sh — edits will be lost.
# ============================================================================

db_path = "${MEILI_DATA}/data.ms"
dump_dir = "${MEILI_DATA}/dumps"
snapshot_dir = "${MEILI_DATA}/snapshots"

# development => no master key is required. When one is already provisioned it is
# preserved above and must reach the umbrella as MEILISEARCH_MASTER_KEY (.envrc
# derives it from this file); otherwise the nil api_key fallback in config/dev.exs
# applies and unauthenticated requests are accepted.
env = "development"
http_addr = "localhost:7700"

# Prismatic bulk-loads ~27K OSINT sources in one shot
# (Prismatic.OSINT.SourcesInitializer); the 100 MB default can be exceeded.
http_payload_size_limit = "512 MiB"

# Meilisearch otherwise takes ~2/3 of system RAM and every core, competing
# directly with the BEAM and umbrella compiles.
max_indexing_memory = "4 GiB"
max_indexing_threads = 4

log_level = "WARN"
no_analytics = true

# Dev indexes are rebuilt by the indexers; snapshots are waste.
schedule_snapshot = false

# Prometheus /metrics endpoint — supports the OTEL pillar locally.
experimental_enable_metrics = true
MEILICONF
  if [[ -n "$MEILI_EXISTING_KEY" ]]; then
    printf '\n# Preserved from the previous config.toml — see provision-local-services.sh.\nmaster_key = "%s"\n' \
      "$MEILI_EXISTING_KEY" >> "$meiliconf_tmp"
  fi
  if install_if_changed "$meiliconf_tmp" "$MEILI_CONF" MEILI_CONFIG_CHANGED; then
    ok "meilisearch config.toml written"
  else
    log "meilisearch config.toml already current"
  fi

  # Restart ONLY when the config actually changed, or when the service is not
  # running. A `brew services start` on a running service is a success no-op
  # that would leave new config unread (shared_preload_libraries is
  # restart-only), but restarting unconditionally is worse: this cluster is
  # shared by concurrent worktree sessions (hence max_connections=300), and a
  # blind restart on a repair/verify run drops every one of their connections.
  _svc_running() { brew services list | grep -qE "^${1}[[:space:]]+started"; }

  if [[ "$PG_CONFIG_CHANGED" -eq 1 || "${PG_LIB_CHANGED:-0}" -eq 1 ]] || ! _svc_running "$PG_FORMULA"; then
    brew services restart "$PG_FORMULA" >/dev/null 2>&1 ||
      brew services start "$PG_FORMULA" >/dev/null 2>&1 ||
      fail "could not start ${PG_FORMULA}"
    ok "${PG_FORMULA} restarted (config changed or was not running)"
  else
    log "${PG_FORMULA} already running with current config — not restarting"
  fi

  if [[ "$MEILI_CONFIG_CHANGED" -eq 1 ]] || ! _svc_running meilisearch; then
    brew services restart meilisearch >/dev/null 2>&1 ||
      brew services start meilisearch >/dev/null 2>&1 ||
      fail "could not start meilisearch"
    ok "meilisearch restarted (config changed or was not running)"
  else
    log "meilisearch already running with current config — not restarting"
  fi
fi

# ---------------------------------------------------------------------------
# 5. Databases + extensions
# ---------------------------------------------------------------------------
# Wait for Postgres to accept connections rather than assuming it is up.
for _ in $(seq 1 30); do
  "${PG_BIN}/pg_isready" -h localhost -U postgres >/dev/null 2>&1 && break
  sleep 1
done
"${PG_BIN}/pg_isready" -h localhost -U postgres >/dev/null 2>&1 \
  || fail "PostgreSQL did not become ready. Check ${BREW_PREFIX}/var/log/${PG_FORMULA}.log"

# Extension sets differ per database; only prismatic_* needs timescaledb.
PRISMATIC_DBS="prismatic_dev prismatic_test prismatic_web_dev prismatic_web_test"
PLAIN_DBS="prismatic_ir_pvm_dev prismatic_ir_pvm_test hawkeye_dev hawkeye_test"

if [[ $CHECK_ONLY -eq 0 ]]; then
  for db in $PRISMATIC_DBS $PLAIN_DBS; do
    # Existence is checked against the catalog rather than by matching the
    # createdb error text: that text is localized, so an "already exists"
    # substring match would miss under a non-English LC_MESSAGES (Czech here)
    # and hard-fail every idempotent re-run on the first existing database.
    # With the catalog check, any createdb failure that remains is real and
    # is surfaced with its stderr instead of being swallowed.
    _db_exists() {
      [[ "$("${PG_BIN}/psql" -h localhost -U postgres -d postgres -tAc \
        "SELECT 1 FROM pg_database WHERE datname = '${1}'" 2>/dev/null || true)" == "1" ]]
    }

    if ! _db_exists "$db"; then
      # The check above is TOCTOU: two worktree sessions running this script
      # concurrently can both see the database as absent and both call
      # createdb. Re-check on failure rather than aborting — if the database
      # exists now, the other session won the race and that is a success, not
      # an error. Only a failure that leaves the database absent is real.
      # stderr is captured rather than discarded: on a genuine (non-race)
      # failure it is the only thing that explains why. It is reported, never
      # matched against — matching localized text is what the catalog check
      # above exists to avoid.
      if ! createdb_err="$("${PG_BIN}/createdb" -h localhost -U postgres -O postgres "$db" 2>&1)"; then
        _db_exists "$db" || fail "createdb ${db} failed: ${createdb_err}"
      fi
    fi
  done
  for db in $PRISMATIC_DBS; do
    "${PG_BIN}/psql" -h localhost -U postgres -d "$db" -q -c '
      CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
      CREATE EXTENSION IF NOT EXISTS pg_trgm;
      CREATE EXTENSION IF NOT EXISTS btree_gin;
      CREATE EXTENSION IF NOT EXISTS pg_stat_statements;
      CREATE EXTENSION IF NOT EXISTS pgcrypto;
      CREATE EXTENSION IF NOT EXISTS timescaledb;'
  done
  for db in $PLAIN_DBS; do
    "${PG_BIN}/psql" -h localhost -U postgres -d "$db" -q -c '
      CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
      CREATE EXTENSION IF NOT EXISTS pgcrypto;
      CREATE EXTENSION IF NOT EXISTS btree_gin;
      CREATE EXTENSION IF NOT EXISTS pg_trgm;'
  done
fi

# ---------------------------------------------------------------------------
# 6. Verification
# ---------------------------------------------------------------------------
echo
log "verification"
"${PG_BIN}/psql" -h localhost -U postgres -d postgres -tAc 'SELECT version();' | sed 's/^/  pg: /'
ts="$("${PG_BIN}/psql" -h localhost -U postgres -d prismatic_dev -tAc \
  "SELECT extversion FROM pg_extension WHERE extname='timescaledb'" 2>/dev/null || true)"
[[ -n "$ts" ]] && ok "timescaledb ${ts} active in prismatic_dev" || fail "timescaledb NOT active in prismatic_dev"

if curl -fsS -m 5 http://localhost:7700/health >/dev/null 2>&1; then
  ok "meilisearch healthy: $(curl -fsS -m 5 http://localhost:7700/version | tr -d '\n')"
else
  fail "meilisearch not answering on :7700 — check ${BREW_PREFIX}/var/log/meilisearch.log"
fi

echo
ok "local services provisioned. Next: mix ecto.migrate && iex -S mix phx.server"
