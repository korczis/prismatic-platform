#!/bin/bash
set -euo pipefail
#
# CI/CD QDP Validation Script
# ABSOLUTE ENFORCEMENT: Validates QDP elimination in CI/CD pipeline
#
# Author: ARCHER SUPREME (Claude)
# Version: 5.0
# Date: 2025-12-03
#
# Usage:
#   ./scripts/ci-qdp-check.sh
#
# Exit codes:
#   0: QDP requirements satisfied
#   1: QDP requirements not satisfied
#   2: Script error

set -Eeuo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}🚨 CI/CD QDP VALIDATION v5.0${NC}"
echo "====================================="

# Function to calculate QDP (simplified for CI)
calculate_qdp_ci() {
    echo -e "${BLUE}📊 Calculating QDP for CI validation...${NC}"

    # Count TODOs
    local todos_count=0
    if command -v find >/dev/null 2>&1 && command -v grep >/dev/null 2>&1; then
        todos_count=$(find . -name "*.ex" -o -name "*.exs" | xargs grep -c "# TODO" 2>/dev/null | awk -F: '{sum += $2} END {print sum+0}')
    fi

    # Get simplified Credo violations count
    local credo_violations=0
    if command -v mix >/dev/null 2>&1; then
        # Simple count of all violations (approximation for CI)
        credo_violations=$(mix credo --strict 2>&1 | grep -E "(warning|readability|refactor|consistency)" | wc -l || echo 0)
    fi

    # Simplified QDP calculation (conservative estimate)
    local todo_qdp=$((todos_count * 2))
    local credo_qdp=$((credo_violations * 2))  # Conservative 2 QDP per violation
    local total_qdp=$((todo_qdp + credo_qdp))

    echo "  TODOs: $todos_count × 2 = $todo_qdp QDP"
    echo "  Credo issues: $credo_violations × 2 = $credo_qdp QDP (estimated)"
    echo "  TOTAL QDP: $total_qdp (CI estimate)"

    echo "$total_qdp"
}

# Function to determine if CI should enforce QDP
should_enforce_qdp() {
    local total_qdp=$1

    # Only enforce on very high QDP (CI is less strict than local)
    if [ "$total_qdp" -ge 10000 ]; then
        echo "true"
    else
        echo "false"
    fi
}

# Main CI validation logic
echo -e "${YELLOW}Checking if QDP enforcement is needed in CI...${NC}"

# Calculate QDP
total_qdp=$(calculate_qdp_ci)

# Check enforcement requirement
enforce=$(should_enforce_qdp "$total_qdp")

echo ""
echo -e "${BLUE}CI QDP Analysis:${NC}"
echo "  Total QDP: $total_qdp"
echo "  Enforce in CI: $enforce"

if [ "$enforce" = "true" ]; then
    echo ""
    echo -e "${RED}❌ CI QDP ENFORCEMENT TRIGGERED${NC}"
    echo ""
    echo -e "${RED}QDP level too high for CI bypass (>10,000 QDP)${NC}"
    echo "Current QDP: $total_qdp"
    echo ""
    echo -e "${YELLOW}Required actions:${NC}"
    echo "  1. Reduce QDP below 10,000 before CI passes"
    echo "  2. Fix critical technical debt issues"
    echo "  3. Use local enforcement: /quality-enforce"
    echo ""
    echo -e "${RED}🚨 CI BUILD BLOCKED until QDP reduced${NC}"

    exit 1
else
    echo ""
    echo -e "${GREEN}✅ CI QDP CHECK PASSED${NC}"
    echo ""
    echo -e "${GREEN}QDP level acceptable for CI (${total_qdp} < 10,000)${NC}"
    echo "Local enforcement handles standard QDP reduction"
    echo ""
    echo -e "${BLUE}ℹ️  Local pre-commit hooks enforce per-session quotas${NC}"
    echo -e "${BLUE}ℹ️  This CI check prevents extreme QDP accumulation${NC}"

    exit 0
fi