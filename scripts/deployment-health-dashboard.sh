#!/usr/bin/env bash
set -euo pipefail
# =============================================================================
# PRISMATIC PLATFORM - DEPLOYMENT HEALTH DASHBOARD
# =============================================================================
# Real-time deployment health monitoring dashboard
#
# ARCHER SUPREME PROTOCOL - Live deployment status visualization
#
# Features:
#   - Real-time traffic metrics
#   - WebSocket connection status
#   - Performance graphs (ASCII)
#   - Alert notifications
#   - Rollback readiness indicator
#   - Live deployment progress
#
# Usage:
#   ./scripts/deployment-health-dashboard.sh
#   ./scripts/deployment-health-dashboard.sh --production-url https://custom-url.com
#
# =============================================================================

set -Eeuo pipefail

# =============================================================================
# Configuration
# =============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# Default URLs (use environment variables for production)
FLY_APP_NAME="${FLY_APP_NAME:-prismatic-prod}"
PRODUCTION_URL="${PRODUCTION_URL:-https://${FLY_APP_NAME}.fly.dev}"
API_URL="${API_URL:-https://${FLY_APP_NAME}.fly.dev:4004}"

# Dashboard configuration
REFRESH_INTERVAL="${REFRESH_INTERVAL:-2}"        # Dashboard refresh rate (seconds)
METRICS_HISTORY="${METRICS_HISTORY:-60}"         # Keep 60 data points
GRAPH_WIDTH="${GRAPH_WIDTH:-50}"                 # ASCII graph width
ALERT_THRESHOLD_ERROR_RATE="${ALERT_THRESHOLD_ERROR_RATE:-5}"  # Alert if error rate > 5%
ALERT_THRESHOLD_RESPONSE_TIME="${ALERT_THRESHOLD_RESPONSE_TIME:-2000}"  # Alert if response > 2s

# Data storage
RESULTS_DIR="${PROJECT_ROOT}/.deploy-checkpoints"
DASHBOARD_DATA="${RESULTS_DIR}/dashboard-data.json"
ALERTS_FILE="${RESULTS_DIR}/active-alerts.json"

# =============================================================================
# Color and Display Configuration
# =============================================================================

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
PURPLE='\033[0;35m'
WHITE='\033[1;37m'
BOLD='\033[1m'
DIM='\033[2m'
NC='\033[0m'

# Unicode characters for better display
CHECK_MARK="✅"
CROSS_MARK="❌"
WARNING_MARK="⚠️"
INFO_MARK="ℹ️"
ROCKET="🚀"
GRAPH_CHAR="█"
LIGHT_GRAPH_CHAR="▄"

# =============================================================================
# Data Collection Functions
# =============================================================================

collect_metrics() {
    local timestamp=$(date +%s)
    local response_time=0
    local http_code="000"
    local api_response_time=0
    local api_code="000"

    # Test main application
    if command -v curl >/dev/null 2>&1; then
        local start_time=$(date +%s%3N)
        http_code=$(timeout 10 curl -s -o /dev/null -w "%{http_code}" "$PRODUCTION_URL/health" 2>/dev/null || echo "000")
        local end_time=$(date +%s%3N)
        response_time=$((end_time - start_time))

        # Test API
        local api_start_time=$(date +%s%3N)
        api_code=$(timeout 10 curl -s -o /dev/null -w "%{http_code}" "$API_URL/api/v1/health" 2>/dev/null || echo "000")
        local api_end_time=$(date +%s%3N)
        api_response_time=$((api_end_time - api_start_time))
    fi

    # Collect system metrics
    local load_avg=""
    local memory_usage=""
    local disk_usage=""

    if command -v uptime >/dev/null 2>&1; then
        load_avg=$(uptime | awk -F'load average:' '{print $2}' | awk '{print $1}' | sed 's/,//')
    fi

    if command -v free >/dev/null 2>&1; then
        memory_usage=$(free | grep Mem | awk '{printf "%.1f", ($3/$2) * 100.0}')
    elif command -v vm_stat >/dev/null 2>&1; then
        # macOS memory calculation
        local page_size=$(vm_stat | grep "page size" | awk '{print $8}')
        local pages_free=$(vm_stat | grep "Pages free" | awk '{print $3}' | sed 's/\.//')
        local pages_active=$(vm_stat | grep "Pages active" | awk '{print $3}' | sed 's/\.//')
        local pages_inactive=$(vm_stat | grep "Pages inactive" | awk '{print $3}' | sed 's/\.//')
        local pages_wired=$(vm_stat | grep "Pages wired down" | awk '{print $4}' | sed 's/\.//')

        if [ -n "$page_size" ] && [ -n "$pages_free" ]; then
            local total_pages=$((pages_free + pages_active + pages_inactive + pages_wired))
            local used_pages=$((pages_active + pages_inactive + pages_wired))
            memory_usage=$(echo "scale=1; $used_pages * 100 / $total_pages" | bc -l 2>/dev/null || echo "0")
        fi
    fi

    if command -v df >/dev/null 2>&1; then
        disk_usage=$(df / | tail -1 | awk '{print $5}' | sed 's/%//')
    fi

    # Create metrics JSON
    local metrics=$(cat <<EOF
{
  "timestamp": $timestamp,
  "main_app": {
    "response_time": $response_time,
    "http_code": "$http_code",
    "status": $([ "$http_code" = "200" ] && echo "true" || echo "false")
  },
  "api": {
    "response_time": $api_response_time,
    "http_code": "$api_code",
    "status": $([ "$api_code" = "200" ] && echo "true" || echo "false")
  },
  "system": {
    "load_average": "${load_avg:-0}",
    "memory_usage": "${memory_usage:-0}",
    "disk_usage": "${disk_usage:-0}"
  }
}
EOF
)

    # Append to dashboard data
    echo "$metrics" >> "$DASHBOARD_DATA"

    # Keep only recent metrics (last N entries)
    if [ -f "$DASHBOARD_DATA" ] && [ "$(wc -l < "$DASHBOARD_DATA")" -gt "$METRICS_HISTORY" ]; then
        tail -n "$METRICS_HISTORY" "$DASHBOARD_DATA" > "${DASHBOARD_DATA}.tmp"
        mv "${DASHBOARD_DATA}.tmp" "$DASHBOARD_DATA"
    fi
}

# =============================================================================
# Alert System
# =============================================================================

check_alerts() {
    local current_metrics=""
    if [ -f "$DASHBOARD_DATA" ]; then
        current_metrics=$(tail -n 1 "$DASHBOARD_DATA" 2>/dev/null || echo '{}')
    else
        current_metrics='{}'
    fi

    local alerts=()
    local timestamp=$(date +%s)

    # Check response time alerts
    local main_response_time=$(echo "$current_metrics" | jq -r '.main_app.response_time // 0' 2>/dev/null || echo "0")
    local api_response_time=$(echo "$current_metrics" | jq -r '.api.response_time // 0' 2>/dev/null || echo "0")

    if [ "$main_response_time" -gt "$ALERT_THRESHOLD_RESPONSE_TIME" ]; then
        alerts+=("{\"type\":\"performance\",\"severity\":\"warning\",\"message\":\"Main app response time: ${main_response_time}ms\",\"timestamp\":$timestamp}")
    fi

    if [ "$api_response_time" -gt "$ALERT_THRESHOLD_RESPONSE_TIME" ]; then
        alerts+=("{\"type\":\"performance\",\"severity\":\"warning\",\"message\":\"API response time: ${api_response_time}ms\",\"timestamp\":$timestamp}")
    fi

    # Check service status alerts
    local main_status=$(echo "$current_metrics" | jq -r '.main_app.status // false' 2>/dev/null || echo "false")
    local api_status=$(echo "$current_metrics" | jq -r '.api.status // false' 2>/dev/null || echo "false")

    if [ "$main_status" = "false" ]; then
        alerts+=("{\"type\":\"service\",\"severity\":\"critical\",\"message\":\"Main application not responding\",\"timestamp\":$timestamp}")
    fi

    if [ "$api_status" = "false" ]; then
        alerts+=("{\"type\":\"service\",\"severity\":\"critical\",\"message\":\"API not responding\",\"timestamp\":$timestamp}")
    fi

    # Check system resource alerts
    local memory_usage=$(echo "$current_metrics" | jq -r '.system.memory_usage // 0' 2>/dev/null || echo "0")
    local disk_usage=$(echo "$current_metrics" | jq -r '.system.disk_usage // 0' 2>/dev/null || echo "0")

    if [ "$(echo "$memory_usage > 90" | bc -l 2>/dev/null || echo "0")" -eq 1 ]; then
        alerts+=("{\"type\":\"resource\",\"severity\":\"warning\",\"message\":\"High memory usage: ${memory_usage}%\",\"timestamp\":$timestamp}")
    fi

    if [ "$disk_usage" -gt 90 ]; then
        alerts+=("{\"type\":\"resource\",\"severity\":\"warning\",\"message\":\"High disk usage: ${disk_usage}%\",\"timestamp\":$timestamp}")
    fi

    # Save alerts
    if [ ${#alerts[@]} -gt 0 ]; then
        printf '%s\n' "${alerts[@]}" > "$ALERTS_FILE"
    else
        echo "[]" > "$ALERTS_FILE"
    fi
}

# =============================================================================
# ASCII Graph Generation
# =============================================================================

generate_ascii_graph() {
    local metric_name="$1"
    local max_value="${2:-100}"

    if [ ! -f "$DASHBOARD_DATA" ]; then
        printf "%*s" $GRAPH_WIDTH " "
        return
    fi

    # Extract last N values for the metric
    local values=()
    while IFS= read -r line; do
        if [ -n "$line" ]; then
            local value=$(echo "$line" | jq -r ".$metric_name // 0" 2>/dev/null || echo "0")
            values+=("$value")
        fi
    done < <(tail -n $GRAPH_WIDTH "$DASHBOARD_DATA" 2>/dev/null || true)

    # Generate ASCII graph
    local graph=""
    local max_height=8

    for value in "${values[@]}"; do
        local height=0
        if [ "$value" -gt 0 ] && [ "$max_value" -gt 0 ]; then
            height=$(echo "scale=0; $value * $max_height / $max_value" | bc -l 2>/dev/null || echo "0")
            if [ "$height" -gt $max_height ]; then height=$max_height; fi
        fi

        if [ "$height" -ge 4 ]; then
            graph+="${GRAPH_CHAR}"
        elif [ "$height" -ge 2 ]; then
            graph+="${LIGHT_GRAPH_CHAR}"
        else
            graph+="."
        fi
    done

    printf "%-${GRAPH_WIDTH}s" "$graph"
}

# =============================================================================
# Dashboard Display
# =============================================================================

display_header() {
    clear
    echo -e "${CYAN}${BOLD}════════════════════════════════════════════════════════════════════════════════${NC}"
    echo -e "${CYAN}${BOLD}                    PRISMATIC PLATFORM - DEPLOYMENT HEALTH DASHBOARD             ${NC}"
    echo -e "${CYAN}${BOLD}════════════════════════════════════════════════════════════════════════════════${NC}"
    echo ""
    echo -e "${WHITE}Production: ${PRODUCTION_URL}${NC}"
    echo -e "${WHITE}API:        ${API_URL}${NC}"
    echo -e "${WHITE}Updated:    $(date '+%Y-%m-%d %H:%M:%S')${NC}"
    echo ""
}

display_service_status() {
    echo -e "${BOLD}📊 SERVICE STATUS${NC}"
    echo "─────────────────────────────────────────────────────────────────"

    local current_metrics=""
    if [ -f "$DASHBOARD_DATA" ]; then
        current_metrics=$(tail -n 1 "$DASHBOARD_DATA" 2>/dev/null || echo '{}')
    else
        current_metrics='{}'
    fi

    # Main application status
    local main_status=$(echo "$current_metrics" | jq -r '.main_app.status // false' 2>/dev/null || echo "false")
    local main_response_time=$(echo "$current_metrics" | jq -r '.main_app.response_time // 0' 2>/dev/null || echo "0")
    local main_http_code=$(echo "$current_metrics" | jq -r '.main_app.http_code // "000"' 2>/dev/null || echo "000")

    if [ "$main_status" = "true" ]; then
        echo -e "  ${CHECK_MARK} Main Application    ${GREEN}HEALTHY${NC}     Response: ${main_response_time}ms (HTTP $main_http_code)"
    else
        echo -e "  ${CROSS_MARK} Main Application    ${RED}UNHEALTHY${NC}   Response: ${main_response_time}ms (HTTP $main_http_code)"
    fi

    # API status
    local api_status=$(echo "$current_metrics" | jq -r '.api.status // false' 2>/dev/null || echo "false")
    local api_response_time=$(echo "$current_metrics" | jq -r '.api.response_time // 0' 2>/dev/null || echo "0")
    local api_http_code=$(echo "$current_metrics" | jq -r '.api.http_code // "000"' 2>/dev/null || echo "000")

    if [ "$api_status" = "true" ]; then
        echo -e "  ${CHECK_MARK} API Service         ${GREEN}HEALTHY${NC}     Response: ${api_response_time}ms (HTTP $api_http_code)"
    else
        echo -e "  ${CROSS_MARK} API Service         ${RED}UNHEALTHY${NC}   Response: ${api_response_time}ms (HTTP $api_http_code)"
    fi

    echo ""
}

display_performance_graphs() {
    echo -e "${BOLD}📈 PERFORMANCE TRENDS${NC}"
    echo "─────────────────────────────────────────────────────────────────"

    # Response time graph
    echo -e "  Main App Response Time (ms):"
    echo -n "  "
    generate_ascii_graph ".main_app.response_time" 3000
    echo ""

    echo -e "  API Response Time (ms):"
    echo -n "  "
    generate_ascii_graph ".api.response_time" 3000
    echo ""

    # System metrics graphs
    echo -e "  Memory Usage (%):"
    echo -n "  "
    generate_ascii_graph ".system.memory_usage" 100
    echo ""

    echo ""
}

display_system_metrics() {
    echo -e "${BOLD}💻 SYSTEM METRICS${NC}"
    echo "─────────────────────────────────────────────────────────────────"

    local current_metrics=""
    if [ -f "$DASHBOARD_DATA" ]; then
        current_metrics=$(tail -n 1 "$DASHBOARD_DATA" 2>/dev/null || echo '{}')
    else
        current_metrics='{}'
    fi

    local load_avg=$(echo "$current_metrics" | jq -r '.system.load_average // "0"' 2>/dev/null || echo "0")
    local memory_usage=$(echo "$current_metrics" | jq -r '.system.memory_usage // "0"' 2>/dev/null || echo "0")
    local disk_usage=$(echo "$current_metrics" | jq -r '.system.disk_usage // "0"' 2>/dev/null || echo "0")

    echo "  Load Average:   $load_avg"
    echo "  Memory Usage:   ${memory_usage}%"
    echo "  Disk Usage:     ${disk_usage}%"
    echo ""
}

display_alerts() {
    echo -e "${BOLD}🚨 ACTIVE ALERTS${NC}"
    echo "─────────────────────────────────────────────────────────────────"

    if [ ! -f "$ALERTS_FILE" ]; then
        echo "  ${CHECK_MARK} No active alerts"
        echo ""
        return
    fi

    local alert_count=0
    while IFS= read -r line; do
        if [ -n "$line" ] && [ "$line" != "[]" ]; then
            local severity=$(echo "$line" | jq -r '.severity // "info"' 2>/dev/null || echo "info")
            local message=$(echo "$line" | jq -r '.message // "Unknown alert"' 2>/dev/null || echo "Unknown alert")
            local alert_time=$(echo "$line" | jq -r '.timestamp // 0' 2>/dev/null || echo "0")

            local severity_icon=""
            local severity_color=""

            case "$severity" in
                "critical")
                    severity_icon="${CROSS_MARK}"
                    severity_color="${RED}"
                    ;;
                "warning")
                    severity_icon="${WARNING_MARK}"
                    severity_color="${YELLOW}"
                    ;;
                *)
                    severity_icon="${INFO_MARK}"
                    severity_color="${BLUE}"
                    ;;
            esac

            if [ "$alert_time" -gt 0 ]; then
                local time_str=$(date -r "$alert_time" '+%H:%M:%S' 2>/dev/null || echo "")
                echo -e "  ${severity_icon} ${severity_color}${message}${NC} (${time_str})"
            else
                echo -e "  ${severity_icon} ${severity_color}${message}${NC}"
            fi

            ((alert_count++))
        fi
    done < "$ALERTS_FILE" 2>/dev/null

    if [ $alert_count -eq 0 ]; then
        echo "  ${CHECK_MARK} No active alerts"
    fi

    echo ""
}

display_rollback_status() {
    echo -e "${BOLD}🔄 ROLLBACK READINESS${NC}"
    echo "─────────────────────────────────────────────────────────────────"

    local rollback_ready=false

    if [ -f "${RESULTS_DIR}/rollback-command.sh" ] && command -v flyctl >/dev/null 2>&1; then
        rollback_ready=true
        echo -e "  ${CHECK_MARK} Rollback command ready"
        echo -e "  ${INFO_MARK} Command: $(cat "${RESULTS_DIR}/rollback-command.sh" 2>/dev/null || echo "Not available")"
    else
        echo -e "  ${CROSS_MARK} Rollback not ready"
        if ! command -v flyctl >/dev/null 2>&1; then
            echo -e "  ${WARNING_MARK} Fly CLI not available"
        fi
        if [ ! -f "${RESULTS_DIR}/rollback-command.sh" ]; then
            echo -e "  ${WARNING_MARK} Rollback command not prepared"
        fi
    fi

    echo ""
}

display_footer() {
    echo -e "${CYAN}${BOLD}════════════════════════════════════════════════════════════════════════════════${NC}"
    echo -e "${DIM}Refreshing every ${REFRESH_INTERVAL} seconds... Press Ctrl+C to exit${NC}"
    echo ""
}

display_deployment_progress() {
    echo -e "${BOLD}${ROCKET} DEPLOYMENT STATUS${NC}"
    echo "─────────────────────────────────────────────────────────────────"

    # Check for verification processes
    local verification_active=false
    local monitoring_active=false

    if [ -f "${RESULTS_DIR}/traffic-monitor.pid" ] && kill -0 "$(cat "${RESULTS_DIR}/traffic-monitor.pid" 2>/dev/null)" 2>/dev/null; then
        monitoring_active=true
        echo -e "  ${CHECK_MARK} Traffic monitoring active"
    fi

    if [ -f "${RESULTS_DIR}/websocket-monitor.pid" ] && kill -0 "$(cat "${RESULTS_DIR}/websocket-monitor.pid" 2>/dev/null)" 2>/dev/null; then
        echo -e "  ${CHECK_MARK} WebSocket monitoring active"
    fi

    if [ -f "${RESULTS_DIR}/health-monitor.pid" ] && kill -0 "$(cat "${RESULTS_DIR}/health-monitor.pid" 2>/dev/null)" 2>/dev/null; then
        echo -e "  ${CHECK_MARK} Health monitoring active"
    fi

    if [ "$monitoring_active" = "false" ]; then
        echo -e "  ${INFO_MARK} No active monitoring processes"
        echo -e "  ${INFO_MARK} Run: ./scripts/zero-downtime-verification.sh --mode monitor"
    fi

    # Show recent verification results
    if [ -f "${RESULTS_DIR}/traffic-success.log" ]; then
        local recent_success=$(tail -n 10 "${RESULTS_DIR}/traffic-success.log" 2>/dev/null | wc -l || echo "0")
        local recent_errors=$(tail -n 10 "${RESULTS_DIR}/traffic-errors.log" 2>/dev/null | wc -l || echo "0")
        local total_recent=$((recent_success + recent_errors))

        if [ $total_recent -gt 0 ]; then
            local success_rate=$(echo "scale=1; $recent_success * 100 / $total_recent" | bc -l 2>/dev/null || echo "0")
            echo -e "  ${INFO_MARK} Recent success rate: ${success_rate}% (${recent_success}/${total_recent})"
        fi
    fi

    echo ""
}

# =============================================================================
# Main Dashboard Loop
# =============================================================================

run_dashboard() {
    # Create results directory if it doesn't exist
    mkdir -p "$RESULTS_DIR"

    # Initialize data files
    [ ! -f "$DASHBOARD_DATA" ] && echo "" > "$DASHBOARD_DATA"
    [ ! -f "$ALERTS_FILE" ] && echo "[]" > "$ALERTS_FILE"

    log_info() {
        echo "[$(date '+%H:%M:%S')] $1" >> "${RESULTS_DIR}/dashboard.log"
    }

    log_info "Starting deployment health dashboard"

    # Main dashboard loop
    while true; do
        # Collect current metrics
        collect_metrics

        # Check for alerts
        check_alerts

        # Display dashboard
        display_header
        display_deployment_progress
        display_service_status
        display_performance_graphs
        display_system_metrics
        display_alerts
        display_rollback_status
        display_footer

        # Wait for next refresh
        sleep $REFRESH_INTERVAL
    done
}

# =============================================================================
# Signal Handlers
# =============================================================================

cleanup() {
    log_info() {
        echo "[$(date '+%H:%M:%S')] $1" >> "${RESULTS_DIR}/dashboard.log" 2>/dev/null || true
    }

    log_info "Dashboard shutting down"
    echo ""
    echo -e "${YELLOW}Dashboard stopped. Verification data preserved in: ${RESULTS_DIR}${NC}"
    exit 0
}

# Set up signal handlers
trap cleanup SIGINT SIGTERM

# =============================================================================
# Main Function
# =============================================================================

main() {
    # Parse arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            --production-url)
                PRODUCTION_URL="$2"
                shift 2
                ;;
            --api-url)
                API_URL="$2"
                shift 2
                ;;
            --refresh-interval)
                REFRESH_INTERVAL="$2"
                shift 2
                ;;
            --help|-h)
                cat <<EOF
Prismatic Platform - Deployment Health Dashboard

Usage:
  $0 [OPTIONS]

Options:
  --production-url URL      Production URL to monitor
  --api-url URL            API URL to monitor
  --refresh-interval SEC   Dashboard refresh interval (default: 2)
  --help, -h               Show this help

Examples:
  $0                                                    # Default monitoring
  $0 --refresh-interval 5                              # Slower refresh
  $0 --production-url https://custom.example.com       # Custom URL

Controls:
  Ctrl+C                   Stop dashboard

EOF
                exit 0
                ;;
            *)
                echo "Unknown option: $1"
                exit 1
                ;;
        esac
    done

    # Verify required tools
    local missing_tools=()

    if ! command -v jq >/dev/null 2>&1; then
        missing_tools+=("jq")
    fi

    if ! command -v bc >/dev/null 2>&1; then
        missing_tools+=("bc")
    fi

    if [ ${#missing_tools[@]} -gt 0 ]; then
        echo -e "${RED}ERROR: Missing required tools: ${missing_tools[*]}${NC}"
        echo "Install missing tools and try again."
        exit 1
    fi

    # Start dashboard
    run_dashboard
}

# Run main function
main "$@"