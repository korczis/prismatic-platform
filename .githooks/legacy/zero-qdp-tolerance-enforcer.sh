#!/bin/bash
set -euo pipefail
# ARCHER SUPREME - ABSOLUTE ZERO QDP TOLERANCE ENFORCER
# NO QDP TOLERANCE! NO QDP PRISONERS!
#
# This enforcer implements:
# 1. Automatic QDP detection on ANY quality regression
# 2. Auto-trigger fixes regardless of blame/responsibility
# 3. TEAM RESPONSIBILITY - no individual blame
# 4. Automatic commit of fixes

set -euo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
MAGENTA='\033[0;35m'
NC='\033[0m'
BOLD='\033[1m'

# Configuration
PROJECT_ROOT="$(git rev-parse --show-toplevel)"
QDP_LOG_FILE="${PROJECT_ROOT}/.claude/logs/qdp-elimination.log"
AUTO_FIX_ENABLED="${AUTO_FIX_ENABLED:-true}"
MAX_AUTO_FIX_ATTEMPTS=3

echo -e "\n${MAGENTA}${BOLD}======================================================${NC}"
echo -e "${MAGENTA}${BOLD}   ARCHER SUPREME: ABSOLUTE ZERO QDP TOLERANCE${NC}"
echo -e "${MAGENTA}${BOLD}   NO QDP TOLERANCE! NO QDP PRISONERS!${NC}"
echo -e "${MAGENTA}${BOLD}======================================================${NC}\n"

# Ensure log directory exists
mkdir -p "$(dirname "$QDP_LOG_FILE")"

# Function to count QDP from various sources
count_qdp() {
    local total=0
    local dialyzer_count=0
    local credo_count=0
    local warning_count=0
    local unsafe_map_count=0

    echo -e "${CYAN}Scanning for QDP violations...${NC}"

    # 1. Check compilation warnings
    echo -e "${YELLOW}  Checking compilation warnings...${NC}"
    warning_output=$(mix compile --warnings-as-errors --force 2>&1 || true)
    warning_count=$(echo "$warning_output" | grep -c "warning:" 2>/dev/null || echo "0")
    if [ "$warning_count" -gt 0 ]; then
        echo -e "${RED}    Found $warning_count compilation warnings${NC}"
        total=$((total + warning_count))
    else
        echo -e "${GREEN}    Zero compilation warnings${NC}"
    fi

    # 2. Check Credo violations
    echo -e "${YELLOW}  Checking Credo violations...${NC}"
    credo_count=$(mix credo --strict 2>/dev/null | grep -c "^\s*●\|^\s*!" | tr -d ' ' || echo "0")
    if [ "$credo_count" -gt 0 ]; then
        echo -e "${RED}    Found $credo_count Credo violations${NC}"
        total=$((total + credo_count))
    else
        echo -e "${GREEN}    Zero Credo violations${NC}"
    fi

    # 3. Count unsafe map access patterns (QDP weight: 2 each)
    echo -e "${YELLOW}  Checking unsafe map access patterns...${NC}"
    unsafe_map_count=$(grep -r '\[[a-z_][a-z0-9_]*\]' apps --include="*.ex" 2>/dev/null | \
        grep -v "Map.get" | \
        grep -v "^#" | \
        grep -v "_test.exs" | \
        grep -v "/deps/" | \
        wc -l | tr -d ' ' || echo "0")
    if [ "$unsafe_map_count" -gt 0 ]; then
        echo -e "${RED}    Found $unsafe_map_count unsafe map access patterns (QDP: $((unsafe_map_count * 2)))${NC}"
        total=$((total + unsafe_map_count * 2))
    else
        echo -e "${GREEN}    Zero unsafe map access patterns${NC}"
    fi

    echo "$total"
}

# Function to auto-fix QDP
auto_fix_qdp() {
    local attempt=$1
    echo -e "\n${YELLOW}${BOLD}AUTO-FIX ATTEMPT $attempt of $MAX_AUTO_FIX_ATTEMPTS${NC}\n"

    # 1. Run safe map access fixer
    echo -e "${CYAN}Running safe map access fixer...${NC}"
    if [ -f "${PROJECT_ROOT}/scripts/safe_map_access_fixer.exs" ]; then
        mix run "${PROJECT_ROOT}/scripts/safe_map_access_fixer.exs" --no-dry-run --batch=25 2>&1 || true
    fi

    # 2. Run warning fixer
    echo -e "${CYAN}Running warning fixer...${NC}"
    if [ -f "${PROJECT_ROOT}/scripts/archer-supreme-warning-fixer.exs" ]; then
        mix run "${PROJECT_ROOT}/scripts/archer-supreme-warning-fixer.exs" 2>&1 || true
    fi

    # 3. Run mix format
    echo -e "${CYAN}Running mix format...${NC}"
    mix format 2>&1 || true

    # 4. Re-check compilation
    echo -e "${CYAN}Verifying fixes...${NC}"
    if mix compile --warnings-as-errors --force 2>/dev/null; then
        echo -e "${GREEN}Compilation passed after fixes${NC}"
        return 0
    else
        echo -e "${RED}Compilation still has issues${NC}"
        return 1
    fi
}

# Function to log QDP elimination
log_qdp_action() {
    local action=$1
    local qdp_before=$2
    local qdp_after=$3
    local timestamp=$(date -u +"%Y-%m-%dT%H:%M:%SZ")

    echo "[$timestamp] $action | Before: $qdp_before | After: $qdp_after | Eliminated: $((qdp_before - qdp_after))" >> "$QDP_LOG_FILE"
}

# Main execution
main() {
    echo -e "${CYAN}Starting QDP scan...${NC}\n"

    # Get initial QDP count
    QDP_BEFORE=$(count_qdp)
    echo -e "\n${BOLD}Initial QDP Count: ${RED}$QDP_BEFORE${NC}\n"

    if [ "$QDP_BEFORE" -eq 0 ]; then
        echo -e "${GREEN}${BOLD}ZERO QDP DETECTED - ABSOLUTE PERFECTION MAINTAINED${NC}"
        log_qdp_action "SCAN_CLEAN" "$QDP_BEFORE" "$QDP_BEFORE"
        return 0
    fi

    if [ "$AUTO_FIX_ENABLED" != "true" ]; then
        echo -e "${RED}${BOLD}QDP DETECTED: $QDP_BEFORE violations${NC}"
        echo -e "${RED}Auto-fix disabled. Manual intervention required.${NC}"
        log_qdp_action "BLOCKED_NO_AUTOFIX" "$QDP_BEFORE" "$QDP_BEFORE"
        return 1
    fi

    echo -e "${YELLOW}${BOLD}QDP DETECTED! INITIATING AUTO-FIX PROTOCOL...${NC}\n"

    # Auto-fix loop
    for attempt in $(seq 1 $MAX_AUTO_FIX_ATTEMPTS); do
        if auto_fix_qdp $attempt; then
            # Re-count after fix
            QDP_AFTER=$(count_qdp)

            if [ "$QDP_AFTER" -eq 0 ]; then
                echo -e "\n${GREEN}${BOLD}SUCCESS: ALL QDP ELIMINATED!${NC}"
                echo -e "${GREEN}Eliminated: $QDP_BEFORE QDP points${NC}"

                # Stage the fixed files
                echo -e "${CYAN}Staging fixed files...${NC}"
                git add -A

                log_qdp_action "AUTO_FIXED" "$QDP_BEFORE" "$QDP_AFTER"

                echo -e "\n${GREEN}${BOLD}ZERO QDP TOLERANCE ENFORCED - COMMIT AUTHORIZED${NC}"
                return 0
            elif [ "$QDP_AFTER" -lt "$QDP_BEFORE" ]; then
                echo -e "\n${YELLOW}Partial fix: $QDP_BEFORE -> $QDP_AFTER QDP (eliminated: $((QDP_BEFORE - QDP_AFTER)))${NC}"
                QDP_BEFORE=$QDP_AFTER
            else
                echo -e "\n${RED}No improvement in attempt $attempt${NC}"
            fi
        fi
    done

    # Final check after all attempts
    QDP_FINAL=$(count_qdp)

    if [ "$QDP_FINAL" -gt 0 ]; then
        echo -e "\n${RED}${BOLD}======================================================${NC}"
        echo -e "${RED}${BOLD}   COMMIT BLOCKED - REMAINING QDP: $QDP_FINAL${NC}"
        echo -e "${RED}${BOLD}   NO QDP TOLERANCE POLICY - MANUAL FIX REQUIRED${NC}"
        echo -e "${RED}${BOLD}======================================================${NC}\n"

        echo -e "${YELLOW}Suggested actions:${NC}"
        echo -e "  1. Run: mix run scripts/safe_map_access_fixer.exs --no-dry-run"
        echo -e "  2. Run: mix compile --warnings-as-errors --force"
        echo -e "  3. Run: mix credo --strict"
        echo -e "  4. Run: mix format"

        log_qdp_action "BLOCKED_REMAINING_QDP" "$QDP_BEFORE" "$QDP_FINAL"
        return 1
    fi

    return 0
}

# Execute main
main
