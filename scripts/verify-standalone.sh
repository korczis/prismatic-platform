#!/bin/bash
set -euo pipefail

# verify-standalone.sh
# Quick verification that STANDALONE isolation is working

set -e

echo "==========================================="
echo "STANDALONE Isolation Quick Verification"
echo "==========================================="
echo ""

# Colors for output
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Test 1: Check that the functions exist
echo "1. Checking that standalone_mode? functions exist..."
echo ""

# Check Sparkline
echo -n "  Sparkline.Application.standalone_mode?/0... "
if elixir -e 'Code.require_file("apps/sparkline/lib/sparkline/application.ex"); IO.puts(inspect(function_exported?(Sparkline.Application, :standalone_mode?, 0)))' 2>/dev/null | grep -q "true"; then
    echo -e "${GREEN}✓ EXISTS${NC}"
else
    echo -e "${RED}✗ MISSING${NC}"
    exit 1
fi

# Check Prismatic MCP
echo -n "  Prismatic.MCP.Application.standalone_mode?/0... "
if elixir -e 'Code.require_file("apps/prismatic_mcp/lib/prismatic/mcp/application.ex"); IO.puts(inspect(function_exported?(Prismatic.MCP.Application, :standalone_mode?, 0)))' 2>/dev/null | grep -q "true"; then
    echo -e "${GREEN}✓ EXISTS${NC}"
else
    echo -e "${RED}✗ MISSING${NC}"
    exit 1
fi

echo ""
echo "2. Testing STANDALONE environment detection..."
echo ""

# Test various STANDALONE values
test_standalone() {
    local value=$1
    local expected=$2

    export STANDALONE="$value"

    # Test Sparkline
    RESULT=$(elixir -e 'Code.require_file("apps/sparkline/lib/sparkline/application.ex"); IO.puts(Sparkline.Application.standalone_mode?())' 2>/dev/null)

    echo -n "  STANDALONE='$value' -> "
    if [ "$RESULT" = "$expected" ]; then
        echo -e "${GREEN}✓ $expected${NC}"
    else
        echo -e "${RED}✗ Expected $expected, got $RESULT${NC}"
        exit 1
    fi
}

# Test true values
test_standalone "true" "true"
test_standalone "TRUE" "true"
test_standalone "1" "true"
test_standalone "yes" "true"
test_standalone "YES" "true"

# Test false values
test_standalone "false" "false"
test_standalone "0" "false"
test_standalone "no" "false"
test_standalone "" "false"

# Test unset
unset STANDALONE
echo -n "  STANDALONE=<unset> -> "
RESULT=$(elixir -e 'Code.require_file("apps/sparkline/lib/sparkline/application.ex"); IO.puts(Sparkline.Application.standalone_mode?())' 2>/dev/null)
if [ "$RESULT" = "false" ]; then
    echo -e "${GREEN}✓ false${NC}"
else
    echo -e "${RED}✗ Expected false, got $RESULT${NC}"
    exit 1
fi

echo ""
echo "3. Testing Application.start behavior..."
echo ""

# Test that start returns :ignore when STANDALONE=true
export STANDALONE="true"
echo -n "  With STANDALONE=true, Sparkline.Application.start returns :ignore... "
RESULT=$(elixir -e 'Code.require_file("apps/sparkline/lib/sparkline/application.ex"); result = Sparkline.Application.start(:normal, []); IO.puts(inspect(result))' 2>/dev/null)
if echo "$RESULT" | grep -q ":ignore"; then
    echo -e "${GREEN}✓ YES${NC}"
else
    echo -e "${RED}✗ NO (got $RESULT)${NC}"
    exit 1
fi

echo -n "  With STANDALONE=true, Prismatic.MCP.Application.start returns :ignore... "
RESULT=$(elixir -e 'Code.require_file("apps/prismatic_mcp/lib/prismatic/mcp/application.ex"); result = Prismatic.MCP.Application.start(:normal, []); IO.puts(inspect(result))' 2>/dev/null)
if echo "$RESULT" | grep -q ":ignore"; then
    echo -e "${GREEN}✓ YES${NC}"
else
    echo -e "${RED}✗ NO (got $RESULT)${NC}"
    exit 1
fi

# Clean up
unset STANDALONE

echo ""
echo "==========================================="
echo -e "${GREEN}✓ All verifications passed!${NC}"
echo "==========================================="
echo ""
echo "The STANDALONE isolation feature is working correctly:"
echo "- Both applications have standalone_mode?/0 functions"
echo "- Environment variable detection works for all expected values"
echo "- Applications return :ignore when STANDALONE=true"
echo ""
echo "This prevents port conflicts when running selective applications."
exit 0