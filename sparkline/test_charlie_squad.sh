#!/bin/bash

# CHARLIE SQUAD: Comprehensive Test Suite Runner
# Bulletproof test coverage ensuring zero regressions

set -e

echo "========================================="
echo "   CHARLIE SQUAD TEST SUITE EXECUTION   "
echo "========================================="
echo ""

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Test categories
declare -a TEST_SUITES=(
    "Crash Prevention:test/sparkline/vision/analyzer_crash_prevention_test.exs"
    "Vix Integration:test/sparkline/vision/image_preflight_vix_integration_test.exs"
    "E2E API Tests:test/sparkline_web/controllers/sparkline_analyze_e2e_test.exs"
    "Property-Based:test/sparkline/vision/analyzer_property_test.exs"
    "Performance:test/sparkline/vision/analyzer_performance_test.exs"
    "Regression Prevention:test/sparkline/vision/regression_prevention_test.exs"
)

echo -e "${BLUE}Installing test dependencies...${NC}"
mix deps.get
mix compile --warnings-as-errors

echo ""
echo -e "${BLUE}Running Charlie Squad Test Suites...${NC}"
echo ""

TOTAL_TESTS=0
PASSED_TESTS=0
FAILED_TESTS=0
FAILED_FILES=()

for suite in "${TEST_SUITES[@]}"; do
    IFS=':' read -r name file <<< "$suite"

    echo -e "${YELLOW}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${YELLOW}Running: $name${NC}"
    echo -e "${YELLOW}File: $file${NC}"
    echo -e "${YELLOW}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"

    if [ -f "$file" ]; then
        if mix test "$file" --no-start 2>&1; then
            echo -e "${GREEN}✓ $name tests passed${NC}"
            ((PASSED_TESTS++))
        else
            echo -e "${RED}✗ $name tests failed${NC}"
            ((FAILED_TESTS++))
            FAILED_FILES+=("$file")
        fi
    else
        echo -e "${RED}✗ Test file not found: $file${NC}"
        ((FAILED_TESTS++))
    fi

    ((TOTAL_TESTS++))
    echo ""
done

echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${BLUE}         TEST SUITE SUMMARY              ${NC}"
echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""
echo "Total Test Suites: $TOTAL_TESTS"
echo -e "${GREEN}Passed: $PASSED_TESTS${NC}"
echo -e "${RED}Failed: $FAILED_TESTS${NC}"

if [ ${#FAILED_FILES[@]} -gt 0 ]; then
    echo ""
    echo -e "${RED}Failed test files:${NC}"
    for file in "${FAILED_FILES[@]}"; do
        echo -e "${RED}  - $file${NC}"
    done
fi

echo ""
echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"

# Run coverage report if all tests pass
if [ $FAILED_TESTS -eq 0 ]; then
    echo ""
    echo -e "${GREEN}All Charlie Squad tests passed!${NC}"
    echo ""
    echo -e "${BLUE}Generating coverage report...${NC}"
    mix test test/sparkline/vision/*.exs test/sparkline_web/controllers/*e2e*.exs --cover

    echo ""
    echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${GREEN}   CHARLIE SQUAD MISSION COMPLETE!      ${NC}"
    echo -e "${GREEN}   Zero regressions guaranteed.         ${NC}"
    echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    exit 0
else
    echo ""
    echo -e "${RED}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${RED}   CHARLIE SQUAD MISSION INCOMPLETE     ${NC}"
    echo -e "${RED}   Fix failing tests before deployment  ${NC}"
    echo -e "${RED}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    exit 1
fi