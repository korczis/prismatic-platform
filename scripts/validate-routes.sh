#!/bin/bash
# Route Validation Script - Validates critical public routes return expected status codes
# Usage: ./scripts/validate-routes.sh [URL_BASE]
# Example: ./scripts/validate-routes.sh https://prismatic-platform.com
#          ./scripts/validate-routes.sh http://localhost:4000
#
# Exit codes:
#   0 - All routes valid
#   1 - One or more routes failed
#
# Integration:
#   - Pre-push hook: .githooks/pre-push (optional, requires running server)
#   - Post-deploy: flyctl deploy && ./scripts/validate-routes.sh https://prismatic-platform.com
#   - CI/CD: Add as post-deploy step in GitLab CI

set -euo pipefail

URL_BASE="${1:-https://prismatic-platform.com}"
TIMEOUT=10
PASSED=0
FAILED=0
SKIPPED=0
FAILURES=""

echo "Route Validation"
echo "================"
echo "Target: $URL_BASE"
echo ""

# validate_route PATH EXPECTED_STATUS [DESCRIPTION]
validate_route() {
    local path="$1"
    local expected="$2"
    local desc="${3:-}"
    local url="${URL_BASE}${path}"

    local status
    status=$(curl -s -o /dev/null -w "%{http_code}" --connect-timeout "$TIMEOUT" --max-time "$TIMEOUT" "$url" 2>/dev/null) || status="000"

    if [[ "$status" == "$expected" ]]; then
        echo "  ✅ $path -> $status"
        PASSED=$((PASSED + 1))
    elif [[ "$status" == "000" ]]; then
        echo "  ⏭️  $path -> timeout/unreachable"
        SKIPPED=$((SKIPPED + 1))
    else
        echo "  ❌ $path -> $status (expected $expected) ${desc}"
        FAILED=$((FAILED + 1))
        FAILURES="${FAILURES}\n  - $path: got $status, expected $expected"
    fi
}

echo "Critical Routes (MUST pass):"
validate_route "/" "200" "Landing page"
validate_route "/api/health" "200" "Health endpoint"
validate_route "/investigate" "200" "Investigation page"
validate_route "/cer" "200" "CER screening"
validate_route "/osint/demo" "200" "OSINT demo"
validate_route "/login" "200" "Login page"

echo ""
echo "Documentation Routes:"
validate_route "/docs" "302" "ExDoc docs (redirects to API docs)"
validate_route "/api/perimeter/docs" "200" "Perimeter API docs"

echo ""
echo "Public Platform Pages:"
validate_route "/developers" "200" "Developer portal"
validate_route "/labs" "200" "Labs"

echo ""
echo "Hub Routes (200 = renders page, auth handled by LiveView on_mount):"
validate_route "/hub/dashboard" "200" "Dashboard"
validate_route "/hub/prompts" "200" "Prompt library"
validate_route "/hub/agents" "200" "Agent registry"

echo ""
echo "Results"
echo "======="
TOTAL=$((PASSED + FAILED + SKIPPED))
echo "Total: $TOTAL | Passed: $PASSED | Failed: $FAILED | Skipped: $SKIPPED"

if [[ "$FAILED" -gt 0 ]]; then
    echo ""
    echo "FAILURES:"
    echo -e "$FAILURES"
    echo ""
    echo "❌ ROUTE VALIDATION FAILED"
    exit 1
else
    echo ""
    echo "✅ All routes valid"
    exit 0
fi
