#!/bin/bash
set -euo pipefail

# Production Status Monitor
# Continuous monitoring of Prismatic production infrastructure

MONITOR_INTERVAL=60  # seconds
LOG_FILE="/tmp/prismatic-production-monitor.log"

log_with_timestamp() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

check_website() {
    local status
    status=$(curl -s -o /dev/null -w "%{http_code}" https://prismatic-platform.com/ --connect-timeout 10 --max-time 15 2>/dev/null)

    if [ "$status" = "200" ]; then
        log_with_timestamp "✅ WEBSITE: RECOVERED - HTTP $status"
        return 0
    elif [ "$status" = "503" ]; then
        log_with_timestamp "🔴 WEBSITE: Still down - HTTP $status"
        return 1
    else
        log_with_timestamp "🔴 WEBSITE: Connection failed/timeout"
        return 1
    fi
}

check_fly_status() {
    local machines_status
    machines_status=$(fly status --app prismatic-prod 2>/dev/null | grep -c "started")

    if [ "$machines_status" -ge 1 ]; then
        log_with_timestamp "📊 FLY: $machines_status machine(s) running"
    else
        log_with_timestamp "🔴 FLY: No machines started"
    fi
}

check_network() {
    if ping -c 1 google.com >/dev/null 2>&1; then
        log_with_timestamp "🌐 NETWORK: Connected"
        return 0
    else
        log_with_timestamp "🔴 NETWORK: Disconnected"
        return 1
    fi
}

check_gitlab() {
    if curl -s -I gitlab.com --connect-timeout 5 | grep -q "HTTP/1.1"; then
        log_with_timestamp "🦊 GITLAB: Reachable"
        return 0
    else
        log_with_timestamp "🔴 GITLAB: Unreachable"
        return 1
    fi
}

# check_error_logs() was removed: it grepped Fly logs for "ai_drift_db_config",
# a probe for one specific 2026-05-30 incident tied to the now-retired ai_drift
# app/DB. The app, its config, and that log string are gone, so the probe could
# never fire again. The rest of this monitoring loop (website/fly/network/gitlab
# checks) is generic and still useful, so only this probe was removed.

main() {
    log_with_timestamp "🚀 PRODUCTION MONITOR STARTED - Interval: ${MONITOR_INTERVAL}s"

    while true; do
        log_with_timestamp "--- MONITOR CYCLE ---"

        # Check website status
        if check_website; then
            log_with_timestamp "🎉 RECOVERY DETECTED! Website is responding!"
            # Could trigger notification here
        fi

        # Check infrastructure
        check_fly_status
        check_network
        check_gitlab

        # Check for network recovery to trigger deployment
        if check_network && check_gitlab; then
            log_with_timestamp "🔧 RECOVERY PATH: Network + GitLab available for deployment"
        fi

        log_with_timestamp "--- CYCLE COMPLETE ---"
        echo "" >> "$LOG_FILE"

        sleep "$MONITOR_INTERVAL"
    done
}

# Handle Ctrl+C gracefully
trap 'log_with_timestamp "🛑 MONITOR STOPPED"; exit 0' INT

main "$@"