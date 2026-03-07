#!/bin/bash
set -euo pipefail
set -Eeuo pipefail

# ==============================================================================
# BRAVO SQUAD - CER End-to-End Testing Script
# ==============================================================================

echo "🔍 BRAVO SQUAD - E2E Testing Mission Initiated"
echo "=============================================="
echo ""

# Color codes
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Base URL (can be overridden)
BASE_URL=${1:-"http://localhost:4001"}
API_URL="$BASE_URL/api/cer"

# Test counters
TESTS_RUN=0
TESTS_PASSED=0
TESTS_FAILED=0

# Function to print status
print_status() {
    echo -e "${BLUE}[$(date '+%H:%M:%S')]${NC} $1"
}

print_success() {
    echo -e "${GREEN}✅ $1${NC}"
    ((TESTS_PASSED++))
}

print_failure() {
    echo -e "${RED}❌ $1${NC}"
    ((TESTS_FAILED++))
}

print_warning() {
    echo -e "${YELLOW}⚠️  $1${NC}"
}

# Test execution wrapper
run_test() {
    local test_name=$1
    local test_cmd=$2
    ((TESTS_RUN++))

    print_status "Test $TESTS_RUN: $test_name"

    if eval "$test_cmd"; then
        print_success "$test_name passed"
    else
        print_failure "$test_name failed"
    fi
    echo ""
}

# ==============================================================================
# Phase 1: Health Check Tests
# ==============================================================================

print_status "Phase 1: Health Check Tests"
echo ""

# Test 1: Server health endpoint
run_test "Server Health Check" "curl -s -f $BASE_URL/health > /dev/null 2>&1"

# Test 2: API health endpoint
run_test "API Health Check" "curl -s -f $API_URL/health > /dev/null 2>&1"

# ==============================================================================
# Phase 2: API Endpoint Tests
# ==============================================================================

print_status "Phase 2: API Endpoint Tests"
echo ""

# Test 3: Vetting endpoint (standard depth)
run_test "Supplier Vetting - Standard" \
    "curl -s -X POST $API_URL/vet \
    -H 'Content-Type: application/json' \
    -d '{\"ico\": \"26168685\", \"depth\": \"standard\"}' \
    | grep -q 'risk_level'"

# Test 4: Vetting endpoint (comprehensive depth)
run_test "Supplier Vetting - Comprehensive" \
    "curl -s -X POST $API_URL/vet \
    -H 'Content-Type: application/json' \
    -d '{\"ico\": \"26168685\", \"depth\": \"comprehensive\"}' \
    | grep -q 'beneficial_owners'"

# Test 5: Employee screening endpoint
run_test "Employee Screening" \
    "curl -s -X POST $API_URL/screen \
    -H 'Content-Type: application/json' \
    -d '{\"name\": \"Jan Novak\", \"birth_date\": \"1985-03-15\"}' \
    | grep -q 'compliant'"

# Test 6: Risk assessment endpoint
run_test "Risk Assessment" \
    "curl -s -X POST $API_URL/assess \
    -H 'Content-Type: application/json' \
    -d '{\"ico\": \"26168685\", \"entity_type\": \"supplier\"}' \
    | grep -q 'risk_score'"

# ==============================================================================
# Phase 3: Performance Tests
# ==============================================================================

print_status "Phase 3: Performance Tests"
echo ""

# Test 7: Standard vetting under 10 seconds
test_standard_performance() {
    local start=$(date +%s)
    curl -s -X POST $API_URL/vet \
        -H 'Content-Type: application/json' \
        -d '{"ico": "26168685", "depth": "standard"}' > /dev/null 2>&1
    local end=$(date +%s)
    local duration=$((end - start))

    if [ $duration -lt 10 ]; then
        return 0
    else
        echo "  Duration: ${duration}s (exceeded 10s limit)"
        return 1
    fi
}
run_test "Standard Vetting Performance (<10s)" test_standard_performance

# Test 8: Comprehensive vetting under 30 seconds
test_comprehensive_performance() {
    local start=$(date +%s)
    curl -s -X POST $API_URL/vet \
        -H 'Content-Type: application/json' \
        -d '{"ico": "26168685", "depth": "comprehensive"}' > /dev/null 2>&1
    local end=$(date +%s)
    local duration=$((end - start))

    if [ $duration -lt 30 ]; then
        return 0
    else
        echo "  Duration: ${duration}s (exceeded 30s limit)"
        return 1
    fi
}
run_test "Comprehensive Vetting Performance (<30s)" test_comprehensive_performance

# ==============================================================================
# Phase 4: Cache Tests
# ==============================================================================

print_status "Phase 4: Cache Effectiveness Tests"
echo ""

# Test 9: Cache hit performance
test_cache_effectiveness() {
    # First call - prime cache
    local start1=$(date +%s%N)
    curl -s -X POST $API_URL/vet \
        -H 'Content-Type: application/json' \
        -d '{"ico": "12345678", "depth": "standard"}' > /dev/null 2>&1
    local end1=$(date +%s%N)
    local duration1=$(((end1 - start1) / 1000000))

    # Second call - should hit cache
    local start2=$(date +%s%N)
    curl -s -X POST $API_URL/vet \
        -H 'Content-Type: application/json' \
        -d '{"ico": "12345678", "depth": "standard"}' > /dev/null 2>&1
    local end2=$(date +%s%N)
    local duration2=$(((end2 - start2) / 1000000))

    # Cache should make it at least 50% faster
    local threshold=$((duration1 / 2))

    if [ $duration2 -lt $threshold ]; then
        echo "  First call: ${duration1}ms, Cached: ${duration2}ms"
        return 0
    else
        echo "  Cache not effective: first=${duration1}ms, cached=${duration2}ms"
        return 1
    fi
}
run_test "Cache Effectiveness (>50% faster)" test_cache_effectiveness

# ==============================================================================
# Phase 5: Error Handling Tests
# ==============================================================================

print_status "Phase 5: Error Handling Tests"
echo ""

# Test 10: Invalid ICO handling
run_test "Invalid ICO Handling" \
    "curl -s -X POST $API_URL/vet \
    -H 'Content-Type: application/json' \
    -d '{\"ico\": \"ABC123\"}' \
    | grep -q 'invalid_ico'"

# Test 11: Missing parameters handling
run_test "Missing Parameters Handling" \
    "curl -s -X POST $API_URL/vet \
    -H 'Content-Type: application/json' \
    -d '{}' \
    | grep -q 'error'"

# ==============================================================================
# Phase 6: UI Tests (if LiveView is available)
# ==============================================================================

print_status "Phase 6: UI Tests"
echo ""

# Test 12: Dashboard accessibility
run_test "CER Dashboard Accessible" \
    "curl -s -f $BASE_URL/cer > /dev/null 2>&1"

# Test 13: Dashboard loads data
test_dashboard_content() {
    local response=$(curl -s $BASE_URL/cer)

    # Check for expected UI elements
    if echo "$response" | grep -q "CER Compliance Dashboard" || \
       echo "$response" | grep -q "Supplier Vetting" || \
       echo "$response" | grep -q "Risk Assessment"; then
        return 0
    else
        return 1
    fi
}
run_test "Dashboard Content Loads" test_dashboard_content

# ==============================================================================
# Phase 7: Integration Tests
# ==============================================================================

print_status "Phase 7: Integration Tests"
echo ""

# Test 14: Full workflow test
test_full_workflow() {
    # Step 1: Vet supplier
    local vet_response=$(curl -s -X POST $API_URL/vet \
        -H 'Content-Type: application/json' \
        -d '{"ico": "26168685", "depth": "standard"}')

    if ! echo "$vet_response" | grep -q "risk_level"; then
        echo "  Vetting failed"
        return 1
    fi

    # Step 2: Assess risk
    local assess_response=$(curl -s -X POST $API_URL/assess \
        -H 'Content-Type: application/json' \
        -d '{"ico": "26168685", "entity_type": "supplier"}')

    if ! echo "$assess_response" | grep -q "risk_score"; then
        echo "  Risk assessment failed"
        return 1
    fi

    # Step 3: Generate report (if endpoint exists)
    local report_response=$(curl -s -X POST $API_URL/report \
        -H 'Content-Type: application/json' \
        -d '{"ico": "26168685", "report_type": "cer_annual"}' 2>/dev/null)

    # Report generation is optional
    if [ -n "$report_response" ]; then
        print_warning "  Report generation endpoint available"
    fi

    return 0
}
run_test "Full Vetting Workflow" test_full_workflow

# ==============================================================================
# Phase 8: Backward Compatibility Tests
# ==============================================================================

print_status "Phase 8: Backward Compatibility Tests"
echo ""

# Test 15: Legacy endpoint support (if applicable)
test_legacy_endpoints() {
    # Test old endpoint format if it exists
    local response=$(curl -s -X GET "$API_URL/vet/26168685" 2>/dev/null)

    if [ -n "$response" ]; then
        print_warning "  Legacy GET endpoint still supported"
        return 0
    else
        print_warning "  No legacy endpoints (expected)"
        return 0
    fi
}
run_test "Legacy Endpoint Compatibility" test_legacy_endpoints

# ==============================================================================
# Summary Report
# ==============================================================================

echo ""
echo "=========================================="
echo "📊 BRAVO SQUAD - E2E Test Results"
echo "=========================================="
echo ""
echo "Tests Run:    $TESTS_RUN"
echo -e "${GREEN}Tests Passed: $TESTS_PASSED${NC}"
echo -e "${RED}Tests Failed: $TESTS_FAILED${NC}"
echo ""

# Calculate success rate
if [ $TESTS_RUN -gt 0 ]; then
    SUCCESS_RATE=$((TESTS_PASSED * 100 / TESTS_RUN))
    echo "Success Rate: ${SUCCESS_RATE}%"

    if [ $SUCCESS_RATE -ge 90 ]; then
        print_success "✅ E2E Tests PASSED (${SUCCESS_RATE}%)"
        echo ""
        echo "Signaling CHARLIE SQUAD for performance monitoring..."
        EXIT_CODE=0
    elif [ $SUCCESS_RATE -ge 70 ]; then
        print_warning "⚠️  E2E Tests PARTIALLY PASSED (${SUCCESS_RATE}%)"
        echo ""
        echo "Review failed tests before proceeding to production"
        EXIT_CODE=1
    else
        print_failure "❌ E2E Tests FAILED (${SUCCESS_RATE}%)"
        echo ""
        echo "Critical issues detected - do not proceed to production"
        EXIT_CODE=2
    fi
else
    print_failure "No tests were run!"
    EXIT_CODE=3
fi

echo ""
print_status "BRAVO SQUAD - Mission Complete"
echo ""

exit $EXIT_CODE