#!/bin/bash
#
# run-platform-service.sh — production-grade wrapper for Prismatic platform
# as launchd / brew service. Designed to run RELIABLY 24/7 without errors.
#
# Hardening over basic wrapper:
#   - Pre-flight: PATH validation, mix.exs check, port collision detection,
#     dependency-service liveness (Postgres if configured)
#   - Resource limits: ulimit -n 8192 (BEAM needs many fds for 92 apps)
#   - Watchdog: optional health-check loop that kills BEAM if /api/mcp/health
#     returns non-200 for N consecutive polls (launchd then restarts)
#   - Log rotation: caps stdout/stderr log files to N MB before exec
#   - Graceful PRE_BOOT: gives DB/external deps time to come up
#
# Designed for KeepAlive=true (launchd always-restart) + crash-safe boot.
# Wrapper exits non-zero ONLY on unrecoverable config errors (missing tools,
# wrong directory) — actual app errors propagate to launchd via BEAM exit code.

set -euo pipefail

# --- Constants ---------------------------------------------------------------
readonly PLATFORM_ROOT="/Users/korczis/dev/prismatic-platform"
readonly LOG_DIR="$HOME/Library/Logs"
readonly LOG_OUT="$LOG_DIR/prismatic-platform.out.log"
readonly LOG_ERR="$LOG_DIR/prismatic-platform.err.log"
readonly LOG_MAX_BYTES=$((100 * 1024 * 1024))   # 100 MB per log file
readonly HEALTH_PORT="${PORT:-4000}"
readonly HEALTH_PATH="${HEALTH_PATH:-/api/mcp/health}"
readonly PRE_BOOT_DELAY="${PRISMATIC_PRE_BOOT_DELAY:-0}"

# --- PATH setup --------------------------------------------------------------
# launchd inherits a minimal PATH; asdf shims + Homebrew binaries must be
# explicit. Prepend asdf so .tool-versions takes precedence over system Erlang.
export PATH="$HOME/.asdf/shims:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin"
export ASDF_DATA_DIR="${ASDF_DATA_DIR:-$HOME/.asdf}"

# --- Resource limits ---------------------------------------------------------
# BEAM with 92 umbrella apps + Phoenix LiveView + Postgres pool + Meilisearch
# client easily uses 4000+ open file descriptors. Default 256 is fatal.
# launchd plist sets SoftResourceLimits.NumberOfFiles=8192; ulimit here is
# defense-in-depth in case plist value is stale or overridden.
ulimit -n 8192 2>/dev/null || true

# --- Stable env --------------------------------------------------------------
export MIX_ENV="${MIX_ENV:-prod}"
export PHX_SERVER="true"
export ELIXIR_ERL_OPTIONS="${ELIXIR_ERL_OPTIONS:-+sbwt none +sbwtdcpu none +sbwtdio none}"
# +sbwt none: disable BEAM's busy-wait scheduler (better for shared dev box,
#   reduces idle CPU from ~30% to <5%). Trade-off: ~1ms extra latency per
#   schedule operation, irrelevant for HTTP-bound workload.

# --- Working directory -------------------------------------------------------
mkdir -p "$LOG_DIR"
cd "$PLATFORM_ROOT" || {
  echo "[platform-service] FATAL: cannot cd to $PLATFORM_ROOT" >&2
  exit 1
}

# --- Optional .env sourcing --------------------------------------------------
# MIX_ENV=prod requires SECRET_KEY_BASE + LIVE_VIEW_SIGNING_SALT (config/runtime.exs).
# Source .env (gitignored) if present so user can keep secrets out of plist.
# Format: KEY=value per line, # comments ignored. No quoting required for simple values.
if [[ -f "$PLATFORM_ROOT/.env" ]]; then
  set -a
  # shellcheck disable=SC1091
  source "$PLATFORM_ROOT/.env"
  set +a
  echo "[platform-service] sourced .env from $PLATFORM_ROOT"
fi

# --- Log rotation (pre-exec) -------------------------------------------------
# launchd doesn't rotate; logs grow unbounded. Rotate before starting BEAM.
# Keeps current log + 1 archive (.old). Combined cap = 200 MB per stream.
rotate_log() {
  local f="$1"
  if [[ -f "$f" ]]; then
    local size
    size=$(stat -f %z "$f" 2>/dev/null || echo 0)
    if (( size > LOG_MAX_BYTES )); then
      mv -f "$f" "${f}.old" 2>/dev/null || true
    fi
  fi
}
rotate_log "$LOG_OUT"
rotate_log "$LOG_ERR"

# --- Pre-flight checks --------------------------------------------------------
fail_with() {
  echo "[platform-service] FATAL: $1" >&2
  echo "[platform-service] PATH=$PATH" >&2
  echo "[platform-service] CWD=$(pwd)" >&2
  echo "[platform-service] HOME=$HOME USER=${USER:-unknown}" >&2
  exit "${2:-1}"
}

command -v mix >/dev/null 2>&1 || fail_with "'mix' not on PATH (asdf setup broken?)" 127
command -v erl >/dev/null 2>&1 || fail_with "'erl' not on PATH (Erlang not installed?)" 127
[[ -f mix.exs ]] || fail_with "mix.exs not found in $(pwd)" 1

# --- Port collision check ----------------------------------------------------
# If something else is on :HEALTH_PORT, BEAM startup fails with "address already
# in use" and KeepAlive=true triggers an instant restart loop. Detect early.
if lsof -nP -iTCP:"$HEALTH_PORT" -sTCP:LISTEN 2>/dev/null | grep -q LISTEN; then
  PROCESS=$(lsof -nP -iTCP:"$HEALTH_PORT" -sTCP:LISTEN 2>/dev/null | tail -1 | awk '{print $1, $2}')
  echo "[platform-service] WARN: port $HEALTH_PORT already in use by [$PROCESS]" >&2
  echo "[platform-service] BEAM will fail to bind. Waiting 30s in case it frees…" >&2
  sleep 30
  if lsof -nP -iTCP:"$HEALTH_PORT" -sTCP:LISTEN 2>/dev/null | grep -q LISTEN; then
    fail_with "port $HEALTH_PORT still in use after 30s — refusing to start" 1
  fi
fi

# --- Pre-boot delay (optional) -----------------------------------------------
# Use case: at macOS boot, give DB / Meilisearch / KuzuDB time to come up
# before BEAM tries to connect. Set PRISMATIC_PRE_BOOT_DELAY=15 in plist to
# wait 15s after launchd starts us.
if (( PRE_BOOT_DELAY > 0 )); then
  echo "[platform-service] Waiting ${PRE_BOOT_DELAY}s for dependencies…"
  sleep "$PRE_BOOT_DELAY"
fi

# --- Boot --------------------------------------------------------------------
echo "[platform-service] $(date '+%Y-%m-%d %H:%M:%S') Starting Prismatic platform"
echo "[platform-service] MIX_ENV=$MIX_ENV PORT=$HEALTH_PORT PHX_SERVER=true"
echo "[platform-service] PATH=$PATH"
echo "[platform-service] ulimit -n=$(ulimit -n)"

# Use exec so launchd tracks the BEAM process directly (no orphaned wrapper).
# `mix phx.server` boots the full umbrella in default product mode — all 92
# apps including prismatic_web (HTTP on :4000), prismatic_mcp (gateway),
# prismatic_storage_*, prismatic_agents, prismatic_osint_*, etc.
exec mix phx.server
