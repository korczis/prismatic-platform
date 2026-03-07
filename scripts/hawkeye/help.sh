#!/bin/bash
set -euo pipefail

# HAWKEYE Help Script
# Purpose: Display usage information for all Hawkeye scripts
# Provides examples and common workflows

set -Eeuo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
MAGENTA='\033[0;35m'
NC='\033[0m' # No Color

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

echo -e "${BLUE}🦅 HAWKEYE Script Suite${NC}"
echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo "Collection of scripts for HAWKEYE development and testing"
echo ""

echo -e "${CYAN}📚 Available Scripts:${NC}"
echo ""

# dev.sh
echo -e "${GREEN}./scripts/hawkeye/dev.sh${NC}"
echo "  Start the HAWKEYE development server on port 4001"
echo "  • Sets up environment variables"
echo "  • Checks dependencies and compilation"
echo "  • Verifies database is ready"
echo "  • Starts Phoenix server with LiveView"
echo -e "  ${YELLOW}Example:${NC} ./scripts/hawkeye/dev.sh"
echo ""

# verify.sh
echo -e "${GREEN}./scripts/hawkeye/verify.sh${NC}"
echo "  Run comprehensive verification suite"
echo "  • Runs isolation verification (mix hawkeye.isolation.verify)"
echo "  • Checks if server is running on port 4001"
echo "  • Runs smoke tests if server is available"
echo -e "  ${YELLOW}Example:${NC} ./scripts/hawkeye/verify.sh"
echo ""

# test.sh
echo -e "${GREEN}./scripts/hawkeye/test.sh${NC}"
echo "  Run Hawkeye-specific tests (fast feedback)"
echo "  • Tests Hawkeye modules"
echo "  • Tests visitor intelligence"
echo "  • Tests auth flows"
echo "  • Skips unrelated tests for speed"
echo -e "  ${YELLOW}Example:${NC} ./scripts/hawkeye/test.sh"
echo ""

# reset.sh
echo -e "${GREEN}./scripts/hawkeye/reset.sh${NC}"
echo "  Reset the hawkeye_dev database"
echo "  • Drops existing database"
echo "  • Creates fresh database"
echo "  • Runs migrations"
echo "  • Optionally seeds test data"
echo "  • Optionally starts server"
echo -e "  ${YELLOW}Example:${NC} ./scripts/hawkeye/reset.sh"
echo -e "  ${YELLOW}Force:${NC}   ./scripts/hawkeye/reset.sh --force  # Skip confirmation"
echo ""

# smoke-4001.sh (if exists)
if [[ -f "$SCRIPT_DIR/smoke-4001.sh" ]]; then
    echo -e "${GREEN}./scripts/hawkeye/smoke-4001.sh${NC}"
    echo "  Run smoke tests against port 4001"
    echo "  • Tests root page"
    echo "  • Tests health endpoint"
    echo "  • Tests auth routes"
    echo "  • Optional authenticated flow (SEED=1)"
    echo -e "  ${YELLOW}Example:${NC} ./scripts/hawkeye/smoke-4001.sh"
    echo -e "  ${YELLOW}Auth:${NC}    SEED=1 ./scripts/hawkeye/smoke-4001.sh"
    echo ""
fi

echo -e "${MAGENTA}🎯 Common Workflows:${NC}"
echo ""

echo -e "${CYAN}1. Fresh Start (Clean Database + Server):${NC}"
echo "   ./scripts/hawkeye/reset.sh"
echo "   ./scripts/hawkeye/dev.sh"
echo ""

echo -e "${CYAN}2. Quick Development (Existing Database):${NC}"
echo "   ./scripts/hawkeye/dev.sh"
echo ""

echo -e "${CYAN}3. Full Verification (Tests + Smoke):${NC}"
echo "   ./scripts/hawkeye/test.sh"
echo "   ./scripts/hawkeye/dev.sh &  # Start in background"
echo "   sleep 5                      # Wait for server"
echo "   ./scripts/hawkeye/verify.sh"
echo ""

echo -e "${CYAN}4. Pre-Commit Check:${NC}"
echo "   ./scripts/hawkeye/test.sh && ./scripts/hawkeye/verify.sh"
echo ""

echo -e "${CYAN}5. Debug Failed Tests:${NC}"
echo "   mix test test/hawkeye --trace"
echo "   mix test path/to/specific_test.exs:42"
echo ""

echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${YELLOW}💡 Tips:${NC}"
echo "  • All scripts use bash with 'set -Eeuo pipefail' for safety"
echo "  • Scripts are relative-path aware (can run from any directory)"
echo "  • Use --force flags where available to skip confirmations"
echo "  • Check port 4001: lsof -i :4001"
echo "  • Kill port 4001: kill \$(lsof -t -i:4001)"
echo ""

echo -e "${GREEN}📖 Documentation:${NC}"
echo "  • HAWKEYE Guide: apps/prismatic_visitor_intelligence/README.md"
echo "  • Mix Tasks: mix help | grep hawkeye"
echo "  • Session Context: .claude/session-context/"
echo ""

echo -e "${BLUE}Need more help? Check the documentation or run:${NC}"
echo "  mix help hawkeye"