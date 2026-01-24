#!/usr/bin/env bash

# Boundary Checking Script
# Validates module imports don't violate product boundaries
# Usage: ./check_boundaries.sh [options]

set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
MODE="${1:-check}"
OUTPUT_FORMAT="${2:-human}"  # human or json

# Boundary rules - using functions instead of associative arrays for compatibility
get_allowed_imports() {
    local domain="$1"
    case "$domain" in
        perimeter)
            echo "Sparkline.Perimeter Sparkline.Core Sparkline.Auth Sparkline.Billing"
            ;;
        platform)
            echo "Sparkline.Analysis Sparkline.Decision Sparkline.Intelligence Sparkline.Core Sparkline.Auth Sparkline.Billing"
            ;;
        aiad)
            echo "ALL"
            ;;
        *)
            echo ""
            ;;
    esac
}

# Helper functions
print_error() {
    if [[ "$OUTPUT_FORMAT" == "human" ]]; then
        echo -e "${RED}ERROR: $1${NC}" >&2
    fi
}

print_success() {
    if [[ "$OUTPUT_FORMAT" == "human" ]]; then
        echo -e "${GREEN}✓ $1${NC}"
    fi
}

print_warning() {
    if [[ "$OUTPUT_FORMAT" == "human" ]]; then
        echo -e "${YELLOW}⚠ $1${NC}"
    fi
}

print_info() {
    if [[ "$OUTPUT_FORMAT" == "human" ]]; then
        echo -e "${BLUE}ℹ $1${NC}"
    fi
}

# Function to detect module from file path
get_module_domain() {
    local file="$1"

    if [[ "$file" =~ lib/sparkline/perimeter/ ]]; then
        echo "perimeter"
    elif [[ "$file" =~ lib/sparkline_web/.*perimeter ]]; then
        echo "perimeter"
    elif [[ "$file" =~ \.aiad/ ]] || [[ "$file" =~ \.claude/ ]]; then
        echo "aiad"
    elif [[ "$file" =~ lib/sparkline/ ]]; then
        echo "platform"
    else
        echo "unknown"
    fi
}

# Function to extract imports from Elixir file
extract_imports() {
    local file="$1"

    # Extract alias, import, and use statements
    grep -E '^\s*(alias|import|use)\s+' "$file" 2>/dev/null | \
        sed -E 's/^\s*(alias|import|use)\s+//' | \
        sed -E 's/[,{].*$//' | \
        sed -E 's/\s+as:.*$//' | \
        tr -d '[:space:]' | \
        sort -u
}

# Function to check if import is allowed
is_import_allowed() {
    local source_domain="$1"
    local import="$2"

    # AIAD can import anything
    if [[ "$source_domain" == "aiad" ]]; then
        return 0
    fi

    # Get allowed imports for domain
    local allowed=$(get_allowed_imports "$source_domain")

    # If no rules defined, block by default
    if [[ -z "$allowed" ]]; then
        return 1
    fi

    # Check if import is in allowed list
    for allowed_module in $allowed; do
        if [[ "$import" =~ ^$allowed_module ]]; then
            return 0
        fi
    done

    # Special case: allow imports within same domain
    if [[ "$source_domain" == "perimeter" ]] && [[ "$import" =~ ^Sparkline\.Perimeter ]]; then
        return 0
    fi

    if [[ "$source_domain" == "platform" ]] && \
       [[ "$import" =~ ^Sparkline\. ]] && \
       ! [[ "$import" =~ ^Sparkline\.Perimeter ]]; then
        return 0
    fi

    return 1
}

# Function to check single file
check_file() {
    local file="$1"
    local violations=()

    # Skip non-Elixir files
    if ! [[ "$file" =~ \.ex$ ]]; then
        return 0
    fi

    # Get source domain
    local domain=$(get_module_domain "$file")

    if [[ "$domain" == "unknown" ]]; then
        return 0
    fi

    # Extract and check imports
    while IFS= read -r import; do
        if [[ -n "$import" ]]; then
            if ! is_import_allowed "$domain" "$import"; then
                violations+=("$import")
            fi
        fi
    done < <(extract_imports "$file")

    # Return violations
    if [[ ${#violations[@]} -gt 0 ]]; then
        echo "$file:$domain:${violations[*]}"
        return 1
    fi

    return 0
}

# Function to check all files
check_all_files() {
    local total_files=0
    local violation_count=0
    local violations=()

    print_info "Checking module boundaries..."

    # Find all Elixir files
    while IFS= read -r file; do
        ((total_files++))

        if result=$(check_file "$file"); then
            # No violations
            :
        else
            ((violation_count++))
            violations+=("$result")
        fi
    done < <(find lib -name "*.ex" -type f)

    # Report results
    if [[ "$OUTPUT_FORMAT" == "json" ]]; then
        # JSON output for CI integration
        echo "{"
        echo "  \"total_files\": $total_files,"
        echo "  \"violation_count\": $violation_count,"
        echo "  \"violations\": ["

        local first=true
        for violation in "${violations[@]}"; do
            IFS=':' read -r file domain imports <<< "$violation"

            if [[ "$first" != true ]]; then
                echo ","
            fi
            first=false

            echo -n "    {"
            echo -n "\"file\": \"$file\", "
            echo -n "\"domain\": \"$domain\", "
            echo -n "\"illegal_imports\": ["

            local first_import=true
            for import in $imports; do
                if [[ "$first_import" != true ]]; then
                    echo -n ", "
                fi
                first_import=false
                echo -n "\"$import\""
            done

            echo -n "]}"
        done

        echo ""
        echo "  ]"
        echo "}"
    else
        # Human-readable output
        if [[ $violation_count -eq 0 ]]; then
            print_success "All $total_files files pass boundary checks"
        else
            print_error "Found $violation_count files with boundary violations"
            echo ""

            for violation in "${violations[@]}"; do
                IFS=':' read -r file domain imports <<< "$violation"

                echo "File: $file"
                echo "  Domain: $domain"
                echo "  Illegal imports:"
                for import in $imports; do
                    echo "    - $import"
                done
                echo ""
            done

            print_info "Fix violations by:"
            echo "  1. Using facade modules for cross-boundary access"
            echo "  2. Moving code to appropriate domain"
            echo "  3. Updating boundary rules if legitimately needed"
        fi
    fi

    return $violation_count
}

# Function to generate boundary report
generate_report() {
    print_info "Generating boundary report..."

    local perimeter_files=0
    local platform_files=0
    local shared_files=0
    local perimeter_imports=()
    local platform_imports=()

    # Count files by domain
    while IFS= read -r file; do
        domain=$(get_module_domain "$file")
        case "$domain" in
            perimeter)
                ((perimeter_files++))
                ;;
            platform)
                ((platform_files++))
                ;;
            *)
                ((shared_files++))
                ;;
        esac
    done < <(find lib -name "*.ex" -type f)

    echo ""
    echo "=== Module Boundary Report ==="
    echo ""
    echo "File Distribution:"
    echo "  Perimeter: $perimeter_files files"
    echo "  Platform: $platform_files files"
    echo "  Other: $shared_files files"
    echo ""

    # Analyze cross-boundary imports
    echo "Boundary Rules:"
    echo "  Perimeter can import:"
    for module in $(get_allowed_imports perimeter); do
        echo "    - $module"
    done
    echo ""
    echo "  Platform can import:"
    for module in $(get_allowed_imports platform); do
        echo "    - $module"
    done
    echo ""
    echo "  AIAD can import: ALL modules"
    echo ""

    print_success "Report generated"
}

# Main logic
case "$MODE" in
    check)
        check_all_files
        exit $?
        ;;
    report)
        generate_report
        ;;
    help|--help|-h)
        echo "Boundary Checking Script"
        echo ""
        echo "Usage: $0 [mode] [format]"
        echo ""
        echo "Modes:"
        echo "  check   - Check all files for boundary violations (default)"
        echo "  report  - Generate boundary analysis report"
        echo "  help    - Show this help message"
        echo ""
        echo "Formats (for check mode):"
        echo "  human   - Human-readable output (default)"
        echo "  json    - JSON output for CI integration"
        echo ""
        echo "Examples:"
        echo "  $0              # Check all files"
        echo "  $0 check json   # Check with JSON output"
        echo "  $0 report       # Generate report"
        ;;
    *)
        print_error "Unknown mode: $MODE"
        echo "Use '$0 help' for usage information"
        exit 1
        ;;
esac