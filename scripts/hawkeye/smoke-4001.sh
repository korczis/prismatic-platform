#!/bin/bash
set -euo pipefail

# HAWKEYE Smoke Test (Port 4001)
# Purpose: Verify Hawkeye endpoint is functional
# Optional: SEED=1 enables authenticated testing with seeded user
# Target: <= 100 lines (slightly expanded for auth testing)

set -Eeuo pipefail

BASE_URL="${BASE_URL:-http://127.0.0.1:4001}"
RETRIES=20
RETRY_DELAY=1
SEED_MODE="${SEED:-0}"

echo "🔍 Testing HAWKEYE endpoint: $BASE_URL"
if [[ "$SEED_MODE" == "1" ]]; then
    echo "🌱 Seed mode enabled - will test authentication"
fi

# Wait for server
wait_for_server() {
    for i in $(seq 1 $RETRIES); do
        if curl -sf --max-time 3 "$BASE_URL" >/dev/null 2>&1; then
            echo "✅ Server ready (${i}s)"
            return 0
        fi
        echo "⏳ Waiting for server... (${i}/${RETRIES})"
        sleep $RETRY_DELAY
    done
    echo "❌ Server not ready after ${RETRIES}s"
    return 1
}

# Test root page
test_root() {
    echo "🧪 Testing GET /"
    response=$(curl -sf "$BASE_URL" 2>/dev/null || echo "ERROR")

    [[ "$response" != "ERROR" ]] || { echo "❌ GET / failed"; return 1; }
    [[ "$response" == *"<!DOCTYPE html"* ]] || { echo "❌ Missing <!DOCTYPE html>"; return 1; }
    [[ "$response" == *"/assets/app"*".css"* ]] || { echo "❌ Missing assets"; return 1; }

    echo "✅ GET / - OK"
}

# Test health endpoint
test_health() {
    echo "🧪 Testing GET /api/health"
    status=$(curl -sf -o /dev/null -w "%{http_code}" "$BASE_URL/api/health" 2>/dev/null || echo "000")

    if [[ "$status" != "200" ]]; then
        echo "❌ GET /api/health failed ($status)"
        return 1
    fi

    echo "✅ GET /api/health - OK"
    return 0
}

# Test auth routes
test_auth_routes() {
    echo "🧪 Testing auth routes"

    # Test /login route (should return 200)
    echo "  Testing GET /login..."
    login_status=$(curl -sf -o /dev/null -w "%{http_code}" "$BASE_URL/login" 2>/dev/null || echo "000")
    if [[ "$login_status" != "200" ]]; then
        echo "❌ GET /login failed (expected 200, got $login_status)"
        return 1
    fi
    echo "  ✅ GET /login - 200 OK"

    # Test /register route (should return 200)
    echo "  Testing GET /register..."
    register_status=$(curl -sf -o /dev/null -w "%{http_code}" "$BASE_URL/register" 2>/dev/null || echo "000")
    if [[ "$register_status" != "200" ]]; then
        echo "❌ GET /register failed (expected 200, got $register_status)"
        return 1
    fi
    echo "  ✅ GET /register - 200 OK"

    # Test /dashboard route (should redirect to /login when unauthenticated)
    echo "  Testing GET /dashboard (unauthenticated)..."
    dashboard_response=$(curl -sI "$BASE_URL/dashboard" 2>/dev/null || echo "ERROR")
    dashboard_status=$(echo "$dashboard_response" | head -n1 | grep -oE '[0-9]{3}' || echo "000")

    if [[ "$dashboard_status" != "302" ]]; then
        echo "❌ GET /dashboard failed (expected 302 redirect, got $dashboard_status)"
        return 1
    fi

    # Verify redirect location points to /login
    dashboard_location=$(echo "$dashboard_response" | grep -i "location:" | cut -d: -f2- | tr -d '\r\n ' || echo "")
    if [[ "$dashboard_location" != *"/login"* ]]; then
        echo "❌ GET /dashboard redirect location wrong (expected /login, got: $dashboard_location)"
        return 1
    fi
    echo "  ✅ GET /dashboard - 302 redirects to /login"

    echo "✅ Auth routes - ALL PASS"
    return 0
}

# Test authenticated flow (SEED mode only)
test_authenticated_flow() {
    echo "🧪 Testing authenticated flow"

    # Seed the test user
    echo "  Seeding smoke test user..."
    if ! (cd "$(dirname "$0")/../.." && mix hawkeye.seed_smoke_user 2>&1 | grep -q "Smoke test user ready"); then
        echo "❌ Failed to seed smoke test user"
        return 1
    fi
    echo "  ✅ Smoke user seeded"

    # Test login with seeded credentials
    echo "  Testing POST /login with smoke credentials..."
    login_response=$(curl -s -X POST "$BASE_URL/login" \
        -H "Content-Type: application/x-www-form-urlencoded" \
        -d "user[email]=smoke@hawkeye.test&user[password]=SmokeTest123!" \
        -D - \
        -o /dev/null \
        2>/dev/null || echo "ERROR")

    if [[ "$login_response" == "ERROR" ]]; then
        echo "❌ POST /login request failed"
        return 1
    fi

    # Check for redirect status (302 or 303)
    login_status=$(echo "$login_response" | head -n1 | grep -oE '[0-9]{3}' || echo "000")
    if [[ "$login_status" != "302" && "$login_status" != "303" ]]; then
        echo "❌ POST /login failed (expected 302/303 redirect, got $login_status)"
        return 1
    fi

    # Verify redirect to dashboard
    login_location=$(echo "$login_response" | grep -i "location:" | cut -d: -f2- | tr -d '\r\n ' || echo "")
    if [[ "$login_location" != *"/dashboard"* ]]; then
        echo "❌ POST /login redirect location wrong (expected /dashboard, got: $login_location)"
        return 1
    fi

    echo "  ✅ POST /login - redirects to /dashboard"
    echo "✅ Authenticated flow - PASS"
    return 0
}

# Run tests
main() {
    local failed=0

    wait_for_server || exit 1

    test_root || failed=1
    test_health || failed=1
    test_auth_routes || failed=1

    # Run authenticated tests if SEED=1
    if [[ "$SEED_MODE" == "1" ]]; then
        test_authenticated_flow || failed=1
    fi

    echo ""
    if [[ $failed -eq 0 ]]; then
        echo "✅ HAWKEYE-4001: PASS"
        exit 0
    else
        echo "❌ HAWKEYE-4001: FAIL"
        exit 1
    fi
}

main "$@"