#!/bin/sh
# LAB ONLY — Prismatic-SHAPED fake worker.
# Mimics the operational shape of a future Prismatic Oban worker release:
#  - consumes secrets from env (rendered by Nomad template from Vault)
#  - emits single-line JSON structured logs (shape per docs/architecture/logger-observability.md)
#  - maintains a heartbeat health file (stand-in for GET /api/v1/health)
#  - drains gracefully on SIGTERM/SIGINT (stand-in for Oban queue drain)
# It NEVER prints secret values — only asserts key presence by NAME.

MODE="${FAKE_WORKER_MODE:-service}"
ITEMS="${FAKE_WORKER_ITEMS:-5}"
QUEUE="${FAKE_WORKER_QUEUE:-extraction}"
WORKER_ID="fake-worker-$$"
HEALTH_FILE="${NOMAD_ALLOC_DIR:-/tmp}/data/health.json"
mkdir -p "$(dirname "$HEALTH_FILE")"

log() { # level event msg
  printf '{"ts":"%s","level":"%s","event":"%s","msg":"%s","worker_id":"%s","queue":"%s","mode":"%s"}\n' \
    "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$1" "$2" "$3" "$WORKER_ID" "$QUEUE" "$MODE"
}

heartbeat() {
  printf '{"status":"healthy","ts":"%s","worker_id":"%s"}\n' \
    "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$WORKER_ID" > "$HEALTH_FILE"
}

# --- secret presence check (names only, never values) ---
missing=""
for key in WORKER_QUEUE_TOKEN DATABASE_URL REDIS_URL OLLAMA_BASE_URL; do
  eval "val=\${$key:-}"
  [ -n "$val" ] || missing="$missing $key"
done
if [ -n "$missing" ]; then
  log error secrets_missing "missing env keys:$missing"
  exit 1
fi
log info startup "worker started; secret env keys present: WORKER_QUEUE_TOKEN DATABASE_URL REDIS_URL OLLAMA_BASE_URL"

# --- graceful shutdown (Oban drain stand-in) ---
SHUTDOWN=0
on_term() {
  SHUTDOWN=1
  log info shutdown_requested "signal received, draining"
}
trap on_term TERM INT

process_item() { # i
  log info item_processed "fake item $1/$ITEMS processed"
}

heartbeat
if [ "$MODE" = "batch" ]; then
  i=1
  while [ "$i" -le "$ITEMS" ] && [ "$SHUTDOWN" -eq 0 ]; do
    process_item "$i"; heartbeat; sleep 1; i=$((i+1))
  done
  log info shutdown_complete "batch drained ($((i-1)) items), exiting 0"
  exit 0
else
  i=1
  while [ "$SHUTDOWN" -eq 0 ]; do
    process_item "$i"; heartbeat; i=$((i+1)); sleep 2 &
    wait $! 2>/dev/null   # sleep in bg + wait so the TERM trap fires immediately
  done
  log info shutdown_complete "service drained gracefully, exiting 0"
  exit 0
fi
