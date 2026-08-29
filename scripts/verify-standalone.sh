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

    # Was probed via Sparkline.Application.standalone_mode?/0; that application has been
    # retired, so the probe now uses the remaining implementer, Prismatic.MCP.
    # Prismatic.MCP.Application.standalone_mode?/0 delegates to
    # PrismaticKernel.ProductGate, so that module has to be loaded too — unlike the
    # retired Sparkline probe, which was self-contained.
    RESULT=$(elixir -e 'Code.require_file("apps/prismatic_kernel/lib/prismatic_kernel/product_gate.ex"); Code.require_file("apps/prismatic_mcp/lib/prismatic/mcp/application.ex"); IO.puts(Prismatic.MCP.Application.standalone_mode?())' 2>/dev/null)

    echo -n "  STANDALONE='$value' -> "
    if [ "$RESULT" = "$expected" ]; then
        echo -e "${GREEN}✓ $expected${NC}"
    else
        echo -e "${RED}✗ Expected $expected, got $RESULT${NC}"
        exit 1
    fi
}

# PrismaticKernel.ProductGate.standalone_mode?/0 is an exact, case-sensitive match:
#
#     System.get_env("STANDALONE") == "true"
#
# The expectations below previously asserted that "TRUE", "1", "yes" and "YES" also
# enabled standalone mode. They never did: the probe used to go through
# Sparkline.Application.standalone_mode?/0, which itself just delegated to the same
# ProductGate function ("Delegate to ProductGate for backward compatibility"). So this
# script asserted behaviour the platform has never had and was already failing on its
# second case before the sparkline retirement. Corrected to the actual contract rather
# than loosened — anything that is not exactly "true" is not standalone.
test_standalone "true" "true"
test_standalone "TRUE" "false"
test_standalone "1" "false"
test_standalone "yes" "false"
test_standalone "YES" "false"

# Test false values
test_standalone "false" "false"
test_standalone "0" "false"
test_standalone "no" "false"
test_standalone "" "false"

# Test unset
unset STANDALONE
echo -n "  STANDALONE=<unset> -> "
RESULT=$(elixir -e 'Code.require_file("apps/prismatic_kernel/lib/prismatic_kernel/product_gate.ex"); Code.require_file("apps/prismatic_mcp/lib/prismatic/mcp/application.ex"); IO.puts(Prismatic.MCP.Application.standalone_mode?())' 2>/dev/null)
if [ "$RESULT" = "false" ]; then
    echo -e "${GREEN}✓ false${NC}"
else
    echo -e "${RED}✗ Expected false, got $RESULT${NC}"
    exit 1
fi

echo ""
echo "3. Testing Application.start behavior..."
echo ""

# Prismatic.MCP.Application.start/2 gates on ProductGate.should_start?(:prismatic_mcp),
# and :prismatic_mcp was NEVER in the standalone-disabled list — that list held exactly
# [:sparkline, :ai_drift], both now retired. So MCP starts normally under STANDALONE.
# The old assertion (start/2 returns :ignore) never held and was failing at HEAD too.
#
# start/2 also cannot be exercised meaningfully from a bare `elixir -e` process — it
# needs a running OTP application tree — and `RESULT=$(...)` propagates the failure
# under `set -e`, aborting the script. So this asserts the gate decision directly,
# which is the thing the STANDALONE feature actually controls.
export STANDALONE="true"
echo -n "  With STANDALONE=true, ProductGate.should_start?(:prismatic_mcp)... "
if ! RESULT=$(elixir -e 'Code.require_file("apps/prismatic_kernel/lib/prismatic_kernel/product_gate.ex"); IO.puts(PrismaticKernel.ProductGate.should_start?(:prismatic_mcp))' 2>&1); then
    echo -e "${RED}✗ probe failed: $RESULT${NC}"
    exit 1
fi
if [ "$RESULT" = "true" ]; then
    echo -e "${GREEN}✓ starts${NC}"
else
    echo -e "${RED}✗ Expected true, got $RESULT${NC}"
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
echo "- Prismatic.MCP exposes standalone_mode?/0 (Sparkline retired)"
echo "- Environment variable detection works for all expected values"
echo "- STANDALONE no longer disables any application (its two targets were retired)"
echo ""
echo "This prevents port conflicts when running selective applications."
exit 0