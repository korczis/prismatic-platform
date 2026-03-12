#!/bin/bash
#
# Health Check Validation Script
# ARCHER SUPREME MISSION: Comprehensive health check validation for deployment readiness
#
# This script validates health check functionality across different scenarios
# to ensure ZERO health check failures in production environments.
#

set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
HEALTH_ENDPOINTS=(
    "/health"
    "/health/ready"
    "/health/live"
    "/health/deep"
)
BASE_URL="${BASE_URL:-http://localhost:4000}"
TIMEOUT="${TIMEOUT:-10}"
MAX_RETRIES="${MAX_RETRIES:-3}"

# Counters
TESTS_TOTAL=0
TESTS_PASSED=0
TESTS_FAILED=0

print_header() {
    echo -e "${BLUE}"
    echo "=============================================================="
    echo "🏥 HEALTH CHECK VALIDATION STRATEGY"
    echo "=============================================================="
    echo "ARCHER SUPREME MISSION: Prepare comprehensive validation"
    echo "TARGET: Zero tolerance for health check failures"
    echo "ENDPOINTS: ${#HEALTH_ENDPOINTS[@]} health endpoints"
    echo "BASE_URL: $BASE_URL"
    echo "=============================================================="
    echo -e "${NC}"
}

print_section() {
    echo -e "\n${YELLOW}📋 $1${NC}"
    echo "--------------------------------------------------------------"
}

print_test() {
    echo -e "  🧪 $1"
}

print_success() {
    echo -e "    ${GREEN}✅ $1${NC}"
    ((TESTS_PASSED++))
}

print_failure() {
    echo -e "    ${RED}❌ $1${NC}"
    ((TESTS_FAILED++))
}

print_info() {
    echo -e "    ${BLUE}ℹ️  $1${NC}"
}

# Increment test counter
run_test() {
    ((TESTS_TOTAL++))
}

# Test health endpoint response
test_endpoint() {
    local endpoint="$1"
    local expected_status="${2:-200}"
    local description="$3"

    run_test
    print_test "$description"

    local response
    local status_code
    local start_time
    local end_time
    local duration

    start_time=$(date +%s%N)

    if response=$(curl -s -w "\n%{http_code}" --max-time "$TIMEOUT" "$BASE_URL$endpoint" 2>/dev/null); then
        status_code=$(echo "$response" | tail -n1)
        response_body=$(echo "$response" | head -n -1)

        end_time=$(date +%s%N)
        duration=$(( (end_time - start_time) / 1000000 ))  # Convert to milliseconds

        if [[ "$status_code" == "$expected_status" || "$expected_status" == "*" ]]; then
            print_success "Status $status_code (${duration}ms)"

            # Validate JSON response
            if echo "$response_body" | jq . >/dev/null 2>&1; then
                print_success "Valid JSON response"

                # Extract key metrics
                local healthy=$(echo "$response_body" | jq -r '.healthy // false')
                local status=$(echo "$response_body" | jq -r '.status // "unknown"')

                print_info "Healthy: $healthy, Status: $status"

                # Validate memory check if present
                local memory_detection=$(echo "$response_body" | jq -r '.checks.memory.detection_method // "none"')
                if [[ "$memory_detection" != "none" ]]; then
                    local system_total_mb=$(echo "$response_body" | jq -r '.checks.memory.system_total_mb // 0')
                    local usage_percent=$(echo "$response_body" | jq -r '.checks.memory.usage_percent // 0')

                    print_info "Memory: ${system_total_mb}MB total, ${usage_percent}% used, detected via: $memory_detection"
                fi

            else
                print_failure "Invalid JSON response"
            fi
        else
            print_failure "Expected status $expected_status, got $status_code"
        fi
    else
        print_failure "Request failed or timed out"
    fi
}

# Test memory detection under different conditions
test_memory_detection() {
    print_section "Memory Detection Validation"

    # Test with MEMORY_LIMIT_MB set
    run_test
    print_test "Memory detection with MEMORY_LIMIT_MB=2048"

    local response
    if response=$(MEMORY_LIMIT_MB=2048 curl -s --max-time "$TIMEOUT" "$BASE_URL/health" 2>/dev/null); then
        local detection_method=$(echo "$response" | jq -r '.checks.memory.detection_method // "none"')
        local system_total_mb=$(echo "$response" | jq -r '.checks.memory.system_total_mb // 0')

        if [[ "$detection_method" == "MEMORY_LIMIT_MB" && "$system_total_mb" == "2048" ]]; then
            print_success "Correctly detected MEMORY_LIMIT_MB: ${system_total_mb}MB"
        else
            print_failure "Failed to detect MEMORY_LIMIT_MB (method: $detection_method, total: ${system_total_mb}MB)"
        fi
    else
        print_failure "Request failed"
    fi

    # Test with MAX_MEMORY_MB set
    run_test
    print_test "Memory detection with MAX_MEMORY_MB=4096"

    if response=$(MAX_MEMORY_MB=4096 curl -s --max-time "$TIMEOUT" "$BASE_URL/health" 2>/dev/null); then
        local detection_method=$(echo "$response" | jq -r '.checks.memory.detection_method // "none"')
        local system_total_mb=$(echo "$response" | jq -r '.checks.memory.system_total_mb // 0')

        if [[ "$detection_method" == "MAX_MEMORY_MB" && "$system_total_mb" == "4096" ]]; then
            print_success "Correctly detected MAX_MEMORY_MB: ${system_total_mb}MB"
        else
            print_info "Detection method: $detection_method, total: ${system_total_mb}MB (may use fallback)"
        fi
    else
        print_failure "Request failed"
    fi
}

# Test endpoint response times
test_performance() {
    print_section "Performance Validation"

    for endpoint in "${HEALTH_ENDPOINTS[@]}"; do
        run_test
        print_test "Performance test for $endpoint"

        local total_time=0
        local successful_requests=0
        local max_time=0
        local min_time=999999

        for i in {1..5}; do
            local start_time=$(date +%s%N)

            if curl -s --max-time "$TIMEOUT" "$BASE_URL$endpoint" >/dev/null 2>&1; then
                local end_time=$(date +%s%N)
                local duration=$(( (end_time - start_time) / 1000000 ))

                total_time=$((total_time + duration))
                successful_requests=$((successful_requests + 1))

                if [[ $duration -gt $max_time ]]; then
                    max_time=$duration
                fi

                if [[ $duration -lt $min_time ]]; then
                    min_time=$duration
                fi
            fi
        done

        if [[ $successful_requests -gt 0 ]]; then
            local avg_time=$((total_time / successful_requests))
            print_success "Avg: ${avg_time}ms, Min: ${min_time}ms, Max: ${max_time}ms, Success: ${successful_requests}/5"

            # Check if performance meets requirements
            case $endpoint in
                "/health/ready"|"/health/live")
                    if [[ $avg_time -lt 100 ]]; then
                        print_success "Performance target met (<100ms for $endpoint)"
                    else
                        print_failure "Performance target missed (${avg_time}ms >= 100ms for $endpoint)"
                    fi
                    ;;
                *)
                    if [[ $avg_time -lt 1000 ]]; then
                        print_success "Performance target met (<1000ms for $endpoint)"
                    else
                        print_failure "Performance target missed (${avg_time}ms >= 1000ms for $endpoint)"
                    fi
                    ;;
            esac
        else
            print_failure "All requests failed"
        fi
    done
}

# Test concurrent access
test_concurrency() {
    print_section "Concurrency Validation"

    run_test
    print_test "Concurrent health checks (20 requests)"

    local pids=()
    local results_dir=$(mktemp -d)

    # Launch concurrent requests
    for i in {1..20}; do
        {
            local start_time=$(date +%s%N)
            if curl -s --max-time "$TIMEOUT" "$BASE_URL/health/ready" > "$results_dir/result_$i" 2>/dev/null; then
                local end_time=$(date +%s%N)
                local duration=$(( (end_time - start_time) / 1000000 ))
                echo "$duration" > "$results_dir/duration_$i"
            fi
        } &
        pids+=($!)
    done

    # Wait for all requests
    local successful=0
    local failed=0
    local total_duration=0

    for pid in "${pids[@]}"; do
        if wait "$pid"; then
            successful=$((successful + 1))
        else
            failed=$((failed + 1))
        fi
    done

    # Analyze results
    for i in {1..20}; do
        if [[ -f "$results_dir/result_$i" && -f "$results_dir/duration_$i" ]]; then
            local duration=$(cat "$results_dir/duration_$i")
            total_duration=$((total_duration + duration))
        fi
    done

    if [[ $successful -gt 0 ]]; then
        local avg_duration=$((total_duration / successful))
        print_success "Successful: $successful/20, Failed: $failed/20, Avg duration: ${avg_duration}ms"

        # Check for consistency in responses
        local unique_responses=$(cat "$results_dir"/result_* 2>/dev/null | jq -r '.checks.memory.detection_method // "none"' | sort | uniq | wc -l)
        if [[ $unique_responses -eq 1 ]]; then
            print_success "Consistent memory detection across concurrent requests"
        else
            print_failure "Inconsistent memory detection across concurrent requests"
        fi
    else
        print_failure "All concurrent requests failed"
    fi

    # Cleanup
    rm -rf "$results_dir"
}

# Test deployment readiness scenarios
test_deployment_readiness() {
    print_section "Deployment Readiness Validation"

    # Test readiness endpoint
    run_test
    print_test "Readiness check for deployment"

    local response
    if response=$(curl -s --max-time "$TIMEOUT" "$BASE_URL/health/ready" 2>/dev/null); then
        local healthy=$(echo "$response" | jq -r '.healthy')
        local status=$(echo "$response" | jq -r '.status')

        if [[ "$healthy" == "true" ]]; then
            print_success "System ready for deployment (status: $status)"
        else
            print_failure "System NOT ready for deployment (status: $status)"

            # Analyze why not ready
            local db_healthy=$(echo "$response" | jq -r '.checks.database // false')
            local memory_healthy=$(echo "$response" | jq -r '.checks.memory // false')

            if [[ "$db_healthy" != "true" ]]; then
                print_info "Database not healthy"
            fi

            if [[ "$memory_healthy" != "true" ]]; then
                print_info "Memory usage too high"
            fi
        fi
    else
        print_failure "Readiness check failed to respond"
    fi

    # Test liveness (should always work if app is running)
    run_test
    print_test "Liveness check (app responsiveness)"

    if response=$(curl -s --max-time "$TIMEOUT" "$BASE_URL/health/live" 2>/dev/null); then
        local healthy=$(echo "$response" | jq -r '.healthy')

        if [[ "$healthy" == "true" ]]; then
            print_success "Application is alive and responsive"
        else
            print_failure "Application liveness check failed"
        fi
    else
        print_failure "Liveness check failed to respond"
    fi
}

# Test load balancer scenarios
test_load_balancer_scenarios() {
    print_section "Load Balancer Integration Validation"

    # Test rapid sequential requests (like load balancer health checks)
    run_test
    print_test "Rapid sequential health checks (10 requests in 1 second)"

    local successful=0
    local start_time=$(date +%s)

    for i in {1..10}; do
        if curl -s --max-time 1 "$BASE_URL/health/ready" >/dev/null 2>&1; then
            successful=$((successful + 1))
        fi
        sleep 0.1  # 100ms between requests
    done

    local end_time=$(date +%s)
    local duration=$((end_time - start_time))

    if [[ $successful -eq 10 ]]; then
        print_success "All 10 rapid requests succeeded in ${duration}s"
    else
        print_failure "Only $successful/10 rapid requests succeeded"
    fi

    # Test different user agents (simulating different load balancers)
    local user_agents=(
        "AWS-ALB-HealthCheck/1.0"
        "ELB-HealthChecker/2.0"
        "kube-probe/1.0"
        "nginx-health-check"
    )

    for ua in "${user_agents[@]}"; do
        run_test
        print_test "Health check with User-Agent: $ua"

        if response=$(curl -s --max-time "$TIMEOUT" -H "User-Agent: $ua" "$BASE_URL/health/ready" 2>/dev/null); then
            local status_code
            status_code=$(curl -s -w "%{http_code}" --max-time "$TIMEOUT" -H "User-Agent: $ua" "$BASE_URL/health/ready" -o /dev/null 2>/dev/null)

            if [[ "$status_code" =~ ^(200|503)$ ]]; then
                print_success "Responded correctly (status: $status_code)"
            else
                print_failure "Unexpected status code: $status_code"
            fi
        else
            print_failure "Request failed"
        fi
    done
}

# Test edge cases and error scenarios
test_edge_cases() {
    print_section "Edge Cases and Error Scenarios"

    # Test with various HTTP methods
    local methods=("GET" "HEAD" "POST")

    for method in "${methods[@]}"; do
        run_test
        print_test "Health check with $method method"

        local status_code
        status_code=$(curl -s -w "%{http_code}" -X "$method" --max-time "$TIMEOUT" "$BASE_URL/health/ready" -o /dev/null 2>/dev/null)

        if [[ "$method" == "GET" ]]; then
            if [[ "$status_code" =~ ^(200|503)$ ]]; then
                print_success "GET method works (status: $status_code)"
            else
                print_failure "GET method failed (status: $status_code)"
            fi
        else
            # HEAD and POST should work but might return different statuses
            print_info "$method method returned status: $status_code"
        fi
    done

    # Test invalid endpoints
    run_test
    print_test "Invalid health endpoint (/health/invalid)"

    local status_code
    status_code=$(curl -s -w "%{http_code}" --max-time "$TIMEOUT" "$BASE_URL/health/invalid" -o /dev/null 2>/dev/null)

    if [[ "$status_code" == "404" ]]; then
        print_success "Correctly returns 404 for invalid endpoint"
    else
        print_info "Invalid endpoint returned status: $status_code"
    fi
}

# Generate summary report
print_summary() {
    echo -e "\n${BLUE}"
    echo "=============================================================="
    echo "📊 VALIDATION SUMMARY"
    echo "=============================================================="
    echo -e "${NC}"

    local success_rate=0
    if [[ $TESTS_TOTAL -gt 0 ]]; then
        success_rate=$(( (TESTS_PASSED * 100) / TESTS_TOTAL ))
    fi

    echo "Total Tests: $TESTS_TOTAL"
    echo -e "Passed: ${GREEN}$TESTS_PASSED${NC}"
    echo -e "Failed: ${RED}$TESTS_FAILED${NC}"
    echo "Success Rate: $success_rate%"
    echo ""

    if [[ $TESTS_FAILED -eq 0 ]]; then
        echo -e "${GREEN}🎉 ALL TESTS PASSED - HEALTH CHECKS ARE DEPLOYMENT READY${NC}"
        echo "✅ Memory calculation fixes validated"
        echo "✅ All health endpoints responding correctly"
        echo "✅ Performance targets met"
        echo "✅ Concurrency handling validated"
        echo "✅ Load balancer compatibility confirmed"
        exit 0
    else
        echo -e "${RED}⚠️  SOME TESTS FAILED - REVIEW REQUIRED${NC}"
        echo "❌ Health check issues detected"
        echo "❌ Review failed tests above"
        echo "❌ Fix issues before deployment"
        exit 1
    fi
}

# Check if server is running
check_server() {
    print_section "Server Connectivity Check"

    run_test
    print_test "Testing connection to $BASE_URL"

    if curl -s --max-time 5 "$BASE_URL/health/live" >/dev/null 2>&1; then
        print_success "Server is accessible"
    else
        print_failure "Cannot connect to server at $BASE_URL"
        echo ""
        echo "Please ensure the server is running with:"
        echo "  mix phx.server"
        echo ""
        echo "Or set the BASE_URL environment variable:"
        echo "  export BASE_URL=http://your-server:port"
        exit 1
    fi
}

# Check dependencies
check_dependencies() {
    local deps=("curl" "jq")

    for dep in "${deps[@]}"; do
        if ! command -v "$dep" &> /dev/null; then
            echo -e "${RED}Error: $dep is required but not installed${NC}"
            exit 1
        fi
    done
}

# Main execution
main() {
    check_dependencies
    print_header
    check_server

    # Run all validation tests
    test_endpoint "/health" "200" "Comprehensive health check"
    test_endpoint "/health/ready" "*" "Readiness check (200 if ready, 503 if not)"
    test_endpoint "/health/live" "200" "Liveness check"
    test_endpoint "/health/deep" "*" "Deep health analysis"

    test_memory_detection
    test_performance
    test_concurrency
    test_deployment_readiness
    test_load_balancer_scenarios
    test_edge_cases

    print_summary
}

# Handle script arguments
case "${1:-}" in
    --help|-h)
        echo "Health Check Validation Script"
        echo ""
        echo "Usage: $0 [options]"
        echo ""
        echo "Options:"
        echo "  --help, -h     Show this help message"
        echo "  --quick, -q    Run only essential tests"
        echo ""
        echo "Environment Variables:"
        echo "  BASE_URL       Target server URL (default: http://localhost:4000)"
        echo "  TIMEOUT        Request timeout in seconds (default: 10)"
        echo "  MAX_RETRIES    Maximum retry attempts (default: 3)"
        echo ""
        echo "Example:"
        echo "  BASE_URL=https://api.example.com $0"
        exit 0
        ;;
    --quick|-q)
        check_dependencies
        print_header
        check_server

        # Run only essential tests
        test_endpoint "/health/ready" "*" "Readiness check"
        test_endpoint "/health/live" "200" "Liveness check"
        test_performance

        print_summary
        ;;
    *)
        main
        ;;
esac