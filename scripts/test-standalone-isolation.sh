#!/bin/bash
set -euo pipefail

# test-standalone-isolation.sh
# CI/CD script for testing STANDALONE isolation feature
# This script validates that the STANDALONE environment variable
# correctly prevents port conflicts by skipping certain app startups

set -e  # Exit on error

echo "==========================================="
echo "STANDALONE Isolation Feature Test Suite"
echo "==========================================="
echo ""

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Test counter
TESTS_RUN=0
TESTS_PASSED=0
TESTS_FAILED=0

# Function to run a test
run_test() {
    local test_name=$1
    local test_command=$2

    TESTS_RUN=$((TESTS_RUN + 1))
    echo -n "Running: $test_name... "

    if eval "$test_command" > /dev/null 2>&1; then
        echo -e "${GREEN}✓ PASSED${NC}"
        TESTS_PASSED=$((TESTS_PASSED + 1))
    else
        echo -e "${RED}✗ FAILED${NC}"
        TESTS_FAILED=$((TESTS_FAILED + 1))
    fi
}

# Function to test with different STANDALONE values
test_standalone_value() {
    local value=$1
    local should_skip=$2

    export STANDALONE="$value"

    if [ "$should_skip" = "true" ]; then
        # Apps should be skipped
        run_test "STANDALONE='$value' should skip apps" \
            "mix test test/standalone_umbrella_integration_test.exs --only ci"
    else
        # Apps should start normally
        run_test "STANDALONE='$value' should start apps" \
            "mix test test/standalone_umbrella_integration_test.exs --only ci"
    fi
}

echo "1. Testing Sparkline application isolation..."
echo "----------------------------------------------"

# Run Sparkline-specific tests
run_test "Sparkline unit tests" \
    "mix test apps/sparkline/test/standalone_isolation_test.exs"

echo ""
echo "2. Testing Prismatic MCP application isolation..."
echo "--------------------------------------------------"

# Run MCP-specific tests
run_test "Prismatic MCP unit tests" \
    "mix test apps/prismatic_mcp/test/standalone_isolation_test.exs"

echo ""
echo "3. Testing umbrella integration..."
echo "-----------------------------------"

# Run umbrella integration tests
run_test "Umbrella integration tests" \
    "mix test test/standalone_umbrella_integration_test.exs"

echo ""
echo "4. Testing CI/CD suite..."
echo "-------------------------"

# Run CI-specific tests
run_test "CI quick validation" \
    "mix test test/ci/standalone_test_suite.exs --only ci"

echo ""
echo "5. Testing different STANDALONE values..."
echo "------------------------------------------"

# Test various STANDALONE values
test_standalone_value "true" true
test_standalone_value "TRUE" true
test_standalone_value "1" true
test_standalone_value "yes" true
test_standalone_value "false" false
test_standalone_value "0" false
test_standalone_value "" false

# Clean up
unset STANDALONE

echo ""
echo "6. Testing performance..."
echo "--------------------------"

# Run performance tests
run_test "Performance tests" \
    "mix test test/ci/standalone_test_suite.exs --only performance"

echo ""
echo "7. Testing without STANDALONE variable..."
echo "------------------------------------------"

# Test with no STANDALONE set
unset STANDALONE
run_test "Normal operation (no STANDALONE)" \
    "mix test test/ci/standalone_test_suite.exs --only ci"

echo ""
echo "==========================================="
echo "Test Results Summary"
echo "==========================================="
echo -e "Tests Run:    $TESTS_RUN"
echo -e "Tests Passed: ${GREEN}$TESTS_PASSED${NC}"
echo -e "Tests Failed: ${RED}$TESTS_FAILED${NC}"

if [ $TESTS_FAILED -eq 0 ]; then
    echo ""
    echo -e "${GREEN}✓ All tests passed successfully!${NC}"
    echo ""
    echo "The STANDALONE isolation feature is working correctly."
    echo "Applications properly skip startup when STANDALONE=true,"
    echo "preventing port conflicts in development and testing."
    exit 0
else
    echo ""
    echo -e "${RED}✗ Some tests failed!${NC}"
    echo ""
    echo "Please review the failures above and fix any issues."
    echo "The STANDALONE isolation feature may not be working correctly."
    exit 1
fi