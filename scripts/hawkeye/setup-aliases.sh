#!/bin/bash
set -euo pipefail

# Setup HAWKEYE aliases for quick access
# This script adds aliases to your shell configuration

set -Eeuo pipefail

# Color output
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

# Get project root
PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

echo -e "${BLUE}🦅 HAWKEYE Alias Setup${NC}"
echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━${NC}"

# Detect shell configuration file
if [ -n "$BASH_VERSION" ]; then
    SHELL_CONFIG="$HOME/.bashrc"
    SHELL_TYPE="bash"
elif [ -n "$ZSH_VERSION" ]; then
    SHELL_CONFIG="$HOME/.zshrc"
    SHELL_TYPE="zsh"
else
    echo -e "${RED}❌ Unsupported shell. Please add aliases manually.${NC}"
    exit 1
fi

echo -e "${GREEN}✓ Detected shell:${NC} $SHELL_TYPE"
echo -e "${GREEN}✓ Config file:${NC} $SHELL_CONFIG"

# Backup existing configuration
if [ -f "$SHELL_CONFIG" ]; then
    cp "$SHELL_CONFIG" "$SHELL_CONFIG.backup.$(date +%Y%m%d_%H%M%S)"
    echo -e "${GREEN}✓ Backed up existing config${NC}"
fi

# Check if aliases already exist
if grep -q "HAWKEYE Development Aliases" "$SHELL_CONFIG" 2>/dev/null; then
    echo -e "${YELLOW}⚠️  HAWKEYE aliases already exist in $SHELL_CONFIG${NC}"
    echo -e "Remove the existing section and re-run if you want to update them."
    exit 0
fi

# Add aliases to shell config
cat >> "$SHELL_CONFIG" << EOF

# HAWKEYE Development Aliases (added $(date))
# Project: $PROJECT_ROOT
alias hawkeye-dev="cd '$PROJECT_ROOT' && ./scripts/hawkeye/dev.sh"
alias hawkeye-test="cd '$PROJECT_ROOT' && ./scripts/hawkeye/test.sh"
alias hawkeye-verify="cd '$PROJECT_ROOT' && ./scripts/hawkeye/verify.sh"
alias hawkeye-reset="cd '$PROJECT_ROOT' && ./scripts/hawkeye/reset.sh"
alias hawkeye-smoke="cd '$PROJECT_ROOT' && ./scripts/hawkeye/smoke-4001.sh"
alias hawkeye-help="cd '$PROJECT_ROOT' && ./scripts/hawkeye/help.sh"

# Quick navigation
alias hawkeye-cd="cd '$PROJECT_ROOT'"
alias hawkeye-logs="cd '$PROJECT_ROOT' && tail -f _build/dev/rel/prismatic_platform/tmp/log/erlang.log"

EOF

echo -e "${GREEN}✅ Successfully added HAWKEYE aliases!${NC}"
echo
echo -e "${BLUE}Available aliases:${NC}"
echo "  hawkeye-dev     - Start development server"
echo "  hawkeye-test    - Run tests"
echo "  hawkeye-verify  - Run verification suite"
echo "  hawkeye-reset   - Reset database"
echo "  hawkeye-smoke   - Run smoke tests"
echo "  hawkeye-help    - Show help"
echo "  hawkeye-cd      - Navigate to project"
echo "  hawkeye-logs    - Tail server logs"
echo
echo -e "${YELLOW}To activate the aliases, run:${NC}"
echo -e "  source $SHELL_CONFIG"
echo
echo -e "${YELLOW}Or restart your terminal.${NC}"