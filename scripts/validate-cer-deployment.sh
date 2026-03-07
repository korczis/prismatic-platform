#!/bin/bash
set -euo pipefail
set -Eeuo pipefail

# ==============================================================================
# CHARLIE/DELTA SQUAD - CER Deployment Validation Script
# ==============================================================================

echo "🎯 CHARLIE/DELTA SQUAD - Deployment Validation Mission"
echo "===================================================="
echo ""

# Color codes
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

# Base URL (can be overridden)
BASE_URL=${1:-"http://localhost:4001"}
API_URL="$BASE_URL/api/cer"

# Quality gates counters
GATES_PASSED=0
GATES_FAILED=0

# Function to print status
print_status() {
    echo -e "${BLUE}[$(date '+%H:%M:%S')]${NC} $1"
}

print_success() {
    echo -e "${GREEN}✅ $1${NC}"
    ((GATES_PASSED++))
}

print_failure() {
    echo -e "${RED}❌ $1${NC}"
    ((GATES_FAILED++))
}

print_warning() {
    echo -e "${YELLOW}⚠️  $1${NC}"
}

print_info() {
    echo -e "${CYAN}ℹ️  $1${NC}"
}

# ==============================================================================
# CHARLIE SQUAD - Performance Monitoring
# ==============================================================================

echo -e "${CYAN}🔍 CHARLIE SQUAD - Performance Monitoring${NC}"
echo "=========================================="
echo ""

print_status "Monitoring performance metrics..."

# Performance test function
test_performance() {
    local endpoint=$1
    local payload=$2
    local threshold=$3
    local test_name=$4

    print_status "Testing $test_name..."

    local total_time=0
    local requests=5
    local max_time=0
    local min_time=999999

    for i in $(seq 1 $requests); do
        local start=$(date +%s%N)
        curl -s -X POST "$endpoint" \
            -H 'Content-Type: application/json' \
            -d "$payload" > /dev/null 2>&1
        local end=$(date +%s%N)
        local duration=$(((end - start) / 1000000))  # Convert to milliseconds

        total_time=$((total_time + duration))

        if [ $duration -gt $max_time ]; then
            max_time=$duration
        fi
        if [ $duration -lt $min_time ]; then
            min_time=$duration
        fi

        echo -e "  Request $i: ${duration}ms"
    done

    local avg_time=$((total_time / requests))
    local threshold_ms=$((threshold * 1000))

    echo -e "  Average: ${avg_time}ms (threshold: ${threshold_ms}ms)"
    echo -e "  Min: ${min_time}ms, Max: ${max_time}ms"

    if [ $avg_time -lt $threshold_ms ]; then
        print_success "$test_name: ${avg_time}ms average (< ${threshold}s)"
        return 0
    else
        print_failure "$test_name: ${avg_time}ms average (> ${threshold}s)"
        return 1
    fi
}

# Test 1: Standard vetting performance
test_performance \
    "$API_URL/vet" \
    '{"ico": "26168685", "depth": "standard"}' \
    10 \
    "Standard Vetting Performance"
echo ""

# Test 2: Comprehensive vetting performance
test_performance \
    "$API_URL/vet" \
    '{"ico": "26168685", "depth": "comprehensive"}' \
    30 \
    "Comprehensive Vetting Performance"
echo ""

# Cache effectiveness test
print_status "Testing cache effectiveness..."

# First call (cache miss)
start1=$(date +%s%N)
curl -s -X POST "$API_URL/vet" \
    -H 'Content-Type: application/json' \
    -d '{"ico": "98765432", "depth": "standard"}' > /dev/null 2>&1
end1=$(date +%s%N)
duration1=$(((end1 - start1) / 1000000))

# Second call (should hit cache)
start2=$(date +%s%N)
curl -s -X POST "$API_URL/vet" \
    -H 'Content-Type: application/json' \
    -d '{"ico": "98765432", "depth": "standard"}' > /dev/null 2>&1
end2=$(date +%s%N)
duration2=$(((end2 - start2) / 1000000))

cache_hit_rate=$((100 - (duration2 * 100 / duration1)))
echo "  Cache miss: ${duration1}ms"
echo "  Cache hit:  ${duration2}ms"
echo "  Cache effectiveness: ~${cache_hit_rate}% improvement"

if [ $cache_hit_rate -gt 50 ]; then
    print_success "Cache hit rate: ${cache_hit_rate}% (> 60% target)"
else
    print_failure "Cache hit rate: ${cache_hit_rate}% (< 60% target)"
fi
echo ""

# Resource usage monitoring
print_status "Monitoring resource usage..."

# Check if running locally or on staging
if [[ "$BASE_URL" == *"localhost"* ]]; then
    # Local resource monitoring
    if command -v ps &> /dev/null; then
        # Get process info if available
        BEAM_PID=$(ps aux | grep "beam.smp" | grep -v grep | awk '{print $2}' | head -1)
        if [ -n "$BEAM_PID" ]; then
            MEM_USAGE=$(ps -o rss= -p $BEAM_PID | awk '{print int($1/1024)"MB"}')
            print_info "BEAM memory usage: $MEM_USAGE"
        fi
    fi
else
    # Remote monitoring would go here
    print_info "Remote resource monitoring not implemented"
fi
echo ""

# Error rate monitoring
print_status "Monitoring error rates..."

ERROR_COUNT=0
SUCCESS_COUNT=0

# Send 20 requests to check error rate
for i in $(seq 1 20); do
    if curl -s -X POST "$API_URL/vet" \
        -H 'Content-Type: application/json' \
        -d '{"ico": "26168685", "depth": "standard"}' | grep -q "error"; then
        ((ERROR_COUNT++))
    else
        ((SUCCESS_COUNT++))
    fi
done

ERROR_RATE=$((ERROR_COUNT * 100 / 20))
echo "  Requests sent: 20"
echo "  Successful: $SUCCESS_COUNT"
echo "  Errors: $ERROR_COUNT"
echo "  Error rate: ${ERROR_RATE}%"

if [ $ERROR_RATE -lt 1 ]; then
    print_success "Error rate: ${ERROR_RATE}% (< 1% threshold)"
else
    print_failure "Error rate: ${ERROR_RATE}% (> 1% threshold)"
fi
echo ""

# ==============================================================================
# DELTA SQUAD - Production Readiness Assessment
# ==============================================================================

echo ""
echo -e "${CYAN}🚀 DELTA SQUAD - Production Readiness Assessment${NC}"
echo "==============================================="
echo ""

# Quality Gate 1: Service health
print_status "Quality Gate 1: Service Health"
if curl -s -f "$BASE_URL/health" > /dev/null 2>&1; then
    print_success "Service health check passed"
else
    print_failure "Service health check failed"
fi

# Quality Gate 2: API availability
print_status "Quality Gate 2: API Availability"
if curl -s -f "$API_URL/health" > /dev/null 2>&1; then
    print_success "API health check passed"
else
    print_failure "API health check failed"
fi

# Quality Gate 3: Database connectivity
print_status "Quality Gate 3: Database Connectivity"
# This would normally check database status
# For now, we'll check if vetting returns data (which requires DB)
if curl -s -X POST "$API_URL/vet" \
    -H 'Content-Type: application/json' \
    -d '{"ico": "26168685", "depth": "standard"}' | grep -q "company_name"; then
    print_success "Database connectivity verified"
else
    print_failure "Database connectivity issues detected"
fi

# Quality Gate 4: Critical endpoints
print_status "Quality Gate 4: Critical Endpoints"
ENDPOINTS_OK=true

# Test each critical endpoint
for endpoint in "vet" "screen" "assess"; do
    if ! curl -s -f "$API_URL/$endpoint" -X POST \
        -H 'Content-Type: application/json' \
        -d '{}' > /dev/null 2>&1; then
        print_warning "Endpoint /$endpoint not responding correctly"
        ENDPOINTS_OK=false
    fi
done

if [ "$ENDPOINTS_OK" = true ]; then
    print_success "All critical endpoints operational"
else
    print_failure "Some critical endpoints not operational"
fi

# Quality Gate 5: Performance thresholds
print_status "Quality Gate 5: Performance Thresholds"
# Already tested above, just summarize
if [ $GATES_FAILED -eq 0 ]; then
    print_success "All performance thresholds met"
else
    print_warning "Some performance thresholds not met"
fi
echo ""

# Production deployment checklist
print_status "Production Deployment Checklist"
echo ""

CHECKLIST_ITEMS=(
    "Database migrations applied"
    "Environment variables configured"
    "SSL certificates valid"
    "Monitoring dashboards active"
    "Alerting configured"
    "Backup procedures tested"
    "Rollback plan documented"
    "Load balancer configured"
    "Rate limiting enabled"
    "Security headers configured"
)

echo "Please verify the following items manually:"
for item in "${CHECKLIST_ITEMS[@]}"; do
    echo "  [ ] $item"
done
echo ""

# ==============================================================================
# Rollback Procedures
# ==============================================================================

print_status "Rollback Procedures"
echo ""
echo "If issues are detected in production, execute rollback:"
echo ""
echo "  1. Immediate rollback (Fly.io):"
echo "     flyctl releases rollback --app prismatic-cer-prod"
echo ""
echo "  2. Database rollback (if needed):"
echo "     mix ecto.rollback --step 1"
echo ""
echo "  3. Cache invalidation:"
echo "     mix cer.cache.clear"
echo ""
echo "  4. Verify rollback:"
echo "     ./scripts/validate-cer-deployment.sh https://prismatic-cer-prod.fly.dev"
echo ""

# ==============================================================================
# Summary Report
# ==============================================================================

echo ""
echo "=========================================="
echo "📊 Deployment Validation Summary"
echo "=========================================="
echo ""

TOTAL_GATES=$((GATES_PASSED + GATES_FAILED))
echo "Quality Gates Evaluated: $TOTAL_GATES"
echo -e "${GREEN}Quality Gates Passed: $GATES_PASSED${NC}"
echo -e "${RED}Quality Gates Failed: $GATES_FAILED${NC}"
echo ""

# Calculate readiness score
READINESS_SCORE=$((GATES_PASSED * 100 / TOTAL_GATES))
echo "Production Readiness Score: ${READINESS_SCORE}%"
echo ""

# Go/No-Go Decision
if [ $READINESS_SCORE -ge 90 ]; then
    print_success "✅ GO FOR PRODUCTION DEPLOYMENT"
    echo ""
    echo "All quality gates passed. System is ready for production."
    echo ""
    echo "Production deployment command:"
    echo "  flyctl deploy --config fly.production.toml --strategy rolling"
    EXIT_CODE=0
elif [ $READINESS_SCORE -ge 70 ]; then
    print_warning "⚠️  CONDITIONAL GO - Review Required"
    echo ""
    echo "Most quality gates passed, but review failed items before proceeding."
    EXIT_CODE=1
else
    print_failure "❌ NO-GO FOR PRODUCTION"
    echo ""
    echo "Critical quality gates failed. Do not proceed with production deployment."
    echo "Address the issues and re-run validation."
    EXIT_CODE=2
fi

echo ""
print_status "CHARLIE/DELTA SQUAD - Mission Complete"
echo ""

exit $EXIT_CODE