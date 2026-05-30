#!/bin/bash
# Emergency Dashboard - Real-time emergency monitoring dashboard
# Usage: ./scripts/emergency/emergency-dashboard.sh [--refresh=5]

set -euo pipefail

# Configuration
REFRESH_INTERVAL="${1:-5}"
DASHBOARD_WIDTH=120

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color
BOLD='\033[1m'
DIM='\033[2m'

# Unicode symbols
CHECK="✅"
WARNING="⚠️ "
CRITICAL="🚨"
INFO="ℹ️ "
ARROW="→"

clear_screen() {
    clear
    echo -e "${CYAN}${BOLD}╔══════════════════════════════════════════════════════════════════════════════════════════════════════════════════════╗${NC}"
    echo -e "${CYAN}${BOLD}║                                    🚨 EMERGENCY MONITORING DASHBOARD 🚨                                            ║${NC}"
    echo -e "${CYAN}${BOLD}╚══════════════════════════════════════════════════════════════════════════════════════════════════════════════════════╝${NC}"
    echo ""
}

draw_separator() {
    echo -e "${DIM}$(printf '━%.0s' $(seq 1 $DASHBOARD_WIDTH))${NC}"
}

get_status_indicator() {
    local status="$1"
    case "$status" in
        "ok"|"healthy"|"running"|"pass") echo -e "${GREEN}${CHECK}${NC}" ;;
        "warning"|"degraded") echo -e "${YELLOW}${WARNING}${NC}" ;;
        "critical"|"failed"|"dead") echo -e "${RED}${CRITICAL}${NC}" ;;
        *) echo -e "${BLUE}${INFO}${NC}" ;;
    esac
}

format_metric() {
    local label="$1"
    local value="$2"
    local status="$3"
    local width="${4:-30}"

    local indicator
    indicator=$(get_status_indicator "$status")

    printf "  %-${width}s %s %s\n" "$label:" "$indicator" "$value"
}

get_guardian_status() {
    if [[ -f "/tmp/emergency-health-guardian.pid" ]]; then
        local pid
        pid=$(cat "/tmp/emergency-health-guardian.pid")
        if kill -0 "$pid" 2>/dev/null; then
            echo "running:$pid"
        else
            echo "dead:stale-pid"
        fi
    else
        echo "stopped:no-pid"
    fi
}

get_monitor_status() {
    local monitor="$1"
    local pid_file="/tmp/${monitor}-monitor.pid"

    if [[ -f "$pid_file" ]]; then
        local pid
        pid=$(cat "$pid_file")
        if kill -0 "$pid" 2>/dev/null; then
            echo "running:$pid"
        else
            echo "dead:stale-pid"
        fi
    else
        echo "stopped:no-pid"
    fi
}

get_production_health() {
    local response_time http_code health_status

    # Quick health check
    response_time=$(curl -w "%{time_total}" -s -o /dev/null -m 5 "https://prismatic-prod.fly.dev" 2>/dev/null || echo "999")
    http_code=$(curl -w "%{http_code}" -s -o /dev/null -m 5 "https://prismatic-prod.fly.dev" 2>/dev/null || echo "000")

    if [[ "$response_time" == "999" || "$http_code" == "000" ]]; then
        echo "critical:connection-failed:$response_time:$http_code"
    elif (( $(echo "$response_time > 0.5" | bc -l 2>/dev/null || echo "1") )); then
        echo "warning:slow:$response_time:$http_code"
    elif [[ "${http_code:0:1}" != "2" ]]; then
        echo "warning:http-error:$response_time:$http_code"
    else
        echo "ok:healthy:$response_time:$http_code"
    fi
}

get_integration_health() {
    local unstaged_count conflict_count divergence_count

    unstaged_count=$(git status --porcelain 2>/dev/null | wc -l || echo "0")
    conflict_count=$(git diff --name-only --diff-filter=U 2>/dev/null | wc -l || echo "0")

    local current_branch
    current_branch=$(git branch --show-current 2>/dev/null || echo "DETACHED")

    if [[ "$current_branch" != "DETACHED" && "$current_branch" != "main" ]]; then
        local ahead
        ahead=$(git rev-list --count HEAD...origin/main 2>/dev/null | cut -d$'\t' -f1 || echo "0")
        divergence_count="$ahead"
    else
        divergence_count="0"
    fi

    if (( conflict_count > 0 )); then
        echo "critical:conflicts:$unstaged_count:$conflict_count:$divergence_count"
    elif (( unstaged_count > 50 )); then
        echo "warning:high-changes:$unstaged_count:$conflict_count:$divergence_count"
    elif (( divergence_count > 20 )); then
        echo "warning:diverged:$unstaged_count:$conflict_count:$divergence_count"
    else
        echo "ok:healthy:$unstaged_count:$conflict_count:$divergence_count"
    fi
}

get_platform_health() {
    local health_score disk_usage compilation_status

    # Platform health score
    if command -v mix >/dev/null 2>&1; then
        health_score=$(mix health.score 2>/dev/null | grep "Score:" | awk '{print $2}' | cut -d'/' -f1 || echo "N/A")
    else
        health_score="N/A"
    fi

    # Disk usage
    disk_usage=$(df . | tail -1 | awk '{print $5}' | sed 's/%//' || echo "0")

    # Compilation status
    if mix compile --return-errors >/dev/null 2>&1; then
        compilation_status="ok"
    else
        compilation_status="failed"
    fi

    if [[ "$compilation_status" == "failed" ]]; then
        echo "critical:compile-failed:$health_score:$disk_usage"
    elif [[ "$health_score" != "N/A" ]] && (( $(echo "$health_score < 85" | bc -l 2>/dev/null || echo "1") )); then
        echo "warning:low-score:$health_score:$disk_usage"
    elif (( disk_usage > 90 )); then
        echo "warning:disk-full:$health_score:$disk_usage"
    else
        echo "ok:healthy:$health_score:$disk_usage"
    fi
}

get_alert_summary() {
    if [[ ! -f "/tmp/emergency-alerts.log" ]]; then
        echo "ok:no-alerts:0:0"
        return
    fi

    local total_alerts recent_alerts
    total_alerts=$(wc -l < "/tmp/emergency-alerts.log")

    # Count recent alerts (last hour)
    local cutoff_time
    cutoff_time=$(date -d "1 hour ago" -Iseconds 2>/dev/null || date -v-1H -Iseconds)
    recent_alerts=$(awk -v cutoff="$cutoff_time" '$1 > cutoff' "/tmp/emergency-alerts.log" | wc -l)

    if (( recent_alerts > 10 )); then
        echo "critical:high-volume:$total_alerts:$recent_alerts"
    elif (( recent_alerts > 5 )); then
        echo "warning:elevated:$total_alerts:$recent_alerts"
    else
        echo "ok:normal:$total_alerts:$recent_alerts"
    fi
}

display_guardian_section() {
    echo -e "${PURPLE}${BOLD}🛡️  GUARDIAN STATUS${NC}"
    draw_separator

    local guardian_status
    guardian_status=$(get_guardian_status)
    IFS=':' read -r status pid <<< "$guardian_status"

    case "$status" in
        running)
            format_metric "Emergency Guardian" "Running (PID: $pid)" "ok"
            ;;
        dead)
            format_metric "Emergency Guardian" "Dead (stale PID)" "critical"
            ;;
        stopped)
            format_metric "Emergency Guardian" "Stopped" "warning"
            ;;
    esac

    # Monitor statuses
    local int_status prod_status
    int_status=$(get_monitor_status "integration")
    prod_status=$(get_monitor_status "production")

    IFS=':' read -r int_state int_pid <<< "$int_status"
    IFS=':' read -r prod_state prod_pid <<< "$prod_status"

    case "$int_state" in
        running) format_metric "Integration Monitor" "Running (PID: $int_pid)" "ok" ;;
        dead) format_metric "Integration Monitor" "Dead (stale PID)" "critical" ;;
        stopped) format_metric "Integration Monitor" "Stopped" "warning" ;;
    esac

    case "$prod_state" in
        running) format_metric "Production Monitor" "Running (PID: $prod_pid)" "ok" ;;
        dead) format_metric "Production Monitor" "Dead (stale PID)" "critical" ;;
        stopped) format_metric "Production Monitor" "Stopped" "warning" ;;
    esac

    echo ""
}

display_production_section() {
    echo -e "${RED}${BOLD}🏥 PRODUCTION HEALTH${NC}"
    draw_separator

    local prod_health
    prod_health=$(get_production_health)
    IFS=':' read -r status condition response_time http_code <<< "$prod_health"

    case "$status" in
        ok)
            format_metric "Production Status" "Healthy (${response_time}s, HTTP $http_code)" "ok"
            ;;
        warning)
            format_metric "Production Status" "Warning: $condition (${response_time}s, HTTP $http_code)" "warning"
            ;;
        critical)
            format_metric "Production Status" "Critical: $condition" "critical"
            ;;
    esac

    # Additional production checks
    local smoke_status
    if smoke_status=$(just smoke-test production 2>/dev/null | grep -E "Passed|Failed"); then
        local passed failed
        passed=$(echo "$smoke_status" | grep -o "Passed: [0-9]*" | awk '{print $2}' || echo "0")
        failed=$(echo "$smoke_status" | grep -o "Failed: [0-9]*" | awk '{print $2}' || echo "0")

        if [[ "$failed" == "0" ]]; then
            format_metric "Smoke Tests" "$passed passed, $failed failed" "ok"
        else
            format_metric "Smoke Tests" "$passed passed, $failed failed" "warning"
        fi
    else
        format_metric "Smoke Tests" "Unable to run" "warning"
    fi

    echo ""
}

display_integration_section() {
    echo -e "${BLUE}${BOLD}🔧 INTEGRATION HEALTH${NC}"
    draw_separator

    local int_health
    int_health=$(get_integration_health)
    IFS=':' read -r status condition unstaged conflicts divergence <<< "$int_health"

    case "$status" in
        ok)
            format_metric "Integration Status" "Healthy ($unstaged unstaged, $divergence diverged)" "ok"
            ;;
        warning)
            format_metric "Integration Status" "Warning: $condition ($unstaged unstaged, $divergence diverged)" "warning"
            ;;
        critical)
            format_metric "Integration Status" "Critical: $condition ($conflicts conflicts)" "critical"
            ;;
    esac

    # Worktree info
    local active_worktrees
    active_worktrees=$(find ../prismatic-worktrees -name ".git" 2>/dev/null | wc -l || echo "0")

    if (( active_worktrees > 5 )); then
        format_metric "Active Worktrees" "$active_worktrees (high)" "warning"
    else
        format_metric "Active Worktrees" "$active_worktrees" "ok"
    fi

    local current_branch
    current_branch=$(git branch --show-current 2>/dev/null || echo "DETACHED")
    format_metric "Current Branch" "$current_branch" "ok"

    echo ""
}

display_platform_section() {
    echo -e "${GREEN}${BOLD}⚡ PLATFORM HEALTH${NC}"
    draw_separator

    local platform_health
    platform_health=$(get_platform_health)
    IFS=':' read -r status condition health_score disk_usage <<< "$platform_health"

    case "$status" in
        ok)
            format_metric "Platform Health" "Score: $health_score/100, Disk: ${disk_usage}%" "ok"
            ;;
        warning)
            format_metric "Platform Health" "Warning: $condition (Score: $health_score, Disk: ${disk_usage}%)" "warning"
            ;;
        critical)
            format_metric "Platform Health" "Critical: $condition" "critical"
            ;;
    esac

    # Service checks
    if pgrep postgres >/dev/null 2>&1; then
        format_metric "PostgreSQL" "Running" "ok"
    else
        format_metric "PostgreSQL" "Not running" "critical"
    fi

    if pgrep redis-server >/dev/null 2>&1; then
        format_metric "Redis" "Running" "ok"
    else
        format_metric "Redis" "Not running" "warning"
    fi

    echo ""
}

display_alerts_section() {
    echo -e "${YELLOW}${BOLD}🚨 ALERT SUMMARY${NC}"
    draw_separator

    local alert_summary
    alert_summary=$(get_alert_summary)
    IFS=':' read -r status condition total recent <<< "$alert_summary"

    case "$status" in
        ok)
            format_metric "Alert Status" "Normal ($total total, $recent recent)" "ok"
            ;;
        warning)
            format_metric "Alert Status" "Elevated: $condition ($total total, $recent recent)" "warning"
            ;;
        critical)
            format_metric "Alert Status" "Critical: $condition ($total total, $recent recent)" "critical"
            ;;
    esac

    # Show recent alerts if any
    if [[ -f "/tmp/emergency-alerts.log" ]] && (( recent > 0 )); then
        echo -e "${DIM}  Recent alerts:${NC}"
        tail -3 "/tmp/emergency-alerts.log" | while read -r line; do
            if [[ -n "$line" ]]; then
                local timestamp alert_text
                timestamp=$(echo "$line" | cut -d' ' -f1 | cut -d'T' -f2 | cut -d'+' -f1)
                alert_text=$(echo "$line" | cut -d' ' -f2- | cut -c1-70)
                echo -e "${DIM}    $timestamp: $alert_text${NC}"
            fi
        done
    fi

    echo ""
}

display_actions_section() {
    echo -e "${CYAN}${BOLD}🎯 QUICK ACTIONS${NC}"
    draw_separator

    echo -e "${DIM}  Emergency Commands:${NC}"
    echo "    just emergency-guardian-start     - Start monitoring"
    echo "    just emergency-guardian-stop      - Stop monitoring"
    echo "    just production-recover           - Rollback production"
    echo "    just emergency-procedures         - View procedures"
    echo ""
    echo -e "${DIM}  Monitoring Commands:${NC}"
    echo "    just production-monitor           - Monitor production"
    echo "    just integration-monitor          - Monitor integration"
    echo "    just production-status            - Check production"
    echo ""
}

main() {
    if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
        echo "Usage: $0 [refresh_interval]"
        echo ""
        echo "Emergency Dashboard - Real-time monitoring overview"
        echo "  refresh_interval: Refresh rate in seconds (default: 5)"
        echo ""
        echo "Press Ctrl+C to exit"
        exit 0
    fi

    # Set up signal handler
    trap 'echo -e "\n${GREEN}Emergency dashboard stopped${NC}"; exit 0' INT

    echo -e "${GREEN}Starting Emergency Dashboard (refresh: ${REFRESH_INTERVAL}s)${NC}"
    echo -e "${DIM}Press Ctrl+C to exit${NC}"
    echo ""

    while true; do
        clear_screen

        display_guardian_section
        display_production_section
        display_integration_section
        display_platform_section
        display_alerts_section
        display_actions_section

        echo -e "${DIM}Last updated: $(date '+%Y-%m-%d %H:%M:%S') | Refresh: ${REFRESH_INTERVAL}s | Press Ctrl+C to exit${NC}"

        sleep "$REFRESH_INTERVAL"
    done
}

main "$@"