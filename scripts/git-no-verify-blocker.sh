#!/bin/bash
set -euo pipefail
# =============================================================================
# ABSOLUTE BAN: git --no-verify BLOCKER
# =============================================================================
#
# This script wraps git to ABSOLUTELY PROHIBIT --no-verify usage.
# Install by adding to PATH or creating git alias.
#
# Authority: ARCHER SUPREME ABSOLUTE
# Doctrine: NO MERCY, NO DOUBTS
# Classification: PSYCHO MODE MAXIMUM SECURITY
#
# Installation:
#   Option 1: Add alias to ~/.zshrc or ~/.bashrc:
#     alias git='/path/to/prismatic-platform/scripts/git-no-verify-blocker.sh'
#
#   Option 2: Create wrapper in ~/bin/git (must be before /usr/bin in PATH)
#
# =============================================================================

set -Eeuo pipefail

RED='\033[0;31m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

AUDIT_LOG="${PRISMATIC_ROOT:-.}/.aiad/audit/bypass_attempts.jsonl"

log_violation() {
    local details="$1"
    mkdir -p "$(dirname "$AUDIT_LOG")" 2>/dev/null || true
    echo "{\"timestamp\":\"$(date -u +%Y-%m-%dT%H:%M:%SZ)\",\"type\":\"no_verify_blocked\",\"user\":\"$(whoami)\",\"hostname\":\"$(hostname)\",\"command\":\"git $*\",\"details\":\"$details\"}" >> "$AUDIT_LOG" 2>/dev/null || true
}

block_no_verify() {
    echo ""
    echo -e "${RED}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${RED}🚨 ABSOLUTE PROHIBITION: --no-verify IS BANNED${NC}"
    echo -e "${RED}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo ""
    echo -e "${RED}Command BLOCKED: git $*${NC}"
    echo ""
    echo -e "${YELLOW}--no-verify bypasses quality gates and is ABSOLUTELY PROHIBITED.${NC}"
    echo -e "${YELLOW}Fix the underlying issues instead of bypassing quality checks.${NC}"
    echo ""
    echo -e "${CYAN}If tests are failing, fix them.${NC}"
    echo -e "${CYAN}If hooks are slow, optimize them.${NC}"
    echo -e "${CYAN}NEVER bypass quality gates.${NC}"
    echo ""
    echo -e "${CYAN}Doctrine: NO MERCY, NO DOUBTS${NC}"
    echo -e "${CYAN}Authority: ARCHER SUPREME ABSOLUTE${NC}"
    echo ""
    echo -e "${RED}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo ""

    log_violation "Attempted to use --no-verify"
    exit 1
}

# Check for --no-verify or -n (short form) in any argument
for arg in "$@"; do
    case "$arg" in
        --no-verify|-n)
            # Check if this is a commit or push command
            if [[ "$1" == "commit" ]] || [[ "$1" == "push" ]] || [[ "$1" == "merge" ]] || [[ "$1" == "rebase" ]]; then
                block_no_verify "$@"
            fi
            ;;
        -n*)
            # Could be -nm or other combined flags
            if [[ "$arg" == *"n"* ]] && [[ "$1" == "commit" ]]; then
                # Check if 'n' is the no-verify flag, not part of -am or similar
                if [[ "$arg" =~ n && ! "$arg" =~ ^-[amvq]*$ ]]; then
                    block_no_verify "$@"
                fi
            fi
            ;;
    esac
done

# If we get here, no --no-verify was found, execute real git
exec /usr/bin/git "$@"
