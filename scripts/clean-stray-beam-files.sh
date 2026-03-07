#!/bin/bash
set -euo pipefail
# ==============================================================================
# CLEAN STRAY BEAM FILES SCRIPT
# ==============================================================================
#
# Purpose: Remove any .beam files found in source directories
#
# Beam files should ONLY exist in _build/ and deps/ directories.
# This script finds and removes any stray beam files that may cause
# compilation warnings or module redefinition errors.
#
# Usage:
#   ./scripts/clean-stray-beam-files.sh          # Interactive mode
#   ./scripts/clean-stray-beam-files.sh --force  # Auto-delete without confirmation
#
# ==============================================================================

set -Eeuo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Parse arguments
FORCE=false
if [[ "$1" == "--force" ]] || [[ "$1" == "-f" ]]; then
    FORCE=true
fi

echo -e "${GREEN}╔════════════════════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║         Prismatic Platform - Beam File Cleanup Script         ║${NC}"
echo -e "${GREEN}╚════════════════════════════════════════════════════════════════╝${NC}"
echo ""

# Find stray beam files in source directories (excluding _build and deps)
echo -e "${YELLOW}Scanning for stray .beam files in source directories...${NC}"
echo ""

BEAM_FILES=$(find . \
    -name "*.beam" \
    -not -path "./_build/*" \
    -not -path "./deps/*" \
    -not -path "./.elixir_ls/*" \
    -not -path "./apps/*/_build/*" \
    -not -path "./apps/*/deps/*" \
    -type f)

if [[ -z "$BEAM_FILES" ]]; then
    echo -e "${GREEN}✅ No stray beam files found!${NC}"
    echo -e "${GREEN}   All beam files are in proper locations (_build/ or deps/)${NC}"
    exit 0
fi

# Count beam files
BEAM_COUNT=$(echo "$BEAM_FILES" | wc -l | tr -d ' ')

echo -e "${RED}⚠️  Found $BEAM_COUNT stray beam file(s):${NC}"
echo ""
echo "$BEAM_FILES" | while read -r file; do
    echo -e "   ${YELLOW}→${NC} $file"
done
echo ""

# Confirm deletion unless --force
if [[ "$FORCE" == false ]]; then
    echo -e "${YELLOW}These files should NOT exist in source directories.${NC}"
    echo -e "${YELLOW}They may cause compilation warnings or module redefinition errors.${NC}"
    echo ""
    read -p "Delete these files? [y/N] " -n 1 -r
    echo ""
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        echo -e "${YELLOW}Aborted. No files deleted.${NC}"
        exit 1
    fi
fi

# Delete the files
echo -e "${GREEN}Deleting stray beam files...${NC}"
echo "$BEAM_FILES" | while read -r file; do
    rm -f "$file"
    echo -e "   ${GREEN}✓${NC} Deleted: $file"
done

echo ""
echo -e "${GREEN}✅ Cleanup complete! Removed $BEAM_COUNT file(s).${NC}"
echo ""
echo -e "${YELLOW}Recommended next steps:${NC}"
echo -e "   1. Run: ${GREEN}mix clean${NC}"
echo -e "   2. Run: ${GREEN}mix compile --force${NC}"
echo -e "   3. Verify: ${GREEN}mix compile 2>&1 | grep warning${NC}"
echo ""
