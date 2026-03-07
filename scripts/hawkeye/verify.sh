#!/bin/bash
set -euo pipefail

# HAWKEYE Verification Script
# Purpose: Run isolation verification and optionally smoke tests
# Checks if server is running on port 4001 and runs smoke tests if available

set -Eeuo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

PROJECT_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$PROJECT_ROOT"

echo -e "${BLUE}🔍 HAWKEYE Verification Suite${NC}"
echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"

# Track overall status
VERIFICATION_FAILED=0

# Run isolation verification
echo ""
echo -e "${BLUE}📋 Running isolation verification...${NC}"
if mix hawkeye.isolation.verify 2>&1 | tee /tmp/hawkeye_verify.log | grep -E "✅|❌|⚠️|🔍"; then
    if grep -q "❌" /tmp/hawkeye_verify.log; then
        echo -e "${RED}❌ Isolation verification failed${NC}"
        VERIFICATION_FAILED=1
    else
        echo -e "${GREEN}✅ Isolation verification passed${NC}"
    fi
else
    echo -e "${RED}❌ Failed to run isolation verification${NC}"
    VERIFICATION_FAILED=1
fi

# Check if server is running on port 4001
echo ""
echo -e "${BLUE}🌐 Checking for server on port 4001...${NC}"
if lsof -Pi :4001 -sTCP:LISTEN -t >/dev/null 2>&1; then
    echo -e "${GREEN}✅ Server is running on port 4001${NC}"

    # Run smoke tests if server is available
    echo ""
    echo -e "${BLUE}🧪 Running smoke tests...${NC}"
    SMOKE_SCRIPT="$PROJECT_ROOT/scripts/hawkeye/smoke-4001.sh"

    if [[ -f "$SMOKE_SCRIPT" ]]; then
        if "$SMOKE_SCRIPT"; then
            echo -e "${GREEN}✅ Smoke tests passed${NC}"
        else
            echo -e "${RED}❌ Smoke tests failed${NC}"
            VERIFICATION_FAILED=1
        fi
    else
        echo -e "${YELLOW}⚠️  Smoke test script not found at: $SMOKE_SCRIPT${NC}"
        echo "Skipping smoke tests"
    fi
else
    echo -e "${YELLOW}⚠️  No server running on port 4001${NC}"
    echo "Skipping smoke tests (start server with ./scripts/hawkeye/dev.sh)"
fi

# Summary
echo ""
echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
if [[ $VERIFICATION_FAILED -eq 0 ]]; then
    echo -e "${GREEN}✅ HAWKEYE VERIFICATION: PASS${NC}"
    exit 0
else
    echo -e "${RED}❌ HAWKEYE VERIFICATION: FAIL${NC}"
    echo ""
    echo "To debug failures:"
    echo "  • Check isolation: mix hawkeye.isolation.verify --verbose"
    echo "  • Start server: ./scripts/hawkeye/dev.sh"
    echo "  • Run smoke tests: ./scripts/hawkeye/smoke-4001.sh"
    exit 1
fi