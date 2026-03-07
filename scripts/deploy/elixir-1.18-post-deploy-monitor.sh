#!/usr/bin/env bash
set -euo pipefail
# Elixir 1.18 Post-Deployment Monitoring Script
# This script monitors the system after deployment to verify Elixir 1.18 is performing correctly
#
# Usage: ./scripts/deploy/elixir-1.18-post-deploy-monitor.sh [duration_minutes]
# Default duration: 60 minutes (1 hour)
# Exit codes: 0 = healthy, 1 = issues detected

set -Eeuo pipefail

# Configuration
MONITOR_DURATION_MINUTES=${1:-60}
CHECK_INTERVAL_SECONDS=30
HEALTH_ENDPOINT="${HEALTH_ENDPOINT:-http://localhost:4000/api/health}"
LOG_FILE="${LOG_FILE:-/tmp/elixir-1.18-post-deploy-monitor.log}"
METRICS_FILE="${METRICS_FILE:-/tmp/elixir-1.18-metrics.json}"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
MAGENTA='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Counters
TOTAL_CHECKS=0
HEALTHY_CHECKS=0
UNHEALTHY_CHECKS=0
WARNING_CHECKS=0

# Baselines (will be set from first check)
BASELINE_RESPONSE_TIME=0
BASELINE_MEMORY_MB=0
BASELINE_CPU_PERCENT=0

# Metrics arrays (for calculating averages)
RESPONSE_TIMES=()
MEMORY_VALUES=()
CPU_VALUES=()
ERROR_COUNTS=()

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "🔍 Elixir 1.18 Post-Deployment Monitoring"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "Monitoring Duration: $MONITOR_DURATION_MINUTES minutes"
echo "Check Interval: $CHECK_INTERVAL_SECONDS seconds"
echo "Health Endpoint: $HEALTH_ENDPOINT"
echo "Log File: $LOG_FILE"
echo "Metrics File: $METRICS_FILE"
echo ""
echo "Starting monitoring at $(date)"
echo ""

# Initialize log file
echo "=== Elixir 1.18 Post-Deployment Monitoring Started at $(date) ===" > "$LOG_FILE"
echo "Monitoring duration: $MONITOR_DURATION_MINUTES minutes" >> "$LOG_FILE"
echo "" >> "$LOG_FILE"

# Initialize metrics file
echo "{" > "$METRICS_FILE"
echo "  \"deployment_time\": \"$(date -u +%Y-%m-%dT%H:%M:%SZ)\"," >> "$METRICS_FILE"
echo "  \"elixir_version\": \"$(elixir --version | grep 'Elixir' | awk '{print $2}')\"," >> "$METRICS_FILE"
echo "  \"otp_version\": \"$(erl -eval 'erlang:display(erlang:system_info(otp_release)), halt().' -noshell 2>&1 | tr -d '\"')\"," >> "$METRICS_FILE"
echo "  \"checks\": [" >> "$METRICS_FILE"

# Function to print with timestamp
print_timestamped() {
    local message="$1"
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    echo -e "${BLUE}[$timestamp]${NC} $message"
    echo "[$timestamp] $message" >> "$LOG_FILE"
}

# Function to print success
print_success() {
    print_timestamped "${GREEN}✓${NC} $1"
}

# Function to print failure
print_failure() {
    print_timestamped "${RED}✗${NC} $1"
}

# Function to print warning
print_warning() {
    print_timestamped "${YELLOW}⚠${NC} $1"
}

# Function to print metric
print_metric() {
    local metric_name="$1"
    local metric_value="$2"
    local metric_unit="$3"
    print_timestamped "${CYAN}📊${NC} $metric_name: $metric_value$metric_unit"
}

# Function to check health endpoint
check_health_endpoint() {
    local start_time=$(date +%s%3N)
    local http_code=$(curl -s -o /dev/null -w "%{http_code}" "$HEALTH_ENDPOINT" 2>/dev/null || echo "000")
    local end_time=$(date +%s%3N)
    local response_time=$((end_time - start_time))

    RESPONSE_TIMES+=("$response_time")

    if [ "$http_code" = "200" ]; then
        print_success "Health endpoint responding (HTTP $http_code, ${response_time}ms)"
        echo "    {" >> "$METRICS_FILE"
        echo "      \"timestamp\": \"$(date -u +%Y-%m-%dT%H:%M:%SZ)\"," >> "$METRICS_FILE"
        echo "      \"http_code\": $http_code," >> "$METRICS_FILE"
        echo "      \"response_time_ms\": $response_time," >> "$METRICS_FILE"
        echo "      \"status\": \"healthy\"" >> "$METRICS_FILE"
        echo "    }," >> "$METRICS_FILE"
        return 0
    else
        print_failure "Health endpoint failed (HTTP $http_code, ${response_time}ms)"
        echo "    {" >> "$METRICS_FILE"
        echo "      \"timestamp\": \"$(date -u +%Y-%m-%dT%H:%M:%SZ)\"," >> "$METRICS_FILE"
        echo "      \"http_code\": $http_code," >> "$METRICS_FILE"
        echo "      \"response_time_ms\": $response_time," >> "$METRICS_FILE"
        echo "      \"status\": \"unhealthy\"" >> "$METRICS_FILE"
        echo "    }," >> "$METRICS_FILE"
        return 1
    fi
}

# Function to check memory usage
check_memory_usage() {
    if command -v ps &> /dev/null; then
        # Find BEAM processes
        local beam_pids=$(pgrep -f "beam.*phx.server" || pgrep beam || echo "")

        if [ -n "$beam_pids" ]; then
            local total_memory=0
            local process_count=0

            for pid in $beam_pids; do
                if [ -d "/proc/$pid" ]; then
                    # Linux: Read from /proc
                    local mem_kb=$(awk '/VmRSS/ {print $2}' /proc/$pid/status 2>/dev/null || echo "0")
                    total_memory=$((total_memory + mem_kb))
                    ((process_count++))
                elif command -v ps &> /dev/null; then
                    # macOS/BSD: Use ps
                    local mem_kb=$(ps -o rss= -p $pid 2>/dev/null | awk '{print $1}' || echo "0")
                    total_memory=$((total_memory + mem_kb))
                    ((process_count++))
                fi
            done

            local memory_mb=$((total_memory / 1024))
            MEMORY_VALUES+=("$memory_mb")

            # Set baseline on first check
            if [ "$BASELINE_MEMORY_MB" -eq 0 ]; then
                BASELINE_MEMORY_MB=$memory_mb
                print_metric "Baseline Memory" "$memory_mb" "MB (from $process_count BEAM processes)"
            else
                local memory_diff=$((memory_mb - BASELINE_MEMORY_MB))
                local memory_percent_change=$((memory_diff * 100 / BASELINE_MEMORY_MB))

                if [ $memory_percent_change -gt 20 ]; then
                    print_warning "Memory increased by ${memory_percent_change}% (${memory_mb}MB vs ${BASELINE_MEMORY_MB}MB baseline)"
                elif [ $memory_percent_change -lt -10 ]; then
                    print_success "Memory decreased by ${memory_percent_change#-}% (${memory_mb}MB vs ${BASELINE_MEMORY_MB}MB baseline)"
                else
                    print_metric "Memory" "$memory_mb" "MB (${memory_diff:+$memory_diff}MB from baseline)"
                fi
            fi
        else
            print_warning "No BEAM processes found"
        fi
    else
        print_warning "ps command not available - skipping memory check"
    fi
}

# Function to check CPU usage
check_cpu_usage() {
    if command -v ps &> /dev/null; then
        local beam_pids=$(pgrep -f "beam.*phx.server" || pgrep beam || echo "")

        if [ -n "$beam_pids" ]; then
            local total_cpu=0
            local process_count=0

            for pid in $beam_pids; do
                local cpu_percent=$(ps -o %cpu= -p $pid 2>/dev/null | awk '{print $1}' || echo "0")
                total_cpu=$(echo "$total_cpu + $cpu_percent" | bc 2>/dev/null || echo "0")
                ((process_count++))
            done

            CPU_VALUES+=("$total_cpu")

            # Set baseline on first check
            if [ "$BASELINE_CPU_PERCENT" = "0" ]; then
                BASELINE_CPU_PERCENT=$total_cpu
                print_metric "Baseline CPU" "$total_cpu" "% (from $process_count BEAM processes)"
            else
                print_metric "CPU" "$total_cpu" "% (baseline: ${BASELINE_CPU_PERCENT}%)"
            fi
        fi
    fi
}

# Function to check for errors in logs
check_error_logs() {
    # Look for recent errors in the last 30 seconds
    if [ -f "/var/log/prismatic/erlang.log" ]; then
        local error_count=$(tail -n 100 /var/log/prismatic/erlang.log | grep -c "\[error\]" || echo "0")
        ERROR_COUNTS+=("$error_count")

        if [ "$error_count" -gt 0 ]; then
            print_warning "Found $error_count error log entries in recent logs"
        else
            print_success "No errors in recent logs"
        fi
    else
        # Try alternative log location
        if command -v journalctl &> /dev/null; then
            local error_count=$(journalctl -u prismatic --since "30 seconds ago" | grep -c "\[error\]" || echo "0")
            ERROR_COUNTS+=("$error_count")

            if [ "$error_count" -gt 0 ]; then
                print_warning "Found $error_count error entries in systemd journal"
            fi
        fi
    fi
}

# Function to calculate average
calculate_average() {
    local array_name="$1[@]"
    local array=("${!array_name}")
    local sum=0
    local count=${#array[@]}

    if [ $count -eq 0 ]; then
        echo "0"
        return
    fi

    for value in "${array[@]}"; do
        sum=$(echo "$sum + $value" | bc 2>/dev/null || echo "$sum")
    done

    echo "scale=2; $sum / $count" | bc 2>/dev/null || echo "0"
}

# Function to perform periodic check
perform_check() {
    ((TOTAL_CHECKS++))

    echo ""
    print_timestamped "${MAGENTA}━━━ Check #$TOTAL_CHECKS ━━━${NC}"

    local check_healthy=true

    # Check 1: Health endpoint
    if check_health_endpoint; then
        ((HEALTHY_CHECKS++))
    else
        ((UNHEALTHY_CHECKS++))
        check_healthy=false
    fi

    # Check 2: Memory usage
    check_memory_usage

    # Check 3: CPU usage
    check_cpu_usage

    # Check 4: Error logs
    check_error_logs

    # Summary for this check
    if [ "$check_healthy" = true ]; then
        print_success "Check #$TOTAL_CHECKS completed successfully"
    else
        print_failure "Check #$TOTAL_CHECKS detected issues"
    fi
}

# Main monitoring loop
END_TIME=$(($(date +%s) + MONITOR_DURATION_MINUTES * 60))
CHECK_COUNT=0

while [ $(date +%s) -lt $END_TIME ]; do
    perform_check

    # Calculate time remaining
    TIME_REMAINING=$((END_TIME - $(date +%s)))
    MINUTES_REMAINING=$((TIME_REMAINING / 60))

    if [ $TIME_REMAINING -le 0 ]; then
        break
    fi

    print_timestamped "Next check in ${CHECK_INTERVAL_SECONDS}s (${MINUTES_REMAINING}m remaining)..."
    sleep $CHECK_INTERVAL_SECONDS
done

# Finalize metrics file
echo "    {}" >> "$METRICS_FILE"  # Dummy last entry to fix JSON
echo "  ]," >> "$METRICS_FILE"

# Calculate and write summary statistics
AVG_RESPONSE_TIME=$(calculate_average RESPONSE_TIMES)
AVG_MEMORY=$(calculate_average MEMORY_VALUES)
AVG_CPU=$(calculate_average CPU_VALUES)
TOTAL_ERRORS=0
for error_count in "${ERROR_COUNTS[@]}"; do
    TOTAL_ERRORS=$((TOTAL_ERRORS + error_count))
done

echo "  \"summary\": {" >> "$METRICS_FILE"
echo "    \"total_checks\": $TOTAL_CHECKS," >> "$METRICS_FILE"
echo "    \"healthy_checks\": $HEALTHY_CHECKS," >> "$METRICS_FILE"
echo "    \"unhealthy_checks\": $UNHEALTHY_CHECKS," >> "$METRICS_FILE"
echo "    \"warning_checks\": $WARNING_CHECKS," >> "$METRICS_FILE"
echo "    \"avg_response_time_ms\": $AVG_RESPONSE_TIME," >> "$METRICS_FILE"
echo "    \"baseline_response_time_ms\": $BASELINE_RESPONSE_TIME," >> "$METRICS_FILE"
echo "    \"avg_memory_mb\": $AVG_MEMORY," >> "$METRICS_FILE"
echo "    \"baseline_memory_mb\": $BASELINE_MEMORY_MB," >> "$METRICS_FILE"
echo "    \"avg_cpu_percent\": $AVG_CPU," >> "$METRICS_FILE"
echo "    \"baseline_cpu_percent\": $BASELINE_CPU_PERCENT," >> "$METRICS_FILE"
echo "    \"total_errors\": $TOTAL_ERRORS" >> "$METRICS_FILE"
echo "  }" >> "$METRICS_FILE"
echo "}" >> "$METRICS_FILE"

# Final summary
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "📊 Monitoring Summary"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "Monitoring completed at $(date)"
echo ""
echo -e "${BLUE}Total Checks:${NC}      $TOTAL_CHECKS"
echo -e "${GREEN}Healthy:${NC}          $HEALTHY_CHECKS"
echo -e "${RED}Unhealthy:${NC}        $UNHEALTHY_CHECKS"
echo -e "${YELLOW}Warnings:${NC}         $WARNING_CHECKS"
echo ""
echo -e "${CYAN}Performance Metrics:${NC}"
echo "  Average Response Time: ${AVG_RESPONSE_TIME}ms"
echo "  Average Memory Usage:  ${AVG_MEMORY}MB (baseline: ${BASELINE_MEMORY_MB}MB)"
echo "  Average CPU Usage:     ${AVG_CPU}% (baseline: ${BASELINE_CPU_PERCENT}%)"
echo "  Total Errors Logged:   $TOTAL_ERRORS"
echo ""

# Calculate success rate
SUCCESS_RATE=$((HEALTHY_CHECKS * 100 / TOTAL_CHECKS))

# Determine overall status
if [ "$UNHEALTHY_CHECKS" -eq 0 ] && [ "$SUCCESS_RATE" -ge 95 ]; then
    echo -e "${GREEN}✅ DEPLOYMENT HEALTHY - Success rate: ${SUCCESS_RATE}%${NC}"
    echo ""
    echo "Elixir 1.18 deployment is performing as expected."
    echo "No critical issues detected during monitoring period."
    exit 0
elif [ "$SUCCESS_RATE" -ge 80 ]; then
    echo -e "${YELLOW}⚠️  DEPLOYMENT STABLE WITH WARNINGS - Success rate: ${SUCCESS_RATE}%${NC}"
    echo ""
    echo "Deployment is functional but some warnings were detected."
    echo "Review the detailed logs at: $LOG_FILE"
    echo "Review the metrics at: $METRICS_FILE"
    exit 0
else
    echo -e "${RED}❌ DEPLOYMENT ISSUES DETECTED - Success rate: ${SUCCESS_RATE}%${NC}"
    echo ""
    echo "Critical issues detected during monitoring."
    echo "Consider rollback to previous version."
    echo "Review the detailed logs at: $LOG_FILE"
    echo "Review the metrics at: $METRICS_FILE"
    exit 1
fi
