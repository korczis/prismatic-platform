#!/usr/bin/env bash
set -euo pipefail
# =============================================================================
# PRISMATIC PLATFORM - PRODUCTION HEALTH MONITOR
# =============================================================================
# Comprehensive production health monitoring with alerting
#
# UNIVERSE ECHO ENHANCEMENT - Production Infrastructure Excellence
#
# Usage:
#   ./scripts/production/health-monitor.sh                    # Single check
#   ./scripts/production/health-monitor.sh --continuous       # Continuous monitoring
#   ./scripts/production/health-monitor.sh --json             # JSON output
#   ./scripts/production/health-monitor.sh --alert-only       # Only output on failure
#
# Environment Variables:
#   SLACK_WEBHOOK_URL     - Slack webhook for alerts
#   PAGERDUTY_KEY         - PagerDuty integration key
#   HEALTH_CHECK_INTERVAL - Check interval in seconds (default: 60)
#   ALERT_THRESHOLD       - Number of failures before alerting (default: 3)
# =============================================================================

set -Eeuo pipefail

# =============================================================================
# Configuration
# =============================================================================

PRODUCTION_URL="${PRODUCTION_URL:-https://prismatic-prod.fly.dev}"
STAGING_URL="${STAGING_URL:-https://prismatic-staging.fly.dev}"
CHECK_INTERVAL="${HEALTH_CHECK_INTERVAL:-60}"
ALERT_THRESHOLD="${ALERT_THRESHOLD:-3}"
TIMEOUT="${TIMEOUT:-30}"

# Endpoints to monitor
declare -A ENDPOINTS=(
    ["health"]="/health"
    ["api_health"]="/api/health"
    ["database"]="/api/health/database"
    ["ready"]="/api/health/ready"
)

# State tracking
declare -A FAILURE_COUNTS
declare -A LAST_STATUS
CONSECUTIVE_FAILURES=0

# =============================================================================
# Color Output
# =============================================================================

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

# =============================================================================
# Logging Functions
# =============================================================================

log_info() {
    if [ "${JSON_OUTPUT:-false}" != "true" ] && [ "${ALERT_ONLY:-false}" != "true" ]; then
        echo -e "${BLUE}[$(date '+%Y-%m-%d %H:%M:%S')]${NC} $1"
    fi
}

log_success() {
    if [ "${JSON_OUTPUT:-false}" != "true" ] && [ "${ALERT_ONLY:-false}" != "true" ]; then
        echo -e "${GREEN}[$(date '+%Y-%m-%d %H:%M:%S')] OK${NC} $1"
    fi
}

log_warning() {
    if [ "${JSON_OUTPUT:-false}" != "true" ]; then
        echo -e "${YELLOW}[$(date '+%Y-%m-%d %H:%M:%S')] WARN${NC} $1" >&2
    fi
}

log_error() {
    if [ "${JSON_OUTPUT:-false}" != "true" ]; then
        echo -e "${RED}[$(date '+%Y-%m-%d %H:%M:%S')] ERROR${NC} $1" >&2
    fi
}

# =============================================================================
# Health Check Functions
# =============================================================================

check_endpoint() {
    local base_url="$1"
    local endpoint_name="$2"
    local endpoint_path="$3"
    local url="${base_url}${endpoint_path}"

    local start_time=$(date +%s%N)
    local response
    local http_code
    local body

    # Make request with timeout
    response=$(curl -s -w "\n%{http_code}" --max-time "$TIMEOUT" "$url" 2>&1) || true
    http_code=$(echo "$response" | tail -1)
    body=$(echo "$response" | sed '$d')

    local end_time=$(date +%s%N)
    local latency_ms=$(( (end_time - start_time) / 1000000 ))

    # Determine status
    local status="unknown"
    local message=""

    if [ "$http_code" = "200" ]; then
        status="healthy"
        message="OK"

        # Parse JSON response for detailed status
        if echo "$body" | jq -e '.status' &>/dev/null; then
            local json_status=$(echo "$body" | jq -r '.status')
            if [ "$json_status" = "degraded" ]; then
                status="degraded"
                message="Degraded"
            fi
        fi
    elif [ "$http_code" = "503" ]; then
        status="unhealthy"
        message="Service Unavailable"
    elif [ "$http_code" = "000" ]; then
        status="unreachable"
        message="Connection failed or timeout"
    else
        status="unhealthy"
        message="HTTP $http_code"
    fi

    # Return result as JSON
    cat <<EOF
{
    "endpoint": "$endpoint_name",
    "url": "$url",
    "status": "$status",
    "http_code": "$http_code",
    "latency_ms": $latency_ms,
    "message": "$message",
    "timestamp": "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
}
EOF
}

check_all_endpoints() {
    local base_url="$1"
    local results=()

    for endpoint_name in "${!ENDPOINTS[@]}"; do
        local result
        result=$(check_endpoint "$base_url" "$endpoint_name" "${ENDPOINTS[$endpoint_name]}")
        results+=("$result")
    done

    # Combine results
    local combined="["
    local first=true
    for result in "${results[@]}"; do
        if [ "$first" = true ]; then
            first=false
        else
            combined+=","
        fi
        combined+="$result"
    done
    combined+="]"

    echo "$combined"
}

calculate_overall_status() {
    local results="$1"

    local unhealthy_count=$(echo "$results" | jq '[.[] | select(.status == "unhealthy" or .status == "unreachable")] | length')
    local degraded_count=$(echo "$results" | jq '[.[] | select(.status == "degraded")] | length')
    local total_count=$(echo "$results" | jq 'length')

    if [ "$unhealthy_count" -gt 0 ]; then
        echo "unhealthy"
    elif [ "$degraded_count" -gt 0 ]; then
        echo "degraded"
    else
        echo "healthy"
    fi
}

# =============================================================================
# Alerting Functions
# =============================================================================

send_slack_alert() {
    local status="$1"
    local message="$2"
    local details="$3"

    if [ -z "${SLACK_WEBHOOK_URL:-}" ]; then
        return 0
    fi

    local color="#ff0000"
    local emoji=":x:"

    if [ "$status" = "recovered" ]; then
        color="#36a64f"
        emoji=":white_check_mark:"
    elif [ "$status" = "degraded" ]; then
        color="#ffcc00"
        emoji=":warning:"
    fi

    local payload=$(cat <<EOF
{
    "attachments": [
        {
            "color": "$color",
            "title": "$emoji Prismatic Platform Health Alert",
            "text": "$message",
            "fields": [
                {
                    "title": "Environment",
                    "value": "Production",
                    "short": true
                },
                {
                    "title": "Status",
                    "value": "$status",
                    "short": true
                }
            ],
            "footer": "Prismatic Health Monitor",
            "ts": $(date +%s)
        }
    ]
}
EOF
)

    curl -s -X POST "$SLACK_WEBHOOK_URL" \
        -H "Content-Type: application/json" \
        -d "$payload" || log_warning "Failed to send Slack alert"
}

send_pagerduty_alert() {
    local status="$1"
    local message="$2"

    if [ -z "${PAGERDUTY_KEY:-}" ]; then
        return 0
    fi

    local event_action="trigger"
    if [ "$status" = "recovered" ]; then
        event_action="resolve"
    fi

    local payload=$(cat <<EOF
{
    "routing_key": "$PAGERDUTY_KEY",
    "event_action": "$event_action",
    "dedup_key": "prismatic-production-health",
    "payload": {
        "summary": "Prismatic Production: $message",
        "source": "health-monitor",
        "severity": "critical",
        "timestamp": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
        "custom_details": {
            "environment": "production",
            "url": "$PRODUCTION_URL"
        }
    }
}
EOF
)

    curl -s -X POST "https://events.pagerduty.com/v2/enqueue" \
        -H "Content-Type: application/json" \
        -d "$payload" || log_warning "Failed to send PagerDuty alert"
}

handle_status_change() {
    local new_status="$1"
    local results="$2"

    local old_status="${LAST_OVERALL_STATUS:-healthy}"
    LAST_OVERALL_STATUS="$new_status"

    if [ "$new_status" != "$old_status" ]; then
        if [ "$new_status" = "unhealthy" ]; then
            CONSECUTIVE_FAILURES=$((CONSECUTIVE_FAILURES + 1))

            if [ "$CONSECUTIVE_FAILURES" -ge "$ALERT_THRESHOLD" ]; then
                log_error "Production is UNHEALTHY! Sending alerts..."

                local failing_endpoints=$(echo "$results" | jq -r '.[] | select(.status != "healthy") | "\(.endpoint): \(.message)"' | tr '\n' ', ')
                send_slack_alert "unhealthy" "Production health check failed" "$failing_endpoints"
                send_pagerduty_alert "unhealthy" "Health check failed: $failing_endpoints"
            fi
        elif [ "$new_status" = "healthy" ] && [ "$old_status" = "unhealthy" ]; then
            CONSECUTIVE_FAILURES=0
            log_success "Production has RECOVERED!"

            send_slack_alert "recovered" "Production health has recovered" ""
            send_pagerduty_alert "recovered" "Health recovered"
        elif [ "$new_status" = "degraded" ]; then
            log_warning "Production is DEGRADED"

            local degraded_endpoints=$(echo "$results" | jq -r '.[] | select(.status == "degraded") | "\(.endpoint): \(.message)"' | tr '\n' ', ')
            send_slack_alert "degraded" "Production is degraded" "$degraded_endpoints"
        fi
    else
        if [ "$new_status" = "unhealthy" ]; then
            CONSECUTIVE_FAILURES=$((CONSECUTIVE_FAILURES + 1))
        fi
    fi
}

# =============================================================================
# Output Functions
# =============================================================================

output_human_readable() {
    local results="$1"
    local overall_status="$2"
    local environment="$3"

    echo ""
    echo "================================================================"
    echo "  PRISMATIC PLATFORM HEALTH STATUS"
    echo "  Environment: $environment"
    echo "  Timestamp: $(date '+%Y-%m-%d %H:%M:%S %Z')"
    echo "================================================================"
    echo ""

    # Overall status with color
    case "$overall_status" in
        healthy)
            echo -e "  Overall Status: ${GREEN}HEALTHY${NC}"
            ;;
        degraded)
            echo -e "  Overall Status: ${YELLOW}DEGRADED${NC}"
            ;;
        unhealthy)
            echo -e "  Overall Status: ${RED}UNHEALTHY${NC}"
            ;;
    esac

    echo ""
    echo "  Endpoint Status:"
    echo "  ----------------"

    echo "$results" | jq -r '.[] | "  \(.endpoint): \(.status) (\(.latency_ms)ms) - \(.message)"' | while read -r line; do
        if echo "$line" | grep -q "healthy"; then
            echo -e "  ${GREEN}$line${NC}"
        elif echo "$line" | grep -q "degraded"; then
            echo -e "  ${YELLOW}$line${NC}"
        else
            echo -e "  ${RED}$line${NC}"
        fi
    done

    echo ""
    echo "================================================================"
}

output_json() {
    local results="$1"
    local overall_status="$2"
    local environment="$3"

    cat <<EOF
{
    "environment": "$environment",
    "overall_status": "$overall_status",
    "timestamp": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
    "endpoints": $results,
    "consecutive_failures": $CONSECUTIVE_FAILURES,
    "alert_threshold": $ALERT_THRESHOLD
}
EOF
}

# =============================================================================
# Main Execution
# =============================================================================

run_health_check() {
    local environment="${1:-production}"
    local base_url="$PRODUCTION_URL"

    if [ "$environment" = "staging" ]; then
        base_url="$STAGING_URL"
    fi

    log_info "Checking health of $environment ($base_url)..."

    local results
    results=$(check_all_endpoints "$base_url")

    local overall_status
    overall_status=$(calculate_overall_status "$results")

    # Handle status changes and alerting
    handle_status_change "$overall_status" "$results"

    # Output results
    if [ "${JSON_OUTPUT:-false}" = "true" ]; then
        output_json "$results" "$overall_status" "$environment"
    elif [ "${ALERT_ONLY:-false}" != "true" ] || [ "$overall_status" != "healthy" ]; then
        output_human_readable "$results" "$overall_status" "$environment"
    fi

    # Return appropriate exit code
    case "$overall_status" in
        healthy) return 0 ;;
        degraded) return 1 ;;
        unhealthy) return 2 ;;
    esac
}

main() {
    local continuous=false
    local json_output=false
    local alert_only=false
    local environment="production"

    # Parse arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            --continuous|-c)
                continuous=true
                shift
                ;;
            --json|-j)
                JSON_OUTPUT=true
                shift
                ;;
            --alert-only|-a)
                ALERT_ONLY=true
                shift
                ;;
            --staging|-s)
                environment="staging"
                shift
                ;;
            --help|-h)
                cat <<EOF
Prismatic Platform - Production Health Monitor

Usage:
  $0 [OPTIONS]

Options:
  --continuous, -c    Run continuous monitoring
  --json, -j          Output results as JSON
  --alert-only, -a    Only output when unhealthy
  --staging, -s       Monitor staging instead of production
  --help, -h          Show this help message

Environment Variables:
  SLACK_WEBHOOK_URL     Slack webhook URL for alerts
  PAGERDUTY_KEY         PagerDuty integration key
  HEALTH_CHECK_INTERVAL Check interval in seconds (default: 60)
  ALERT_THRESHOLD       Failures before alerting (default: 3)
  TIMEOUT               Request timeout in seconds (default: 30)

Examples:
  $0                           # Single health check
  $0 --continuous              # Continuous monitoring
  $0 --json                    # JSON output for scripting
  $0 --continuous --alert-only # Silent until failure

EOF
                exit 0
                ;;
            *)
                log_error "Unknown option: $1"
                exit 1
                ;;
        esac
    done

    if [ "$continuous" = true ]; then
        log_info "Starting continuous health monitoring (interval: ${CHECK_INTERVAL}s)"
        log_info "Press Ctrl+C to stop"

        while true; do
            run_health_check "$environment" || true
            sleep "$CHECK_INTERVAL"
        done
    else
        run_health_check "$environment"
    fi
}

# Run main function
main "$@"
