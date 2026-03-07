#!/usr/bin/env bash
set -euo pipefail
set -Eeuo pipefail

# Boundary Checker for Perimeter Separation
# Enforces strict boundaries between Perimeter and Platform code

readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

# Colors
readonly RED='\033[0;31m'
readonly YELLOW='\033[1;33m'
readonly GREEN='\033[0;32m'
readonly NC='\033[0m' # No Color

# Counters
violation_count=0
warning_count=0

log_error() {
    echo -e "${RED}ERROR: $*${NC}" >&2
    ((violation_count++))
}

log_warning() {
    echo -e "${YELLOW}WARNING: $*${NC}" >&2
    ((warning_count++))
}

log_success() {
    echo -e "${GREEN}SUCCESS: $*${NC}" >&2
}

log_info() {
    echo "INFO: $*" >&2
}

usage() {
    cat << 'EOF'
Usage: check_boundaries.sh [OPTIONS]

Options:
    --all                Check all boundary violations
    --perimeter         Check only Perimeter boundaries
    --aiad              Check only AIAD access boundaries
    --report            Generate detailed JSON report
    --fix               Suggest fixes for violations (read-only)
    --help              Show this help

Examples:
    check_boundaries.sh --all
    check_boundaries.sh --perimeter --report
    check_boundaries.sh --aiad --fix

Boundary Rules:
    1. Perimeter code MUST NOT import Platform internals directly
    2. Platform code MUST NOT import Perimeter internals directly
    3. AIAD access MUST go through Sparkline.AIAD.Facade only
    4. Shared modules are accessible by all products
    5. Cross-boundary access requires explicit facades

EOF
}

# Define boundary patterns
declare -A PERIMETER_PATTERNS
PERIMETER_PATTERNS["source_paths"]="^(apps/prismatic_perimeter|apps/sparkline/lib/sparkline/perimeter|apps/sparkline/lib/sparkline_web/.*perimeter)"
PERIMETER_PATTERNS["modules"]="^(Sparkline\.Perimeter|SparklineWeb\.PerimeterLive|PrismaticPerimeter)"

declare -A PLATFORM_PATTERNS
PLATFORM_PATTERNS["source_paths"]="^(apps/prismatic_[^p]|apps/sparkline/lib/sparkline/(analysis|decision|intelligence))"
PLATFORM_PATTERNS["modules"]="^(Sparkline\.(Analysis|Decision|Intelligence)|PrismaticWeb\.(?!Perimeter))"

declare -A SHARED_PATTERNS
SHARED_PATTERNS["source_paths"]="^(apps/sparkline/lib/sparkline/(auth|billing|core)|config/|priv/)"
SHARED_PATTERNS["modules"]="^(Sparkline\.(Auth|Billing|Core))"

declare -A AIAD_PATTERNS
AIAD_PATTERNS["source_paths"]="^(\.aiad/|apps/prismatic_agents|\.claude/|apps/sparkline/lib/sparkline/aiad/)"
AIAD_PATTERNS["modules"]="^(Sparkline\.AIAD|PrismaticAgents|PrismaticAIAD)"

# Allowed imports
declare -A ALLOWED_FACADES
ALLOWED_FACADES["perimeter_to_platform"]="Sparkline.Platform.Facade"
ALLOWED_FACADES["platform_to_perimeter"]="Sparkline.Perimeter.Facade"
ALLOWED_FACADES["any_to_aiad"]="Sparkline.AIAD.Facade"

get_file_domain() {
    local file="$1"
    local normalized_file="${file#./}"

    if [[ $normalized_file =~ ${PERIMETER_PATTERNS[source_paths]} ]]; then
        echo "perimeter"
    elif [[ $normalized_file =~ ${AIAD_PATTERNS[source_paths]} ]]; then
        echo "aiad"
    elif [[ $normalized_file =~ ${SHARED_PATTERNS[source_paths]} ]]; then
        echo "shared"
    elif [[ $normalized_file =~ ${PLATFORM_PATTERNS[source_paths]} ]]; then
        echo "platform"
    else
        echo "unknown"
    fi
}

get_module_domain() {
    local module="$1"

    if [[ $module =~ ${PERIMETER_PATTERNS[modules]} ]]; then
        echo "perimeter"
    elif [[ $module =~ ${AIAD_PATTERNS[modules]} ]]; then
        echo "aiad"
    elif [[ $module =~ ${SHARED_PATTERNS[modules]} ]]; then
        echo "shared"
    elif [[ $module =~ ${PLATFORM_PATTERNS[modules]} ]]; then
        echo "platform"
    else
        echo "unknown"
    fi
}

check_file_imports() {
    local file="$1"
    local file_domain
    file_domain=$(get_file_domain "$file")

    # Skip files not in our domain control
    if [[ "$file_domain" == "unknown" ]] || [[ ! -f "$file" ]]; then
        return 0
    fi

    log_info "Checking $file (domain: $file_domain)"

    # Extract imports, aliases, and uses from the file
    local imports=()
    local violations=()

    # Find alias, import, and use statements
    while IFS= read -r line; do
        if [[ "$line" =~ ^[[:space:]]*(alias|import|use)[[:space:]]+([A-Z][A-Za-z0-9_.]*) ]]; then
            local import_type="${BASH_REMATCH[1]}"
            local module="${BASH_REMATCH[2]}"
            local module_domain
            module_domain=$(get_module_domain "$module")

            # Check for violations
            case "$file_domain" in
                "perimeter")
                    if [[ "$module_domain" == "platform" && "$module" != "${ALLOWED_FACADES[perimeter_to_platform]}" ]]; then
                        violations+=("$line")
                        log_error "$file: Perimeter code imports Platform module $module directly"
                        log_error "  Use ${ALLOWED_FACADES[perimeter_to_platform]} instead"
                    fi
                    ;;
                "platform")
                    if [[ "$module_domain" == "perimeter" && "$module" != "${ALLOWED_FACADES[platform_to_perimeter]}" ]]; then
                        violations+=("$line")
                        log_error "$file: Platform code imports Perimeter module $module directly"
                        log_error "  Use ${ALLOWED_FACADES[platform_to_perimeter]} instead"
                    fi
                    ;;
            esac

            # Check AIAD access boundaries
            if [[ "$module_domain" == "aiad" && "$file_domain" != "aiad" ]]; then
                if [[ "$module" != "${ALLOWED_FACADES[any_to_aiad]}" ]]; then
                    violations+=("$line")
                    log_error "$file: Direct AIAD access detected for $module"
                    log_error "  Use ${ALLOWED_FACADES[any_to_aiad]} instead"
                fi
            fi
        fi
    done < <(grep -E "^[[:space:]]*(alias|import|use)[[:space:]]+[A-Z]" "$file" 2>/dev/null || true)

    # Check for direct runtime calls to forbidden modules
    if grep -q "PrismaticAgents\." "$file" 2>/dev/null; then
        if ! grep -q "Sparkline\.AIAD\.Facade" "$file" 2>/dev/null; then
            log_error "$file: Direct PrismaticAgents usage without facade"
            violations+=("Direct runtime call to PrismaticAgents")
        fi
    fi

    return ${#violations[@]}
}

check_cross_boundary_tests() {
    log_info "Checking cross-boundary test dependencies..."

    # Find test files that might cross boundaries
    find "$PROJECT_ROOT" -name "*test*.ex" -o -name "*_test.exs" | while IFS= read -r test_file; do
        local test_domain
        test_domain=$(get_file_domain "$test_file")

        # Check if test files are importing across boundaries
        if [[ "$test_domain" == "perimeter" ]]; then
            if grep -q "Platform\." "$test_file" 2>/dev/null; then
                log_warning "$test_file: Perimeter test importing Platform modules"
                log_warning "  Consider using test doubles or mocks"
            fi
        elif [[ "$test_domain" == "platform" ]]; then
            if grep -q "Perimeter\." "$test_file" 2>/dev/null; then
                log_warning "$test_file: Platform test importing Perimeter modules"
                log_warning "  Consider using test doubles or mocks"
            fi
        fi
    done
}

check_configuration_boundaries() {
    log_info "Checking configuration boundaries..."

    # Check config files for cross-boundary configuration
    find "$PROJECT_ROOT/config" -name "*.exs" 2>/dev/null | while IFS= read -r config_file; do
        if grep -q "PrismaticPerimeter\|Sparkline\.Perimeter" "$config_file" 2>/dev/null; then
            if grep -q "Sparkline\.(?!Perimeter\|AIAD)" "$config_file" 2>/dev/null; then
                log_warning "$config_file: Mixed product configuration detected"
                log_warning "  Consider separating product configurations"
            fi
        fi
    done
}

generate_report() {
    local output_file="${1:-boundary_report.json}"

    log_info "Generating boundary report to $output_file"

    # Analyze all Elixir files
    local all_violations=()
    local perimeter_files=()
    local platform_files=()
    local shared_files=()
    local aiad_files=()

    find "$PROJECT_ROOT" -name "*.ex" -o -name "*.exs" | while IFS= read -r file; do
        local domain
        domain=$(get_file_domain "$file")

        case "$domain" in
            "perimeter") perimeter_files+=("$file") ;;
            "platform") platform_files+=("$file") ;;
            "shared") shared_files+=("$file") ;;
            "aiad") aiad_files+=("$file") ;;
        esac
    done

    cat > "$output_file" << EOF
{
  "timestamp": "$(date -u +"%Y-%m-%dT%H:%M:%SZ")",
  "summary": {
    "total_violations": $violation_count,
    "total_warnings": $warning_count,
    "perimeter_files": ${#perimeter_files[@]},
    "platform_files": ${#platform_files[@]},
    "shared_files": ${#shared_files[@]},
    "aiad_files": ${#aiad_files[@]}
  },
  "boundaries": {
    "perimeter": {
      "allowed_imports": ["shared", "aiad_facade"],
      "forbidden_imports": ["platform_internals"],
      "facade_required": "Sparkline.Platform.Facade"
    },
    "platform": {
      "allowed_imports": ["shared", "aiad_facade"],
      "forbidden_imports": ["perimeter_internals"],
      "facade_required": "Sparkline.Perimeter.Facade"
    },
    "aiad": {
      "access_pattern": "facade_only",
      "facade_module": "Sparkline.AIAD.Facade"
    }
  },
  "status": "$(if [[ $violation_count -eq 0 ]]; then echo "PASS"; else echo "FAIL"; fi)"
}
EOF

    log_info "Report written to $output_file"
}

suggest_fixes() {
    log_info "Analyzing codebase for boundary violation fixes..."

    cat << 'EOF'

BOUNDARY VIOLATION FIXES
========================

Common Patterns and Solutions:

1. Perimeter → Platform Access:
   VIOLATION: alias Sparkline.Analysis.Scorer
   FIX:       alias Sparkline.Platform.Facade
              result = Facade.analyze_content(content)

2. Platform → Perimeter Access:
   VIOLATION: import Sparkline.Perimeter.RiskScore
   FIX:       alias Sparkline.Perimeter.Facade
              score = Facade.get_risk_score(entity_id)

3. Direct AIAD Access:
   VIOLATION: PrismaticAgents.execute_task(...)
   FIX:       alias Sparkline.AIAD.Facade
              Facade.execute_task(agent_id, task)

4. Cross-boundary Tests:
   VIOLATION: Testing across product boundaries
   FIX:       Use test doubles, mocks, or contract testing

FACADE IMPLEMENTATION NEEDED:
- Sparkline.Platform.Facade (for Perimeter → Platform)
- Sparkline.Perimeter.Facade (for Platform → Perimeter)
- Sparkline.AIAD.Facade (already exists)

EOF
}

check_all_boundaries() {
    log_info "Starting comprehensive boundary check..."

    local checked_files=0

    # Find all Elixir source files
    find "$PROJECT_ROOT" \( -name "*.ex" -o -name "*.exs" \) -not -path "*/deps/*" -not -path "*/_build/*" | while IFS= read -r file; do
        check_file_imports "$file"
        ((checked_files++))
    done

    check_cross_boundary_tests
    check_configuration_boundaries

    log_info "Checked $checked_files files"
    log_info "Found $violation_count violations and $warning_count warnings"

    if [[ $violation_count -eq 0 ]]; then
        log_success "All boundary checks passed!"
        return 0
    else
        log_error "Found $violation_count boundary violations"
        return 1
    fi
}

check_perimeter_boundaries() {
    log_info "Checking Perimeter-specific boundaries..."

    # Focus only on Perimeter files
    find "$PROJECT_ROOT" -name "*.ex" -o -name "*.exs" | while IFS= read -r file; do
        if [[ $(get_file_domain "$file") == "perimeter" ]]; then
            check_file_imports "$file"
        fi
    done
}

check_aiad_boundaries() {
    log_info "Checking AIAD access boundaries..."

    # Check all files for AIAD usage
    find "$PROJECT_ROOT" -name "*.ex" -o -name "*.exs" | while IFS= read -r file; do
        local domain
        domain=$(get_file_domain "$file")
        if [[ "$domain" != "aiad" && "$domain" != "unknown" ]]; then
            check_file_imports "$file"
        fi
    done
}

main() {
    case "${1:-}" in
        --all)
            check_all_boundaries
            ;;
        --perimeter)
            check_perimeter_boundaries
            ;;
        --aiad)
            check_aiad_boundaries
            ;;
        --report)
            check_all_boundaries
            generate_report "${2:-boundary_report.json}"
            ;;
        --fix)
            check_all_boundaries
            suggest_fixes
            ;;
        --help|-h)
            usage
            exit 0
            ;;
        *)
            log_error "Unknown option: ${1:-}"
            usage
            exit 1
            ;;
    esac
}

main "$@"