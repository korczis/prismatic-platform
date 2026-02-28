#!/bin/bash
# =============================================================================
# INSTALL CODEOWNERS GUARD
# =============================================================================
#
# Installs the CODEOWNERS guard into the git hooks pipeline.
#
# Usage:
#   ./install-codeowners-guard.sh
#
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
HOOKS_DIR="$PROJECT_ROOT/.githooks"
GIT_HOOKS_DIR="$PROJECT_ROOT/.git/hooks"

# Color codes
RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
BOLD='\033[1m'
NC='\033[0m'

echo ""
echo -e "${BOLD}================================================================================${NC}"
echo -e "${BOLD}CODEOWNERS GUARD INSTALLATION${NC}"
echo -e "${BOLD}================================================================================${NC}"
echo ""

# Ensure .githooks directory exists
mkdir -p "$HOOKS_DIR"

# Copy the guard script
echo -e "${BLUE}[1/4]${NC} Installing CODEOWNERS guard script..."
cp "$SCRIPT_DIR/pre-commit-codeowners-guard.sh" "$HOOKS_DIR/pre-commit-codeowners-guard"
chmod +x "$HOOKS_DIR/pre-commit-codeowners-guard"
echo -e "${GREEN}[OK]${NC} Guard script installed to $HOOKS_DIR/pre-commit-codeowners-guard"

# Update pre-commit hook to include CODEOWNERS guard
echo -e "${BLUE}[2/4]${NC} Updating pre-commit hook..."

PRE_COMMIT_HOOK="$HOOKS_DIR/pre-commit"

# Check if CODEOWNERS guard is already integrated
if grep -q "pre-commit-codeowners-guard" "$PRE_COMMIT_HOOK" 2>/dev/null; then
    echo -e "${GREEN}[OK]${NC} CODEOWNERS guard already integrated in pre-commit"
else
    # Append CODEOWNERS guard call to pre-commit
    cat >> "$PRE_COMMIT_HOOK" << 'HOOKAPPEND'

# =============================================================================
# CODEOWNERS GUARD - Quality Infrastructure Protection
# =============================================================================
if [[ -x ".githooks/pre-commit-codeowners-guard" ]]; then
    echo "[CODEOWNERS GUARD] Running quality infrastructure protection check..."
    .githooks/pre-commit-codeowners-guard
    CODEOWNERS_EXIT=$?
    if [[ $CODEOWNERS_EXIT -ne 0 ]]; then
        echo "[CODEOWNERS GUARD] Check failed with exit code $CODEOWNERS_EXIT"
        exit $CODEOWNERS_EXIT
    fi
fi
HOOKAPPEND
    echo -e "${GREEN}[OK]${NC} CODEOWNERS guard integrated into pre-commit"
fi

# Configure git to use .githooks directory
echo -e "${BLUE}[3/4]${NC} Configuring git hooks path..."
git config core.hooksPath .githooks
echo -e "${GREEN}[OK]${NC} Git hooks path set to .githooks"

# Verify installation
echo -e "${BLUE}[4/4]${NC} Verifying installation..."

if [[ -x "$HOOKS_DIR/pre-commit-codeowners-guard" ]]; then
    echo -e "${GREEN}[OK]${NC} Guard script is executable"
else
    echo -e "${RED}[ERROR]${NC} Guard script is not executable"
    exit 1
fi

if grep -q "pre-commit-codeowners-guard" "$PRE_COMMIT_HOOK"; then
    echo -e "${GREEN}[OK]${NC} Guard is integrated in pre-commit hook"
else
    echo -e "${RED}[ERROR]${NC} Guard integration failed"
    exit 1
fi

echo ""
echo -e "${GREEN}${BOLD}CODEOWNERS GUARD INSTALLATION COMPLETE${NC}"
echo ""
echo "The following protections are now active:"
echo "  - L4 files require Supreme Authority approval"
echo "  - L3 files require Platform Architect approval"
echo "  - Bypass environment variables are blocked"
echo "  - Contract integrity is verified on each commit"
echo ""
echo "Protected files are defined in:"
echo "  - .github/CODEOWNERS"
echo "  - .aiad/quality/guards/pre-commit-codeowners-guard.sh"
echo ""
