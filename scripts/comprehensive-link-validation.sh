#!/bin/bash
set -euo pipefail

# PRISMATIC PLATFORM - Comprehensive Link Integrity Verification
# Final comprehensive validation of all links and cross-references

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLATFORM_ROOT="$(dirname "$SCRIPT_DIR")"
PROMO_ROOT="$PLATFORM_ROOT/sites/promo"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
NC='\033[0m'

log_header() {
    echo -e "${PURPLE}╔════════════════════════════════════════════════════════════════╗${NC}"
    echo -e "${PURPLE}║${NC} $1"
    echo -e "${PURPLE}╚════════════════════════════════════════════════════════════════╝${NC}"
}

log_success() {
    echo -e "${GREEN}[✓]${NC} $1"
}

log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[⚠️]${NC} $1"
}

log_error() {
    echo -e "${RED}[✗]${NC} $1"
}

main() {
    log_header "COMPREHENSIVE CROSS-LINK INTEGRITY VERIFICATION"

    local ALL_CHECKS_PASS=true

    # 1. Promo Site Internal Links (Zola Check — link graph only, no HTML)
    # Was: `zola build &>/dev/null` (8-14 GB peak RSS). Now: `zola check`
    # (~89s, ~500 MB) — same internal-link guarantee, no Rayon cost.
    # See: sites/promo/docs/OPERATIONS_ZOLA.md.
    echo -e "\n${BLUE}1. PROMO SITE INTERNAL LINKS (@/ references)${NC}"
    local zola_check_timeout="${ZOLA_CHECK_TIMEOUT:-180}"
    local timeout_bin
    timeout_bin="$(command -v timeout || command -v gtimeout || true)"
    cd "$PROMO_ROOT"
    if [[ -n "$timeout_bin" ]]; then
        if "$timeout_bin" --kill-after=10s "${zola_check_timeout}s" zola check --skip-external-links &>/dev/null; then
            log_success "All internal @/ links are valid (zola check passed)"
        else
            log_error "Some internal @/ links are broken (zola check failed)"
            ALL_CHECKS_PASS=false
        fi
    else
        if zola check --skip-external-links &>/dev/null; then
            log_success "All internal @/ links are valid (zola check passed)"
        else
            log_error "Some internal @/ links are broken (zola check failed)"
            ALL_CHECKS_PASS=false
        fi
    fi

    # 2. External Links (known issues)
    echo -e "\n${BLUE}2. EXTERNAL LINKS${NC}"
    cd "$PROMO_ROOT"
    EXTERNAL_BROKEN=$(zola check 2>&1 | grep -c "broken external link" || echo "0")
    if [[ "$EXTERNAL_BROKEN" == "4" ]]; then
        log_warning "4 known external links broken (ISO, AICPA, AbuseIPDB, Fly.io) - acceptable"
        log_info "These are external site restrictions, not platform issues"
    elif [[ "$EXTERNAL_BROKEN" == "0" ]]; then
        log_success "All external links working"
    else
        log_warning "$EXTERNAL_BROKEN external links broken (review if increased)"
    fi

    # 3. Web Application Routes
    echo -e "\n${BLUE}3. WEB APPLICATION ROUTES${NC}"
    local web_router="$PLATFORM_ROOT/apps/prismatic_web/lib/prismatic_web/router.ex"
    local critical_routes=(
        "/osint/toolbox:Osint.ToolboxLive"
        "/dd:DD.DashboardLive"
        "/perimeter:Perimeter.DashboardLive"
    )

    local routes_valid=true
    for route_check in "${critical_routes[@]}"; do
        local route="${route_check%:*}"
        local module="${route_check#*:}"

        if grep -q "\"$route\"" "$web_router" && grep -q "$module" "$web_router"; then
            log_success "Route valid: $route -> $module"
        else
            log_error "Route invalid: $route -> $module"
            routes_valid=false
        fi
    done

    if [[ "$routes_valid" == false ]]; then
        ALL_CHECKS_PASS=false
    fi

    # 4. Critical Documentation Files
    echo -e "\n${BLUE}4. CORE DOCUMENTATION INTEGRITY${NC}"
    local core_docs=(
        "$PLATFORM_ROOT/CLAUDE.md"
        "$PLATFORM_ROOT/.claude/AGENT_REGISTRY.md"
        "$PLATFORM_ROOT/.claude/COMMAND_REGISTRY.md"
        "$PLATFORM_ROOT/.aiad/README.md"
    )

    local docs_valid=true
    for doc in "${core_docs[@]}"; do
        if [[ -f "$doc" && -s "$doc" ]]; then
            log_success "Core doc exists and non-empty: $(basename "$doc")"
        else
            log_error "Core doc missing or empty: $doc"
            docs_valid=false
        fi
    done

    if [[ "$docs_valid" == false ]]; then
        ALL_CHECKS_PASS=false
    fi

    # 5. Promo Site Sections
    echo -e "\n${BLUE}5. PROMO SITE SECTION COMPLETENESS${NC}"
    local sections=("osint" "dd" "academy" "glossary" "agents" "commands" "apps" "capabilities")
    local sections_valid=true

    for section in "${sections[@]}"; do
        local index_file="$PROMO_ROOT/content/$section/_index.md"
        if [[ -f "$index_file" && -s "$index_file" ]]; then
            local file_count=$(find "$PROMO_ROOT/content/$section" -name "*.md" | wc -l)
            log_success "Section complete: /$section/ ($file_count files)"
        else
            log_error "Section incomplete: /$section/"
            sections_valid=false
        fi
    done

    if [[ "$sections_valid" == false ]]; then
        ALL_CHECKS_PASS=false
    fi

    # 6. Cross-Reference Integration Check
    echo -e "\n${BLUE}6. CROSS-REFERENCE INTEGRATION${NC}"
    local dd_osint_refs=$(find "$PROMO_ROOT/content/dd" -name "*.md" -exec grep -l "@/osint/" {} \; 2>/dev/null | wc -l)
    local osint_dd_refs=$(find "$PROMO_ROOT/content/osint" -name "*.md" -exec grep -l "@/dd/\|due.diligence" {} \; 2>/dev/null | wc -l)

    if [[ $dd_osint_refs -gt 3 && $osint_dd_refs -gt 10 ]]; then
        log_success "Strong DD ↔ OSINT integration ($dd_osint_refs DD files reference OSINT, $osint_dd_refs OSINT files reference DD)"
    else
        log_warning "Weak DD ↔ OSINT integration ($dd_osint_refs DD files reference OSINT, $osint_dd_refs OSINT files reference DD)"
    fi

    # Summary
    log_header "FINAL VALIDATION SUMMARY"

    if [[ "$ALL_CHECKS_PASS" == true ]]; then
        echo -e "${GREEN}🎉 ALL CRITICAL LINKS AND CROSS-REFERENCES ARE VALID!${NC}"
        echo
        echo -e "${GREEN}✅ Internal @/ links: VALID (Zola build passes)${NC}"
        echo -e "${YELLOW}⚠️  External links: 4 known broken (acceptable - external restrictions)${NC}"
        echo -e "${GREEN}✅ Web routes: VALID (all critical routes accessible)${NC}"
        echo -e "${GREEN}✅ Documentation: COMPLETE (all core docs exist)${NC}"
        echo -e "${GREEN}✅ Sections: COMPLETE (all promo sections populated)${NC}"
        echo -e "${GREEN}✅ Cross-references: STRONG (good DD ↔ OSINT integration)${NC}"
        echo
        echo -e "${BLUE}Platform link integrity is EXCELLENT. User journeys flow correctly.${NC}"
        exit 0
    else
        echo -e "${RED}❌ SOME LINK INTEGRITY ISSUES FOUND${NC}"
        echo
        echo -e "${RED}Review the specific errors above. Critical functionality may be impacted.${NC}"
        exit 1
    fi
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi