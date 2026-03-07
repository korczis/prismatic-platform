#!/bin/bash
set -euo pipefail
# ARCHER SUPREME - CI/CD QDP Gate
# Zero QDP Tolerance enforcement for CI/CD pipelines
#
# Usage: ./scripts/ci-qdp-gate.sh
# Exit codes:
#   0 - Zero QDP, pipeline continues
#   1 - QDP detected, pipeline blocked

set -Eeuo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
MAGENTA='\033[0;35m'
NC='\033[0m'
BOLD='\033[1m'

echo -e "\n${MAGENTA}${BOLD}======================================================${NC}"
echo -e "${MAGENTA}${BOLD}   ARCHER SUPREME: CI/CD QDP GATE${NC}"
echo -e "${MAGENTA}${BOLD}   ZERO QDP TOLERANCE - PIPELINE ENFORCEMENT${NC}"
echo -e "${MAGENTA}${BOLD}======================================================${NC}\n"

# Configuration
PROJECT_ROOT="${CI_PROJECT_DIR:-$(git rev-parse --show-toplevel 2>/dev/null || pwd)}"
cd "$PROJECT_ROOT"

# Function to count QDP
count_qdp() {
    local total=0

    echo -e "${CYAN}QDP Scan in Progress...${NC}\n"

    # 1. Compilation warnings
    echo -e "${YELLOW}[1/4] Checking compilation warnings...${NC}"
    warning_count=0
    compile_output=$(mix compile --force 2>&1 || true)
    warning_count=$(echo "$compile_output" | grep -c "warning:" 2>/dev/null || echo "0")
    echo -e "      Warnings: ${warning_count}"
    total=$((total + warning_count))

    # 2. Strict compilation check
    echo -e "${YELLOW}[2/4] Checking strict compilation...${NC}"
    if ! mix compile --warnings-as-errors --force >/dev/null 2>&1; then
        echo -e "      ${RED}FAILED - warnings treated as errors${NC}"
        total=$((total + 10))  # Penalty for failing strict compilation
    else
        echo -e "      ${GREEN}PASSED${NC}"
    fi

    # 3. Credo check
    echo -e "${YELLOW}[3/4] Checking Credo strict...${NC}"
    credo_count=0
    credo_output=$(mix credo --strict --format json 2>/dev/null || echo '{"issues":[]}')
    if command -v jq >/dev/null 2>&1; then
        credo_count=$(echo "$credo_output" | jq '.issues | length' 2>/dev/null || echo "0")
    else
        credo_count=$(echo "$credo_output" | grep -o '"category"' 2>/dev/null | wc -l | tr -d ' ' || echo "0")
    fi
    echo -e "      Violations: ${credo_count}"
    total=$((total + credo_count))

    # 4. Unsafe map access patterns
    echo -e "${YELLOW}[4/4] Checking unsafe map access...${NC}"
    unsafe_count=0
    if [ -d "apps" ]; then
        unsafe_count=$(grep -r '\[[a-z_][a-z0-9_]*\]' apps --include="*.ex" 2>/dev/null | \
            grep -v "Map.get" | \
            grep -v "^#" | \
            grep -v "_test.exs" | \
            grep -v "/deps/" | \
            wc -l | tr -d ' ' || echo "0")
    fi
    echo -e "      Patterns: ${unsafe_count} (QDP weight: $((unsafe_count * 2)))"
    total=$((total + unsafe_count * 2))

    echo ""
    echo "$total"
}

# Main execution
main() {
    QDP_COUNT=$(count_qdp)

    echo -e "${BOLD}======================================================${NC}"

    if [ "$QDP_COUNT" -eq 0 ]; then
        echo -e "${GREEN}${BOLD}   ZERO QDP - PIPELINE AUTHORIZED${NC}"
        echo -e "${BOLD}======================================================${NC}\n"
        exit 0
    else
        echo -e "${RED}${BOLD}   QDP DETECTED: ${QDP_COUNT} points${NC}"
        echo -e "${RED}${BOLD}   PIPELINE BLOCKED${NC}"
        echo -e "${BOLD}======================================================${NC}\n"

        echo -e "${YELLOW}To fix:${NC}"
        echo -e "  1. Run: mix qdp.monitor --auto-fix"
        echo -e "  2. Run: mix compile --warnings-as-errors"
        echo -e "  3. Run: mix credo --strict"
        echo -e "  4. Commit fixes and re-push"

        exit 1
    fi
}

main
