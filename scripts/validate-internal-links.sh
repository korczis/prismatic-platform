#!/bin/bash
set -euo pipefail

# PRISMATIC PLATFORM - Comprehensive Internal Link Integrity Verification
# Validates all @/path/file.md references and cross-references

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLATFORM_ROOT="$(dirname "$SCRIPT_DIR")"
PROMO_ROOT="$PLATFORM_ROOT/sites/promo"
WEB_ROOT="$PLATFORM_ROOT/apps/prismatic_web"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
NC='\033[0m' # No Color

BROKEN_LINKS=()
TOTAL_LINKS=0
VALID_LINKS=0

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
}

log_header() {
    echo -e "${PURPLE}╔═══════════════════════════════════════════════════════════════╗${NC}"
    echo -e "${PURPLE}║${NC} $1"
    echo -e "${PURPLE}╚═══════════════════════════════════════════════════════════════╝${NC}"
}

# Function to validate promo site internal links
validate_promo_internal_links() {
    log_header "VALIDATING PROMO SITE INTERNAL LINKS (@/ references)"

    if [[ ! -d "$PROMO_ROOT/content" ]]; then
        log_error "Promo site content directory not found: $PROMO_ROOT/content"
        return 1
    fi

    local content_dir="$PROMO_ROOT/content"

    # Find all markdown files with @/ references, but exclude code blocks and examples
    while IFS= read -r -d '' file; do
        if [[ -f "$file" ]]; then
            # Extract @/path/file.md references but skip ones inside backticks or code blocks
            # Use a more precise regex and filter out documentation examples
            while IFS= read -r line; do
                # Skip lines that are inside code blocks or contain backticks
                if [[ "$line" =~ ^\s*\`\`\` ]] || [[ "$line" =~ \`.*@/.*\` ]]; then
                    continue
                fi

                # Extract actual links from the line
                while read -r link; do
                    if [[ -n "$link" && "$link" != "path/file.md" ]]; then
                        TOTAL_LINKS=$((TOTAL_LINKS + 1))

                        # Convert @/path/file.md to actual path
                        local target_path="${link#@/}"  # Remove @/ prefix
                        local full_target_path="$content_dir/$target_path"

                        if [[ -f "$full_target_path" ]]; then
                            VALID_LINKS=$((VALID_LINKS + 1))
                            # Only show first 20 successes to reduce noise
                            if [[ $VALID_LINKS -le 20 ]]; then
                                log_success "✓ $(basename $file) -> $target_path"
                            fi
                        else
                            BROKEN_LINKS+=("$(basename $file) -> $target_path (TARGET NOT FOUND)")
                            log_error "✗ $(basename $file) -> $target_path (TARGET NOT FOUND)"
                        fi
                    fi
                done < <(echo "$line" | grep -oE '@/[^)[:space:]]*\.md' 2>/dev/null || true)
            done < "$file"
        fi
    done < <(find "$content_dir" -name "*.md" -print0 2>/dev/null || true)
}

# Function to validate cross-section references
validate_cross_section_links() {
    log_header "VALIDATING CROSS-SECTION REFERENCES"

    local sections=("osint" "dd" "academy" "glossary" "agents" "commands" "apps" "capabilities")

    for section in "${sections[@]}"; do
        local section_dir="$PROMO_ROOT/content/$section"
        if [[ -d "$section_dir" ]]; then
            log_info "Checking $section section for cross-references..."

            # Check for references to other sections
            while IFS= read -r -d '' file; do
                if [[ -f "$file" ]]; then
                    for other_section in "${sections[@]}"; do
                        if [[ "$other_section" != "$section" ]]; then
                            # Look for @/other_section/ references
                            local ref_pattern="@/$other_section/"
                            if grep -q "$ref_pattern" "$file" 2>/dev/null; then
                                local refs_count=$(grep -c "$ref_pattern" "$file" 2>/dev/null || echo "0")
                                log_info "  $file has $refs_count references to $other_section section"
                            fi
                        fi
                    done
                fi
            done < <(find "$section_dir" -name "*.md" -print0 2>/dev/null || true)
        else
            log_warning "Section directory not found: $section_dir"
        fi
    done
}

# Function to validate web application routes
validate_web_routes() {
    log_header "VALIDATING WEB APPLICATION ROUTES"

    local router_file="$WEB_ROOT/lib/prismatic_web/router.ex"
    if [[ -f "$router_file" ]]; then
        log_info "Found router file: $router_file"

        # Extract live routes
        local live_routes=$(grep -E '^\s*live\s+' "$router_file" 2>/dev/null || true)
        if [[ -n "$live_routes" ]]; then
            log_info "Live routes found:"
            while IFS= read -r route; do
                log_info "  $route"
            done <<< "$live_routes"
        fi

        # Check for specific critical routes
        local critical_routes=("/osint/toolbox" "/dd" "/perimeter")
        for route in "${critical_routes[@]}"; do
            if grep -q "\"$route\"" "$router_file" 2>/dev/null; then
                log_success "✓ Critical route found: $route"
            else
                log_warning "? Critical route not found in router: $route"
            fi
        done
    else
        log_error "Router file not found: $router_file"
    fi
}

# Function to validate CLAUDE.md references
validate_claude_md_references() {
    log_header "VALIDATING CLAUDE.MD REFERENCES"

    local main_claude_md="$PLATFORM_ROOT/CLAUDE.md"
    if [[ -f "$main_claude_md" ]]; then
        log_success "✓ Main CLAUDE.md found"

        # Check for references to app-specific CLAUDE.md files
        local app_dirs=()
        while IFS= read -r -d '' dir; do
            app_dirs+=("$dir")
        done < <(find "$PLATFORM_ROOT/apps" -maxdepth 1 -type d -print0 2>/dev/null || true)

        local claude_md_count=0
        for app_dir in "${app_dirs[@]}"; do
            local app_claude_md="$app_dir/CLAUDE.md"
            if [[ -f "$app_claude_md" ]]; then
                claude_md_count=$((claude_md_count + 1))
                log_success "✓ App CLAUDE.md found: $app_claude_md"
            fi
        done

        log_info "Total CLAUDE.md files found: $claude_md_count"
    else
        log_error "Main CLAUDE.md not found: $main_claude_md"
    fi
}

# Function to validate agent registry links
validate_agent_registry_links() {
    log_header "VALIDATING AGENT REGISTRY LINKS"

    local agent_registry="$PLATFORM_ROOT/.claude/AGENT_REGISTRY.md"
    local aiad_agents_dir="$PLATFORM_ROOT/.aiad/agents"

    if [[ -f "$agent_registry" ]]; then
        log_success "✓ Agent registry found: $agent_registry"

        # Count references to .aiad/agents/ files
        local agent_refs=$(grep -c '\.aiad/agents/' "$agent_registry" 2>/dev/null || echo "0")
        log_info "Agent references in registry: $agent_refs"

        if [[ -d "$aiad_agents_dir" ]]; then
            local agent_files_count=$(find "$aiad_agents_dir" -name "*.agent.md" | wc -l)
            log_info "Actual agent files: $agent_files_count"
        fi
    else
        log_error "Agent registry not found: $agent_registry"
    fi
}

# Function to validate navigation menu consistency
validate_navigation_menu() {
    log_header "VALIDATING NAVIGATION MENU CONSISTENCY"

    local base_template="$PROMO_ROOT/templates/base.html"
    local index_template="$PROMO_ROOT/templates/index.html"

    if [[ -f "$base_template" ]]; then
        log_success "✓ Base template found: $base_template"

        # Check for navigation links
        local nav_sections=("osint" "dd" "academy" "glossary" "agents" "apps")
        for section in "${nav_sections[@]}"; do
            if grep -q "/$section" "$base_template" 2>/dev/null; then
                log_success "✓ Navigation link found: $section"
            else
                log_warning "? Navigation link not found: $section"
            fi
        done
    else
        log_error "Base template not found: $base_template"
    fi
}

# Function to check for orphaned content
check_orphaned_content() {
    log_header "CHECKING FOR ORPHANED CONTENT"

    local content_dir="$PROMO_ROOT/content"
    if [[ -d "$content_dir" ]]; then
        # Find files that are not referenced by any other file
        local all_md_files=()
        while IFS= read -r -d '' file; do
            local relative_path="${file#$content_dir/}"
            all_md_files+=("$relative_path")
        done < <(find "$content_dir" -name "*.md" -not -name "_index.md" -print0 2>/dev/null || true)

        local orphaned_count=0
        for md_file in "${all_md_files[@]}"; do
            # Check if this file is referenced anywhere
            local ref_count=$(grep -r "@/$md_file" "$content_dir" 2>/dev/null | wc -l || echo "0")
            if [[ "$ref_count" -eq 0 ]]; then
                orphaned_count=$((orphaned_count + 1))
                log_warning "? Potentially orphaned: $md_file"
            fi
        done

        log_info "Total potentially orphaned files: $orphaned_count"
    fi
}

# Main execution
main() {
    log_header "PRISMATIC PLATFORM - COMPREHENSIVE LINK INTEGRITY VERIFICATION"

    validate_promo_internal_links
    validate_cross_section_links
    validate_web_routes
    validate_claude_md_references
    validate_agent_registry_links
    validate_navigation_menu
    check_orphaned_content

    # Final summary
    log_header "LINK INTEGRITY VERIFICATION SUMMARY"

    if [[ ${#BROKEN_LINKS[@]} -eq 0 ]]; then
        log_success "🎉 ALL INTERNAL LINKS ARE VALID!"
        log_success "Total links checked: $TOTAL_LINKS"
        log_success "Valid links: $VALID_LINKS"
    else
        log_error "❌ FOUND ${#BROKEN_LINKS[@]} BROKEN INTERNAL LINKS:"
        for broken_link in "${BROKEN_LINKS[@]}"; do
            log_error "  - $broken_link"
        done
        echo
        log_info "Total links checked: $TOTAL_LINKS"
        log_info "Valid links: $VALID_LINKS"
        log_error "Broken links: ${#BROKEN_LINKS[@]}"

        return 1
    fi
}

# Run main function if script is executed directly
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi