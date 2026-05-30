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

LOGFILE="/tmp/prismatic-prod-monitoring.log"
LAST_STATE_FILE="/tmp/prismatic-prod-last-state.txt"

# Initialize log
echo "=== PRODUCTION HEALTH MONITORING STARTED $(TIMESTAMP) ===" >> "$LOGFILE"

# Function to extract machine states from fly status
get_machine_states() {
    fly status --app prismatic-prod 2>/dev/null | grep -E "^app" | awk '{print $2":"$3":"$5":"$6" "$7" "$8" "$9" "$10}' | sort
}

# Function to check health endpoint
check_health_endpoint() {
    local timeout_code=28
    local result=$(curl -I https://prismatic-platform.com/health/live --connect-timeout 5 --max-time 10 2>&1)
    local exit_code=$?

    if [ $exit_code -eq 0 ]; then
        echo "HTTP_SUCCESS"
    elif [ $exit_code -eq $timeout_code ]; then
        echo "HTTP_TIMEOUT"
    else
        echo "HTTP_ERROR:$exit_code"
    fi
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

        # Check for improvements
        if echo "$NEW_MACHINES" | grep -q "warning" && ! echo "$NEW_MACHINES" | grep -q "critical"; then
            LOG "🎉 HEALTH IMPROVEMENT: All machines showing warning or better!"
        fi

        # Check for version alignment
        VERSIONS=$(echo "$NEW_MACHINES" | cut -d':' -f2 | sort -u | wc -l)
        if [ "$VERSIONS" -eq 1 ]; then
            VERSION=$(echo "$NEW_MACHINES" | cut -d':' -f2 | head -1)
            LOG "✅ VERSION ALIGNMENT: All machines at version $VERSION"
        fi

        # Check for started state
        if echo "$NEW_MACHINES" | grep -q "started" && ! echo "$NEW_MACHINES" | grep -v "started" | grep -E "^app"; then
            LOG "✅ ALL MACHINES STARTED"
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