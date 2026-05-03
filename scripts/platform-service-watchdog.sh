#!/bin/bash
#
# platform-service-watchdog.sh — external health monitor for prismatic platform
# launchd service. Polls /api/mcp/health every N seconds; if N consecutive
# polls fail, sends SIGTERM to the BEAM (launchd KeepAlive=true then restarts).
#
# Why a separate watchdog:
#   launchd KeepAlive only triggers on PROCESS exit. A hung BEAM (livelocked,
#   blocked on a deadlock, GC death-spiral) keeps the process alive but the
#   HTTP endpoint stops responding. Watchdog catches this case.
#
# Install as separate LaunchAgent (com.prismatic.platform.watchdog.plist) OR
# as a cron entry. NOT REQUIRED for basic install — the main service KeepAlive
# handles 95% of failure modes.
#
# Usage:
#   ./scripts/platform-service-watchdog.sh                 # foreground
#   ./scripts/platform-service-watchdog.sh --check-once    # single probe + exit
#
# Exit codes:
#   0  — health OK at exit (or watchdog SIGINT/SIGTERM)
#   1  — health FAILED N times consecutively (BEAM signaled, watchdog continues)

set -uo pipefail

readonly HEALTH_URL="${HEALTH_URL:-http://localhost:4000/api/mcp/health}"
readonly POLL_INTERVAL="${POLL_INTERVAL:-60}"        # seconds between polls
readonly MAX_FAILURES="${MAX_FAILURES:-3}"           # consecutive failures before SIGTERM
readonly TIMEOUT="${TIMEOUT:-10}"                    # curl timeout per poll
readonly SERVICE_LABEL="${SERVICE_LABEL:-com.prismatic.platform}"

failures=0

probe() {
  local code
  code=$(curl -sS -o /dev/null -w '%{http_code}' --max-time "$TIMEOUT" "$HEALTH_URL" 2>/dev/null || echo "000")
  echo "$code"
}

if [[ "${1:-}" == "--check-once" ]]; then
  code=$(probe)
  if [[ "$code" == "200" ]]; then
    echo "OK $code $HEALTH_URL"
    exit 0
  else
    echo "FAIL $code $HEALTH_URL"
    exit 1
  fi
fi

echo "[watchdog] $(date '+%Y-%m-%d %H:%M:%S') Starting health monitor"
echo "[watchdog] HEALTH_URL=$HEALTH_URL POLL=${POLL_INTERVAL}s MAX_FAIL=$MAX_FAILURES"

trap 'echo "[watchdog] received signal, exiting"; exit 0' INT TERM

while true; do
  code=$(probe)
  if [[ "$code" == "200" ]]; then
    if (( failures > 0 )); then
      echo "[watchdog] $(date '+%H:%M:%S') RECOVERED (was $failures failures)"
    fi
    failures=0
  else
    failures=$((failures + 1))
    echo "[watchdog] $(date '+%H:%M:%S') health probe failed: $code (failure $failures/$MAX_FAILURES)"
    if (( failures >= MAX_FAILURES )); then
      echo "[watchdog] $(date '+%H:%M:%S') KICKING service via launchctl kickstart -k"
      launchctl kickstart -k "gui/$UID/$SERVICE_LABEL" 2>&1 || true
      failures=0
      sleep 30   # give BEAM cold start time before resuming polls
    fi
  fi
  sleep "$POLL_INTERVAL"
done
