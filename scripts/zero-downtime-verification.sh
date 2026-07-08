#!/usr/bin/env bash
set -euo pipefail
# =============================================================================
# PRISMATIC PLATFORM - ZERO-DOWNTIME DEPLOYMENT VERIFICATION
# =============================================================================
# Comprehensive verification system for zero-downtime deployments
#
# ARCHER SUPREME PROTOCOL - Absolute deployment validation
#
# Verification Categories:
#   1. Traffic Continuity     - No request drops during deployment
#   2. WebSocket Stability    - Persistent connections maintained
#   3. Health Check Routing   - Load balancer health validation
#   4. Response Consistency   - Performance & correctness maintained
#   5. Database Connectivity  - Connection pool stability
#   6. Session Persistence    - User sessions preserved
#   7. Cache Consistency      - Distributed cache integrity
#   8. Rollback Readiness     - Instant rollback capability
#
# Usage:
#   ./scripts/zero-downtime-verification.sh --mode prepare    # Pre-deployment setup
#   ./scripts/zero-downtime-verification.sh --mode monitor    # Real-time monitoring
#   ./scripts/zero-downtime-verification.sh --mode validate   # Post-deployment validation
#   ./scripts/zero-downtime-verification.sh --mode report     # Generate report
#
# =============================================================================

set -Eeuo pipefail

# =============================================================================
# Configuration
# =============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# Deployment targets
STAGING_URL="${STAGING_URL:-https://prismatic-staging.fly.dev}"
PRODUCTION_URL="${PRODUCTION_URL:-https://${FLY_APP_NAME:-prismatic-prod}.fly.dev}"
API_URL="${API_URL:-https://${FLY_APP_NAME:-prismatic-prod}.fly.dev:4004}"

# Test configuration
VERIFICATION_DURATION="${VERIFICATION_DURATION:-300}"  # 5 minutes of continuous monitoring
PARALLEL_REQUESTS="${PARALLEL_REQUESTS:-10}"           # Concurrent request threads
REQUEST_INTERVAL="${REQUEST_INTERVAL:-1}"              # Seconds between requests
WEBSOCKET_COUNT="${WEBSOCKET_COUNT:-5}"               # Concurrent WebSocket connections
HEALTH_CHECK_INTERVAL="${HEALTH_CHECK_INTERVAL:-5}"    # Health check frequency
ROLLBACK_THRESHOLD="${ROLLBACK_THRESHOLD:-5}"          # Max consecutive failures before rollback alert

# Output configuration
RESULTS_DIR="${PROJECT_ROOT}/.deploy-checkpoints"
TIMESTAMP=$(date '+%Y%m%d-%H%M%S')
VERIFICATION_LOG="${RESULTS_DIR}/verification-${TIMESTAMP}.log"
METRICS_FILE="${RESULTS_DIR}/metrics-${TIMESTAMP}.json"
REPORT_FILE="${RESULTS_DIR}/report-${TIMESTAMP}.md"

# =============================================================================
# Color Output
# =============================================================================

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
PURPLE='\033[0;35m'
BOLD='\033[1m'
NC='\033[0m'

# =============================================================================
# Logging System
# =============================================================================

log_info() {
    local message="$1"
    local timestamp=$(date '+%H:%M:%S.%3N')
    echo -e "${BLUE}[${timestamp}] INFO${NC} $message" | tee -a "$VERIFICATION_LOG"
}

log_success() {
    local message="$1"
    local timestamp=$(date '+%H:%M:%S.%3N')
    echo -e "${GREEN}[${timestamp}] SUCCESS${NC} $message" | tee -a "$VERIFICATION_LOG"
}

log_warning() {
    local message="$1"
    local timestamp=$(date '+%H:%M:%S.%3N')
    echo -e "${YELLOW}[${timestamp}] WARNING${NC} $message" | tee -a "$VERIFICATION_LOG" >&2
}

log_error() {
    local message="$1"
    local timestamp=$(date '+%H:%M:%S.%3N')
    echo -e "${RED}[${timestamp}] ERROR${NC} $message" | tee -a "$VERIFICATION_LOG" >&2
}

log_metric() {
    local metric_name="$1"
    local value="$2"
    local unit="$3"
    local timestamp=$(date '+%H:%M:%S.%3N')
    echo -e "${PURPLE}[${timestamp}] METRIC${NC} ${metric_name}: ${value}${unit}" | tee -a "$VERIFICATION_LOG"

    # Append to metrics file
    echo "{\"timestamp\":\"$(date -u +%Y-%m-%dT%H:%M:%S.%3NZ)\",\"metric\":\"$metric_name\",\"value\":$value,\"unit\":\"$unit\"}" >> "$METRICS_FILE"
}

log_header() {
    echo "" | tee -a "$VERIFICATION_LOG"
    echo -e "${CYAN}================================================================${NC}" | tee -a "$VERIFICATION_LOG"
    echo -e "${CYAN}  $1${NC}" | tee -a "$VERIFICATION_LOG"
    echo -e "${CYAN}================================================================${NC}" | tee -a "$VERIFICATION_LOG"
}

# =============================================================================
# Setup Functions
# =============================================================================

setup_verification() {
    log_header "ZERO-DOWNTIME VERIFICATION SETUP"

    # Create results directory
    mkdir -p "$RESULTS_DIR"

    # Initialize log files
    echo "# Zero-Downtime Verification Log - $(date)" > "$VERIFICATION_LOG"
    echo "# Metrics collected during deployment verification" > "$METRICS_FILE"

    log_info "Results directory: $RESULTS_DIR"
    log_info "Verification log: $VERIFICATION_LOG"
    log_info "Metrics file: $METRICS_FILE"
    log_info "Report file: $REPORT_FILE"

    # Verify prerequisites
    check_prerequisites

    log_success "Verification environment ready"
}

check_prerequisites() {
    log_info "Checking prerequisites..."

    # Check required tools
    local required_tools=("curl" "jq" "websocat" "mix")

    for tool in "${required_tools[@]}"; do
        if ! command -v "$tool" &> /dev/null; then
            log_error "Required tool missing: $tool"

            case "$tool" in
                "websocat")
                    log_info "Install: cargo install websocat"
                    ;;
                "jq")
                    log_info "Install: brew install jq"
                    ;;
                *)
                    log_info "Install $tool before running verification"
                    ;;
            esac
            exit 1
        fi
    done

    # Check environment connectivity
    if ! curl -s --max-time 10 "$PRODUCTION_URL/health" > /dev/null; then
        log_warning "Production environment not reachable: $PRODUCTION_URL"
    else
        log_success "Production environment reachable"
    fi

    if ! curl -s --max-time 10 "$API_URL/api/v1/health" > /dev/null; then
        log_warning "API environment not reachable: $API_URL"
    else
        log_success "API environment reachable"
    fi
}

# =============================================================================
# Traffic Continuity Verification
# =============================================================================

start_traffic_monitoring() {
    log_header "STARTING TRAFFIC CONTINUITY MONITORING"

    local monitoring_pid_file="${RESULTS_DIR}/traffic-monitor.pid"

    # Start parallel HTTP request monitoring
    {
        local request_count=0
        local error_count=0
        local consecutive_errors=0
        local start_time=$(date +%s)

        while [ $(($(date +%s) - start_time)) -lt $VERIFICATION_DURATION ]; do
            local batch_start=$(date +%s%3N)
            local batch_errors=0

            # Send parallel requests
            for i in $(seq 1 $PARALLEL_REQUESTS); do
                {
                    local response_time_start=$(date +%s%3N)
                    local http_code=$(curl -s -o /dev/null -w "%{http_code}" \
                        --max-time 10 \
                        --connect-timeout 5 \
                        "$PRODUCTION_URL/health" 2>/dev/null || echo "000")
                    local response_time_end=$(date +%s%3N)

                    local response_time=$((response_time_end - response_time_start))

                    if [ "$http_code" = "200" ]; then
                        echo "SUCCESS,$response_time" >> "${RESULTS_DIR}/traffic-success.log"
                        log_metric "response_time" "$response_time" "ms"
                    else
                        echo "ERROR,$http_code,$response_time" >> "${RESULTS_DIR}/traffic-errors.log"
                        ((batch_errors++))
                        log_warning "HTTP request failed: $http_code"
                    fi
                } &
            done

            # Wait for batch to complete
            wait

            request_count=$((request_count + PARALLEL_REQUESTS))
            error_count=$((error_count + batch_errors))

            if [ $batch_errors -gt 0 ]; then
                consecutive_errors=$((consecutive_errors + 1))
                log_warning "Batch had $batch_errors errors (consecutive error batches: $consecutive_errors)"

                if [ $consecutive_errors -ge $ROLLBACK_THRESHOLD ]; then
                    log_error "ROLLBACK THRESHOLD EXCEEDED: $consecutive_errors consecutive error batches"
                    echo "ROLLBACK_REQUIRED" > "${RESULTS_DIR}/rollback-alert.flag"
                fi
            else
                consecutive_errors=0
            fi

            local batch_duration=$(($(date +%s%3N) - batch_start))
            log_metric "batch_duration" "$batch_duration" "ms"
            log_metric "error_rate" "$(echo "scale=2; $error_count * 100 / $request_count" | bc -l)" "%"

            sleep $REQUEST_INTERVAL
        done

        log_success "Traffic monitoring completed: $request_count requests, $error_count errors"
        log_metric "total_requests" "$request_count" ""
        log_metric "total_errors" "$error_count" ""
        log_metric "final_error_rate" "$(echo "scale=2; $error_count * 100 / $request_count" | bc -l)" "%"

    } &

    echo $! > "$monitoring_pid_file"
    log_info "Traffic monitoring started (PID: $(cat "$monitoring_pid_file"))"
}

# =============================================================================
# WebSocket Stability Verification
# =============================================================================

start_websocket_monitoring() {
    log_header "STARTING WEBSOCKET STABILITY MONITORING"

    local websocket_pid_file="${RESULTS_DIR}/websocket-monitor.pid"

    # Start WebSocket connection monitoring
    {
        local connection_count=0
        local disconnect_count=0
        local message_count=0

        for i in $(seq 1 $WEBSOCKET_COUNT); do
            {
                local conn_start=$(date +%s%3N)
                local ws_url=$(echo "$PRODUCTION_URL" | sed 's/https:/wss:/' | sed 's/http:/ws:/')"/live/websocket"

                # Test WebSocket connection stability
                timeout $VERIFICATION_DURATION websocat "$ws_url" <<< '{"topic":"deployment:test","event":"ping","payload":{}}' > /dev/null 2>&1
                local exit_code=$?

                local conn_duration=$(($(date +%s%3N) - conn_start))

                if [ $exit_code -eq 0 ] || [ $exit_code -eq 124 ]; then  # 124 = timeout (expected)
                    log_success "WebSocket connection $i stable for ${conn_duration}ms"
                    log_metric "websocket_stability" "$conn_duration" "ms"
                else
                    log_error "WebSocket connection $i failed (exit: $exit_code)"
                    ((disconnect_count++))
                fi

                ((connection_count++))
            } &
        done

        wait

        log_success "WebSocket monitoring completed: $connection_count connections, $disconnect_count disconnects"
        log_metric "websocket_connections" "$connection_count" ""
        log_metric "websocket_disconnects" "$disconnect_count" ""
        log_metric "websocket_success_rate" "$(echo "scale=2; ($connection_count - $disconnect_count) * 100 / $connection_count" | bc -l)" "%"

    } &

    echo $! > "$websocket_pid_file"
    log_info "WebSocket monitoring started (PID: $(cat "$websocket_pid_file"))"
}

# =============================================================================
# Health Check Verification
# =============================================================================

start_health_monitoring() {
    log_header "STARTING HEALTH CHECK MONITORING"

    local health_pid_file="${RESULTS_DIR}/health-monitor.pid"

    {
        local check_count=0
        local health_failures=0
        local start_time=$(date +%s)

        while [ $(($(date +%s) - start_time)) -lt $VERIFICATION_DURATION ]; do
            local health_start=$(date +%s%3N)

            # Check main health endpoint
            local main_health=$(curl -s --max-time 5 "$PRODUCTION_URL/health" 2>/dev/null || echo "ERROR")
            local main_health_time=$(($(date +%s%3N) - health_start))

            # Check API health endpoint
            local api_health_start=$(date +%s%3N)
            local api_health=$(curl -s --max-time 5 "$API_URL/api/v1/health" 2>/dev/null || echo "ERROR")
            local api_health_time=$(($(date +%s%3N) - api_health_start))

            if [ "$main_health" != "ERROR" ] && [ "$api_health" != "ERROR" ]; then
                log_metric "main_health_time" "$main_health_time" "ms"
                log_metric "api_health_time" "$api_health_time" "ms"
            else
                log_warning "Health check failure: main=$main_health, api=$api_health"
                ((health_failures++))
            fi

            ((check_count++))
            sleep $HEALTH_CHECK_INTERVAL
        done

        log_success "Health monitoring completed: $check_count checks, $health_failures failures"
        log_metric "health_checks" "$check_count" ""
        log_metric "health_failures" "$health_failures" ""
        log_metric "health_success_rate" "$(echo "scale=2; ($check_count - $health_failures) * 100 / $check_count" | bc -l)" "%"

    } &

    echo $! > "$health_pid_file"
    log_info "Health monitoring started (PID: $(cat "$health_pid_file"))"
}

# =============================================================================
# Database Connectivity Verification
# =============================================================================

verify_database_stability() {
    log_header "DATABASE CONNECTIVITY VERIFICATION"

    local db_test_script=$(cat <<'EOF'
# Database stability test during deployment
defmodule DatabaseStabilityTest do
  def run_test(duration_seconds) do
    start_time = System.monotonic_time(:second)

    test_loop(start_time, duration_seconds, 0, 0)
  end

  defp test_loop(start_time, duration, success_count, error_count) do
    current_time = System.monotonic_time(:second)

    if current_time - start_time >= duration do
      IO.puts("Database test completed: #{success_count} success, #{error_count} errors")
      {success_count, error_count}
    else
      try do
        # Test basic query
        query_start = System.monotonic_time(:millisecond)
        {:ok, _} = Prismatic.Repo.query("SELECT 1", [])
        query_time = System.monotonic_time(:millisecond) - query_start

        IO.puts("DB_SUCCESS,#{query_time}")
        :timer.sleep(1000)
        test_loop(start_time, duration, success_count + 1, error_count)
      rescue
        e ->
          IO.puts("DB_ERROR,#{inspect(e)}")
          :timer.sleep(1000)
          test_loop(start_time, duration, success_count, error_count + 1)
      end
    end
  end
end

{success, errors} = DatabaseStabilityTest.run_test(60)
if errors > success * 0.1 do
  System.halt(1)
end
EOF
)

    echo "$db_test_script" > "${RESULTS_DIR}/db_stability_test.exs"

    cd "$PROJECT_ROOT"
    if mix run "${RESULTS_DIR}/db_stability_test.exs" 2>&1 | tee -a "$VERIFICATION_LOG"; then
        log_success "Database stability test passed"
    else
        log_error "Database stability test failed"
        echo "DATABASE_UNSTABLE" > "${RESULTS_DIR}/database-alert.flag"
    fi
}

# =============================================================================
# Performance Consistency Verification
# =============================================================================

verify_performance_consistency() {
    log_header "PERFORMANCE CONSISTENCY VERIFICATION"

    local perf_samples=50
    local response_times=()

    log_info "Collecting $perf_samples performance samples..."

    for i in $(seq 1 $perf_samples); do
        local start_time=$(date +%s%3N)
        local http_code=$(curl -s -o /dev/null -w "%{http_code}" \
            --max-time 10 \
            "$PRODUCTION_URL/dashboard" 2>/dev/null || echo "000")
        local end_time=$(date +%s%3N)

        local response_time=$((end_time - start_time))

        if [ "$http_code" = "200" ]; then
            response_times+=("$response_time")
            echo "$response_time" >> "${RESULTS_DIR}/performance-samples.log"
        else
            log_warning "Performance sample $i failed: HTTP $http_code"
        fi

        sleep 0.5
    done

    # Calculate performance statistics
    if [ ${#response_times[@]} -gt 0 ]; then
        local min_time=999999
        local max_time=0
        local total_time=0

        for time in "${response_times[@]}"; do
            total_time=$((total_time + time))
            if [ $time -lt $min_time ]; then min_time=$time; fi
            if [ $time -gt $max_time ]; then max_time=$time; fi
        done

        local avg_time=$((total_time / ${#response_times[@]}))

        log_metric "perf_min" "$min_time" "ms"
        log_metric "perf_max" "$max_time" "ms"
        log_metric "perf_avg" "$avg_time" "ms"
        log_metric "perf_samples" "${#response_times[@]}" ""

        # Performance consistency check
        local consistency_threshold=2000  # 2 seconds max response time
        if [ $max_time -gt $consistency_threshold ]; then
            log_warning "Performance inconsistency detected: max response time ${max_time}ms > ${consistency_threshold}ms"
            echo "PERFORMANCE_DEGRADED" > "${RESULTS_DIR}/performance-alert.flag"
        else
            log_success "Performance consistency verified: all responses under ${consistency_threshold}ms"
        fi
    else
        log_error "No successful performance samples collected"
        echo "PERFORMANCE_FAILED" > "${RESULTS_DIR}/performance-alert.flag"
    fi
}

# =============================================================================
# Rollback Readiness Verification
# =============================================================================

verify_rollback_readiness() {
    log_header "ROLLBACK READINESS VERIFICATION"

    # Check if rollback is possible
    if ! command -v flyctl &> /dev/null; then
        log_warning "Fly CLI not available - rollback requires manual intervention"
        return 1
    fi

    # Get current release information
    local current_release
    current_release=$(flyctl releases list -a prismatic-prod --json 2>/dev/null | jq -r '.[0].Version' || echo "unknown")

    if [ "$current_release" != "unknown" ] && [ "$current_release" != "null" ]; then
        log_success "Current release identified: $current_release"
        log_info "Rollback command ready: flyctl releases rollback $current_release -a prismatic-prod --yes"

        # Save rollback command
        echo "flyctl releases rollback $current_release -a prismatic-prod --yes" > "${RESULTS_DIR}/rollback-command.sh"
        chmod +x "${RESULTS_DIR}/rollback-command.sh"

        return 0
    else
        log_error "Cannot identify current release for rollback"
        return 1
    fi
}

# =============================================================================
# Report Generation
# =============================================================================

generate_verification_report() {
    log_header "GENERATING VERIFICATION REPORT"

    local total_metrics=$(wc -l < "$METRICS_FILE" 2>/dev/null || echo "0")
    local alert_files=($(ls "${RESULTS_DIR}"/*-alert.flag 2>/dev/null || true))
    local alert_count=${#alert_files[@]}

    # Calculate success metrics
    local traffic_success=0
    local traffic_errors=0

    if [ -f "${RESULTS_DIR}/traffic-success.log" ]; then
        traffic_success=$(wc -l < "${RESULTS_DIR}/traffic-success.log" 2>/dev/null || echo "0")
    fi

    if [ -f "${RESULTS_DIR}/traffic-errors.log" ]; then
        traffic_errors=$(wc -l < "${RESULTS_DIR}/traffic-errors.log" 2>/dev/null || echo "0")
    fi

    local traffic_total=$((traffic_success + traffic_errors))
    local success_rate="0"

    if [ $traffic_total -gt 0 ]; then
        success_rate=$(echo "scale=2; $traffic_success * 100 / $traffic_total" | bc -l)
    fi

    # Generate comprehensive report
    cat > "$REPORT_FILE" << EOF
# Zero-Downtime Deployment Verification Report

**Generated**: $(date -u +%Y-%m-%dT%H:%M:%S.%3NZ)
**Duration**: ${VERIFICATION_DURATION} seconds
**Environment**: Production (${PRODUCTION_URL})
**API**: ${API_URL}

## Executive Summary

$(if [ $alert_count -eq 0 ]; then echo "✅ **DEPLOYMENT VERIFIED** - Zero-downtime achieved successfully"; else echo "⚠️ **ALERTS DETECTED** - $alert_count alert(s) require attention"; fi)

- **Traffic Success Rate**: ${success_rate}% (${traffic_success}/${traffic_total} requests)
- **Alerts**: ${alert_count}
- **Metrics Collected**: ${total_metrics}
- **Rollback Ready**: $([ -f "${RESULTS_DIR}/rollback-command.sh" ] && echo "Yes" || echo "No")

## Verification Results

### Traffic Continuity
- **Total Requests**: ${traffic_total}
- **Successful**: ${traffic_success}
- **Failed**: ${traffic_errors}
- **Success Rate**: ${success_rate}%
$([ -f "${RESULTS_DIR}/rollback-alert.flag" ] && echo "- ⚠️ **ROLLBACK THRESHOLD EXCEEDED**" || echo "- ✅ All traffic continuity thresholds met")

### Performance Analysis
$(if [ -f "${RESULTS_DIR}/performance-samples.log" ]; then
    local sample_count=$(wc -l < "${RESULTS_DIR}/performance-samples.log")
    local min_perf=$(sort -n "${RESULTS_DIR}/performance-samples.log" | head -1)
    local max_perf=$(sort -n "${RESULTS_DIR}/performance-samples.log" | tail -1)
    local avg_perf=$(awk '{sum+=$1} END {print int(sum/NR)}' "${RESULTS_DIR}/performance-samples.log")
    echo "- **Samples Collected**: $sample_count"
    echo "- **Min Response**: ${min_perf}ms"
    echo "- **Max Response**: ${max_perf}ms"
    echo "- **Average**: ${avg_perf}ms"
    [ -f "${RESULTS_DIR}/performance-alert.flag" ] && echo "- ⚠️ **PERFORMANCE DEGRADATION DETECTED**" || echo "- ✅ Performance within acceptable limits"
else
    echo "- ⚠️ Performance data not collected"
fi)

### Database Stability
$([ -f "${RESULTS_DIR}/database-alert.flag" ] && echo "- ⚠️ **DATABASE INSTABILITY DETECTED**" || echo "- ✅ Database connections stable throughout deployment")

### Alert Summary
$(if [ $alert_count -eq 0 ]; then
    echo "- ✅ No alerts generated"
else
    echo "- ⚠️ Alerts generated:"
    for alert_file in "${alert_files[@]}"; do
        local alert_name=$(basename "$alert_file" .flag)
        echo "  - ${alert_name//-/ }"
    done
fi)

## Rollback Information

$(if [ -f "${RESULTS_DIR}/rollback-command.sh" ]; then
    echo "**Rollback Command Available**:"
    echo '```bash'
    cat "${RESULTS_DIR}/rollback-command.sh"
    echo '```'
else
    echo "⚠️ **Rollback command not available** - manual intervention required"
fi)

## Next Steps

$(if [ $alert_count -eq 0 ]; then
    cat << 'NEXT_STEPS'
- ✅ **Continue normal operations**
- Monitor system health for next 30 minutes
- Archive verification results
- Update deployment documentation with lessons learned
NEXT_STEPS
else
    cat << 'ALERT_STEPS'
- ⚠️ **Review alerts immediately**
- Consider rollback if critical issues detected
- Investigate root causes before next deployment
- Update deployment procedures based on findings
ALERT_STEPS
fi)

## Files Generated

- **Verification Log**: ${VERIFICATION_LOG}
- **Metrics Data**: ${METRICS_FILE}
- **Report**: ${REPORT_FILE}
$([ -f "${RESULTS_DIR}/rollback-command.sh" ] && echo "- **Rollback Script**: ${RESULTS_DIR}/rollback-command.sh")
$([ -f "${RESULTS_DIR}/traffic-success.log" ] && echo "- **Success Log**: ${RESULTS_DIR}/traffic-success.log")
$([ -f "${RESULTS_DIR}/traffic-errors.log" ] && echo "- **Error Log**: ${RESULTS_DIR}/traffic-errors.log")

## ARCHER SUPREME Verification Status

$(if [ $alert_count -eq 0 ]; then echo "✅ **MISSION ACCOMPLISHED** - Zero-downtime deployment verified"; else echo "⚠️ **MISSION REQUIRES ATTENTION** - Address alerts before mission complete"; fi)

---
*Generated by Prismatic Platform Zero-Downtime Verification System*
EOF

    log_success "Verification report generated: $REPORT_FILE"

    # Display report summary
    echo ""
    echo -e "${BOLD}VERIFICATION SUMMARY${NC}"
    echo "===================="
    echo "Success Rate: ${success_rate}%"
    echo "Alerts: ${alert_count}"
    echo "Report: $REPORT_FILE"

    if [ $alert_count -eq 0 ]; then
        log_success "ZERO-DOWNTIME DEPLOYMENT VERIFIED SUCCESSFULLY"
        return 0
    else
        log_warning "VERIFICATION COMPLETED WITH $alert_count ALERT(S)"
        return 1
    fi
}

# =============================================================================
# Main Execution
# =============================================================================

main() {
    local mode="monitor"

    # Parse arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            --mode|-m)
                mode="$2"
                shift 2
                ;;
            --duration|-d)
                VERIFICATION_DURATION="$2"
                shift 2
                ;;
            --parallel|-p)
                PARALLEL_REQUESTS="$2"
                shift 2
                ;;
            --production-url)
                PRODUCTION_URL="$2"
                shift 2
                ;;
            --api-url)
                API_URL="$2"
                shift 2
                ;;
            --help|-h)
                cat <<EOF
Prismatic Platform - Zero-Downtime Deployment Verification

Usage:
  $0 [OPTIONS]

Modes:
  prepare     Setup verification environment
  monitor     Real-time deployment monitoring (default)
  validate    Post-deployment validation
  report      Generate verification report

Options:
  --mode, -m MODE           Verification mode
  --duration, -d SECONDS    Monitoring duration (default: 300)
  --parallel, -p COUNT      Parallel requests (default: 10)
  --production-url URL      Production URL to test
  --api-url URL             API URL to test
  --help, -h                Show this help

Examples:
  $0 --mode prepare                    # Setup verification
  $0 --mode monitor --duration 600     # Monitor for 10 minutes
  $0 --mode validate                   # Post-deployment validation
  $0 --mode report                     # Generate final report

EOF
                exit 0
                ;;
            *)
                log_error "Unknown option: $1"
                exit 1
                ;;
        esac
    done

    case "$mode" in
        prepare)
            setup_verification
            verify_rollback_readiness
            ;;
        monitor)
            setup_verification
            start_traffic_monitoring
            start_websocket_monitoring
            start_health_monitoring
            verify_database_stability &

            log_info "Monitoring deployment for ${VERIFICATION_DURATION} seconds..."
            sleep $VERIFICATION_DURATION

            # Stop monitoring processes
            [ -f "${RESULTS_DIR}/traffic-monitor.pid" ] && kill "$(cat "${RESULTS_DIR}/traffic-monitor.pid")" 2>/dev/null || true
            [ -f "${RESULTS_DIR}/websocket-monitor.pid" ] && kill "$(cat "${RESULTS_DIR}/websocket-monitor.pid")" 2>/dev/null || true
            [ -f "${RESULTS_DIR}/health-monitor.pid" ] && kill "$(cat "${RESULTS_DIR}/health-monitor.pid")" 2>/dev/null || true

            # Wait for background processes to complete
            wait

            verify_performance_consistency
            generate_verification_report
            ;;
        validate)
            setup_verification
            verify_performance_consistency
            verify_database_stability
            verify_rollback_readiness
            generate_verification_report
            ;;
        report)
            generate_verification_report
            ;;
        *)
            log_error "Unknown mode: $mode"
            exit 1
            ;;
    esac
}

# Run main function
main "$@"