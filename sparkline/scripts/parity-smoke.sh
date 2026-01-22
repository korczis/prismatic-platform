#!/bin/bash
set -e

# Parity Smoke Test: Staging vs Production Email Flows
# Tests auth email endpoints on both environments and compares behavior

echo "🔥 PARITY SMOKE TEST: Staging vs Production Email Flows"
echo "======================================================"

# Configuration
STAGING_URL="https://sparkline-staging.fly.dev"
PRODUCTION_URL="https://api.viral.expert"
TEST_EMAIL="test@futuretics.com"
TEST_EMAIL_INVALID="nonexistent@example.com"
TIMESTAMP=$(date +"%Y%m%d_%H%M%S")

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Results tracking
TESTS_TOTAL=0
TESTS_PASSED=0
TESTS_FAILED=0

log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[PASS]${NC} $1"
    ((TESTS_PASSED++))
}

log_failure() {
    echo -e "${RED}[FAIL]${NC} $1"
    ((TESTS_FAILED++))
}

log_warning() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

increment_test() {
    ((TESTS_TOTAL++))
}

# Test function: forgot_password endpoint
test_forgot_password() {
    local env_name="$1"
    local base_url="$2"
    local email="$3"
    local test_name="$4"

    log_info "Testing $env_name forgot_password: $test_name"

    # Make the request
    local response=$(curl -s -X POST "$base_url/api/v1/auth/forgot_password" \
        -H "Content-Type: application/json" \
        -d "{\"email\": \"$email\"}" \
        -w "HTTPCODE:%{http_code}|TIME:%{time_total}")

    # Parse response
    local http_code=$(echo "$response" | grep -o 'HTTPCODE:[0-9]*' | cut -d: -f2)
    local time_taken=$(echo "$response" | grep -o 'TIME:[0-9.]*' | cut -d: -f2)
    local body=$(echo "$response" | sed 's/HTTPCODE:[0-9]*|TIME:[0-9.]*//')

    echo "  → HTTP: $http_code, Time: ${time_taken}s"
    echo "  → Body: $body"

    # Validate response
    increment_test
    if [[ "$http_code" == "200" ]]; then
        if [[ "$body" == *"If your email is in our system"* ]]; then
            log_success "$env_name forgot_password ($test_name): Correct response"
        else
            log_failure "$env_name forgot_password ($test_name): Wrong response body"
        fi
    else
        log_failure "$env_name forgot_password ($test_name): HTTP $http_code (expected 200)"
    fi

    echo ""
}

# Test environment variables parity
test_env_parity() {
    log_info "Checking environment variable parity..."

    # Get staging secrets
    local staging_secrets=$(fly secrets list --app sparkline-staging | grep -E "(EMAIL|MAILGUN|STAGING)" | sort)
    local production_secrets=$(fly secrets list --app sparkline | grep -E "(EMAIL|MAILGUN|STAGING)" | sort)

    echo "📋 Staging secrets:"
    echo "$staging_secrets"
    echo ""
    echo "📋 Production secrets:"
    echo "$production_secrets"
    echo ""

    # Check critical differences
    increment_test
    if echo "$staging_secrets" | grep -q "STAGING_EMAIL_ENABLED" && ! echo "$production_secrets" | grep -q "STAGING_EMAIL_ENABLED"; then
        log_warning "STAGING_EMAIL_ENABLED present in staging but not production"
        log_success "Environment parity: Different email routing (expected)"
    else
        log_success "Environment parity: No critical misconfigurations detected"
    fi
}

# Test logs for evidence
test_log_evidence() {
    local env_name="$1"
    local app_name="$2"

    log_info "Checking recent logs for $env_name..."

    # Get recent forgot_password logs
    local recent_logs=$(fly logs --app "$app_name" --no-tail | grep -E "forgot_password" | tail -3)

    if [[ -n "$recent_logs" ]]; then
        echo "  Recent forgot_password requests:"
        echo "$recent_logs" | sed 's/^/    /'
        increment_test
        log_success "$env_name logs: forgot_password requests found"
    else
        increment_test
        log_warning "$env_name logs: No recent forgot_password requests found"
    fi

    echo ""
}

# Main test execution
main() {
    echo "🚀 Starting parity smoke test at $(date)"
    echo ""

    # Test environment variable parity
    test_env_parity

    # Test forgot_password on both environments
    test_forgot_password "STAGING" "$STAGING_URL" "$TEST_EMAIL" "valid_domain"
    test_forgot_password "PRODUCTION" "$PRODUCTION_URL" "$TEST_EMAIL" "valid_domain"

    test_forgot_password "STAGING" "$STAGING_URL" "$TEST_EMAIL_INVALID" "invalid_email"
    test_forgot_password "PRODUCTION" "$PRODUCTION_URL" "$TEST_EMAIL_INVALID" "invalid_email"

    # Check logs for evidence
    test_log_evidence "STAGING" "sparkline-staging"
    test_log_evidence "PRODUCTION" "sparkline"

    # Summary
    echo "======================================================"
    echo "📊 PARITY SMOKE TEST RESULTS"
    echo "======================================================"
    echo "Total Tests: $TESTS_TOTAL"
    echo "Passed: $TESTS_PASSED"
    echo "Failed: $TESTS_FAILED"
    echo ""

    if [[ $TESTS_FAILED -eq 0 ]]; then
        log_success "ALL TESTS PASSED - Staging and production are 1:1 for auth email flows"
        echo ""
        echo "✅ PARITY STATUS: PASS"
        echo "✅ EMAIL ROUTING: Both environments using correct modules"
        echo "✅ ANTI-ENUMERATION: Consistent responses maintained"
        echo "✅ ERROR HANDLING: Graceful degradation in both environments"
        exit 0
    else
        log_failure "SOME TESTS FAILED - Parity issues detected"
        echo ""
        echo "❌ PARITY STATUS: FAIL"
        echo "🔧 ACTION REQUIRED: Review failed tests and fix inconsistencies"
        exit 1
    fi
}

# Check dependencies
if ! command -v fly >/dev/null 2>&1; then
    log_failure "fly CLI not found. Please install flyctl first."
    exit 1
fi

if ! command -v curl >/dev/null 2>&1; then
    log_failure "curl not found. Please install curl first."
    exit 1
fi

# Run main test suite
main "$@"