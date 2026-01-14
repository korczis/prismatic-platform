#!/bin/bash

# Comprehensive Image Analysis Test Suite Runner
# Tests all aspects of image analysis integration

echo "================================="
echo "COMPREHENSIVE IMAGE ANALYSIS TEST"
echo "================================="
echo ""

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Test files (simpler approach for compatibility)
test_files=(
    "test/sparkline_web/controllers/image_security_test.exs:Security"
    "test/sparkline_web/controllers/image_limits_test.exs:Limits"
    "test/sparkline_web/controllers/image_formats_test.exs:Formats"
    "test/sparkline_web/controllers/backwards_compatibility_test.exs:Backwards_Compatibility"
    "test/sparkline_web/controllers/sparkline_analyze_image_test.exs:Image_Analysis"
    "test/sparkline_web/controllers/vision_scoring_integration_test.exs:Vision_Scoring"
)

# Track results
total_tests=0
total_failures=0
failed_categories=()

echo "Running comprehensive test suite..."
echo ""

# Run each test file
for entry in "${test_files[@]}"; do
    file="${entry%%:*}"
    category="${entry##*:}"

    echo -e "${YELLOW}Testing: $category${NC}"
    echo "File: $file"

    # Run the test and capture output
    output=$(mix test "$file" 2>&1)

    # Extract test results
    if echo "$output" | grep -q "tests, 0 failures"; then
        result=$(echo "$output" | grep -E "^\d+ tests," | tail -1)
        num_tests=$(echo "$result" | grep -oE "^\d+")
        echo -e "${GREEN}✓ PASSED: $result${NC}"
        total_tests=$((total_tests + num_tests))
    elif echo "$output" | grep -q "tests.*failures"; then
        result=$(echo "$output" | grep -E "^\d+ tests," | tail -1)
        num_tests=$(echo "$result" | grep -oE "^\d+" | head -1)
        num_failures=$(echo "$result" | grep -oE "\d+ failures" | grep -oE "\d+")
        echo -e "${RED}✗ FAILED: $result${NC}"
        total_tests=$((total_tests + num_tests))
        total_failures=$((total_failures + num_failures))
        failed_categories+=("$category")

        # Show first few failure messages
        echo "$output" | grep -A 2 "test .* (" | head -10
    else
        echo -e "${RED}✗ ERROR: Could not parse test results${NC}"
        failed_categories+=("$category")
    fi

    echo ""
done

# Summary
echo "================================="
echo "TEST SUMMARY"
echo "================================="
echo ""

if [ $total_failures -eq 0 ]; then
    echo -e "${GREEN}✓ ALL TESTS PASSED!${NC}"
    echo "Total: $total_tests tests, 0 failures"
else
    echo -e "${RED}✗ TESTS FAILED${NC}"
    echo "Total: $total_tests tests, $total_failures failures"
    echo ""
    echo "Failed categories:"
    for cat in "${failed_categories[@]}"; do
        echo "  - $cat"
    done
fi

echo ""
echo "================================="

# Exit with appropriate code
if [ $total_failures -eq 0 ]; then
    exit 0
else
    exit 1
fi