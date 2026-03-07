#!/bin/bash
set -euo pipefail
# ============================================================================
# AIAD SIX SIGMA Git Hooks Installation
# ============================================================================
#
# Installs SIX SIGMA pre-commit and pre-push hooks.
# NO MERCY, NO DOUBTS enforcement active after installation.
#
# Usage:
#   ./.githooks/install-six-sigma.sh
#   ./.githooks/install-six-sigma.sh --uninstall
#
# ============================================================================

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

HOOKS_DIR=".githooks"
GIT_HOOKS_DIR=".git/hooks"

# Parse arguments
UNINSTALL=false
if [[ "$1" == "--uninstall" ]]; then
    UNINSTALL=true
fi

echo ""
echo -e "${BLUE}============================================================================${NC}"
echo -e "${BLUE}AIAD SIX SIGMA Git Hooks${NC}"
echo -e "${BLUE}============================================================================${NC}"
echo ""

# Check if we're in the right directory
if [ ! -f "mix.exs" ]; then
    echo -e "${RED}Error: Run this from the project root directory${NC}"
    exit 1
fi

if [ ! -d ".git" ]; then
    echo -e "${RED}Error: Not a git repository${NC}"
    exit 1
fi

if [ "$UNINSTALL" = true ]; then
    echo -e "${YELLOW}Uninstalling SIX SIGMA hooks...${NC}"
    echo ""

    # Remove hooks
    if [ -f "$GIT_HOOKS_DIR/pre-commit" ]; then
        rm "$GIT_HOOKS_DIR/pre-commit"
        echo -e "${GREEN}Removed pre-commit hook${NC}"
    fi

    if [ -f "$GIT_HOOKS_DIR/pre-push" ]; then
        rm "$GIT_HOOKS_DIR/pre-push"
        echo -e "${GREEN}Removed pre-push hook${NC}"
    fi

    echo ""
    echo -e "${GREEN}SIX SIGMA hooks uninstalled${NC}"
    echo -e "${YELLOW}Warning: Quality enforcement is now disabled!${NC}"
    echo ""
    exit 0
fi

echo -e "${BLUE}Installing SIX SIGMA hooks...${NC}"
echo ""

# Create hooks directory if not exists
mkdir -p "$GIT_HOOKS_DIR"

# Install pre-commit hook
if [ -f "$HOOKS_DIR/pre-commit-six-sigma" ]; then
    cp "$HOOKS_DIR/pre-commit-six-sigma" "$GIT_HOOKS_DIR/pre-commit"
    chmod +x "$GIT_HOOKS_DIR/pre-commit"
    echo -e "${GREEN}[+] Installed pre-commit hook${NC}"
else
    echo -e "${RED}[-] pre-commit-six-sigma not found${NC}"
fi

# Install pre-push hook
if [ -f "$HOOKS_DIR/pre-push-six-sigma" ]; then
    cp "$HOOKS_DIR/pre-push-six-sigma" "$GIT_HOOKS_DIR/pre-push"
    chmod +x "$GIT_HOOKS_DIR/pre-push"
    echo -e "${GREEN}[+] Installed pre-push hook${NC}"
else
    echo -e "${RED}[-] pre-push-six-sigma not found${NC}"
fi

# Configure git to use hooks directory (optional - for shared hooks)
# git config core.hooksPath "$HOOKS_DIR"

echo ""
echo -e "${GREEN}============================================================================${NC}"
echo -e "${GREEN}AIAD SIX SIGMA Git Hooks Installed${NC}"
echo -e "${GREEN}============================================================================${NC}"
echo ""
echo -e "${BLUE}Hooks installed:${NC}"
echo -e "  pre-commit: precommit mode (< 30s)"
echo -e "  pre-push:   prepush mode (< 2min)"
echo ""
echo -e "${BLUE}Commands:${NC}"
echo -e "  mix aiad.six_sigma --mode precommit  # Fast check"
echo -e "  mix aiad.six_sigma --mode prepush    # Standard check"
echo -e "  mix aiad.six_sigma --mode ci         # Full CI check"
echo -e "  mix aiad.six_sigma --status          # View status"
echo ""
echo -e "${YELLOW}NO MERCY, NO DOUBTS enforcement is now active.${NC}"
echo ""
