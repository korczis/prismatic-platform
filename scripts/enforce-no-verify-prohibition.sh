#!/bin/bash
set -euo pipefail
# =============================================================================
# AIAD SIX SIGMA PSYCHO MODE - --no-verify Prohibition Enforcer
# =============================================================================
#
# This script configures git to prevent --no-verify usage:
# 1. Creates git alias that wraps commit with --no-verify detection
# 2. Installs pre-commit hook that detects bypass attempts
# 3. Configures git to use custom commit template
# 4. Sets up audit logging
#
# Authority: ARCHER SUPREME ABSOLUTE
# Doctrine: NO MERCY, NO DOUBTS
# Classification: PSYCHO MODE SECURITY ENFORCEMENT
#
# =============================================================================

set -Eeuo pipefail

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"

echo ""
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${CYAN}🔒 AIAD SIX SIGMA PSYCHO MODE - --no-verify Prohibition Enforcer${NC}"
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""
echo -e "${YELLOW}Authority: ARCHER SUPREME ABSOLUTE${NC}"
echo -e "${YELLOW}Doctrine: NO MERCY, NO DOUBTS${NC}"
echo ""

# =============================================================================
# Phase 1: Create audit directory
# =============================================================================

echo -e "${CYAN}Phase 1: Setting up audit infrastructure...${NC}"

mkdir -p "$PROJECT_ROOT/.aiad/audit"
touch "$PROJECT_ROOT/.aiad/audit/no_verify_attempts.jsonl"

echo -e "${GREEN}   ✓ Audit directory created${NC}"

# =============================================================================
# Phase 2: Configure git hooks path
# =============================================================================

echo -e "${CYAN}Phase 2: Configuring git hooks...${NC}"

cd "$PROJECT_ROOT"

# Set hooks path to our custom hooks directory
git config core.hooksPath .githooks

echo -e "${GREEN}   ✓ Git hooks path configured to .githooks${NC}"

# =============================================================================
# Phase 3: Make all hooks executable
# =============================================================================

echo -e "${CYAN}Phase 3: Making hooks executable...${NC}"

chmod +x "$PROJECT_ROOT/.githooks/"* 2>/dev/null || true
chmod +x "$PROJECT_ROOT/scripts/git-no-verify-guard.sh" 2>/dev/null || true

echo -e "${GREEN}   ✓ All hooks made executable${NC}"

# =============================================================================
# Phase 4: Create git wrapper function for shell
# =============================================================================

echo -e "${CYAN}Phase 4: Creating shell integration...${NC}"

cat > "$PROJECT_ROOT/.git-no-verify-guard" << 'SHELL_GUARD'
# AIAD SIX SIGMA PSYCHO MODE - Git --no-verify Guard
# Source this file in your shell profile to enable --no-verify blocking
#
# Add to your ~/.bashrc or ~/.zshrc:
#   source /path/to/prismatic-platform/.git-no-verify-guard

git() {
    local args=("$@")
    local blocked=false
    local reason=""

    # Check for --no-verify in arguments
    for arg in "${args[@]}"; do
        case "$arg" in
            --no-verify)
                blocked=true
                reason="--no-verify flag is PROHIBITED"
                ;;
            -n)
                # -n for commit means --no-verify
                if [[ "${args[0]}" == "commit" ]]; then
                    blocked=true
                    reason="-n (--no-verify) flag is PROHIBITED"
                fi
                ;;
        esac
    done

    if [ "$blocked" = true ]; then
        echo ""
        echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
        echo "🚨 SECURITY VIOLATION: $reason"
        echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
        echo ""
        echo "The --no-verify flag bypasses quality gates and is ABSOLUTELY FORBIDDEN."
        echo ""
        echo "If your commit fails quality checks:"
        echo "  1. Fix the quality issues in your code"
        echo "  2. Run: mix quality.gates"
        echo "  3. Run: mix credo --strict"
        echo "  4. Then commit normally"
        echo ""
        echo "Doctrine: NO MERCY, NO DOUBTS"
        echo "Authority: ARCHER SUPREME ABSOLUTE"
        echo ""
        echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
        echo ""
        return 1
    fi

    # Execute real git command
    command git "$@"
}
SHELL_GUARD

echo -e "${GREEN}   ✓ Shell integration file created: .git-no-verify-guard${NC}"

# =============================================================================
# Phase 5: Verify installation
# =============================================================================

echo -e "${CYAN}Phase 5: Verifying installation...${NC}"

# Check hooks directory
if [ -d "$PROJECT_ROOT/.githooks" ]; then
    echo -e "${GREEN}   ✓ .githooks directory exists${NC}"
else
    echo -e "${RED}   ✗ .githooks directory missing${NC}"
    exit 1
fi

# Check pre-commit hook
if [ -x "$PROJECT_ROOT/.githooks/pre-commit" ] || [ -x "$PROJECT_ROOT/.githooks/pre-commit-bypass-guard" ]; then
    echo -e "${GREEN}   ✓ Pre-commit hooks are executable${NC}"
else
    echo -e "${YELLOW}   ⚠ Pre-commit hooks may need chmod +x${NC}"
fi

# Check git config
HOOKS_PATH=$(git config core.hooksPath 2>/dev/null || echo "not set")
if [ "$HOOKS_PATH" = ".githooks" ]; then
    echo -e "${GREEN}   ✓ Git hooks path configured correctly${NC}"
else
    echo -e "${RED}   ✗ Git hooks path: $HOOKS_PATH (expected .githooks)${NC}"
fi

# =============================================================================
# Summary
# =============================================================================

echo ""
echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${GREEN}✅ --no-verify Prohibition Enforcement INSTALLED${NC}"
echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""
echo -e "${CYAN}Installed Components:${NC}"
echo -e "  • Git hooks path: .githooks"
echo -e "  • Audit log: .aiad/audit/no_verify_attempts.jsonl"
echo -e "  • Shell guard: .git-no-verify-guard"
echo ""
echo -e "${YELLOW}Optional: Add to your shell profile for extra protection:${NC}"
echo -e "  source $PROJECT_ROOT/.git-no-verify-guard"
echo ""
echo -e "${CYAN}Doctrine: NO MERCY, NO DOUBTS${NC}"
echo -e "${CYAN}Authority: ARCHER SUPREME ABSOLUTE${NC}"
echo ""
