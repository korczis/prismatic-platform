#!/bin/bash
set -euo pipefail
#
# Pre-commit hook for QDP (Quality Debt Points) enforcement
# ABSOLUTE ENFORCEMENT: Blocks ALL commits unless QDP quota met
#
# Author: ARCHER SUPREME (Claude)
# Version: 5.0
# Date: 2025-12-03
#
# Usage:
#   cp scripts/pre-commit-qdp.sh .git/hooks/pre-commit
#   chmod +x .git/hooks/pre-commit
#
# Auto-install:
#   ./scripts/setup-qdp-enforcement.sh

set -Eeuo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# QDP Configuration
QDP_SESSION_FILE="./.qdp-session-$(date +%Y-%m-%d)"
QDP_CRISIS_QUOTA=50
QDP_WARNING_QUOTA=30

echo -e "${BLUE}🚨 QDP ENFORCEMENT v5.0 - ABSOLUTE BLOCKING${NC}"
echo "=================================================================="

# Function to calculate current QDP
calculate_qdp() {
    local todos_count=0
    local credo_warnings=0
    local credo_readability=0
    local credo_refactoring=0
    local credo_consistency=0

    echo -e "${BLUE}📊 Calculating current QDP...${NC}"

    # Count TODOs (assume all are without tickets for safety)
    if command -v grep >/dev/null 2>&1; then
        todos_count=$(find . -name "*.ex" -o -name "*.exs" | xargs grep -c "# TODO" 2>/dev/null | awk -F: '{sum += $2} END {print sum+0}')
    fi

    # Run Credo analysis (suppress output, just count)
    if command -v mix >/dev/null 2>&1; then
        local credo_output
        credo_output=$(mix credo --format=json 2>/dev/null || echo '{"issues": []}')

        # Parse JSON if jq is available
        if command -v jq >/dev/null 2>&1; then
            credo_warnings=$(echo "$credo_output" | jq '.issues | map(select(.category == "warning")) | length' 2>/dev/null || echo 0)
            credo_readability=$(echo "$credo_output" | jq '.issues | map(select(.category == "readability")) | length' 2>/dev/null || echo 0)
            credo_refactoring=$(echo "$credo_output" | jq '.issues | map(select(.category == "refactor")) | length' 2>/dev/null || echo 0)
            credo_consistency=$(echo "$credo_output" | jq '.issues | map(select(.category == "consistency")) | length' 2>/dev/null || echo 0)
        else
            # Fallback: rough estimation from text output
            credo_warnings=$(mix credo --strict 2>&1 | grep -c "warning" || echo 0)
            credo_readability=$(mix credo --strict 2>&1 | grep -c "readability" || echo 0)
            credo_refactoring=$(mix credo --strict 2>&1 | grep -c "refactor" || echo 0)
            credo_consistency=$(mix credo --strict 2>&1 | grep -c "consistency" || echo 0)
        fi
    fi

    # Calculate QDP using the official formula
    local todo_qdp=$((todos_count * 2))  # Assuming no tickets
    local warning_qdp=$((credo_warnings * 2))
    local readability_qdp=$((credo_readability * 1))
    local refactoring_qdp=$((credo_refactoring * 3 / 2))  # 1.5 QDP per issue
    local consistency_qdp=$((credo_consistency * 1))

    local total_qdp=$((todo_qdp + warning_qdp + readability_qdp + refactoring_qdp + consistency_qdp))

    echo -e "${BLUE}QDP Breakdown:${NC}"
    echo "  TODOs: $todos_count × 2 = $todo_qdp QDP"
    echo "  Credo Warnings: $credo_warnings × 2 = $warning_qdp QDP"
    echo "  Credo Readability: $credo_readability × 1 = $readability_qdp QDP"
    echo "  Credo Refactoring: $credo_refactoring × 1.5 = $refactoring_qdp QDP"
    echo "  Credo Consistency: $credo_consistency × 1 = $consistency_qdp QDP"
    echo -e "${BLUE}TOTAL QDP: $total_qdp${NC}"

    echo "$total_qdp"
}

# Function to get session QDP progress
get_session_progress() {
    if [ -f "$QDP_SESSION_FILE" ]; then
        local progress
        progress=$(cat "$QDP_SESSION_FILE" 2>/dev/null || echo "0")
        echo "$progress"
    else
        echo "0"
    fi
}

# Function to determine required quota based on total QDP
get_required_quota() {
    local total_qdp=$1

    if [ "$total_qdp" -ge 5000 ]; then
        echo "$QDP_CRISIS_QUOTA"  # Crisis phase: 50 QDP
    elif [ "$total_qdp" -ge 500 ]; then
        echo "$QDP_WARNING_QUOTA" # Warning phase: 30 QDP
    elif [ "$total_qdp" -ge 300 ]; then
        echo "20"
    elif [ "$total_qdp" -ge 150 ]; then
        echo "15"
    elif [ "$total_qdp" -ge 75 ]; then
        echo "10"
    else
        echo "$total_qdp"  # Final push: eliminate all remaining
    fi
}

# Main QDP enforcement logic
echo -e "${YELLOW}Checking QDP status...${NC}"

# Calculate current QDP
current_qdp=$(calculate_qdp)
required_quota=$(get_required_quota "$current_qdp")
session_progress=$(get_session_progress)

echo ""
echo -e "${BLUE}📋 QDP Status:${NC}"
echo "  Current QDP: $current_qdp"
echo "  Required Quota: $required_quota QDP"
echo "  Session Progress: $session_progress QDP"
echo ""

# Determine QDP phase and enforcement level
if [ "$current_qdp" -ge 5000 ]; then
    qdp_phase="CRISIS"
    enforcement="PRE-COMMIT BLOCKS"
elif [ "$current_qdp" -ge 500 ]; then
    qdp_phase="Crisis"
    enforcement="Pre-commit warnings"
else
    qdp_phase="Normal"
    enforcement="Session enforcement"
fi

echo -e "${BLUE}Phase: $qdp_phase | Enforcement: $enforcement${NC}"
echo ""

# Check if quota is met
if [ "$session_progress" -lt "$required_quota" ]; then
    remaining_qdp=$((required_quota - session_progress))

    echo -e "${RED}❌ QDP QUOTA NOT MET${NC}"
    echo ""
    echo -e "${RED}COMMIT BLOCKED: QDP elimination quota not satisfied${NC}"
    echo ""
    echo "Required: $required_quota QDP elimination this session"
    echo "Progress: $session_progress QDP eliminated"
    echo "Remaining: $remaining_qdp QDP needed"
    echo ""
    echo -e "${YELLOW}To satisfy quota:${NC}"
    echo "  1. Run: /quality-enforce"
    echo "  2. Or run: mix qdp.eliminate --quota $remaining_qdp"
    echo "  3. Or manually fix $remaining_qdp QDP worth of issues:"
    echo "     - Fix $((remaining_qdp / 2)) TODO comments (2 QDP each)"
    echo "     - Fix $((remaining_qdp / 2)) Credo warnings (2 QDP each)"
    echo "     - Fix $remaining_qdp Credo readability issues (1 QDP each)"
    echo ""
    echo -e "${YELLOW}After fixing issues, update session progress:${NC}"
    echo "  echo $required_quota > $QDP_SESSION_FILE"
    echo ""
    echo -e "${RED}🚨 ABSOLUTE ENFORCEMENT: No commits allowed until quota met${NC}"

    exit 1
fi

# Quota satisfied - allow commit
echo -e "${GREEN}✅ QDP QUOTA SATISFIED${NC}"
echo ""
echo "Required: $required_quota QDP"
echo "Progress: $session_progress QDP"
echo ""
echo -e "${GREEN}🚀 Commit allowed - QDP enforcement satisfied${NC}"

# Reset session file at end of successful session
if [ "$session_progress" -ge "$required_quota" ]; then
    echo ""
    echo -e "${BLUE}📝 Resetting session progress for next session...${NC}"
    echo "0" > "$QDP_SESSION_FILE"
fi

echo "=================================================================="
exit 0