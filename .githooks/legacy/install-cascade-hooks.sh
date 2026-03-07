#!/bin/bash
set -euo pipefail
# =============================================================================
# CASCADE v2.0 Hooks Installation Script
# =============================================================================
#
# Installs CASCADE quality scanning hooks for pre-commit enforcement.
#
# Usage:
#   ./.githooks/install-cascade-hooks.sh
#
# =============================================================================

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

echo ""
echo -e "${BLUE}============================================================================${NC}"
echo -e "${BLUE}           CASCADE v2.0 | HOOK INSTALLATION                                ${NC}"
echo -e "${BLUE}============================================================================${NC}"
echo ""

# Get script directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GIT_HOOKS_DIR="$(git rev-parse --git-dir)/hooks"

# Create hooks directory if it doesn't exist
mkdir -p "$GIT_HOOKS_DIR"

echo -e "${CYAN}Installing CASCADE pre-commit hook...${NC}"

# Check if pre-commit exists
if [ -f "$GIT_HOOKS_DIR/pre-commit" ]; then
    # Check if CASCADE is already integrated
    if grep -q "pre-commit-cascade" "$GIT_HOOKS_DIR/pre-commit" 2>/dev/null; then
        echo -e "${GREEN}CASCADE hook already integrated in pre-commit${NC}"
    else
        # Append CASCADE call to existing pre-commit
        echo "" >> "$GIT_HOOKS_DIR/pre-commit"
        echo "# CASCADE v2.0 Quality Scanner" >> "$GIT_HOOKS_DIR/pre-commit"
        echo "if [ -f \"$SCRIPT_DIR/pre-commit-cascade\" ]; then" >> "$GIT_HOOKS_DIR/pre-commit"
        echo "    \"$SCRIPT_DIR/pre-commit-cascade\"" >> "$GIT_HOOKS_DIR/pre-commit"
        echo "fi" >> "$GIT_HOOKS_DIR/pre-commit"
        echo -e "${GREEN}CASCADE hook appended to existing pre-commit${NC}"
    fi
else
    # Create new pre-commit that calls CASCADE
    cat > "$GIT_HOOKS_DIR/pre-commit" << EOF
#!/bin/bash
# Combined pre-commit hook

# CASCADE v2.0 Quality Scanner
if [ -f "$SCRIPT_DIR/pre-commit-cascade" ]; then
    "$SCRIPT_DIR/pre-commit-cascade"
fi
EOF
    chmod +x "$GIT_HOOKS_DIR/pre-commit"
    echo -e "${GREEN}Created new pre-commit hook with CASCADE${NC}"
fi

echo ""
echo -e "${GREEN}============================================================================${NC}"
echo -e "${GREEN}               CASCADE HOOKS INSTALLED SUCCESSFULLY                        ${NC}"
echo -e "${GREEN}============================================================================${NC}"
echo ""
echo -e "${CYAN}Available commands:${NC}"
echo -e "  ${YELLOW}mix cascade.scan${NC}              - Scan codebase for violations"
echo -e "  ${YELLOW}mix cascade.scan --critical${NC}   - Scan for critical violations only"
echo -e "  ${YELLOW}mix cascade.fix${NC}               - Auto-fix high-confidence violations"
echo -e "  ${YELLOW}mix cascade.fix --dry-run${NC}     - Preview fixes without applying"
echo ""
echo -e "${GREEN}Pre-commit enforcement is now active!${NC}"
echo ""
