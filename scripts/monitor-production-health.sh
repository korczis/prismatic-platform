#!/bin/bash
set -euo pipefail

# Production Health Monitoring Script
# Tracks production deployment and health status

TIMESTAMP() {
    date '+%Y-%m-%d %H:%M:%S'
}

LOG() {
    echo "[$(TIMESTAMP)] $1"
}

LOGFILE="${PRISMATIC_MONITOR_LOGFILE:-/tmp/prismatic-prod-monitoring.log}"
LAST_STATE_FILE="${PRISMATIC_MONITOR_STATE_FILE:-/tmp/prismatic-prod-last-state.txt}"

# Initialize log
echo "=== PRODUCTION HEALTH MONITORING STARTED $(TIMESTAMP) ===" >> "$LOGFILE"

# Function to extract machine states from fly status.
# A failed `fly status`, or output with no machine rows (grep exits 1), made the
# pipeline fail under pipefail, and `CURRENT_MACHINES=$(get_machine_states)`
# then aborted the monitor under `set -e` before it logged anything (#2109).
# A fly failure is reported as a state; awk selects the rows without failing
# on zero matches.
get_machine_states() {
    local status_out
    if ! status_out=$(fly status --app prismatic-prod 2>/dev/null); then
        echo "FLY_STATUS_UNAVAILABLE"
        return 0
    fi
    printf '%s\n' "$status_out" \
        | awk '/^app/ {print $2":"$3":"$5":"$6" "$7" "$8" "$9" "$10}' | sort
}

# Function to check health endpoint.
# `local result=$(curl ...)` made `$?` the status of `local` (always 0), so a
# timeout or connection error was reported as HTTP_SUCCESS (#2109).
# curl exits 0 on any HTTP response, a 503 included, so the status code is read
# with -w and only a 2xx/3xx counts as success.
check_health_endpoint() {
    local timeout_code=28
    local http_code
    local exit_code=0
    http_code=$(curl -I -s -o /dev/null -w '%{http_code}' \
        https://prismatic-platform.com/health/live \
        --connect-timeout 5 --max-time 10 2>/dev/null) || exit_code=$?

    if [ $exit_code -eq $timeout_code ]; then
        echo "HTTP_TIMEOUT"
    elif [ $exit_code -ne 0 ]; then
        echo "HTTP_ERROR:$exit_code"
    elif [[ "$http_code" =~ ^[23][0-9][0-9]$ ]]; then
        echo "HTTP_SUCCESS"
    else
        echo "HTTP_STATUS:${http_code:-none}"
    fi
}

# True when the argument holds machine rows. FLY_STATUS_UNAVAILABLE and an empty
# listing describe a state that was not observed, so the version and started
# checks below must not report it as aligned or started.
machines_observed() {
    [ -n "$1" ] && [ "$1" != "FLY_STATUS_UNAVAILABLE" ]
}

LOG "Starting continuous monitoring (60s intervals)..."
LOG "Current status:"

# Get initial state
CURRENT_MACHINES=$(get_machine_states)
CURRENT_HEALTH=$(check_health_endpoint)

LOG "Machines: $CURRENT_MACHINES"
LOG "Health endpoint: $CURRENT_HEALTH"

echo "$CURRENT_MACHINES|$CURRENT_HEALTH" > "$LAST_STATE_FILE"

# Main monitoring loop
while true; do
    sleep 60

    NEW_MACHINES=$(get_machine_states)
    NEW_HEALTH=$(check_health_endpoint)
    LAST_STATE=$(cat "$LAST_STATE_FILE" 2>/dev/null || echo "")

    if [ "$NEW_MACHINES|$NEW_HEALTH" != "$LAST_STATE" ]; then
        LOG "STATE CHANGE DETECTED!"
        LOG "Previous machines: $(echo $LAST_STATE | cut -d'|' -f1)"
        LOG "New machines: $NEW_MACHINES"
        LOG "Previous health: $(echo $LAST_STATE | cut -d'|' -f2)"
        LOG "New health: $NEW_HEALTH"

        # A lost fly status is still a state change and is logged above; only
        # the checks that describe the machines are skipped for it.
        if ! machines_observed "$NEW_MACHINES"; then
            LOG "⚠️  MACHINE STATE UNKNOWN: ${NEW_MACHINES:-no machines listed}"
        else
            # Check for improvements
            if echo "$NEW_MACHINES" | grep -q "warning" \
                && ! echo "$NEW_MACHINES" | grep -q "critical"; then
                LOG "🎉 HEALTH IMPROVEMENT: All machines showing warning or better!"
            fi

            # Check for version alignment
            VERSIONS=$(echo "$NEW_MACHINES" | cut -d':' -f2 | sort -u | wc -l)
            if [ "$VERSIONS" -eq 1 ]; then
                VERSION=$(echo "$NEW_MACHINES" | cut -d':' -f2 | head -1)
                LOG "✅ VERSION ALIGNMENT: All machines at version $VERSION"
            fi

            # Check for started state
            if echo "$NEW_MACHINES" | grep -q "started" \
                && ! echo "$NEW_MACHINES" | grep -v "started" | grep -E "^app"; then
                LOG "✅ ALL MACHINES STARTED"
            fi
        fi

        # Check for health endpoint success
        if [ "$NEW_HEALTH" = "HTTP_SUCCESS" ]; then
            LOG "🎉 HEALTH ENDPOINT RESPONDING!"
        fi

        echo "$NEW_MACHINES|$NEW_HEALTH" > "$LAST_STATE_FILE"

        # Also log to main log file
        {
            echo "[$(TIMESTAMP)] STATE CHANGE:"
            echo "  Machines: $NEW_MACHINES"
            echo "  Health: $NEW_HEALTH"
        } >> "$LOGFILE"
    else
        # Quiet periodic check - just log timestamp every 10 minutes
        if [ $(($(date +%s) % 600)) -lt 60 ]; then
            LOG "Monitoring... (no changes)"
        fi
    fi
done