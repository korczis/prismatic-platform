#!/bin/bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# ABSOLUTE URL VALIDATION SCRIPT
# Purpose: Pre-commit validation for absolute URL doctrine compliance
# Authority: ARCHER SUPREME - COSMIC CLEARANCE
# License: GHL v2.0

set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

VIOLATIONS=0
PLATFORM_ROOT=""""

echo -e "${GREEN}🔍 ABSOLUTE URL DOCTRINE VALIDATION${NC}"
echo

# Check promo site templates for internal absolute URLs
echo "Checking promo site templates..."
if find "$PLATFORM_ROOT/sites/promo/templates" -name "*.html" -exec grep -l "{{ config\.base_url }}" {} \; 2>/dev/null | \
   xargs -I {} bash -c 'grep "{{ config\.base_url }}" "$1" | grep -v "og:" | grep -v "twitter:" | grep -v "js/" | grep -v "css/"' _ {} | grep -q .; then
    echo -e "${RED}❌ VIOLATION: Internal absolute URLs found in templates${NC}"
    find "$PLATFORM_ROOT/sites/promo/templates" -name "*.html" -exec grep -l "{{ config\.base_url }}" {} \; 2>/dev/null | \
    xargs -I {} bash -c 'echo "  File: $1"; grep -n "{{ config\.base_url }}" "$1" | grep -v "og:" | grep -v "twitter:" | grep -v "js/" | grep -v "css/"' _ {}
    VIOLATIONS=$((VIOLATIONS + 1))
else
    echo -e "${GREEN}✅ Templates: No internal absolute URLs${NC}"
fi

# Check for hardcoded localhost URLs in code
echo "Checking for hardcoded localhost URLs..."
if grep -r "http://localhost:\|https://localhost:\|http://127\.0\.0\.1:\|https://127\.0\.0\.1:" \
   "$PLATFORM_ROOT" \
   --include="*.ex" --include="*.exs" --include="*.md" \
   --exclude-dir=garden --exclude-dir=deps --exclude-dir=_build \
   --exclude-dir=".git" --exclude="*backup*" | \
   grep -v "# Example:" | grep -v "curl " | grep -v "\`curl " | grep -q .; then
    echo -e "${RED}❌ VIOLATION: Hardcoded localhost URLs found${NC}"
    grep -r "http://localhost:\|https://localhost:\|http://127\.0\.0\.1:\|https://127\.0\.0\.1:" \
    "$PLATFORM_ROOT" \
    --include="*.ex" --include="*.exs" --include="*.md" \
    --exclude-dir=garden --exclude-dir=deps --exclude-dir=_build \
    --exclude-dir=".git" --exclude="*backup*" | \
    grep -v "# Example:" | grep -v "curl " | grep -v "\`curl " | head -5
    VIOLATIONS=$((VIOLATIONS + 1))
else
    echo -e "${GREEN}✅ Code: No hardcoded localhost URLs${NC}"
fi

# Check for hardcoded production URLs
echo "Checking for hardcoded production URLs..."
if grep -r "https://prismatic-reality\.com\|http://prismatic-reality\.com" \
   "$PLATFORM_ROOT" \
   --include="*.ex" --include="*.exs" --include="*.html" \
   --exclude-dir=garden --exclude-dir=deps --exclude-dir=_build \
   --exclude-dir=".git" --exclude="*backup*" | \
   grep -v "og:" | grep -v "twitter:" | grep -v "canonical" | \
   grep -v "base_url =" | grep -v "DOMAIN:-" | grep -q .; then
    echo -e "${RED}❌ VIOLATION: Hardcoded production URLs found${NC}"
    grep -r "https://prismatic-reality\.com\|http://prismatic-reality\.com" \
    "$PLATFORM_ROOT" \
    --include="*.ex" --include="*.exs" --include="*.html" \
    --exclude-dir=garden --exclude-dir=deps --exclude-dir=_build \
    --exclude-dir=".git" --exclude="*backup*" | \
    grep -v "og:" | grep -v "twitter:" | grep -v "canonical" | \
    grep -v "base_url =" | grep -v "DOMAIN:-" | head -5
    VIOLATIONS=$((VIOLATIONS + 1))
else
    echo -e "${GREEN}✅ Production: No hardcoded production URLs${NC}"
fi

echo
if [[ $VIOLATIONS -eq 0 ]]; then
    echo -e "${GREEN}✅ DOCTRINE COMPLIANT: All absolute URL checks passed${NC}"
    echo "• Internal links use relative URLs"
    echo "• No hardcoded localhost URLs"
    echo "• No hardcoded production URLs"
    echo "• Absolute URLs only where necessary (meta tags, external links)"
    exit 0
else
    echo -e "${RED}❌ DOCTRINE VIOLATIONS: $VIOLATIONS check(s) failed${NC}"
    echo "• Run ./scripts/eliminate-absolute-urls.sh to fix violations"
    echo "• Review .aiad/policies/absolute-url-elimination-doctrine.policy.md"
    echo "• Use relative URLs for all internal links"
    exit 1
fi