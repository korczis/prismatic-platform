#!/usr/bin/env bash
# safe-zola-serve.sh — bounded local-preview wrapper.
#
# 🇨🇿 Záměr: zola serve pro lokální vývoj. Hlídáme jediné běžící instance,
#            explicitní port, čistý cleanup při Ctrl+C, žádné zombie procesy.
#            NEPOUŽÍVAT v automation/CI/deploy — to je striktně build-only.
#
# Usage:
#   sites/promo/scripts/safe-zola-serve.sh                  # default port 1111
#   PORT=8787 sites/promo/scripts/safe-zola-serve.sh
#   FORCE=1 sites/promo/scripts/safe-zola-serve.sh           # kill stale repo zola first
#
# Environment:
#   PORT              Port to bind. Default: 1111 (Zola default).
#   INTERFACE         Bind address. Default: 127.0.0.1.
#   FORCE             1 = kill stale repo-local Zola before starting. Default: 0 (refuse).
#   ZOLA_TIMEOUT_SEC  Optional max session duration (0 = unlimited). Default: 0.
#
# Exit codes:
#   0   clean shutdown
#   2   stale repo-local Zola active and FORCE != 1
#   3   port already in use

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROMO_DIR="$(dirname "$SCRIPT_DIR")"
REPO_ROOT="$(cd "$PROMO_DIR/../.." && pwd)"

PORT="${PORT:-1111}"
INTERFACE="${INTERFACE:-127.0.0.1}"
FORCE="${FORCE:-0}"
ZOLA_TIMEOUT_SEC="${ZOLA_TIMEOUT_SEC:-0}"

log() { echo "[safe-zola-serve] $*" >&2; }
die() { local code="$1"; shift; echo "[safe-zola-serve] FATAL: $*" >&2; exit "$code"; }

ZOLA_PID=""

cleanup() {
    local exit_code=$?
    if [[ -n "$ZOLA_PID" ]] && kill -0 "$ZOLA_PID" 2>/dev/null; then
        log "Cleanup: terminating zola pid=$ZOLA_PID (TERM)"
        kill -TERM "$ZOLA_PID" 2>/dev/null || true
        for _ in 1 2 3 4 5; do
            kill -0 "$ZOLA_PID" 2>/dev/null || break
            sleep 1
        done
        if kill -0 "$ZOLA_PID" 2>/dev/null; then
            log "Cleanup: KILL"
            kill -KILL "$ZOLA_PID" 2>/dev/null || true
        fi
        wait "$ZOLA_PID" 2>/dev/null || true
    fi
    return "$exit_code"
}
trap cleanup EXIT INT TERM HUP

# Repo-scoped stale-process detection (mirrors safe-zola-build.sh)
list_repo_local_zola_pids() {
    local pids=""
    local all_pids
    all_pids="$(pgrep -x zola 2>/dev/null || true)"
    [[ -z "$all_pids" ]] && { echo ""; return 0; }
    for pid in $all_pids; do
        local cwd=""
        if [[ -r "/proc/$pid/cwd" ]]; then
            cwd="$(readlink "/proc/$pid/cwd" 2>/dev/null || true)"
        elif command -v lsof >/dev/null 2>&1; then
            cwd="$(lsof -a -p "$pid" -d cwd -Fn 2>/dev/null | awk '/^n/{print substr($0,2)}' | head -1)"
        fi
        [[ -n "$cwd" && "$cwd" == "$REPO_ROOT"* ]] && pids+="$pid "
    done
    echo "$pids" | sed 's/[[:space:]]*$//'
}

check_port_free() {
    if command -v lsof >/dev/null 2>&1; then
        if lsof -nP -iTCP:"$PORT" -sTCP:LISTEN 2>/dev/null | grep -q .; then
            die 3 "port $PORT already in use — choose another via PORT=N"
        fi
    fi
}

main() {
    local stale
    stale="$(list_repo_local_zola_pids)"
    if [[ -n "$stale" ]]; then
        if [[ "$FORCE" != "1" ]]; then
            die 2 "stale repo-local zola process(es) active: $stale (use FORCE=1 to kill)"
        fi
        log "FORCE=1 — killing stale: $stale"
        for pid in $stale; do kill -TERM "$pid" 2>/dev/null || true; done
        sleep 2
        for pid in $stale; do kill -0 "$pid" 2>/dev/null && kill -KILL "$pid" 2>/dev/null || true; done
    fi

    check_port_free

    cd "$PROMO_DIR"
    log "Starting zola serve on $INTERFACE:$PORT (Ctrl+C to stop)"
    log "Cleanup on exit is automatic via trap."

    zola serve --interface "$INTERFACE" --port "$PORT" &
    ZOLA_PID=$!

    if [[ "$ZOLA_TIMEOUT_SEC" -gt 0 ]]; then
        log "Watchdog: will terminate after ${ZOLA_TIMEOUT_SEC}s"
        (
            sleep "$ZOLA_TIMEOUT_SEC"
            if kill -0 "$ZOLA_PID" 2>/dev/null; then
                log "Watchdog: timeout — terminating"
                kill -TERM "$ZOLA_PID" 2>/dev/null || true
            fi
        ) &
    fi

    wait "$ZOLA_PID" || true
    ZOLA_PID=""
    log "zola serve exited"
}

case "${1:-}" in
    -h|--help) sed -n '2,30p' "$0"; exit 0 ;;
    *) main "$@" ;;
esac
