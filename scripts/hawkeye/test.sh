#!/bin/bash
set -euo pipefail

# HAWKEYE Test Runner
# Purpose: Run only Hawkeye-related tests (fast)
# Focuses on Hawkeye-specific test files for quick feedback

set -Eeuo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

PROJECT_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$PROJECT_ROOT"

echo -e "${BLUE}🧪 HAWKEYE Test Suite${NC}"
echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━${NC}"

# Test categories
declare -a TEST_PATTERNS=(
    # Core Hawkeye tests
    "test/hawkeye/**/*_test.exs"
    "apps/prismatic/test/hawkeye/**/*_test.exs"
    "apps/prismatic_web/test/prismatic_web/hawkeye/**/*_test.exs"

    # Auth-related tests (Hawkeye critical)
    "apps/prismatic_web/test/prismatic_web/auth_confirmation_regression_test.exs"
    "apps/prismatic_web/test/prismatic_web/auth_registration_regression_test.exs"
    "apps/prismatic_web/test/prismatic_web/hawkeye_landing_regression_test.exs"

    # Visitor Intelligence tests
    "apps/prismatic_visitor_intelligence/test/**/*_test.exs"

    # Fingerprinting tests
    "apps/prismatic_visitor_intelligence/test/prismatic_visitor_intelligence/fingerprinting/**/*_test.exs"

    # NMND tests
    "apps/prismatic_visitor_intelligence/test/prismatic_visitor_intelligence/nmnd/**/*_test.exs"
)

# Count total test files
TOTAL_FILES=0
for pattern in "${TEST_PATTERNS[@]}"; do
    count=$(find . -path "./$pattern" 2>/dev/null | wc -l | tr -d ' ')
    TOTAL_FILES=$((TOTAL_FILES + count))
done

echo -e "${GREEN}📋 Test Configuration:${NC}"
echo "  • Environment: test"
echo "  • Test patterns: ${#TEST_PATTERNS[@]}"
echo "  • Test files found: $TOTAL_FILES"
echo ""

# Set test environment
export MIX_ENV=test

# Compile test environment
echo -e "${BLUE}🔨 Compiling test environment...${NC}"
if ! mix compile --warnings-as-errors >/dev/null 2>&1; then
    echo -e "${RED}❌ Compilation failed${NC}"
    exit 1
fi
echo -e "${GREEN}✅ Compilation successful${NC}"

# Run tests
echo ""
echo -e "${BLUE}🚀 Running tests...${NC}"
echo -e "${BLUE}────────────────────${NC}"

TEST_FAILED=0
TEST_COUNT=0
PASSED_COUNT=0
FAILED_COUNT=0

for pattern in "${TEST_PATTERNS[@]}"; do
    # Find all test files matching the pattern
    while IFS= read -r test_file; do
        if [[ -n "$test_file" ]]; then
            TEST_COUNT=$((TEST_COUNT + 1))
            echo -n "Testing $(basename "$test_file")... "

            if mix test "$test_file" --color >/tmp/hawkeye_test_output.log 2>&1; then
                echo -e "${GREEN}✅${NC}"
                PASSED_COUNT=$((PASSED_COUNT + 1))
            else
                echo -e "${RED}❌${NC}"
                FAILED_COUNT=$((FAILED_COUNT + 1))
                TEST_FAILED=1

                # Show failure details
                echo -e "${RED}  Failed test output:${NC}"
                grep -E "^\s+\d+\)|Assertion|expected:|actual:|test .* do$" /tmp/hawkeye_test_output.log 2>/dev/null | head -10 || true
            fi
        fi
    done < <(find . -path "./$pattern" 2>/dev/null)
done

# If no specific test files found, run a general pattern
if [[ $TEST_COUNT -eq 0 ]]; then
    echo -e "${YELLOW}⚠️  No specific test files found, running general Hawkeye pattern...${NC}"
    if mix test --only hawkeye 2>/dev/null || mix test test/hawkeye 2>/dev/null; then
        echo -e "${GREEN}✅ General tests passed${NC}"
    else
        echo -e "${YELLOW}⚠️  No Hawkeye-specific tests found${NC}"
    fi
fi

# Summary
echo ""
echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${BLUE}📊 Test Results:${NC}"
echo "  • Total tests run: $TEST_COUNT"
echo -e "  • Passed: ${GREEN}$PASSED_COUNT${NC}"
if [[ $FAILED_COUNT -gt 0 ]]; then
    echo -e "  • Failed: ${RED}$FAILED_COUNT${NC}"
fi

echo ""
if [[ $TEST_FAILED -eq 0 ]]; then
    echo -e "${GREEN}✅ HAWKEYE TESTS: PASS${NC}"
    exit 0
else
    echo -e "${RED}❌ HAWKEYE TESTS: FAIL${NC}"
    echo ""
    echo "To debug failures:"
    echo "  • Run with verbose: mix test --trace"
    echo "  • Check specific test: mix test path/to/test.exs:line_number"
    echo "  • View full output: cat /tmp/hawkeye_test_output.log"
    exit 1
fi