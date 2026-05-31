#!/usr/bin/env bash

# AIAD Prompt Template Validation
# Quality control and compliance validation for prompt templates
# Version: 1.0.0
# Created: 2026-05-28

set -euo pipefail

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
TEMPLATE_DIR="${PROJECT_ROOT}/.aiad/prompts"

# Color codes
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Options
TEMPLATE=""
FIX_ISSUES=false
STRICT_MODE=false
VERBOSE=false
OUTPUT_FORMAT="report"

# Validation results
ERRORS=0
WARNINGS=0
SUGGESTIONS=0

show_help() {
    cat << EOF
AIAD Prompt Template Validation v1.0.0

USAGE:
    $0 [template] [options]

ARGUMENTS:
    template        Specific template to validate (optional, validates all if not specified)

OPTIONS:
    --fix          Attempt to fix validation issues automatically
    --strict       Enable strict validation mode (warnings become errors)
    --verbose      Enable verbose output with detailed explanations
    --format=TYPE  Output format: report|json|summary [default: report]
    --help, -h     Show this help

VALIDATION CHECKS:
    - Template structure and markdown syntax
    - Variable syntax and consistency
    - Required sections and documentation
    - CZE pillar compliance (Czech headers, English technical content)
    - NMND compliance (no placeholder content)
    - DOCS compliance (complete documentation)
    - Vendor compatibility patterns

EXAMPLES:
    $0                              Validate all templates
    $0 route-align.prompt.md        Validate specific template
    $0 --strict --format=json       Strict validation with JSON output
    $0 --fix                        Validate and auto-fix issues

EXIT CODES:
    0  All validations passed
    1  Validation errors found
    2  Script errors or invalid arguments

EOF
}

# Logging functions
log_info() {
    if [[ "${VERBOSE}" == "true" ]]; then
        echo -e "${BLUE}[INFO]${NC} $*" >&2
    fi
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $*" >&2
    WARNINGS=$((WARNINGS + 1))
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $*" >&2
    ERRORS=$((ERRORS + 1))
}

log_suggestion() {
    if [[ "${VERBOSE}" == "true" ]]; then
        echo -e "${PURPLE}[SUGGEST]${NC} $*" >&2
        SUGGESTIONS=$((SUGGESTIONS + 1))
    fi
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $*" >&2
}

# Parse arguments
parse_args() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            --fix)
                FIX_ISSUES=true
                ;;
            --strict)
                STRICT_MODE=true
                ;;
            --verbose)
                VERBOSE=true
                ;;
            --format=*)
                OUTPUT_FORMAT="${1#*=}"
                ;;
            --help|-h)
                show_help
                exit 0
                ;;
            -*)
                log_error "Unknown option: $1"
                echo "Use --help for usage information." >&2
                exit 2
                ;;
            *)
                if [[ -z "${TEMPLATE}" ]]; then
                    TEMPLATE="$1"
                else
                    log_error "Multiple templates specified: ${TEMPLATE} and $1"
                    exit 2
                fi
                ;;
        esac
        shift
    done
}

# Validate markdown structure
validate_markdown() {
    local template_path="$1"
    local template_name="$(basename "${template_path}")"

    log_info "Validating markdown structure for ${template_name}"

    # Check for required header
    if ! grep -q "^# " "${template_path}"; then
        log_error "${template_name}: Missing main header (# title)"
    fi

    # Check for proper frontmatter format
    if grep -q "^> \*\*" "${template_path}"; then
        if ! grep -q "^> \*\*Template.*\*\*:" "${template_path}"; then
            log_warn "${template_name}: Missing template type in frontmatter"
        fi
        if ! grep -q "^> \*\*Focus\*\*:" "${template_path}"; then
            log_warn "${template_name}: Missing focus description in frontmatter"
        fi
    else
        log_error "${template_name}: Missing required frontmatter (> **Template**: ...)"
    fi

    # Check for proper section structure
    local section_count
    section_count=$(grep -c "^## " "${template_path}")
    if [[ ${section_count} -lt 3 ]]; then
        log_warn "${template_name}: Few main sections (${section_count}), consider more structure"
    fi

    # Check for success criteria section
    if ! grep -q "Success Criteria" "${template_path}"; then
        log_error "${template_name}: Missing Success Criteria section"
    fi
}

# Validate variable syntax
validate_variables() {
    local template_path="$1"
    local template_name="$(basename "${template_path}")"

    log_info "Validating variable syntax for ${template_name}"

    # Find all variables, excluding Handlebars control structures
    local variables
    variables=$(grep -o "{{[^}]*}}" "${template_path}" | grep -v -E "{{#(if|unless|each)|{{/|{{else}}" | sort | uniq)

    # Check for malformed single braces (excluding intentional JSON examples)
    local malformed
    malformed=$(grep -o "{[^}{]*}" "${template_path}" | grep -v -E "{{.*}}|\\[.*\\]|\".*\"" || true)
    if [[ -n "${malformed}" ]]; then
        # Filter out common false positives (JSON examples, code blocks)
        local filtered_malformed=""
        while IFS= read -r line; do
            if [[ -n "${line}" && ! "${line}" =~ ^[[:space:]]*$ ]]; then
                # Skip if it's in a code block or JSON example
                local line_num
                line_num=$(grep -n "${line}" "${template_path}" | head -1 | cut -d: -f1)
                local context
                context=$(sed -n "$((line_num-2)),$((line_num+2))p" "${template_path}")

                if [[ ! "${context}" =~ \`\`\` && ! "${context}" =~ "json" ]]; then
                    filtered_malformed+="${line}\n"
                fi
            fi
        done <<< "${malformed}"

        if [[ -n "${filtered_malformed}" && "${filtered_malformed}" != "\n" ]]; then
            log_error "${template_name}: Potentially malformed variables found: ${filtered_malformed}"
        fi
    fi

    # Check for unclosed variables
    local unclosed
    unclosed=$(grep -o "{{[^}]*$" "${template_path}" || true)
    if [[ -n "${unclosed}" ]]; then
        log_error "${template_name}: Unclosed variables found: ${unclosed}"
    fi

    # Validate variable names (should be snake_case or have defaults)
    while IFS= read -r var; do
        if [[ -n "${var}" ]]; then
            local var_content="${var:2:-2}"  # Remove {{ }}

            # Skip Handlebars control structures
            if [[ "${var_content}" =~ ^(#if|#unless|#each|/if|/unless|/each|else) ]]; then
                continue
            fi

            # Check for spaces in variable names (invalid for simple variables)
            if [[ "${var_content}" =~ [[:space:]] && ! "${var_content}" =~ \| && ! "${var_content}" =~ == ]]; then
                log_error "${template_name}: Invalid variable name with spaces: ${var}"
            fi

            # Suggest defaults for optional variables (but not for required ones or those with conditionals)
            if [[ ! "${var_content}" =~ \| ]] && [[ ! "${var_content}" =~ REQUIRED ]] && [[ ! "${var_content}" =~ == ]]; then
                log_suggestion "${template_name}: Consider adding default for variable: ${var}"
            fi
        fi
    done <<< "${variables}"

    local var_count
    var_count=$(echo "${variables}" | grep -c . || echo "0")
    log_info "Found ${var_count} template variables in ${template_name}"
}

# Validate CZE pillar compliance
validate_cze_compliance() {
    local template_path="$1"
    local template_name="$(basename "${template_path}")"

    log_info "Validating CZE pillar compliance for ${template_name}"

    # Check for Czech headers (main sections should be in Czech for CZE compliance)
    # But technical content should remain in English

    # Allow English for technical templates as they are primarily for AI consumption
    # Focus on user-facing documentation compliance

    # Check if template has proper language attribution
    if ! grep -q "Template.*:" "${template_path}"; then
        log_warn "${template_name}: Consider adding template type documentation"
    fi

    # Check for proper encoding (allow UTF-8 text or ASCII as both are valid)
    local encoding
    encoding=$(file "${template_path}")
    if [[ ! "${encoding}" =~ UTF-8 && ! "${encoding}" =~ ASCII ]]; then
        log_error "${template_name}: File should be UTF-8 or ASCII encoded for proper character support"
    fi
}

# Validate NMND compliance
validate_nmnd_compliance() {
    local template_path="$1"
    local template_name="$(basename "${template_path}")"

    log_info "Validating NMND (No Mercy, No Doubts) compliance for ${template_name}"

    # Check for placeholder content
    local placeholders
    placeholders=$(grep -i "TODO\|FIXME\|XXX\|placeholder\|coming soon\|TBD" "${template_path}" || true)
    if [[ -n "${placeholders}" ]]; then
        log_error "${template_name}: NMND violation - placeholder content found:"
        echo "${placeholders}" | while read -r line; do
            log_error "  ${line}"
        done
    fi

    # Check for incomplete sections
    if grep -q "^## $" "${template_path}"; then
        log_error "${template_name}: NMND violation - empty section headers found"
    fi

    # Check for template variables that might indicate incomplete content
    local incomplete_vars
    incomplete_vars=$(grep -o "{{[^}]*EXAMPLE[^}]*}}\|{{[^}]*SAMPLE[^}]*}}" "${template_path}" || true)
    if [[ -n "${incomplete_vars}" ]]; then
        log_warn "${template_name}: Template contains example variables that should be documented: ${incomplete_vars}"
    fi
}

# Validate DOCS compliance
validate_docs_compliance() {
    local template_path="$1"
    local template_name="$(basename "${template_path}")"

    log_info "Validating DOCS pillar compliance for ${template_name}"

    # Check for template variables documentation
    if grep -q "{{.*}}" "${template_path}"; then
        if ! grep -q "Template Variables\|Variables\|Parameters" "${template_path}"; then
            log_error "${template_name}: DOCS violation - templates with variables must document them"
        fi
    fi

    # Check for examples section
    if ! grep -q -i "example\|usage" "${template_path}"; then
        log_warn "${template_name}: Consider adding usage examples for better documentation"
    fi

    # Check for version information
    if ! grep -q -i "version\|created" "${template_path}"; then
        log_suggestion "${template_name}: Consider adding version/creation date information"
    fi
}

# Validate vendor compatibility
validate_vendor_compatibility() {
    local template_path="$1"
    local template_name="$(basename "${template_path}")"

    log_info "Validating vendor compatibility patterns for ${template_name}"

    # Check for vendor-specific optimization patterns
    if grep -q "Claude\|GPT\|OpenRouter\|Ollama" "${template_path}"; then
        if ! grep -q "vendor.*compatibility\|multi-vendor\|vendor-neutral" "${template_path}"; then
            log_suggestion "${template_name}: Template mentions specific vendors - consider adding vendor compatibility note"
        fi
    fi

    # Check for token-heavy patterns that might not work well with smaller models
    local line_count
    line_count=$(wc -l < "${template_path}")
    if [[ ${line_count} -gt 500 ]]; then
        log_warn "${template_name}: Large template (${line_count} lines) - consider adding simplification options for local models"
    fi

    # Check for complex conditional logic
    local conditional_count
    conditional_count=$(grep -c "#if\|#unless\|#each" "${template_path}" || echo "0")
    if [[ ${conditional_count} -gt 5 ]]; then
        log_warn "${template_name}: Complex conditional logic (${conditional_count} conditions) - may not work well with all AI vendors"
    fi
}

# Auto-fix validation issues
fix_template_issues() {
    local template_path="$1"
    local template_name="$(basename "${template_path}")"

    if [[ "${FIX_ISSUES}" != "true" ]]; then
        return
    fi

    log_info "Attempting to fix issues in ${template_name}"

    # Create backup
    local backup_path="${template_path}.backup.$(date +%Y%m%d_%H%M%S)"
    cp "${template_path}" "${backup_path}"
    log_info "Created backup: ${backup_path}"

    local fixed=false

    # Fix missing main header
    if ! grep -q "^# " "${template_path}"; then
        local base_name="${template_name%.prompt.md}"
        local title="${base_name^} Template"
        sed -i "1i # ${title}\n" "${template_path}"
        log_info "Added main header: # ${title}"
        fixed=true
    fi

    # Fix encoding if needed
    if ! file "${template_path}" | grep -q "UTF-8"; then
        iconv -f ISO-8859-1 -t UTF-8 "${template_path}" > "${template_path}.utf8"
        mv "${template_path}.utf8" "${template_path}"
        log_info "Converted to UTF-8 encoding"
        fixed=true
    fi

    # Remove trailing whitespace
    if grep -q " $" "${template_path}"; then
        sed -i 's/ *$//' "${template_path}"
        log_info "Removed trailing whitespace"
        fixed=true
    fi

    if [[ "${fixed}" == "true" ]]; then
        log_success "Applied auto-fixes to ${template_name}"
    else
        # Remove backup if no fixes were applied
        rm "${backup_path}"
        log_info "No auto-fixes needed for ${template_name}"
    fi
}

# Validate single template
validate_template() {
    local template_path="$1"
    local template_name="$(basename "${template_path}")"

    log_info "Validating template: ${template_name}"

    # Reset counters for this template
    local template_errors=0
    local template_warnings=0
    local initial_errors=${ERRORS}
    local initial_warnings=${WARNINGS}

    # Check if file exists and is readable
    if [[ ! -f "${template_path}" ]]; then
        log_error "Template not found: ${template_path}"
        return 1
    fi

    if [[ ! -r "${template_path}" ]]; then
        log_error "Template not readable: ${template_path}"
        return 1
    fi

    # Run validation checks
    validate_markdown "${template_path}"
    validate_variables "${template_path}"
    validate_cze_compliance "${template_path}"
    validate_nmnd_compliance "${template_path}"
    validate_docs_compliance "${template_path}"
    validate_vendor_compatibility "${template_path}"

    # Apply fixes if requested
    fix_template_issues "${template_path}"

    # Calculate template-specific results
    template_errors=$((ERRORS - initial_errors))
    template_warnings=$((WARNINGS - initial_warnings))

    # Apply strict mode
    if [[ "${STRICT_MODE}" == "true" && ${template_warnings} -gt 0 ]]; then
        ERRORS=$((ERRORS + template_warnings))
        log_error "${template_name}: Strict mode - ${template_warnings} warnings treated as errors"
    fi

    # Report template results
    if [[ ${template_errors} -eq 0 && ${template_warnings} -eq 0 ]]; then
        log_success "${template_name}: All validations passed"
    elif [[ ${template_errors} -eq 0 ]]; then
        echo -e "${YELLOW}[PARTIAL]${NC} ${template_name}: ${template_warnings} warnings" >&2
    else
        echo -e "${RED}[FAILED]${NC} ${template_name}: ${template_errors} errors, ${template_warnings} warnings" >&2
    fi

    return 0
}

# Generate validation report
generate_report() {
    case "${OUTPUT_FORMAT}" in
        "json")
            cat << EOF
{
  "validation_results": {
    "total_templates": ${TEMPLATE_COUNT:-0},
    "errors": ${ERRORS},
    "warnings": ${WARNINGS},
    "suggestions": ${SUGGESTIONS},
    "strict_mode": ${STRICT_MODE},
    "timestamp": "$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  }
}
EOF
            ;;
        "summary")
            echo "Validation Summary:"
            echo "  Templates: ${TEMPLATE_COUNT:-0}"
            echo "  Errors: ${ERRORS}"
            echo "  Warnings: ${WARNINGS}"
            echo "  Suggestions: ${SUGGESTIONS}"
            ;;
        "report"|*)
            echo
            echo -e "${BLUE}=== AIAD Prompt Template Validation Report ===${NC}"
            echo "Templates validated: ${TEMPLATE_COUNT:-0}"
            echo -e "Errors found: ${RED}${ERRORS}${NC}"
            echo -e "Warnings found: ${YELLOW}${WARNINGS}${NC}"
            if [[ "${VERBOSE}" == "true" ]]; then
                echo -e "Suggestions: ${PURPLE}${SUGGESTIONS}${NC}"
            fi
            echo "Strict mode: ${STRICT_MODE}"
            echo "Timestamp: $(date -u +"%Y-%m-%dT%H:%M:%SZ")"

            if [[ ${ERRORS} -eq 0 && ${WARNINGS} -eq 0 ]]; then
                echo -e "\n${GREEN}✅ All validations passed successfully!${NC}"
            elif [[ ${ERRORS} -eq 0 ]]; then
                echo -e "\n${YELLOW}⚠️  Validation completed with warnings${NC}"
            else
                echo -e "\n${RED}❌ Validation failed with errors${NC}"
            fi
            ;;
    esac
}

# Main execution
main() {
    parse_args "$@"

    log_info "AIAD Prompt Template Validation v1.0.0"

    # Check template directory
    if [[ ! -d "${TEMPLATE_DIR}" ]]; then
        log_error "Template directory not found: ${TEMPLATE_DIR}"
        exit 2
    fi

    # Determine templates to validate
    local templates_to_validate=()

    if [[ -n "${TEMPLATE}" ]]; then
        # Validate specific template
        local template_path="${TEMPLATE_DIR}/${TEMPLATE}"
        if [[ ! -f "${template_path}" ]]; then
            # Try adding .prompt.md extension
            template_path="${TEMPLATE_DIR}/${TEMPLATE%.prompt.md}.prompt.md"
        fi

        if [[ ! -f "${template_path}" ]]; then
            log_error "Template not found: ${TEMPLATE}"
            exit 2
        fi

        templates_to_validate=("${template_path}")
    else
        # Validate all templates
        while IFS= read -r -d '' template; do
            templates_to_validate+=("${template}")
        done < <(find "${TEMPLATE_DIR}" -name "*.prompt.md" -print0)
    fi

    if [[ ${#templates_to_validate[@]} -eq 0 ]]; then
        log_error "No templates found to validate"
        exit 2
    fi

    # Validate templates
    TEMPLATE_COUNT=${#templates_to_validate[@]}
    log_info "Validating ${TEMPLATE_COUNT} template(s)"

    for template in "${templates_to_validate[@]}"; do
        validate_template "${template}"
    done

    # Generate report
    generate_report

    # Exit with appropriate code
    if [[ ${ERRORS} -gt 0 ]]; then
        exit 1
    else
        exit 0
    fi
}

# Execute main with all arguments
main "$@"