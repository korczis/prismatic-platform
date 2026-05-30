#!/usr/bin/env bash

# AIAD Prompt Template Discovery and Listing
# List available templates with metadata and usage information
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
FORMAT="table"
SHOW_DETAILS=false
FILTER=""

show_help() {
    cat << EOF
AIAD Prompt Template Discovery v1.0.0

USAGE:
    $0 [options]

OPTIONS:
    --format=FORMAT     Output format: table|json|yaml [default: table]
    --details          Show detailed template information
    --filter=PATTERN   Filter templates by name pattern
    --help, -h         Show this help

EXAMPLES:
    $0                          List all templates in table format
    $0 --details                Show detailed template information
    $0 --filter="bug"           Show only templates matching "bug"
    $0 --format=json            Output in JSON format

EOF
}

# Parse arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --format=*)
            FORMAT="${1#*=}"
            ;;
        --details)
            SHOW_DETAILS=true
            ;;
        --filter=*)
            FILTER="${1#*=}"
            ;;
        --help|-h)
            show_help
            exit 0
            ;;
        *)
            echo -e "${RED}[ERROR]${NC} Unknown option: $1" >&2
            echo "Use --help for usage information." >&2
            exit 1
            ;;
    esac
    shift
done

# Extract template metadata
extract_metadata() {
    local template_file="$1"
    local template_name="$(basename "${template_file}" .prompt.md)"

    # Extract frontmatter if present, otherwise extract from content
    local purpose=""
    local focus=""
    local variables=""
    local complexity="medium"

    if grep -q "^> \*\*Specialized Template\*\*" "${template_file}" 2>/dev/null; then
        purpose=$(grep "^> \*\*Specialized Template\*\*" "${template_file}" | sed 's/.*: //' | head -1)
        focus=$(grep "^> \*\*Focus\*\*" "${template_file}" | sed 's/.*: //' | head -1)
        if [[ -z "${focus}" ]]; then
            focus="General"
        fi
    elif grep -q "^> \*\*Template System\*\*" "${template_file}" 2>/dev/null; then
        purpose="Base template with variable substitution"
        focus="Route analysis foundation"
    else
        purpose="Route analysis template"
        focus="General"
    fi

    # Sanitize purpose and focus (remove special chars that might break parsing)
    purpose="${purpose//|/ }"
    focus="${focus//|/ }"

    # Count variables in template
    local var_count
    var_count=$(grep -o "{{[^}]*}}" "${template_file}" 2>/dev/null | wc -l || echo "0")

    # Remove leading whitespace from var_count
    var_count=$(echo "${var_count}" | tr -d '[:space:]')

    # Ensure var_count is numeric
    if [[ ! "${var_count}" =~ ^[0-9]+$ ]]; then
        var_count="0"
    fi

    # Determine complexity based on content size and variable count
    local line_count
    line_count=$(wc -l < "${template_file}" 2>/dev/null || echo "0")
    line_count=$(echo "${line_count}" | tr -d '[:space:]')

    # Ensure line_count is numeric
    if [[ ! "${line_count}" =~ ^[0-9]+$ ]]; then
        line_count="0"
    fi

    if [[ ${line_count} -gt 400 ]] || [[ ${var_count} -gt 15 ]]; then
        complexity="high"
    elif [[ ${line_count} -lt 200 ]] || [[ ${var_count} -lt 8 ]]; then
        complexity="low"
    fi

    echo "${template_name}|${purpose}|${focus}|${var_count}|${complexity}|${line_count}"
}

# List templates in table format
list_table() {
    echo -e "${BLUE}Available AIAD Prompt Templates${NC}"
    echo -e "${BLUE}================================${NC}"
    echo

    printf "%-25s %-35s %-20s %-5s %-10s\n" "Template" "Purpose" "Focus" "Vars" "Complexity"
    printf "%-25s %-35s %-20s %-5s %-10s\n" "--------" "-------" "-----" "----" "----------"

    local templates=("${TEMPLATE_DIR}"/*.prompt.md)
    for template in "${templates[@]}"; do
        if [[ -f "${template}" ]]; then
            local template_name="$(basename "${template}" .prompt.md)"

            # Apply filter if specified
            if [[ -n "${FILTER}" && ! "${template_name}" == *"${FILTER}"* ]]; then
                continue
            fi

            local metadata
            metadata=$(extract_metadata "${template}")

            local name=$(echo "${metadata}" | cut -d'|' -f1)
            local purpose=$(echo "${metadata}" | cut -d'|' -f2 | cut -c1-34)
            local focus=$(echo "${metadata}" | cut -d'|' -f3 | cut -c1-19)
            local vars=$(echo "${metadata}" | cut -d'|' -f4)
            local complexity=$(echo "${metadata}" | cut -d'|' -f5)

            # Color code complexity
            local color_complexity
            case "${complexity}" in
                "low") color_complexity="${GREEN}${complexity}${NC}" ;;
                "medium") color_complexity="${YELLOW}${complexity}${NC}" ;;
                "high") color_complexity="${RED}${complexity}${NC}" ;;
            esac

            printf "%-25s %-35s %-20s %-5s %b\n" "${name}" "${purpose}" "${focus}" "${vars}" "${color_complexity}"
        fi
    done

    echo
    echo -e "${CYAN}Usage:${NC} aiad-prompt-render.sh <template>.prompt.md --route=<route> --goal=<goal>"
    echo -e "${CYAN}Help:${NC}  aiad-prompt-render.sh --help"
}

# List templates in JSON format
list_json() {
    echo "{"
    echo '  "templates": ['

    local first=true
    local templates=("${TEMPLATE_DIR}"/*.prompt.md)
    for template in "${templates[@]}"; do
        if [[ -f "${template}" ]]; then
            local template_name="$(basename "${template}" .prompt.md)"

            # Apply filter if specified
            if [[ -n "${FILTER}" && ! "${template_name}" == *"${FILTER}"* ]]; then
                continue
            fi

            local metadata
            metadata=$(extract_metadata "${template}")

            local name=$(echo "${metadata}" | cut -d'|' -f1)
            local purpose=$(echo "${metadata}" | cut -d'|' -f2)
            local focus=$(echo "${metadata}" | cut -d'|' -f3)
            local vars=$(echo "${metadata}" | cut -d'|' -f4)
            local complexity=$(echo "${metadata}" | cut -d'|' -f5)
            local lines=$(echo "${metadata}" | cut -d'|' -f6)

            if [[ "${first}" == "true" ]]; then
                first=false
            else
                echo ","
            fi

            cat << EOF
    {
      "name": "${name}",
      "filename": "${template_name}.prompt.md",
      "purpose": "${purpose}",
      "focus": "${focus}",
      "variables": ${vars},
      "complexity": "${complexity}",
      "lines": ${lines},
      "path": "${template}"
    }EOF
        fi
    done

    echo
    echo "  ],"
    echo '  "metadata": {'
    echo '    "version": "1.0.0",'
    echo '    "generated": "'$(date -u +"%Y-%m-%dT%H:%M:%SZ")'",'
    echo '    "template_dir": "'${TEMPLATE_DIR}'"'
    echo "  }"
    echo "}"
}

# List templates in YAML format
list_yaml() {
    echo "templates:"

    local templates=("${TEMPLATE_DIR}"/*.prompt.md)
    for template in "${templates[@]}"; do
        if [[ -f "${template}" ]]; then
            local template_name="$(basename "${template}" .prompt.md)"

            # Apply filter if specified
            if [[ -n "${FILTER}" && ! "${template_name}" == *"${FILTER}"* ]]; then
                continue
            fi

            local metadata
            metadata=$(extract_metadata "${template}")

            local name=$(echo "${metadata}" | cut -d'|' -f1)
            local purpose=$(echo "${metadata}" | cut -d'|' -f2)
            local focus=$(echo "${metadata}" | cut -d'|' -f3)
            local vars=$(echo "${metadata}" | cut -d'|' -f4)
            local complexity=$(echo "${metadata}" | cut -d'|' -f5)
            local lines=$(echo "${metadata}" | cut -d'|' -f6)

            cat << EOF
  - name: ${name}
    filename: ${template_name}.prompt.md
    purpose: "${purpose}"
    focus: "${focus}"
    variables: ${vars}
    complexity: ${complexity}
    lines: ${lines}
    path: ${template}
EOF
        fi
    done

    echo
    echo "metadata:"
    echo "  version: 1.0.0"
    echo "  generated: $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
    echo "  template_dir: ${TEMPLATE_DIR}"
}

# Show detailed information
show_details() {
    echo -e "${BLUE}AIAD Prompt Template Details${NC}"
    echo -e "${BLUE}=============================${NC}"
    echo

    local templates=("${TEMPLATE_DIR}"/*.prompt.md)
    for template in "${templates[@]}"; do
        if [[ -f "${template}" ]]; then
            local template_name="$(basename "${template}" .prompt.md)"

            # Apply filter if specified
            if [[ -n "${FILTER}" && ! "${template_name}" == *"${FILTER}"* ]]; then
                continue
            fi

            echo -e "${CYAN}Template:${NC} ${template_name}.prompt.md"
            echo -e "${CYAN}Path:${NC} ${template}"
            echo -e "${CYAN}Size:${NC} $(wc -l < "${template}") lines, $(wc -c < "${template}") bytes"

            # Extract description from first few lines
            local description
            description=$(head -10 "${template}" | grep "^>" | head -3 | sed 's/^> \*\*[^*]*\*\*: //' | tr '\n' ' ' | sed 's/  / /g')
            if [[ -n "${description}" ]]; then
                echo -e "${CYAN}Description:${NC} ${description}"
            fi

            # Count template variables
            local variables
            variables=$(grep -o "{{[^}]*}}" "${template}" | sort | uniq | head -5 | tr '\n' ' ')
            if [[ -n "${variables}" ]]; then
                echo -e "${CYAN}Key Variables:${NC} ${variables}..."
            fi

            # Show last modified
            if [[ -f "${template}" ]]; then
                local modified
                modified=$(stat -f "%Sm" -t "%Y-%m-%d %H:%M" "${template}")
                echo -e "${CYAN}Modified:${NC} ${modified}"
            fi

            echo
        fi
    done

    echo -e "${GREEN}Template Usage:${NC}"
    echo "  aiad-prompt-render.sh <template>.prompt.md --route=<route> --goal=<goal> [options]"
    echo
    echo -e "${GREEN}Template Development:${NC}"
    echo "  Templates use Handlebars-style variable substitution: {{variable}}"
    echo "  Default values: {{variable | default: \"fallback value\"}}"
    echo "  See PROMPT_REGISTRY.md for full documentation"
}

# Main execution
main() {
    # Check if template directory exists
    if [[ ! -d "${TEMPLATE_DIR}" ]]; then
        echo -e "${RED}[ERROR]${NC} Template directory not found: ${TEMPLATE_DIR}" >&2
        exit 1
    fi

    # Check if any templates exist
    local template_count
    template_count=$(find "${TEMPLATE_DIR}" -name "*.prompt.md" | wc -l)
    if [[ ${template_count} -eq 0 ]]; then
        echo -e "${RED}[ERROR]${NC} No prompt templates found in: ${TEMPLATE_DIR}" >&2
        exit 1
    fi

    if [[ "${SHOW_DETAILS}" == "true" ]]; then
        show_details
    else
        case "${FORMAT}" in
            "table")
                list_table
                ;;
            "json")
                list_json
                ;;
            "yaml")
                list_yaml
                ;;
            *)
                echo -e "${RED}[ERROR]${NC} Invalid format: ${FORMAT}. Must be: table|json|yaml" >&2
                exit 1
                ;;
        esac
    fi
}

# Execute
main "$@"