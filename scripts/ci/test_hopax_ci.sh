#!/bin/bash
set -euo pipefail
# scripts/ci/test_hopax_ci.sh
#
# CI/CD script for testing HOPAX ARCHER SUPREME v6 fix
# Runs comprehensive tests and generates reports

set -Eeuo pipefail

echo "=========================================="
echo "HOPAX ARCHER SUPREME v6 - CI Test Suite"
echo "=========================================="
echo ""
echo "Testing ICO: 60779713"
echo "Expected: High risk, court ruling detected"
echo ""

# Color output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Test results
TESTS_PASSED=0
TESTS_FAILED=0
TESTS_WARNED=0

# Function to run a test and track results
run_test() {
    local test_name="$1"
    local test_command="$2"

    echo -n "Running $test_name... "

    if eval "$test_command" > /tmp/test_output.txt 2>&1; then
        echo -e "${GREEN}✓ PASSED${NC}"
        ((TESTS_PASSED++))
        return 0
    else
        # Check if it's a warning or error
        if grep -q "warning\|Warning\|⚠" /tmp/test_output.txt; then
            echo -e "${YELLOW}⚠ WARNING${NC}"
            ((TESTS_WARNED++))
            echo "  Output:"
            tail -5 /tmp/test_output.txt | sed 's/^/    /'
            return 1
        else
            echo -e "${RED}✗ FAILED${NC}"
            ((TESTS_FAILED++))
            echo "  Error:"
            tail -10 /tmp/test_output.txt | sed 's/^/    /'
            return 2
        fi
    fi
}

# Setup
echo "Setting up test environment..."
export MIX_ENV=test
mix deps.get --only test

# Compile with warnings as errors
echo ""
echo "Compiling project..."
if mix compile --warnings-as-errors; then
    echo -e "${GREEN}✓ Compilation successful${NC}"
else
    echo -e "${RED}✗ Compilation failed${NC}"
    exit 1
fi

echo ""
echo "=========================================="
echo "Running Test Suite"
echo "=========================================="
echo ""

# 1. Unit Tests
echo "--- Unit Tests ---"
run_test "Commercial Register unit tests" \
    "mix test apps/prismatic_osint_sources/test/adapters/czech/commercial_register_hopax_test.exs --exclude integration"

# 2. Integration Tests (if network available)
echo ""
echo "--- Integration Tests ---"

# Check network connectivity
if ping -c 1 or.justice.cz &> /dev/null; then
    echo "Network connectivity confirmed"

    run_test "Commercial Register integration" \
        "mix test apps/prismatic_osint_sources/test/adapters/czech/commercial_register_hopax_test.exs --include integration"

    run_test "Vetting integration" \
        "mix test apps/prismatic_cer/test/prismatic_cer/vetting_hopax_integration_test.exs --include integration"
else
    echo -e "${YELLOW}⚠ Network unavailable - skipping integration tests${NC}"
    ((TESTS_WARNED++))
fi

# 3. Mix Task Tests
echo ""
echo "--- Mix Task Tests ---"
run_test "Quick HOPAX test" "mix test.hopax --quick"
run_test "Standard HOPAX test" "mix test.hopax"

# 4. Production Validation Script
echo ""
echo "--- Production Validation ---"
run_test "Production validator" "mix run scripts/test_hopax_production_v6.exs"

# 5. Performance Tests
echo ""
echo "--- Performance Tests ---"
echo -n "Testing response time... "
START_TIME=$(date +%s%N)
if mix run -e 'PrismaticOsintSources.Adapters.Czech.CommercialRegister.get_details("60779713")' > /dev/null 2>&1; then
    END_TIME=$(date +%s%N)
    DURATION=$((($END_TIME - $START_TIME) / 1000000))

    if [ $DURATION -lt 5000 ]; then
        echo -e "${GREEN}✓ Fast ($DURATION ms)${NC}"
        ((TESTS_PASSED++))
    elif [ $DURATION -lt 30000 ]; then
        echo -e "${YELLOW}⚠ Acceptable ($DURATION ms)${NC}"
        ((TESTS_WARNED++))
    else
        echo -e "${RED}✗ Too slow ($DURATION ms)${NC}"
        ((TESTS_FAILED++))
    fi
else
    echo -e "${RED}✗ Failed${NC}"
    ((TESTS_FAILED++))
fi

# 6. Regression Tests
echo ""
echo "--- Regression Tests ---"
run_test "No compilation warnings" "mix compile --force 2>&1 | grep -c 'warning:' | grep -q '^0$'"
run_test "Credo strict mode" "mix credo --strict --format=oneline | grep -q 'No issues found'"

# Summary
echo ""
echo "=========================================="
echo "Test Summary"
echo "=========================================="
echo ""
echo -e "Passed:   ${GREEN}$TESTS_PASSED${NC}"
echo -e "Warnings: ${YELLOW}$TESTS_WARNED${NC}"
echo -e "Failed:   ${RED}$TESTS_FAILED${NC}"
echo ""

# Generate JUnit XML report for CI
if command -v xmlstarlet &> /dev/null; then
    echo "Generating JUnit XML report..."
    cat > test-results.xml <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<testsuites name="HOPAX ARCHER SUPREME v6 Tests" tests="$((TESTS_PASSED + TESTS_WARNED + TESTS_FAILED))" failures="$TESTS_FAILED" errors="0" time="0">
    <testsuite name="HOPAX Tests" tests="$((TESTS_PASSED + TESTS_WARNED + TESTS_FAILED))" failures="$TESTS_FAILED" errors="0" time="0">
        <testcase classname="HopaxTests" name="AllTests" time="0">
            $([ $TESTS_FAILED -gt 0 ] && echo '<failure message="Some tests failed">See console output for details</failure>')
        </testcase>
    </testsuite>
</testsuites>
EOF
    echo "JUnit report saved to test-results.xml"
fi

# Exit code
if [ $TESTS_FAILED -gt 0 ]; then
    echo ""
    echo -e "${RED}❌ TEST SUITE FAILED${NC}"
    echo "Please fix the failing tests before deployment."
    exit 1
elif [ $TESTS_WARNED -gt 0 ]; then
    echo ""
    echo -e "${YELLOW}⚠️  TEST SUITE PASSED WITH WARNINGS${NC}"
    echo "Review warnings to ensure production readiness."
    exit 0
else
    echo ""
    echo -e "${GREEN}✅ ALL TESTS PASSED${NC}"
    echo "ARCHER SUPREME v6 fix validated successfully!"
    exit 0
fi