#!/bin/bash
# Emergency Alert Processor - Processes and escalates emergency alerts
# Usage: ./scripts/emergency/emergency-alert-processor.sh [--watch] [--process-file=/tmp/emergency-alerts.log]

set -euo pipefail

# Configuration
ALERT_FILE="${1:-/tmp/emergency-alerts.log}"
WATCH_MODE="${WATCH_MODE:-false}"
ESCALATION_THRESHOLD="${ESCALATION_THRESHOLD:-5}"
CRITICAL_THRESHOLD="${CRITICAL_THRESHOLD:-10}"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
NC='\033[0m' # No Color

log() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') [ALERT-PROCESSOR] $1"
}

alert() {
    echo -e "${RED}🚨 ALERT PROCESSOR: $1${NC}"
}

critical() {
    echo -e "${RED}💥 CRITICAL ESCALATION: $1${NC}"
}

warn() {
    echo -e "${YELLOW}⚠️  ALERT PROCESSOR WARNING: $1${NC}"
}

info() {
    echo -e "${BLUE}ℹ️  ALERT PROCESSOR: $1${NC}"
}

success() {
    echo -e "${GREEN}✅ ALERT PROCESSOR: $1${NC}"
}

categorize_alert() {
    local alert_text="$1"

    case "$alert_text" in
        *"INTEGRATION ALERT"*|*"Merge conflicts"*|*"File count exceeds"*|*"Branch divergence"*)
            echo "integration"
            ;;
        *"PRODUCTION ALERT"*|*"Response time"*|*"Health endpoint"*|*"Smoke test"*)
            echo "production"
            ;;
        *"CRITICAL"*|*"Multiple critical"*|*"died"*|*"failed"*)
            echo "critical"
            ;;
        *"WARNING"*|*"High"*|*"exceeds threshold"*)
            echo "warning"
            ;;
        *)
            echo "unknown"
            ;;
    esac
}

calculate_alert_severity() {
    local category="$1"
    local alert_text="$2"

    case "$category" in
        critical)
            echo "5"
            ;;
        production)
            if [[ "$alert_text" =~ "Response time critical"|"Multiple consecutive critical" ]]; then
                echo "4"
            else
                echo "3"
            fi
            ;;
        integration)
            if [[ "$alert_text" =~ "File count exceeds"|"Branch divergence critical" ]]; then
                echo "3"
            else
                echo "2"
            fi
            ;;
        warning)
            echo "1"
            ;;
        *)
            echo "1"
            ;;
    esac
}

generate_escalation_report() {
    local total_alerts="$1"
    local critical_count="$2"
    local production_count="$3"
    local integration_count="$4"
    local timeframe="$5"

    cat << EOF

🚨 EMERGENCY ESCALATION REPORT
=============================
Timestamp: $(date -Iseconds)
Timeframe: Last $timeframe minutes
Total Alerts: $total_alerts
Critical: $critical_count
Production: $production_count
Integration: $integration_count

RECOMMENDED ACTIONS:
EOF

    if (( critical_count >= 3 )); then
        echo "🔴 IMMEDIATE: Manual intervention required"
        echo "   - Review emergency procedures: just emergency-procedures"
        echo "   - Consider production rollback: just production-recover"
    fi

    if (( production_count >= 5 )); then
        echo "🏥 PRODUCTION: Health degradation detected"
        echo "   - Monitor production: just production-monitor"
        echo "   - Check status: just production-status"
    fi

    if (( integration_count >= 3 )); then
        echo "🔧 INTEGRATION: Development workflow disrupted"
        echo "   - Monitor integration: just integration-monitor"
        echo "   - Review worktree health: just wt-doctor"
    fi

    echo ""
    echo "📚 Full procedures: docs/operations/EMERGENCY_RECOVERY_PROCEDURES.md"
    echo "========================="
}

process_alerts() {
    if [[ ! -f "$ALERT_FILE" ]]; then
        success "No alerts to process"
        return 0
    fi

    local total_alerts
    total_alerts=$(wc -l < "$ALERT_FILE")

    if (( total_alerts == 0 )); then
        success "No alerts to process"
        return 0
    fi

    info "Processing $total_alerts alerts from $ALERT_FILE"

    # Count alerts by category and timeframe
    local timeframe=60  # minutes
    local cutoff_time
    cutoff_time=$(date -d "$timeframe minutes ago" -Iseconds 2>/dev/null || date -v-${timeframe}M -Iseconds)

    local critical_count=0
    local production_count=0
    local integration_count=0
    local warning_count=0
    local recent_alerts=0

    while IFS= read -r line; do
        if [[ -z "$line" ]]; then continue; fi

        local timestamp
        local alert_text
        timestamp=$(echo "$line" | cut -d' ' -f1)
        alert_text=$(echo "$line" | cut -d' ' -f2-)

        # Check if alert is recent
        if [[ "$timestamp" > "$cutoff_time" ]]; then
            ((recent_alerts++))

            local category
            category=$(categorize_alert "$alert_text")

            case "$category" in
                critical) ((critical_count++)) ;;
                production) ((production_count++)) ;;
                integration) ((integration_count++)) ;;
                warning) ((warning_count++)) ;;
            esac

            local severity
            severity=$(calculate_alert_severity "$category" "$alert_text")

            # Log high-severity alerts
            if (( severity >= 3 )); then
                warn "High severity alert: $alert_text (severity: $severity)"
            fi
        fi
    done < "$ALERT_FILE"

    info "Recent alerts ($timeframe min): $recent_alerts total"
    info "Categories: Critical=$critical_count, Production=$production_count, Integration=$integration_count, Warning=$warning_count"

    # Escalation logic
    local needs_escalation=false

    if (( critical_count >= 2 )); then
        critical "Multiple critical alerts detected ($critical_count)"
        needs_escalation=true
    fi

    if (( recent_alerts >= CRITICAL_THRESHOLD )); then
        critical "Alert volume exceeds critical threshold ($recent_alerts >= $CRITICAL_THRESHOLD)"
        needs_escalation=true
    elif (( recent_alerts >= ESCALATION_THRESHOLD )); then
        alert "Alert volume exceeds escalation threshold ($recent_alerts >= $ESCALATION_THRESHOLD)"
        needs_escalation=true
    fi

    if [[ "$needs_escalation" == "true" ]]; then
        generate_escalation_report "$recent_alerts" "$critical_count" "$production_count" "$integration_count" "$timeframe"

        # Write escalation to dedicated file
        generate_escalation_report "$recent_alerts" "$critical_count" "$production_count" "$integration_count" "$timeframe" >> "/tmp/emergency-escalations.log"

        return 1  # Indicate escalation occurred
    else
        success "Alert levels within normal thresholds"
        return 0
    fi
}

watch_alerts() {
    info "Starting alert watch mode on $ALERT_FILE"

    local last_size=0
    if [[ -f "$ALERT_FILE" ]]; then
        last_size=$(wc -l < "$ALERT_FILE")
    fi

    while true; do
        if [[ -f "$ALERT_FILE" ]]; then
            local current_size
            current_size=$(wc -l < "$ALERT_FILE")

            if (( current_size > last_size )); then
                local new_alerts=$((current_size - last_size))
                info "New alerts detected: $new_alerts"

                # Process only if significant new alerts
                if (( new_alerts >= 3 )); then
                    process_alerts
                fi

                last_size=$current_size
            fi
        fi

        sleep 30  # Check every 30 seconds
    done
}

main() {
    case "${1:-}" in
        --help|-h)
            echo "Usage: $0 [--watch] [alert_file]"
            echo ""
            echo "Options:"
            echo "  --watch     Watch for new alerts and process continuously"
            echo "  alert_file  Path to alert file (default: /tmp/emergency-alerts.log)"
            echo ""
            echo "Environment variables:"
            echo "  ESCALATION_THRESHOLD=5   # Alerts to trigger escalation"
            echo "  CRITICAL_THRESHOLD=10    # Alerts to trigger critical escalation"
            echo "  WATCH_MODE=false         # Enable watch mode"
            exit 0
            ;;
        --watch)
            WATCH_MODE=true
            watch_alerts
            ;;
        *)
            process_alerts
            ;;
    esac
}

main "$@"