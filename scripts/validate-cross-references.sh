#!/bin/bash
set -euo pipefail

# PRISMATIC PLATFORM - Cross-Reference and Navigation Validation
# Validates user journey flows and navigation consistency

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

ISSUES=()

log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
    ISSUES+=("$1")
}

log_header() {
    echo -e "${PURPLE}╔═══════════════════════════════════════════════════════════════╗${NC}"
    echo -e "${PURPLE}║${NC} $1"
    echo -e "${PURPLE}╚═══════════════════════════════════════════════════════════════╝${NC}"
}

validate_promo_navigation() {
    log_header "VALIDATING PROMO SITE NAVIGATION INTEGRITY"

    # Check base template exists and has navigation
    local base_template="$PROMO_ROOT/templates/base.html"
    if [[ -f "$base_template" ]]; then
        log_success "✅ Base template found"

        # Check for navigation structure
        if grep -q "nav\|menu\|navbar" "$base_template"; then
            log_success "✅ Navigation elements found"
        else
            log_warning "⚠️ No clear navigation structure in base template"
        fi
    else
        log_error "❌ Base template missing: $base_template"
    fi

    # Check critical navigation targets exist
    local nav_targets=("osint" "dd" "academy" "glossary" "agents" "commands" "apps" "capabilities")
    for target in "${nav_targets[@]}"; do
        local section_index="$PROMO_ROOT/content/$target/_index.md"
        if [[ -f "$section_index" ]]; then
            log_success "✅ Navigation target exists: /$target/"
        else
            log_error "❌ Navigation target missing: /$target/ -> $section_index"
        fi
    done
}

validate_dd_osint_integration() {
    log_header "VALIDATING DD ↔ OSINT INTEGRATION"

    # Check DD section references OSINT tools
    local dd_files=$(find "$PROMO_ROOT/content/dd" -name "*.md" 2>/dev/null || true)
    local dd_osint_refs=0

    while IFS= read -r file; do
        if [[ -f "$file" ]]; then
            local refs=$(grep -c "@/osint/" "$file" 2>/dev/null || echo "0")
            if [[ $refs -gt 0 ]]; then
                dd_osint_refs=$((dd_osint_refs + refs))
                log_info "  $(basename "$file") has $refs OSINT references"
            fi
        fi
    done <<< "$dd_files"

    if [[ $dd_osint_refs -gt 0 ]]; then
        log_success "✅ DD section has $dd_osint_refs cross-references to OSINT"
    else
        log_warning "⚠️ DD section has no references to OSINT tools"
    fi

    # Check OSINT section references DD capabilities
    local osint_files=$(find "$PROMO_ROOT/content/osint" -name "*.md" 2>/dev/null || true)
    local osint_dd_refs=0

    while IFS= read -r file; do
        if [[ -f "$file" ]]; then
            local refs=$(grep -c "@/dd/\|due.diligence\|investigation" "$file" 2>/dev/null || echo "0")
            if [[ $refs -gt 0 ]]; then
                osint_dd_refs=$((osint_dd_refs + refs))
                log_info "  $(basename "$file") has $refs DD references"
            fi
        fi
    done <<< "$osint_files"

    if [[ $osint_dd_refs -gt 0 ]]; then
        log_success "✅ OSINT section has $osint_dd_refs references to DD"
    else
        log_warning "⚠️ OSINT section has minimal DD integration"
    fi
}

validate_glossary_consistency() {
    log_header "VALIDATING GLOSSARY CROSS-REFERENCES"

    # Check if glossary terms are properly linked across sections
    local glossary_terms=$(find "$PROMO_ROOT/content/glossary" -name "*.md" -not -name "_index.md" | xargs -I {} basename {} .md 2>/dev/null || true)
    local linked_terms=0
    local total_terms=0

    while IFS= read -r term; do
        if [[ -n "$term" ]]; then
            total_terms=$((total_terms + 1))
            # Check if term is referenced outside glossary
            local refs=$(find "$PROMO_ROOT/content" -not -path "*/glossary/*" -name "*.md" -exec grep -l "@/glossary/$term.md" {} \; 2>/dev/null | wc -l)
            if [[ $refs -gt 0 ]]; then
                linked_terms=$((linked_terms + 1))
            fi
        fi
    done <<< "$glossary_terms"

    if [[ $total_terms -gt 0 ]]; then
        local link_percentage=$((linked_terms * 100 / total_terms))
        log_info "Glossary linking: $linked_terms/$total_terms terms referenced ($link_percentage%)"

        if [[ $link_percentage -gt 70 ]]; then
            log_success "✅ Excellent glossary cross-referencing ($link_percentage%)"
        elif [[ $link_percentage -gt 40 ]]; then
            log_success "✅ Good glossary cross-referencing ($link_percentage%)"
        else
            log_warning "⚠️ Low glossary cross-referencing ($link_percentage%)"
        fi
    else
        log_warning "⚠️ No glossary terms found"
    fi
}

validate_web_app_routes() {
    log_header "VALIDATING WEB APPLICATION ROUTES"

    local web_router="$PLATFORM_ROOT/apps/prismatic_web/lib/prismatic_web/router.ex"
    if [[ ! -f "$web_router" ]]; then
        log_error "❌ Web router not found: $web_router"
        return 1
    fi

    # Check critical routes and their LiveView modules
    declare -A critical_routes=(
        ["/osint/toolbox"]="Osint.ToolboxLive"
        ["/dd"]="DD.DashboardLive"
        ["/perimeter"]="Perimeter.DashboardLive"
        ["/investigations"]="Investigation.*Live"
        ["/hawkeye"]="Hawkeye.*Live"
    )

    for route in "${!critical_routes[@]}"; do
        local live_module="${critical_routes[$route]}"

        if grep -q "\"$route\"" "$web_router"; then
            log_success "✅ Route defined: $route"

            # Check if corresponding LiveView module exists
            local module_pattern=$(echo "$live_module" | tr '.' '/')
            local module_file=$(find "$PLATFORM_ROOT/apps/prismatic_web/lib" -path "*live*" -name "*$(echo $module_pattern | tr '[:upper:]' '[:lower:]' | sed 's/live/live.ex/')" 2>/dev/null | head -1)

            if [[ -n "$module_file" ]]; then
                log_success "✅ LiveView module exists: $(basename $module_file)"
            else
                log_error "❌ LiveView module missing for route: $route ($live_module)"
            fi
        else
            log_error "❌ Route not defined: $route"
        fi
    done
}

validate_user_journey_flows() {
    log_header "VALIDATING USER JOURNEY FLOWS"

    # Common user journeys to validate
    log_info "Checking critical user journey flows..."

    # Journey 1: OSINT Investigation Flow
    local osint_flow_files=(
        "$PROMO_ROOT/content/osint/_index.md"
        "$PLATFORM_ROOT/apps/prismatic_web/lib/prismatic_web/live/osint/toolbox_live.ex"
        "$PROMO_ROOT/content/osint/email-investigation.md"
        "$PROMO_ROOT/content/osint/domain-analysis.md"
    )

    log_info "OSINT Investigation Journey:"
    for file in "${osint_flow_files[@]}"; do
        if [[ -f "$file" ]]; then
            log_success "  ✅ $(basename "$file")"
        else
            log_error "  ❌ Missing: $(basename "$file")"
        fi
    done

    # Journey 2: Due Diligence Flow
    local dd_flow_files=(
        "$PROMO_ROOT/content/dd/_index.md"
        "$PLATFORM_ROOT/apps/prismatic_web/lib/prismatic_web/live/dd/dashboard_live.ex"
        "$PLATFORM_ROOT/apps/prismatic_web/lib/prismatic_web/live/dd/cases_live_new.ex"
    )

    log_info "Due Diligence Journey:"
    for file in "${dd_flow_files[@]}"; do
        if [[ -f "$file" ]]; then
            log_success "  ✅ $(basename "$file")"
        else
            log_error "  ❌ Missing: $(basename "$file")"
        fi
    done

    # Journey 3: Perimeter Security Flow
    local perimeter_flow_files=(
        "$PROMO_ROOT/content/apps/prismatic-perimeter.md"
        "$PLATFORM_ROOT/apps/prismatic_web/lib/prismatic_web/live/perimeter/dashboard_live.ex"
        "$PLATFORM_ROOT/apps/prismatic_perimeter/lib/prismatic_perimeter.ex"
    )

    log_info "Perimeter Security Journey:"
    for file in "${perimeter_flow_files[@]}"; do
        if [[ -f "$file" ]]; then
            log_success "  ✅ $(basename "$file")"
        else
            log_error "  ❌ Missing: $(basename "$file")"
        fi
    done
}

check_orphaned_content() {
    log_header "CHECKING FOR ORPHANED CONTENT"

    # Find files that aren't referenced anywhere else
    local content_files=$(find "$PROMO_ROOT/content" -name "*.md" -not -name "_index.md" 2>/dev/null || true)
    local orphaned_files=0
    local total_files=0

    while IFS= read -r file; do
        if [[ -f "$file" ]]; then
            total_files=$((total_files + 1))
            local relative_path=$(echo "$file" | sed "s|$PROMO_ROOT/content/||")

            # Check if this file is referenced anywhere (excluding itself)
            local refs=$(find "$PROMO_ROOT/content" -name "*.md" -not -path "$file" -exec grep -l "@/$relative_path" {} \; 2>/dev/null | wc -l)

            if [[ $refs -eq 0 ]]; then
                orphaned_files=$((orphaned_files + 1))
                if [[ $orphaned_files -le 5 ]]; then
                    log_warning "  ⚠️ Potentially orphaned: $relative_path"
                fi
            fi
        fi
    done <<< "$content_files"

    if [[ $total_files -gt 0 ]]; then
        local orphan_percentage=$((orphaned_files * 100 / total_files))
        log_info "Orphaned content: $orphaned_files/$total_files files ($orphan_percentage%)"

        if [[ $orphan_percentage -lt 10 ]]; then
            log_success "✅ Low orphaned content ($orphan_percentage%)"
        elif [[ $orphan_percentage -lt 25 ]]; then
            log_warning "⚠️ Moderate orphaned content ($orphan_percentage%)"
        else
            log_error "❌ High orphaned content ($orphan_percentage%)"
        fi
    fi
}

main() {
    log_header "PRISMATIC PLATFORM - CROSS-REFERENCE VALIDATION"

    validate_promo_navigation
    validate_dd_osint_integration
    validate_glossary_consistency
    validate_web_app_routes
    validate_user_journey_flows
    check_orphaned_content

    # Summary
    log_header "CROSS-REFERENCE VALIDATION SUMMARY"

    if [[ ${#ISSUES[@]} -eq 0 ]]; then
        log_success "🎉 ALL CROSS-REFERENCES AND NAVIGATION ARE VALID!"
        echo -e "${GREEN}User journeys flow correctly across all sections.${NC}"
        exit 0
    else
        log_error "❌ FOUND ${#ISSUES[@]} CROSS-REFERENCE ISSUES:"
        for issue in "${ISSUES[@]}"; do
            echo -e "${RED}  - $issue${NC}"
        done
        echo
        log_warning "Some user journey flows may be broken. Review above issues."
        exit 1
    fi
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi