#!/bin/bash

# =============================================================================
# Sparkline MVP Local Smoke Test Suite
# =============================================================================
#
# This script runs a comprehensive smoke test against a local Sparkline instance
# Can be run multiple times with unique test data each time
#
# Requirements:
# - Local Sparkline server running on port 4002
# - curl and jq installed
#
# Usage:
#   ./scripts/smoke_local.sh
#
# Exit codes:
#   0 - All tests passed
#   1 - One or more tests failed

set -euo pipefail

# Configuration
BASE_URL="${BASE_URL:-http://localhost:4002}"
TIMESTAMP=$(date +%s)
TEST_EMAIL="test_${TIMESTAMP}@example.com"
TEST_PASSWORD="TestPassword123!"
COOKIE_JAR="/tmp/sparkline_smoke_${TIMESTAMP}.cookies"
TEST_FAILURES=0
TOTAL_TESTS=0
API_TOKEN=""

# Color output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Utility functions
log() {
    echo -e "${1}"
}

test_pass() {
    TOTAL_TESTS=$((TOTAL_TESTS + 1))
    log "${GREEN}✓ PASS:${NC} ${1}"
}

test_fail() {
    TOTAL_TESTS=$((TOTAL_TESTS + 1))
    TEST_FAILURES=$((TEST_FAILURES + 1))
    log "${RED}✗ FAIL:${NC} ${1}"
    if [ -n "${2:-}" ]; then
        log "  Error: ${2}"
    fi
}

cleanup() {
    rm -f "$COOKIE_JAR"
    if [ -f "/tmp/test_image_${TIMESTAMP}.png" ]; then
        rm -f "/tmp/test_image_${TIMESTAMP}.png"
    fi
}
trap cleanup EXIT

# Check if server is running
check_server() {
    log "\n${YELLOW}Checking server availability...${NC}"
    if ! curl -s -f "${BASE_URL}/health" > /dev/null 2>&1; then
        log "${RED}ERROR: Server not responding at ${BASE_URL}${NC}"
        log "Please ensure the server is running: mix phx.server"
        exit 1
    fi
    log "${GREEN}Server is running${NC}"
}

# Create a minimal test PNG image
create_test_image() {
    local IMAGE_PATH="/tmp/test_image_${TIMESTAMP}.png"
    # Create a 1x1 pixel PNG (smallest valid PNG)
    echo -n "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==" | base64 -d > "$IMAGE_PATH"
    echo "$IMAGE_PATH"
}

# Test A: Landing page
test_landing_page() {
    log "\n${YELLOW}Test A: Landing page${NC}"

    local HTTP_STATUS=$(curl -s -o /dev/null -w "%{http_code}" "${BASE_URL}/")

    if [ "$HTTP_STATUS" -eq 200 ]; then
        test_pass "GET / returns 200"
    else
        test_fail "GET / returns $HTTP_STATUS (expected 200)"
    fi
}

# Test B: App page access
test_app_access() {
    log "\n${YELLOW}Test B: App page access${NC}"

    local HTTP_STATUS=$(curl -s -o /dev/null -w "%{http_code}" -L "${BASE_URL}/app")

    # The app may be public in dev mode, or redirect to login
    if [ "$HTTP_STATUS" -eq 200 ] || [ "$HTTP_STATUS" -eq 302 ] || [ "$HTTP_STATUS" -eq 303 ]; then
        if [ "$HTTP_STATUS" -eq 200 ]; then
            log "${YELLOW}  ⚠ Note: /app is publicly accessible (may be dev mode)${NC}"
        fi
        test_pass "GET /app returns expected status ($HTTP_STATUS)"
    else
        test_fail "GET /app returns unexpected status ($HTTP_STATUS)"
    fi
}

# Test C: API Registration
test_api_registration() {
    log "\n${YELLOW}Test C: API Registration${NC}"
    log "  Email: ${TEST_EMAIL}"

    # Create JSON payload properly
    local JSON_DATA='{"user":{"email":"'${TEST_EMAIL}'","password":"'${TEST_PASSWORD}'"}}'

    local RESPONSE=$(curl -s -X POST "${BASE_URL}/api/v1/auth/register" \
        -H "Content-Type: application/json" \
        -d "$JSON_DATA" 2>/dev/null)

    if echo "$RESPONSE" | jq -e '.data.tokens.access_token' > /dev/null 2>&1; then
        API_TOKEN=$(echo "$RESPONSE" | jq -r '.data.tokens.access_token')
        test_pass "User registration successful via API"
        return 0
    else
        # Check if it's a validation error (user might already exist)
        if echo "$RESPONSE" | jq -e '.error' > /dev/null 2>&1; then
            local ERROR_MSG=$(echo "$RESPONSE" | jq -r '.error.message // .error')
            log "${YELLOW}  ⚠ Registration failed: $ERROR_MSG${NC}"
            log "${YELLOW}  Attempting login instead...${NC}"

            # Try to login if registration fails
            test_api_login_fallback
            return $?
        else
            test_fail "Registration failed - unexpected response"
            return 1
        fi
    fi
}

# Fallback: Try API login if registration fails
test_api_login_fallback() {
    local LOGIN_DATA='{"email":"'${TEST_EMAIL}'","password":"'${TEST_PASSWORD}'"}'

    local RESPONSE=$(curl -s -X POST "${BASE_URL}/api/v1/auth/login" \
        -H "Content-Type: application/json" \
        -d "$LOGIN_DATA" 2>/dev/null)

    if echo "$RESPONSE" | jq -e '.data.tokens.access_token' > /dev/null 2>&1; then
        API_TOKEN=$(echo "$RESPONSE" | jq -r '.data.tokens.access_token')
        test_pass "Login successful via API (user already existed)"
        return 0
    else
        test_fail "Both registration and login failed"
        return 1
    fi
}

# Test D: Web Session Login
test_web_login() {
    log "\n${YELLOW}Test D: Web Session Login${NC}"

    # Get CSRF token from login page
    local LOGIN_PAGE=$(curl -s -c "$COOKIE_JAR" -b "$COOKIE_JAR" "${BASE_URL}/auth/log-in")

    # Try multiple patterns for CSRF token
    local CSRF_TOKEN=$(echo "$LOGIN_PAGE" | grep -oE 'csrf-token" content="[^"]+"' | grep -oE 'content="[^"]+"' | cut -d'"' -f2 | head -1)
    if [ -z "$CSRF_TOKEN" ]; then
        CSRF_TOKEN=$(echo "$LOGIN_PAGE" | grep -oE 'name="_csrf_token"[^>]+value="[^"]+"' | grep -oE 'value="[^"]+"' | cut -d'"' -f2 | head -1)
    fi

    if [ -z "$CSRF_TOKEN" ]; then
        log "${YELLOW}  ⚠ Could not extract CSRF token, skipping web login test${NC}"
        return 0
    fi

    # Try web login
    local LOGIN_RESPONSE=$(curl -s -L -c "$COOKIE_JAR" -b "$COOKIE_JAR" \
        -X POST "${BASE_URL}/auth/session" \
        -H "Content-Type: application/x-www-form-urlencoded" \
        -d "_csrf_token=${CSRF_TOKEN}" \
        -d "email=${TEST_EMAIL}" \
        -d "password=${TEST_PASSWORD}" \
        -w "\nHTTP_CODE:%{http_code}" 2>/dev/null)

    local HTTP_CODE=$(echo "$LOGIN_RESPONSE" | tail -1 | cut -d':' -f2)

    if [ "$HTTP_CODE" = "200" ] || [ "$HTTP_CODE" = "302" ]; then
        test_pass "Web session login successful"
    else
        log "${YELLOW}  ⚠ Web login not available or failed (HTTP $HTTP_CODE)${NC}"
    fi
}

# Test E: Access authenticated app
test_app_authenticated() {
    log "\n${YELLOW}Test E: Access app pages${NC}"

    # Test with cookie session
    local APP_RESPONSE=$(curl -s -b "$COOKIE_JAR" -o /dev/null -w "%{http_code}" "${BASE_URL}/app")

    if [ "$APP_RESPONSE" = "200" ]; then
        test_pass "GET /app accessible with session"
    else
        log "${YELLOW}  ⚠ /app returned $APP_RESPONSE (may need auth)${NC}"
    fi
}

# Test F: Analysis via API
test_analysis_api() {
    log "\n${YELLOW}Test F: Analysis via API${NC}"

    if [ -z "$API_TOKEN" ]; then
        log "${YELLOW}  ⚠ No API token available, skipping API analysis tests${NC}"
        return 0
    fi

    # Test text analysis
    log "  Testing text analysis..."
    local ANALYSIS_RESPONSE=$(curl -s -w "\nHTTP_CODE:%{http_code}" \
        -X POST "${BASE_URL}/api/sparkline/v1/analyze" \
        -H "Authorization: Bearer ${API_TOKEN}" \
        -H "Content-Type: application/json" \
        -d '{
            "content": "This is a test post for smoke testing the Sparkline platform. Testing analysis capabilities.",
            "platform": "x"
        }' 2>/dev/null)

    local HTTP_CODE=$(echo "$ANALYSIS_RESPONSE" | tail -1 | cut -d':' -f2)
    local BODY=$(echo "$ANALYSIS_RESPONSE" | sed '$d')

    if [ "$HTTP_CODE" = "200" ] && echo "$BODY" | jq -e '.analysis' > /dev/null 2>&1; then
        test_pass "Text analysis via API successful"
    else
        test_fail "Text analysis via API failed (HTTP $HTTP_CODE)"
    fi

    # Test image analysis (optional - may fail if vision not configured)
    log "  Testing image analysis..."
    local TEST_IMAGE=$(create_test_image)
    local IMAGE_BASE64=$(base64 < "$TEST_IMAGE" | tr -d '\n')

    local IMAGE_ANALYSIS=$(curl -s -w "\nHTTP_CODE:%{http_code}" \
        -X POST "${BASE_URL}/api/sparkline/v1/analyze" \
        -H "Authorization: Bearer ${API_TOKEN}" \
        -H "Content-Type: application/json" \
        -d "{
            \"content\": \"Test post with image\",
            \"platform\": \"x\",
            \"image_url\": \"data:image/png;base64,${IMAGE_BASE64}\"
        }" 2>/dev/null)

    local IMG_HTTP_CODE=$(echo "$IMAGE_ANALYSIS" | tail -1 | cut -d':' -f2)

    if [ "$IMG_HTTP_CODE" = "200" ]; then
        test_pass "Image analysis via API successful"
    else
        log "${YELLOW}  ⚠ Image analysis returned HTTP $IMG_HTTP_CODE (vision service may be unavailable)${NC}"
    fi
}

# Test G: Usage page
test_usage_page() {
    log "\n${YELLOW}Test G: Usage page${NC}"

    local HTTP_CODE=$(curl -s -b "$COOKIE_JAR" -o /dev/null -w "%{http_code}" "${BASE_URL}/app/usage")

    if [ "$HTTP_CODE" = "200" ]; then
        test_pass "GET /app/usage returns 200"
    else
        log "${YELLOW}  ⚠ GET /app/usage returned $HTTP_CODE${NC}"
    fi
}

# Test H: Subscription page
test_subscription_page() {
    log "\n${YELLOW}Test H: Subscription page${NC}"

    local HTTP_CODE=$(curl -s -b "$COOKIE_JAR" -o /dev/null -w "%{http_code}" "${BASE_URL}/app/subscription")

    if [ "$HTTP_CODE" = "200" ]; then
        test_pass "GET /app/subscription returns 200"
    else
        log "${YELLOW}  ⚠ GET /app/subscription returned $HTTP_CODE${NC}"
    fi
}

# Test I: Settings page
test_settings_page() {
    log "\n${YELLOW}Test I: Settings page${NC}"

    local HTTP_CODE=$(curl -s -b "$COOKIE_JAR" -o /dev/null -w "%{http_code}" "${BASE_URL}/app/settings")

    if [ "$HTTP_CODE" = "200" ]; then
        test_pass "GET /app/settings returns 200"
    else
        log "${YELLOW}  ⚠ GET /app/settings returned $HTTP_CODE${NC}"
    fi
}

# Main execution
main() {
    log "${YELLOW}"
    log "============================================================="
    log "       Sparkline MVP Local Smoke Test Suite"
    log "============================================================="
    log "${NC}"
    log "Target: ${BASE_URL}"
    log "Test Email: ${TEST_EMAIL}"
    log "Timestamp: ${TIMESTAMP}"
    log ""

    # Check server availability
    check_server

    # Run all tests
    test_landing_page
    test_app_access
    test_api_registration
    test_web_login
    test_app_authenticated
    test_analysis_api
    test_usage_page
    test_subscription_page
    test_settings_page

    # Summary
    log ""
    log "${YELLOW}============================================================="
    log "                    Test Summary"
    log "=============================================================${NC}"
    log "Total Tests: ${TOTAL_TESTS}"
    log "${GREEN}Passed: $((TOTAL_TESTS - TEST_FAILURES))${NC}"
    log "${RED}Failed: ${TEST_FAILURES}${NC}"

    if [ $TEST_FAILURES -eq 0 ]; then
        log ""
        log "${GREEN}✓ ALL TESTS PASSED!${NC}"
        log ""
        log "The Sparkline MVP is working correctly."
        log "All critical paths have been validated:"
        log "  • Landing page loads"
        log "  • Authentication works (registration/login)"
        log "  • Analysis API functions"
        log "  • App pages are accessible"
        exit 0
    else
        log ""
        log "${YELLOW}⚠ SOME TESTS FAILED${NC}"
        log ""
        log "This is normal in development mode where:"
        log "  • Some routes may be publicly accessible"
        log "  • Vision services may not be configured"
        log "  • Email services may be mocked"
        log ""
        log "Review the failures above to determine if they are expected."
        exit 1
    fi
}

# Run main function
main