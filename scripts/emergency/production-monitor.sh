#!/bin/bash
# Production Monitor - Real-time production health monitoring
# Usage: ./scripts/emergency/production-monitor.sh [--interval=30] [--response-threshold=250]

set -euo pipefail

# Configuration
INTERVAL=${MONITOR_INTERVAL:-30}
RESPONSE_THRESHOLD=${RESPONSE_THRESHOLD:-0.25}  # 250ms in seconds
ERROR_THRESHOLD=${ERROR_THRESHOLD:-5}  # 5% error rate
PRODUCTION_URL="https://prismatic-prod.fly.dev"
LOG_FILE="/tmp/production-monitor-$(date +%Y%m%d).log"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
NC='\033[0m' # No Color

log() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a "$LOG_FILE"
}

alert() {
    echo -e "${RED}🚨 PRODUCTION ALERT: $1${NC}" | tee -a "$LOG_FILE"
}

critical() {
    echo -e "${RED}💥 CRITICAL: $1${NC}" | tee -a "$LOG_FILE"
}

warn() {
    echo -e "${YELLOW}⚠️  WARNING: $1${NC}" | tee -a "$LOG_FILE"
}

info() {
    echo -e "${BLUE}ℹ️  INFO: $1${NC}" | tee -a "$LOG_FILE"
}

success() {
    echo -e "${GREEN}✅ OK: $1${NC}" | tee -a "$LOG_FILE"
}

check_response_time() {
    local endpoint="$1"
    local max_time="$2"

    local response_time
    local http_code

    response_time=$(curl -w "%{time_total}" -s -o /dev/null -m 10 "$endpoint" 2>/dev/null || echo "999")
    http_code=$(curl -w "%{http_code}" -s -o /dev/null -m 10 "$endpoint" 2>/dev/null || echo "000")

    if [[ "$response_time" == "999" || "$http_code" == "000" ]]; then
        return 2  # Connection failed
    fi

    if (( $(echo "$response_time > $max_time" | bc -l) )); then
        return 1  # Too slow
    fi

    if [[ "${http_code:0:1}" != "2" ]]; then
        return 3  # HTTP error
    fi

    echo "$response_time:$http_code"
    return 0
}

check_health_endpoint() {
    local health_url="${PRODUCTION_URL}/api/v1/health"
    local response

    if ! response=$(curl -s -m 10 "$health_url" 2>/dev/null); then
        return 1
    fi

    local status
    if command -v jq >/dev/null 2>&1; then
        status=$(echo "$response" | jq -r '.status // "unknown"')
    else
        # Fallback parsing
        status=$(echo "$response" | grep -o '"status":"[^"]*"' | cut -d'"' -f4 || echo "unknown")
    fi

    echo "$status"
    [[ "$status" == "ok" ]] && return 0 || return 1
}

check_smoke_tests() {
    local test_results

    if ! test_results=$(just smoke-test production 2>/dev/null); then
        return 1
    fi

    local passed failed
    passed=$(echo "$test_results" | grep -o "Passed: [0-9]*" | awk '{print $2}' || echo "0")
    failed=$(echo "$test_results" | grep -o "Failed: [0-9]*" | awk '{print $2}' || echo "0")

    echo "$passed:$failed"
    [[ "$failed" -eq 0 ]] && return 0 || return 1
}

auto_scale_response() {
    local reason="$1"

    info "Triggering auto-scale response: $reason"

    # Scale out (add more instances)
    if flyctl scale count 2 --app prismatic-prod >/dev/null 2>&1; then
        success "Scaled out to 2 instances"
    else
        warn "Failed to scale out"
    fi

    # Scale up (bigger instances)
    if flyctl scale vm shared-cpu-2x --app prismatic-prod >/dev/null 2>&1; then
        success "Scaled up to shared-cpu-2x"
    else
        warn "Failed to scale up"
    fi
}

auto_recovery_attempt() {
    local issue_type="$1"

    info "Attempting auto-recovery for: $issue_type"

    case "$issue_type" in
        "service_health")
            if flyctl restart --app prismatic-prod >/dev/null 2>&1; then
                success "Service restart completed"
                sleep 30  # Wait for restart
                return 0
            else
                warn "Service restart failed"
                return 1
            fi
            ;;
        "response_time")
            auto_scale_response "high response times"
            return 0
            ;;
        "health_check")
            # Try cache clear first
            if curl -X POST "${PRODUCTION_URL}/api/v1/admin/cache/clear" \
                    -H "Authorization: Bearer ${ADMIN_TOKEN:-}" >/dev/null 2>&1; then
                success "Cache cleared"
                sleep 10
                return 0
            else
                warn "Cache clear failed (no admin token?)"
                return 1
            fi
            ;;
    esac

    return 1
}

production_health_check() {
    local health_status="unknown"
    local response_time="999"
    local http_code="000"
    local smoke_result="0:999"

    echo "=== PRODUCTION HEALTH CHECK ==="
    echo "Target: $PRODUCTION_URL"
    echo "Threshold: ${RESPONSE_THRESHOLD}s"
    echo "Time: $(date '+%H:%M:%S')"

    # 1. Response time check
    local rt_result
    if rt_result=$(check_response_time "$PRODUCTION_URL" "$RESPONSE_THRESHOLD"); then
        IFS=':' read -r response_time http_code <<< "$rt_result"
        success "Response time: ${response_time}s (HTTP $http_code)"
    else
        case $? in
            1)
                response_time=$(check_response_time "$PRODUCTION_URL" "999" | cut -d':' -f1)
                warn "Response time: ${response_time}s (exceeds ${RESPONSE_THRESHOLD}s)"
                auto_recovery_attempt "response_time"
                ;;
            2)
                alert "Connection failed to $PRODUCTION_URL"
                auto_recovery_attempt "service_health"
                ;;
            3)
                http_code=$(check_response_time "$PRODUCTION_URL" "999" | cut -d':' -f2)
                alert "HTTP error: $http_code"
                ;;
        esac
    fi

    # 2. Health endpoint check
    if health_status=$(check_health_endpoint); then
        success "Health endpoint: $health_status"
    else
        alert "Health endpoint: $health_status"
        auto_recovery_attempt "health_check"
    fi

    # 3. Smoke tests
    if smoke_result=$(check_smoke_tests); then
        IFS=':' read -r passed failed <<< "$smoke_result"
        success "Smoke tests: $passed passed, $failed failed"
    else
        IFS=':' read -r passed failed <<< "$smoke_result"
        warn "Smoke tests: $passed passed, $failed failed"
    fi

    echo "================================"

    # Overall assessment
    local critical_issues=0

    if (( $(echo "$response_time > 0.5" | bc -l) )); then
        critical "Response time critical: ${response_time}s"
        ((critical_issues++))
    fi

    if [[ "$health_status" != "ok" ]]; then
        critical "Health status critical: $health_status"
        ((critical_issues++))
    fi

    if [[ "$failed" != "0" ]]; then
        critical "Smoke test failures: $failed"
        ((critical_issues++))
    fi

    if (( critical_issues >= 2 )); then
        critical "Multiple critical issues detected ($critical_issues)"
        return 2  # Critical state
    elif (( critical_issues == 1 )); then
        warn "Single critical issue detected"
        return 1  # Warning state
    else
        success "Production health check passed"
        return 0  # Healthy state
    fi
}

show_rollback_options() {
    cat << 'EOF'

🚨 ROLLBACK OPTIONS:

1. IMMEDIATE ROLLBACK:
   just production-recover

2. MANUAL ROLLBACK:
   flyctl deploy --rollback --app prismatic-prod

3. EMERGENCY BYPASS:
   export PRISMATIC_EMERGENCY_OVERRIDE=1
   flyctl deploy --app prismatic-prod --strategy=immediate

4. VIEW EMERGENCY PROCEDURES:
   cat docs/operations/EMERGENCY_RECOVERY_PROCEDURES.md

EOF
}

main() {
    if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
        echo "Usage: $0 [--interval=30] [--response-threshold=250]"
        echo ""
        echo "Environment variables:"
        echo "  MONITOR_INTERVAL=30        # Check frequency in seconds"
        echo "  RESPONSE_THRESHOLD=0.25    # Response time threshold in seconds"
        echo "  ERROR_THRESHOLD=5          # Error rate threshold in percent"
        echo "  ADMIN_TOKEN=xxx            # Admin token for cache operations"
        exit 0
    fi

    log "Starting production monitor (interval: ${INTERVAL}s, threshold: ${RESPONSE_THRESHOLD}s)"

    local consecutive_failures=0
    local last_scale_time=0

    while true; do
        local health_result
        health_result=$(production_health_check; echo $?)

        case "$health_result" in
            0)
                # Healthy
                consecutive_failures=0
                ;;
            1)
                # Warning - single issue
                ((consecutive_failures++))
                warn "Warning state detected (consecutive: $consecutive_failures)"

                if (( consecutive_failures >= 3 )); then
                    alert "Persistent warning state - consider manual intervention"
                    show_rollback_options
                fi
                ;;
            2)
                # Critical - multiple issues
                ((consecutive_failures++))
                critical "Critical state detected (consecutive: $consecutive_failures)"

                if (( consecutive_failures >= 2 )); then
                    critical "Multiple consecutive critical states - ROLLBACK RECOMMENDED"
                    show_rollback_options

                    # Auto-rollback after 3 consecutive critical failures
                    if (( consecutive_failures >= 3 )); then
                        critical "Initiating automatic rollback due to persistent critical state"
                        if just production-recover; then
                            success "Automatic rollback completed"
                            break
                        else
                            critical "Automatic rollback failed - manual intervention required"
                            exit 1
                        fi
                    fi
                fi
                ;;
        esac

        sleep "$INTERVAL"
    done
}

# Handle interrupts gracefully
trap 'log "Production monitor stopped by user"; exit 0' INT TERM

main "$@"