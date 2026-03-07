#!/bin/bash
set -euo pipefail
# Cross-Reference Validation Script
# Validates all internal links in .claude documentation
#
# Usage: ./scripts/validate-claude-links.sh [--fix]

set -Eeuo pipefail

CLAUDE_DIR=".claude"
FIX_MODE=false
BROKEN_LINKS_FILE="/tmp/broken-links-$(date +%s).txt"

# Parse arguments
if [[ "${1:-}" == "--fix" ]]; then
  FIX_MODE=true
  echo "🔧 FIX MODE - Will attempt to repair broken links"
fi

# Color output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}🔍 ARCHER SUPREME - Link Validation Script${NC}"
echo "==========================================="

# Check if .claude directory exists
if [[ ! -d "${CLAUDE_DIR}" ]]; then
  echo -e "${RED}❌ Error: ${CLAUDE_DIR} directory not found${NC}"
  exit 1
fi

# Find all markdown files
echo -e "\n${BLUE}📊 Scanning markdown files...${NC}"
MD_FILES=$(find "${CLAUDE_DIR}" -name "*.md" -type f)
TOTAL_FILES=$(echo "${MD_FILES}" | wc -l | tr -d ' ')
echo -e "${GREEN}Found ${TOTAL_FILES} markdown files${NC}"

# Extract and validate links
echo -e "\n${BLUE}🔗 Validating internal links...${NC}"

TOTAL_LINKS=0
BROKEN_LINKS=0
VALID_LINKS=0

> "${BROKEN_LINKS_FILE}"

while IFS= read -r file; do
  # Extract markdown links [text](path)
  grep -oE '\[([^]]+)\]\(([^)]+)\)' "$file" | while read -r link; do
    # Extract path from link
    path=$(echo "$link" | sed -E 's/\[([^]]+)\]\(([^)]+)\)/\2/')

    # Skip external links (http/https)
    if [[ "$path" =~ ^https?:// ]]; then
      continue
    fi

    # Skip mailto links
    if [[ "$path" =~ ^mailto: ]]; then
      continue
    fi

    # Skip anchors without file path
    if [[ "$path" =~ ^# ]]; then
      continue
    fi

    ((TOTAL_LINKS++))

    # Resolve relative path
    file_dir=$(dirname "$file")
    if [[ "$path" =~ ^/ ]]; then
      # Absolute path from repo root
      target_path=".${path}"
    else
      # Relative path
      target_path="${file_dir}/${path}"
    fi

    # Remove anchor from path for file existence check
    target_file="${target_path%%#*}"

    # Check if target exists
    if [[ ! -e "$target_file" ]]; then
      echo -e "${RED}❌ Broken link:${NC} $file"
      echo -e "   Link: $link"
      echo -e "   Target: $target_file"
      echo "${file}|${link}|${target_file}" >> "${BROKEN_LINKS_FILE}"
      ((BROKEN_LINKS++))
    else
      ((VALID_LINKS++))
    fi
  done || true
done <<< "${MD_FILES}"

# Summary
echo -e "\n${BLUE}📊 Validation Summary:${NC}"
echo "  Total files scanned: ${TOTAL_FILES}"
echo "  Total internal links: ${TOTAL_LINKS}"
echo -e "  ${GREEN}Valid links: ${VALID_LINKS}${NC}"
echo -e "  ${RED}Broken links: ${BROKEN_LINKS}${NC}"

if [[ "${BROKEN_LINKS}" -gt 0 ]]; then
  echo -e "\n${YELLOW}📝 Broken links saved to: ${BROKEN_LINKS_FILE}${NC}"

  if [[ "${FIX_MODE}" == true ]]; then
    echo -e "\n${BLUE}🔧 Attempting to fix broken links...${NC}"
    echo -e "${YELLOW}⚠️  Fix mode not yet implemented - manual review required${NC}"
    echo -e "${BLUE}Review broken links in: ${BROKEN_LINKS_FILE}${NC}"
  else
    echo -e "\n${BLUE}💡 Run with --fix to attempt automatic repairs${NC}"
  fi

  exit 1
else
  echo -e "\n${GREEN}✅ All internal links are valid!${NC}"
  rm -f "${BROKEN_LINKS_FILE}"
  exit 0
fi
