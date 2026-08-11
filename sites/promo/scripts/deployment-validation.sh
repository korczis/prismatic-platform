#!/bin/bash
# Deployment validation script
# Verifies live site health after deployment
#
# Usage: ./scripts/deployment-validation.sh [base_url]
# Default base_url: https://prismatic-reality-com.github.io/prismatic-promo

set -euo pipefail

BASE_URL="${1:-https://prismatic-reality-com.github.io/prismatic-promo}"
TEMP_DIR=$(mktemp -d)
trap 'rm -rf "$TEMP_DIR"' EXIT

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Counters
PASS=0
WARN=0
FAIL=0

echo "═════════════════════════════════════════════════════════════════"
echo "🚀 Post-Deployment Validation"
echo "═════════════════════════════════════════════════════════════════"
echo "URL: $BASE_URL"
echo "Time: $(date '+%Y-%m-%d %H:%M:%S UTC')"
echo ""

# Helper functions
pass() {
    echo -e "${GREEN}✓${NC} $1"
    PASS=$((PASS + 1))
}

warn() {
    echo -e "${YELLOW}⚠${NC} $1"
    WARN=$((WARN + 1))
}

fail() {
    echo -e "${RED}✗${NC} $1"
    FAIL=$((FAIL + 1))
}

section() {
    echo ""
    echo -e "${BLUE}━━━ $1 ━━━${NC}"
}

# Test 1: Homepage accessibility
section "1. Site Accessibility"

if curl -s -f "$BASE_URL/" -o "$TEMP_DIR/homepage.html" --max-time 10 2>/dev/null; then
    pass "Homepage responds (HTTP 200)"
else
    fail "Homepage unreachable or HTTP error"
    exit 1
fi

# Test 2: Critical content
section "2. Content Integrity"

if grep -q "Prismatic Platform" "$TEMP_DIR/homepage.html"; then
    pass "Homepage contains expected title"
else
    fail "Homepage missing expected title"
fi

if grep -q "</html>" "$TEMP_DIR/homepage.html"; then
    pass "HTML structure complete"
else
    fail "HTML structure incomplete"
fi

# Test 3: Meta tags
section "3. SEO Configuration"

if grep -q "<meta charset=" "$TEMP_DIR/homepage.html"; then
    pass "Charset meta tag present"
else
    warn "Charset meta tag missing"
fi

if grep -q "<meta name=\"viewport\"" "$TEMP_DIR/homepage.html"; then
    pass "Viewport meta tag present"
else
    warn "Viewport meta tag missing"
fi

if grep -q "<meta property=\"og:title\"" "$TEMP_DIR/homepage.html"; then
    pass "Open Graph tags present"
else
    warn "Open Graph tags missing"
fi

if grep -q "<link rel=\"canonical\"" "$TEMP_DIR/homepage.html"; then
    pass "Canonical link present"
else
    warn "Canonical link missing"
fi

# Test 4: CSS and JavaScript
section "4. Assets"

if grep -q "tailwind.css\|/css/" "$TEMP_DIR/homepage.html"; then
    pass "CSS assets referenced"
else
    warn "CSS assets may not be referenced"
fi

if grep -q "alpine.js\|/js/" "$TEMP_DIR/homepage.html"; then
    pass "JavaScript assets referenced"
else
    warn "JavaScript assets may not be referenced"
fi

# Test 5: Critical pages
section "5. Critical Pages"

CRITICAL_PAGES=(
    "/"
    "/about/"
    "/lab/"
    "/architecture/umbrella-apps/"
)

for page in "${CRITICAL_PAGES[@]}"; do
    url="$BASE_URL$page"
    if curl -s -f "$url" -o /dev/null --max-time 10 2>/dev/null; then
        pass "Page accessible: $page"
    else
        fail "Page unreachable: $page"
    fi
done

# Test 6: SEO files
section "6. SEO Files"

if curl -s -f "$BASE_URL/robots.txt" -o "$TEMP_DIR/robots.txt" --max-time 5 2>/dev/null; then
    if grep -q "Sitemap:" "$TEMP_DIR/robots.txt"; then
        pass "robots.txt present and configured"
    else
        warn "robots.txt present but missing Sitemap directive"
    fi
else
    warn "robots.txt not accessible"
fi

if curl -s -f "$BASE_URL/sitemap.xml" -o "$TEMP_DIR/sitemap.xml" --max-time 5 2>/dev/null; then
    if grep -q "<urlset" "$TEMP_DIR/sitemap.xml"; then
        pass "sitemap.xml present and valid XML"
    else
        warn "sitemap.xml present but invalid XML"
    fi
else
    warn "sitemap.xml not accessible"
fi

# Test 7: 404 handling
section "7. Error Handling"

if curl -s -f "$BASE_URL/nonexistent-page-xyz/" -o /dev/null --max-time 5 2>/dev/null; then
    warn "404 page served with 200 status (SPA routing)"
elif curl -s "$BASE_URL/nonexistent-page-xyz/" -o "$TEMP_DIR/404.html" --max-time 5 2>/dev/null; then
    if grep -q "404\|Not Found" "$TEMP_DIR/404.html"; then
        pass "404 page handling configured"
    else
        warn "404 page exists but may not be configured for SPA"
    fi
else
    warn "404 page handling may not be configured"
fi

# Test 8: Performance
section "8. Performance"

echo "Measuring page load time..."
START_TIME=$(date +%s%N)
curl -s -f "$BASE_URL/" -o /dev/null --max-time 15 2>/dev/null
END_TIME=$(date +%s%N)
LOAD_TIME_MS=$(( (END_TIME - START_TIME) / 1000000 ))

if [ "$LOAD_TIME_MS" -lt 2000 ]; then
    pass "Fast load time: ${LOAD_TIME_MS}ms"
elif [ "$LOAD_TIME_MS" -lt 5000 ]; then
    warn "Acceptable load time: ${LOAD_TIME_MS}ms"
else
    fail "Slow load time: ${LOAD_TIME_MS}ms"
fi

# Test 9: Response headers
section "9. HTTP Headers"

curl -s -I "$BASE_URL/" | head -20 > "$TEMP_DIR/headers.txt"

if grep -qi "Content-Type: text/html" "$TEMP_DIR/headers.txt"; then
    pass "Content-Type header correct"
else
    warn "Content-Type header missing or incorrect"
fi

if grep -qi "X-Frame-Options\|Content-Security-Policy" "$TEMP_DIR/headers.txt"; then
    pass "Security headers present"
else
    warn "Security headers may be missing"
fi

if grep -qi "Cache-Control" "$TEMP_DIR/headers.txt"; then
    pass "Cache-Control header present"
else
    warn "Cache-Control header missing"
fi

# Test 10: Encoding
section "10. Content Encoding"

ENCODING=$(curl -s -I "$BASE_URL/" | grep -i "Content-Encoding" | cut -d: -f2 | xargs)
if [ -n "$ENCODING" ]; then
    pass "Content encoding: $ENCODING"
else
    warn "No Content-Encoding header (GitHub Pages may gzip automatically)"
fi

# Summary
section "Summary"

TOTAL=$((PASS + WARN + FAIL))
echo ""
echo "Results:"
echo -e "  ${GREEN}Pass:${NC}    $PASS"
echo -e "  ${YELLOW}Warn:${NC}    $WARN"
echo -e "  ${RED}Fail:${NC}    $FAIL"
echo -e "  Total:   $TOTAL"
echo ""

if [ "$FAIL" -eq 0 ]; then
    echo -e "${GREEN}✓ Deployment validation PASSED${NC}"
    exit 0
elif [ "$WARN" -gt 0 ] && [ "$FAIL" -eq 0 ]; then
    echo -e "${YELLOW}⚠ Deployment validation PASSED with warnings${NC}"
    exit 0
else
    echo -e "${RED}✗ Deployment validation FAILED${NC}"
    echo ""
    echo "Issues to investigate:"
    echo "  1. Check GitHub Pages deployment status"
    echo "  2. Verify DNS resolution: dig prismatic-reality-com.github.io"
    echo "  3. Check TLS certificates: curl -v https://..."
    echo "  4. Review recent commits in deploy repo"
    exit 1
fi
