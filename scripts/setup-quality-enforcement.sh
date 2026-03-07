#!/bin/bash
set -euo pipefail
#
# Quality Enforcement Setup Script
# BULLETPROOF QUALITY INFRASTRUCTURE v7.0
#
# Author: ARCHER SUPREME (Claude)
# Version: 7.0
# Date: 2025-12-06
#
# This script sets up complete quality enforcement:
# 1. Git hooks (pre-commit, pre-push)
# 2. Quality gates configuration
# 3. CI/CD integration checks
# 4. Development tools validation

set -Eeuo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

echo ""
echo -e "${CYAN}=================================================================="
echo "   QUALITY ENFORCEMENT SETUP v7.0"
echo "   BULLETPROOF INFRASTRUCTURE DEPLOYMENT"
echo "==================================================================${NC}"
echo ""

# Determine project root
PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$PROJECT_ROOT"

echo -e "${BLUE}Project root: $PROJECT_ROOT${NC}"
echo ""

# Check prerequisites
echo -e "${YELLOW}Phase 1: Checking prerequisites...${NC}"

PREREQ_FAILED=false

# Check Elixir
if command -v elixir >/dev/null 2>&1; then
    ELIXIR_VERSION=$(elixir --version | head -1)
    echo -e "  ${GREEN}Elixir: $ELIXIR_VERSION${NC}"
else
    echo -e "  ${RED}Elixir: NOT FOUND${NC}"
    PREREQ_FAILED=true
fi

# Check mix
if command -v mix >/dev/null 2>&1; then
    echo -e "  ${GREEN}Mix: available${NC}"
else
    echo -e "  ${RED}Mix: NOT FOUND${NC}"
    PREREQ_FAILED=true
fi

# Check git
if command -v git >/dev/null 2>&1; then
    GIT_VERSION=$(git --version)
    echo -e "  ${GREEN}Git: $GIT_VERSION${NC}"
else
    echo -e "  ${RED}Git: NOT FOUND${NC}"
    PREREQ_FAILED=true
fi

# Check jq (optional but recommended)
if command -v jq >/dev/null 2>&1; then
    echo -e "  ${GREEN}jq: available (recommended for JSON parsing)${NC}"
else
    echo -e "  ${YELLOW}jq: NOT FOUND (optional - install for better QDP calculation)${NC}"
fi

if [ "$PREREQ_FAILED" = true ]; then
    echo ""
    echo -e "${RED}Prerequisites not met. Please install missing tools.${NC}"
    exit 1
fi

echo ""

# Setup git hooks
echo -e "${YELLOW}Phase 2: Installing git hooks...${NC}"

# Configure git to use .githooks directory
git config core.hooksPath .githooks
echo -e "  ${GREEN}Git hooks path set to: .githooks${NC}"

# Verify hooks exist and are executable
if [ -f ".githooks/pre-commit" ]; then
    chmod +x .githooks/pre-commit
    echo -e "  ${GREEN}pre-commit hook: installed${NC}"
else
    echo -e "  ${RED}pre-commit hook: MISSING${NC}"
fi

if [ -f ".githooks/pre-push" ]; then
    chmod +x .githooks/pre-push
    echo -e "  ${GREEN}pre-push hook: installed${NC}"
else
    echo -e "  ${RED}pre-push hook: MISSING${NC}"
fi

if [ -f ".githooks/commit-msg" ]; then
    chmod +x .githooks/commit-msg
    echo -e "  ${GREEN}commit-msg hook: installed${NC}"
fi

echo ""

# Verify quality tools
echo -e "${YELLOW}Phase 3: Verifying quality tools...${NC}"

# Check Credo
if mix help credo >/dev/null 2>&1; then
    echo -e "  ${GREEN}Credo: available${NC}"
else
    echo -e "  ${YELLOW}Credo: NOT INSTALLED${NC}"
    echo "  Run: mix deps.get"
fi

# Check quality.gates task
if mix help quality.gates >/dev/null 2>&1; then
    echo -e "  ${GREEN}mix quality.gates: available${NC}"
else
    echo -e "  ${YELLOW}mix quality.gates: NOT AVAILABLE${NC}"
fi

# Check Dialyzer
if mix help dialyzer >/dev/null 2>&1; then
    echo -e "  ${GREEN}Dialyzer: available${NC}"
else
    echo -e "  ${YELLOW}Dialyzer: NOT INSTALLED (optional)${NC}"
fi

echo ""

# Create quality state directory
echo -e "${YELLOW}Phase 4: Setting up quality state tracking...${NC}"

mkdir -p .claude/quality-state
echo -e "  ${GREEN}Quality state directory created${NC}"

# Create baseline file if it doesn't exist
if [ ! -f ".claude/quality-state/baseline.json" ]; then
    cat > .claude/quality-state/baseline.json << 'EOF'
{
  "version": "7.0",
  "created": "$(date -Iseconds)",
  "metrics": {
    "compilation_warnings": 0,
    "test_count": 0,
    "credo_issues": 0,
    "todo_count": 0
  },
  "enforcement": {
    "pre_commit": true,
    "pre_push": true,
    "ci_blocking": true
  }
}
EOF
    echo -e "  ${GREEN}Baseline configuration created${NC}"
fi

echo ""

# Run initial quality check
echo -e "${YELLOW}Phase 5: Running initial quality validation...${NC}"
echo ""

# Quick compilation check
echo -n "  Compilation: "
if mix compile --force 2>&1 | grep -q "Compilation failed"; then
    echo -e "${RED}FAILED${NC}"
else
    echo -e "${GREEN}OK${NC}"
fi

# Quick test check
echo -n "  Tests: "
if mix test --max-cases 1 2>&1 | grep -qE "0 failures|1 test, 0 failures"; then
    echo -e "${GREEN}OK${NC}"
else
    echo -e "${YELLOW}RUN FULL SUITE${NC}"
fi

# Credo check
echo -n "  Credo: "
if mix credo --strict 2>&1 | grep -q "no issues found"; then
    echo -e "${GREEN}OK (no issues)${NC}"
else
    CREDO_ISSUES=$(mix credo --strict --format=json 2>/dev/null | jq -s '[.[].issues | length] | add // 0' 2>/dev/null || echo "unknown")
    echo -e "${YELLOW}$CREDO_ISSUES issues${NC}"
fi

echo ""
echo -e "${CYAN}=================================================================="
echo "   QUALITY ENFORCEMENT SETUP COMPLETE"
echo "==================================================================${NC}"
echo ""
echo -e "${GREEN}What's now enforced:${NC}"
echo ""
echo "  Pre-commit hook:"
echo "    - Syntax validation for staged files"
echo "    - Compilation check (errors block commit)"
echo "    - Secret detection (blocks if found)"
echo "    - Debug statement warnings"
echo ""
echo "  Pre-push hook:"
echo "    - Full compilation (warnings-as-errors)"
echo "    - Complete test suite"
echo "    - Credo strict analysis"
echo "    - Quality gates check"
echo "    - Dialyzer type checking (if configured)"
echo ""
echo -e "${YELLOW}Quick commands:${NC}"
echo ""
echo "  mix compile --warnings-as-errors   # Check for warnings"
echo "  mix test                           # Run tests"
echo "  mix credo --strict                 # Run Credo"
echo "  mix quality.gates                  # Full quality check"
echo ""
echo -e "${GREEN}Quality enforcement is now ACTIVE${NC}"
echo ""
