#!/bin/bash
set -euo pipefail

# PRISMATIC PLATFORM - Critical Link Validation
# Quick check of most important cross-references

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLATFORM_ROOT="$(dirname "$SCRIPT_DIR")"
PROMO_ROOT="$PLATFORM_ROOT/sites/promo"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

ISSUES=()

log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
    ISSUES+=("$1")
}

echo -e "${BLUE}╔════════════════════════════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║${NC} CRITICAL LINK VALIDATION"
echo -e "${BLUE}╚════════════════════════════════════════════════════════════════╝${NC}"

# 1. Check Zola internal links (cheap — no HTML rendering, no Rayon)
# Was: `zola build &>/dev/null` (8-14 GB peak RSS, 5-30 min)
# Now: `zola check --skip-external-links` (~89s, ~500 MB, link graph only)
# See: sites/promo/docs/OPERATIONS_ZOLA.md for the rationale.
echo -e "\n${BLUE}1. ZOLA INTERNAL LINK VALIDATION${NC}"
cd "$PROMO_ROOT"
ZOLA_CHECK_TIMEOUT="${ZOLA_CHECK_TIMEOUT:-180}"
TIMEOUT_BIN="$(command -v timeout || command -v gtimeout || true)"
if [[ -n "$TIMEOUT_BIN" ]]; then
    ZOLA_CHECK_CMD=("$TIMEOUT_BIN" --kill-after=10s "${ZOLA_CHECK_TIMEOUT}s" zola check --skip-external-links)
else
    ZOLA_CHECK_CMD=(zola check --skip-external-links)
fi
if "${ZOLA_CHECK_CMD[@]}" &>/dev/null; then
    log_success "✅ zola check passes - all internal @/ links resolve"
else
    log_error "❌ zola check failed - internal links may be broken"
fi

# 2. Check critical web routes exist
echo -e "\n${BLUE}2. WEB ROUTE VALIDATION${NC}"
WEB_ROUTER="$PLATFORM_ROOT/apps/prismatic_web/lib/prismatic_web/router.ex"
if [[ -f "$WEB_ROUTER" ]]; then
    CRITICAL_ROUTES=("/osint/toolbox" "/dd" "/perimeter")
    for route in "${CRITICAL_ROUTES[@]}"; do
        if grep -q "\"$route\"" "$WEB_ROUTER"; then
            log_success "✅ Route exists: $route"
        else
            log_error "❌ Route missing: $route"
        fi
    done
else
    log_error "❌ Web router not found: $WEB_ROUTER"
fi

# 3. Check main documentation files exist
echo -e "\n${BLUE}3. CORE DOCUMENTATION VALIDATION${NC}"
CRITICAL_DOCS=(
    "$PLATFORM_ROOT/CLAUDE.md"
    "$PLATFORM_ROOT/.claude/AGENT_REGISTRY.md"
    "$PLATFORM_ROOT/.claude/COMMAND_REGISTRY.md"
    "$PLATFORM_ROOT/.aiad/README.md"
)

for doc in "${CRITICAL_DOCS[@]}"; do
    if [[ -f "$doc" ]]; then
        log_success "✅ Core doc exists: $(basename $doc)"
    else
        log_error "❌ Core doc missing: $doc"
    fi
done

# 4. Check section index files in promo site
echo -e "\n${BLUE}4. PROMO SITE SECTION VALIDATION${NC}"
PROMO_SECTIONS=("osint" "dd" "academy" "glossary" "agents" "commands" "apps" "capabilities")

for section in "${PROMO_SECTIONS[@]}"; do
    INDEX_FILE="$PROMO_ROOT/content/$section/_index.md"
    if [[ -f "$INDEX_FILE" ]]; then
        log_success "✅ Section index exists: $section"
    else
        log_error "❌ Section index missing: $section"
    fi
done

# 5. Check navigation template consistency
echo -e "\n${BLUE}5. NAVIGATION TEMPLATE VALIDATION${NC}"
BASE_TEMPLATE="$PROMO_ROOT/templates/base.html"
if [[ -f "$BASE_TEMPLATE" ]]; then
    log_success "✅ Base template exists"

    # Check for key navigation elements
    if grep -q "navigation" "$BASE_TEMPLATE" || grep -q "menu" "$BASE_TEMPLATE"; then
        log_success "✅ Navigation elements found in base template"
    else
        log_error "❌ No navigation elements found in base template"
    fi
else
    log_error "❌ Base template missing: $BASE_TEMPLATE"
fi

# Summary
echo -e "\n${BLUE}╔════════════════════════════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║${NC} VALIDATION SUMMARY"
echo -e "${BLUE}╚════════════════════════════════════════════════════════════════╝${NC}"

if [[ ${#ISSUES[@]} -eq 0 ]]; then
    echo -e "${GREEN}🎉 ALL CRITICAL LINKS AND ROUTES ARE VALID!${NC}"
    exit 0
else
    echo -e "${RED}❌ FOUND ${#ISSUES[@]} CRITICAL ISSUES:${NC}"
    for issue in "${ISSUES[@]}"; do
        echo -e "${RED}  - $issue${NC}"
    done
    exit 1
fi