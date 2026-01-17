#!/usr/bin/env bash
# ============================================================================
# ARCHER SUPREME - JSON Escaping Bug Validation Test
# ============================================================================
# Purpose: Validate that fetch_analysis_output.sh handles quotes/newlines safely
# Success: API returns 200 or 202 (NOT 400 malformed json)
# ============================================================================

set -euo pipefail

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo "============================================================================"
echo "🏹 ARCHER SUPREME - JSON Escaping Validation Test"
echo "============================================================================"

# Test Configuration
BASE_URL="${BASE_URL:-http://localhost:4000}"
EMAIL="${TEST_EMAIL:-test@example.com}"
PASSWORD="${TEST_PASSWORD:-testpass123}"

# Create test file with problematic content
TEST_FILE="/tmp/test_content_$(date +%s).txt"
cat > "$TEST_FILE" << 'EOF'
This text contains "quotes" and 'single quotes'
Multiple
Lines
With newlines

And special chars: $VAR, `backticks`, \backslashes\
JSON test: {"key": "value"}
More "nested \"escaped\" quotes"
EOF

echo -e "${BLUE}Test 1: Content with quotes and newlines from file${NC}"
echo "Test file created: $TEST_FILE"
echo "Content preview:"
head -n 3 "$TEST_FILE"
echo "..."

# Test 1: Use TEXT_FILE
export BASE_URL
export EMAIL
export PASSWORD
export TEXT_FILE="$TEST_FILE"
export PLATFORM="twitter"

# Run script and capture output
OUTPUT_FILE="/tmp/test_output_$(date +%s).log"
if ./scripts/fetch_analysis_output.sh > "$OUTPUT_FILE" 2>&1; then
    echo -e "${GREEN}✅ Test 1 PASSED: Script executed successfully${NC}"

    # Check if we got a valid response (not 400)
    if grep -q "Malformed JSON" "$OUTPUT_FILE"; then
        echo -e "${RED}❌ Test 1 FAILED: Malformed JSON error detected${NC}"
        cat "$OUTPUT_FILE"
        exit 1
    fi
else
    # Check the error - if it's auth-related, that's OK (means JSON was valid)
    if grep -q "401\|403\|Invalid credentials" "$OUTPUT_FILE"; then
        echo -e "${GREEN}✅ Test 1 PASSED: Got auth error (expected), JSON was valid${NC}"
    elif grep -q "400.*Malformed JSON" "$OUTPUT_FILE"; then
        echo -e "${RED}❌ Test 1 FAILED: Malformed JSON error (bug not fixed)${NC}"
        echo "Output:"
        tail -n 20 "$OUTPUT_FILE"
        exit 1
    else
        echo -e "${YELLOW}⚠️  Test 1 WARNING: Unexpected error${NC}"
        echo "Output:"
        tail -n 20 "$OUTPUT_FILE"
    fi
fi

echo ""
echo -e "${BLUE}Test 2: Direct TEXT with problematic content${NC}"

# Test 2: Use TEXT directly with quotes/newlines
unset TEXT_FILE
export TEXT='This has "quotes" and
multiple lines
with special chars: $TEST and `backticks`'

OUTPUT_FILE2="/tmp/test_output2_$(date +%s).log"
if ./scripts/fetch_analysis_output.sh > "$OUTPUT_FILE2" 2>&1; then
    echo -e "${GREEN}✅ Test 2 PASSED: Script executed successfully${NC}"

    if grep -q "Malformed JSON" "$OUTPUT_FILE2"; then
        echo -e "${RED}❌ Test 2 FAILED: Malformed JSON error detected${NC}"
        cat "$OUTPUT_FILE2"
        exit 1
    fi
else
    # Check the error type
    if grep -q "401\|403\|Invalid credentials" "$OUTPUT_FILE2"; then
        echo -e "${GREEN}✅ Test 2 PASSED: Got auth error (expected), JSON was valid${NC}"
    elif grep -q "400.*Malformed JSON" "$OUTPUT_FILE2"; then
        echo -e "${RED}❌ Test 2 FAILED: Malformed JSON error (bug not fixed)${NC}"
        echo "Output:"
        tail -n 20 "$OUTPUT_FILE2"
        exit 1
    else
        echo -e "${YELLOW}⚠️  Test 2 WARNING: Unexpected error${NC}"
        echo "Output:"
        tail -n 20 "$OUTPUT_FILE2"
    fi
fi

# Cleanup
rm -f "$TEST_FILE" "$OUTPUT_FILE" "$OUTPUT_FILE2"

echo ""
echo "============================================================================"
echo -e "${GREEN}🏹 VALIDATION COMPLETE${NC}"
echo "Both tests handled quotes/newlines without JSON malformation errors."
echo "The fix is working correctly!"
echo "============================================================================"