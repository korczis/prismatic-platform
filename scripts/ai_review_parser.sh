#!/bin/bash
set -euo pipefail

#
# AI Review Result Parser
#
# Utility for parsing and processing AI review JSON responses
# Provides structured output and actionable feedback from review results
#
# Author: Tomáš Korcak (korczis)
# Version: 1.0.0
# License: GHL
#

readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# Colors
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly BLUE='\033[0;34m'
readonly PURPLE='\033[0;35m'
readonly CYAN='\033[0;36m'
readonly NC='\033[0m'

# Icons
readonly ICON_PASS="✅"
readonly ICON_FAIL="❌"
readonly ICON_WARN="⚠️ "
readonly ICON_INFO="ℹ️ "
readonly ICON_FIX="🔧"
readonly ICON_SECURITY="🔒"

log() {
    local level="$1"
    shift
    echo -e "[AI-REVIEW-PARSER] [${level}] $*" >&2
}

info() { log "INFO" "$@"; }
warn() { log "WARN" "$@"; }
error() { log "ERROR" "$@"; }
debug() { [[ "${DEBUG:-}" == "1" ]] && log "DEBUG" "$@" || true; }

die() {
    error "$@"
    exit 1
}

# Validate JSON structure
validate_json() {
    local json="$1"

    # Check if it's valid JSON
    if ! echo "$json" | jq . >/dev/null 2>&1; then
        return 1
    fi

    # Check required fields
    local required_fields=("review_status" "summary" "findings" "decision")
    for field in "${required_fields[@]}"; do
        if ! echo "$json" | jq -e ".$field" >/dev/null 2>&1; then
            error "Missing required field: $field"
            return 1
        fi
    done

    # Validate review_status
    local status
    status=$(echo "$json" | jq -r '.review_status')
    if [[ ! "$status" =~ ^(PASS|FAIL|WARNING)$ ]]; then
        error "Invalid review_status: $status"
        return 1
    fi

    return 0
}

# Get severity color
get_severity_color() {
    local severity="$1"
    case "$severity" in
        "P0") echo "$RED" ;;
        "P1") echo "$YELLOW" ;;
        "P2") echo "$BLUE" ;;
        *) echo "$NC" ;;
    esac
}

# Get category icon
get_category_icon() {
    local category="$1"
    case "$category" in
        "security") echo "$ICON_SECURITY" ;;
        "correctness") echo "$ICON_FAIL" ;;
        "regression") echo "$ICON_WARN" ;;
        "tests") echo "$ICON_FIX" ;;
        "performance") echo "⚡" ;;
        "maintainability") echo "🛠️ " ;;
        *) echo "$ICON_INFO" ;;
    esac
}

# Parse and display review status
show_review_status() {
    local json="$1"

    local status summary
    status=$(echo "$json" | jq -r '.review_status')
    summary=$(echo "$json" | jq -r '.summary')

    echo ""
    case "$status" in
        "PASS")
            echo -e "${GREEN}${ICON_PASS} REVIEW PASSED${NC}"
            echo -e "${GREEN}Summary: ${summary}${NC}"
            ;;
        "WARNING")
            echo -e "${YELLOW}${ICON_WARN}REVIEW WARNING${NC}"
            echo -e "${YELLOW}Summary: ${summary}${NC}"
            ;;
        "FAIL")
            echo -e "${RED}${ICON_FAIL} REVIEW FAILED${NC}"
            echo -e "${RED}Summary: ${summary}${NC}"
            ;;
    esac
    echo ""
}

# Parse and display findings
show_findings() {
    local json="$1"
    local show_details="${2:-true}"

    local findings_count
    findings_count=$(echo "$json" | jq '.findings | length')

    if [[ $findings_count -eq 0 ]]; then
        echo -e "${GREEN}No issues found${NC}"
        return 0
    fi

    # Count by severity
    local p0_count p1_count p2_count
    p0_count=$(echo "$json" | jq '[.findings[] | select(.severity == "P0")] | length')
    p1_count=$(echo "$json" | jq '[.findings[] | select(.severity == "P1")] | length')
    p2_count=$(echo "$json" | jq '[.findings[] | select(.severity == "P2")] | length')

    echo -e "${CYAN}Findings Summary:${NC}"
    echo -e "  ${RED}P0 (Critical):${NC} $p0_count"
    echo -e "  ${YELLOW}P1 (Important):${NC} $p1_count"
    echo -e "  ${BLUE}P2 (Minor):${NC} $p2_count"
    echo ""

    if [[ "$show_details" == "false" ]]; then
        return 0
    fi

    echo -e "${CYAN}Detailed Findings:${NC}"
    echo ""

    # Process each finding
    local index=0
    while read -r finding; do
        local severity category file line message suggestion
        severity=$(echo "$finding" | jq -r '.severity')
        category=$(echo "$finding" | jq -r '.category')
        file=$(echo "$finding" | jq -r '.file')
        line=$(echo "$finding" | jq -r '.line')
        message=$(echo "$finding" | jq -r '.message')
        suggestion=$(echo "$finding" | jq -r '.suggestion')

        local color icon
        color=$(get_severity_color "$severity")
        icon=$(get_category_icon "$category")

        ((index++))

        echo -e "${color}${index}. ${severity} ${icon}[${category}]${NC}"
        echo -e "   ${CYAN}File:${NC} $file$([ "$line" != "null" ] && echo ":$line" || echo "")"
        echo -e "   ${CYAN}Issue:${NC} $message"
        if [[ "$suggestion" != "null" && -n "$suggestion" ]]; then
            echo -e "   ${GREEN}Fix:${NC} $suggestion"
        fi
        echo ""
    # shellcheck disable=SC2046
    done <<< $(echo "$json" | jq -c '.findings[]')
}

# Parse and display decision
show_decision() {
    local json="$1"

    local allow_merge requires_override reasoning
    allow_merge=$(echo "$json" | jq -r '.decision.allow_merge')
    requires_override=$(echo "$json" | jq -r '.decision.requires_override')
    reasoning=$(echo "$json" | jq -r '.decision.reasoning')

    echo -e "${CYAN}Decision:${NC}"

    if [[ "$allow_merge" == "true" ]]; then
        echo -e "  ${GREEN}${ICON_PASS} Merge allowed${NC}"
    else
        echo -e "  ${RED}${ICON_FAIL} Merge blocked${NC}"
    fi

    if [[ "$requires_override" == "true" ]]; then
        echo -e "  ${YELLOW}${ICON_WARN}Override available${NC}"
    fi

    echo -e "  ${CYAN}Reasoning:${NC} $reasoning"
    echo ""
}

# Generate actionable suggestions
show_next_steps() {
    local json="$1"

    local status allow_merge requires_override
    status=$(echo "$json" | jq -r '.review_status')
    allow_merge=$(echo "$json" | jq -r '.decision.allow_merge')
    requires_override=$(echo "$json" | jq -r '.decision.requires_override')

    echo -e "${CYAN}Next Steps:${NC}"

    case "$status" in
        "PASS")
            echo -e "  ${GREEN}1. Proceed with merge/push${NC}"
            echo -e "  ${GREEN}2. No further action required${NC}"
            ;;
        "WARNING")
            echo -e "  ${YELLOW}1. Review P2 findings above${NC}"
            echo -e "  ${YELLOW}2. Consider addressing minor issues${NC}"
            echo -e "  ${GREEN}3. Merge/push is allowed${NC}"
            ;;
        "FAIL")
            if [[ "$requires_override" == "true" ]]; then
                echo -e "  ${RED}1. Fix P0/P1 issues listed above${NC}"
                echo -e "  ${YELLOW}2. OR create override file if justified:${NC}"
                echo -e "     ${CYAN}   - Edit: .cache/ai_review/override.json${NC}"
                echo -e "     ${CYAN}   - Provide explicit justification${NC}"
                echo -e "     ${CYAN}   - Re-run review within 5 minutes${NC}"
                echo -e "  ${RED}3. Address issues before push/merge${NC}"
            else
                echo -e "  ${RED}1. Fix all issues listed above${NC}"
                echo -e "  ${RED}2. No override available${NC}"
                echo -e "  ${RED}3. Re-run review after fixes${NC}"
            fi
            ;;
    esac
    echo ""
}

# Generate summary statistics
show_statistics() {
    local json="$1"

    local findings_count total_files
    findings_count=$(echo "$json" | jq '.findings | length')
    total_files=$(echo "$json" | jq -r '[.findings[].file] | unique | length')

    echo -e "${CYAN}Review Statistics:${NC}"
    echo -e "  Total findings: $findings_count"
    echo -e "  Files affected: $total_files"

    # Count by category
    local categories
    categories=$(echo "$json" | jq -r '[.findings[].category] | unique | .[]' 2>/dev/null || echo "")

    if [[ -n "$categories" ]]; then
        echo -e "  By category:"
        while read -r category; do
            if [[ -n "$category" ]]; then
                local count
                count=$(echo "$json" | jq "[.findings[] | select(.category == \"$category\")] | length")
                local icon
                icon=$(get_category_icon "$category")
                echo -e "    ${icon}$category: $count"
            fi
        done <<< "$categories"
    fi
    echo ""
}

# Export findings to different formats
export_findings() {
    local json="$1"
    local format="$2"
    local output_file="$3"

    case "$format" in
        "csv")
            {
                echo "Severity,Category,File,Line,Message,Suggestion"
                echo "$json" | jq -r '.findings[] | [.severity, .category, .file, (.line // ""), .message, .suggestion] | @csv'
            } > "$output_file"
            ;;
        "markdown")
            {
                echo "# AI Review Findings"
                echo ""
                echo "## Summary"
                echo "- Status: $(echo "$json" | jq -r '.review_status')"
                echo "- Total Findings: $(echo "$json" | jq '.findings | length')"
                echo ""
                echo "## Findings"
                echo ""
                echo "$json" | jq -r '.findings[] | "### \(.severity) - \(.category) - \(.file)\(.line | if . != null then ":" + tostring else "" end)\n\n**Issue:** \(.message)\n\n**Suggestion:** \(.suggestion)\n"'
            } > "$output_file"
            ;;
        "json")
            echo "$json" | jq . > "$output_file"
            ;;
        *)
            die "Unsupported export format: $format"
            ;;
    esac

    info "Exported findings to: $output_file"
}

# Show usage help
show_help() {
    cat << EOF
AI Review Result Parser

USAGE:
    $0 [OPTIONS] [JSON_FILE|JSON_STRING]

OPTIONS:
    -h, --help              Show this help message
    -s, --summary           Show only summary (no detailed findings)
    -q, --quiet             Show only status and decision
    -f, --format FORMAT     Output format (text|json|table)
    -e, --export FORMAT     Export findings (csv|markdown|json)
    -o, --output FILE       Output file for export
    --no-color              Disable colored output
    --validate-only         Only validate JSON structure

EXAMPLES:
    $0 review.json                      # Parse file
    $0 '\$json_string'                   # Parse JSON string
    $0 -s review.json                   # Summary only
    $0 -e csv -o findings.csv review.json  # Export to CSV
    $0 --validate-only review.json      # Validate structure

INPUT:
    - JSON file path
    - JSON string
    - STDIN (if no arguments)

OUTPUT FORMATS:
    text    - Human-readable colored output (default)
    json    - JSON summary output
    table   - Tabular format

EXPORT FORMATS:
    csv       - CSV file
    markdown  - Markdown report
    json      - JSON file
EOF
}

# Main execution
main() {
    local input_json=""
    local show_summary=false
    local quiet_mode=false
    local output_format="text"
    local export_format=""
    local output_file=""
    local validate_only=false
    local no_color=false

    # Parse arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            -h|--help)
                show_help
                exit 0
                ;;
            -s|--summary)
                show_summary=true
                shift
                ;;
            -q|--quiet)
                quiet_mode=true
                shift
                ;;
            -f|--format)
                output_format="$2"
                shift 2
                ;;
            -e|--export)
                export_format="$2"
                shift 2
                ;;
            -o|--output)
                output_file="$2"
                shift 2
                ;;
            --validate-only)
                validate_only=true
                shift
                ;;
            --no-color)
                no_color=true
                # Disable colors
                RED="" GREEN="" YELLOW="" BLUE="" PURPLE="" CYAN="" NC=""
                shift
                ;;
            -*)
                die "Unknown option: $1"
                ;;
            *)
                if [[ -z "$input_json" ]]; then
                    input_json="$1"
                else
                    die "Multiple inputs specified"
                fi
                shift
                ;;
        esac
    done

    # Get JSON input
    local json_content=""
    if [[ -n "$input_json" ]]; then
        if [[ -f "$input_json" ]]; then
            json_content=$(cat "$input_json")
        else
            json_content="$input_json"
        fi
    else
        # Read from stdin
        json_content=$(cat)
    fi

    if [[ -z "$json_content" ]]; then
        die "No JSON input provided"
    fi

    # Validate JSON
    if ! validate_json "$json_content"; then
        die "Invalid JSON structure"
    fi

    if [[ "$validate_only" == "true" ]]; then
        echo "JSON structure is valid"
        exit 0
    fi

    # Export if requested
    if [[ -n "$export_format" ]]; then
        if [[ -z "$output_file" ]]; then
            die "Output file required for export"
        fi
        export_findings "$json_content" "$export_format" "$output_file"
        if [[ "$quiet_mode" == "true" ]]; then
            exit 0
        fi
    fi

    # Display output based on format and options
    case "$output_format" in
        "text")
            if [[ "$quiet_mode" == "false" ]]; then
                show_review_status "$json_content"
            fi

            if [[ "$show_summary" == "false" && "$quiet_mode" == "false" ]]; then
                show_findings "$json_content"
                show_statistics "$json_content"
            fi

            show_decision "$json_content"

            if [[ "$quiet_mode" == "false" ]]; then
                show_next_steps "$json_content"
            fi
            ;;
        "json")
            echo "$json_content" | jq .
            ;;
        "table")
            echo "$json_content" | jq -r '
                ["SEVERITY", "CATEGORY", "FILE", "LINE", "MESSAGE"] as $headers |
                [$headers] +
                [.findings[] | [.severity, .category, .file, (.line // "N/A"), .message]] |
                .[] |
                @tsv' | column -t
            ;;
        *)
            die "Unsupported output format: $output_format"
            ;;
    esac
}

# Execute main function with all arguments
main "$@"