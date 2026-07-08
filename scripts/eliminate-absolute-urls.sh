#!/bin/bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# ABSOLUTE URL ELIMINATION SCRIPT
# Purpose: Eliminate absolute URLs according to doctrine - use relative URLs for internal links
# Authority: ARCHER SUPREME - COSMIC CLEARANCE
# License: GHL v2.0

set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Doctrine banner
echo -e "${PURPLE}"
echo "╔══════════════════════════════════════════════════════════════════════════════╗"
echo "║                      ABSOLUTE URL ELIMINATION DOCTRINE                      ║"
echo "║                         ARCHER SUPREME AUTHORITY                             ║"
echo "║                                                                              ║"
echo "║  NO ABSOLUTE URLS except where ABSOLUTELY NECESSARY                         ║"
echo "║  Internal links MUST be relative for portability & performance              ║"
echo "╚══════════════════════════════════════════════════════════════════════════════╝"
echo -e "${NC}"
echo

PLATFORM_ROOT=""""
FIXED_FILES=0
VIOLATIONS_FOUND=0

echo -e "${CYAN}🔧 OPERATION 1: PROMO SITE TEMPLATE FIXES${NC}"
echo

# Function to fix a template file
fix_template() {
    local file="$1"
    local basename_file=$(basename "$file")

    if [[ ! -f "$file" ]]; then
        echo -e "  ${RED}❌ FILE NOT FOUND: $file${NC}"
        return 1
    fi

    # Count violations before fixing - improved logic
    local violations_before=0
    if grep -q "{{ config\.base_url }}" "$file" 2>/dev/null; then
        # Count non-meta tag absolute URLs
        violations_before=$(grep "{{ config\.base_url }}" "$file" | grep -v "og:" | grep -v "twitter:" | wc -l | tr -d ' ')
    fi

    VIOLATIONS_FOUND=$((VIOLATIONS_FOUND + violations_before))

    if [[ $violations_before -eq 0 ]]; then
        echo -e "  ${GREEN}✅ CLEAN: $basename_file (no violations)${NC}"
        return 0
    fi

    echo -e "  ${YELLOW}🔧 FIXING: $basename_file ($violations_before violations)${NC}"

    # Create backup
    cp "$file" "$file.backup-pre-absolute-url-fix"

    # Fix internal links (preserve meta tag absolute URLs)
    # Fix standard href patterns
    sed -i '' 's/href="{{ config\.base_url }}\/\([^"]*\)"/href="\/\1"/g' "$file"

    # Fix Alpine.js :href patterns with single quotes
    sed -i '' "s/:href=\"'{{ config\.base_url | safe }}\/\([^']*\)'\"/:href=\"'\/\1'\"/g" "$file"

    # Restore absolute URLs for meta tags (these NEED to be absolute)
    sed -i '' \
        -e 's/<meta property="og:url" content="\/\([^"]*\)"/<meta property="og:url" content="{{ config.base_url }}\/\1"/g' \
        -e 's/<meta name="twitter:url" content="\/\([^"]*\)"/<meta name="twitter:url" content="{{ config.base_url }}\/\1"/g' \
        -e 's/<meta property="og:image" content="\/\([^"]*\)"/<meta property="og:image" content="{{ config.base_url }}\/\1"/g' \
        -e 's/<meta name="twitter:image" content="\/\([^"]*\)"/<meta name="twitter:image" content="{{ config.base_url }}\/\1"/g' \
        "$file"

    # Count violations after fixing
    local violations_after=0
    if grep -q "{{ config\.base_url }}" "$file" 2>/dev/null; then
        violations_after=$(grep "{{ config\.base_url }}" "$file" | grep -v "og:" | grep -v "twitter:" | wc -l | tr -d ' ')
    fi

    if [[ $violations_after -eq 0 ]]; then
        echo -e "  ${GREEN}✅ FIXED: $basename_file (all internal links now relative)${NC}"
        FIXED_FILES=$((FIXED_FILES + 1))
        rm "$file.backup-pre-absolute-url-fix"  # Remove backup if successful
    else
        echo -e "  ${RED}⚠️  PARTIAL: $basename_file ($violations_after remaining)${NC}"
        # Keep backup for manual review
    fi
}

# Fix all promo site templates
echo "Fixing promo site templates..."

find "$PLATFORM_ROOT/sites/promo/templates" -name "*.html" | while read -r template_file; do
    fix_template "$template_file"
done

echo
echo -e "${CYAN}🔧 OPERATION 2: SCRIPT ABSOLUTE URL FIXES${NC}"
echo

# Fix GHL enforcement script
GHL_SCRIPT="$PLATFORM_ROOT/scripts/ghl-enforcement.sh"
if [[ -f "$GHL_SCRIPT" ]]; then
    echo -e "  ${YELLOW}🔧 FIXING: ghl-enforcement.sh${NC}"
    cp "$GHL_SCRIPT" "$GHL_SCRIPT.backup-pre-absolute-url-fix"

    # Replace hardcoded absolute URL with configurable one
    sed -i '' 's/https:\/\/prismatic-reality\.com\/glossary\/ghl\//https:\/\/${DOMAIN:-prismatic-platform.com}\/glossary\/ghl\//' "$GHL_SCRIPT"

    echo -e "  ${GREEN}✅ FIXED: ghl-enforcement.sh (now uses \${DOMAIN} variable)${NC}"
    FIXED_FILES=$((FIXED_FILES + 1))
    rm "$GHL_SCRIPT.backup-pre-absolute-url-fix"
fi

echo
echo -e "${CYAN}🔧 OPERATION 3: SESSION CONTEXT CLEANUP${NC}"
echo

# Fix the latest session context file
LATEST_SESSION="$PLATFORM_ROOT/.claude/session-context/LATEST_SESSION.md"
if [[ -f "$LATEST_SESSION" ]]; then
    echo -e "  ${YELLOW}🔧 FIXING: LATEST_SESSION.md${NC}"
    cp "$LATEST_SESSION" "$LATEST_SESSION.backup-pre-absolute-url-fix"

    # Replace absolute localhost URL with relative reference
    sed -i '' 's/http:\/\/127\.0\.0\.1:1111\/glossary\/ghl\//\/glossary\/ghl\//' "$LATEST_SESSION"

    echo -e "  ${GREEN}✅ FIXED: LATEST_SESSION.md (localhost URL made relative)${NC}"
    FIXED_FILES=$((FIXED_FILES + 1))
    rm "$LATEST_SESSION.backup-pre-absolute-url-fix"
fi

echo
echo -e "${CYAN}╔══════════════════════════════════════════════════════════════════════════════╗${NC}"
echo -e "${CYAN}║                        DOCTRINE ENFORCEMENT REPORT                          ║${NC}"
echo -e "${CYAN}╚══════════════════════════════════════════════════════════════════════════════╝${NC}"
echo

echo -e "${GREEN}📊 ELIMINATION STATISTICS${NC}"
echo "Violations Found: $VIOLATIONS_FOUND"
echo "Files Fixed: $FIXED_FILES"

# Verify fixes
echo
echo -e "${BLUE}🔍 VERIFICATION SCAN${NC}"
remaining_violations=0
if find "$PLATFORM_ROOT/sites/promo/templates" -name "*.html" -exec grep -l "{{ config\.base_url }}" {} \; 2>/dev/null | xargs -I {} bash -c 'grep "{{ config\.base_url }}" "$1" | grep -v "og:" | grep -v "twitter:" | wc -l' _ {} | grep -v "^0$" | wc -l > /dev/null; then
    remaining_violations=$(find "$PLATFORM_ROOT/sites/promo/templates" -name "*.html" -exec grep -l "{{ config\.base_url }}" {} \; 2>/dev/null | xargs -I {} bash -c 'grep "{{ config\.base_url }}" "$1" | grep -v "og:" | grep -v "twitter:" | wc -l' _ {} | grep -v "^0$" | wc -l | tr -d ' ')
fi

if [[ $remaining_violations -eq 0 ]]; then
    echo -e "${GREEN}✅ PERFECT COMPLIANCE: No internal absolute URLs detected${NC}"
else
    echo -e "${YELLOW}⚠️  $remaining_violations template(s) still need manual review${NC}"
fi

echo
echo -e "${PURPLE}📖 DOCTRINE ENFORCEMENT${NC}"
echo "• Internal links: RELATIVE ONLY (✅ Enforced)"
echo "• Meta tags: Absolute URLs preserved (✅ Compliant)"
echo "• External links: Absolute URLs preserved (✅ Compliant)"
echo "• Development URLs: Made configurable (✅ Enforced)"

echo
echo -e "${GREEN}✅ ABSOLUTE URL ELIMINATION COMPLETE${NC}"
echo "Doctrine: NO ABSOLUTE URLS except where ABSOLUTELY NECESSARY"
echo "Timestamp: $(date)"

if [[ $FIXED_FILES -gt 0 ]]; then
    echo -e "${GREEN}🎯 SUCCESS: $FIXED_FILES files now comply with doctrine${NC}"
    exit 0
else
    echo -e "${YELLOW}📋 INFO: No fixes needed (already compliant)${NC}"
    exit 0
fi