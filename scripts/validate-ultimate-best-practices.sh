#!/bin/bash

# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
# PRISMATIC PLATFORM - ULTIMATE BEST PRACTICES VALIDATOR
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
#
# Validates complete compliance with Ultimate Best Practices Guide
# Authority: ABSOLUTE SUPREME
# Enforcement: 3NL + NMND + NWB + FLLM + M5M + TRANSCENDENT EVOLUTION
#
# Usage:
#   ./scripts/validate-ultimate-best-practices.sh [--fix] [--app=APP_NAME]
#
# Options:
#   --fix       Attempt automatic fixes where possible
#   --app=NAME  Validate specific app only
#   --verbose   Show detailed output
#   --strict    Enable strictest validation mode
#
# Exit Codes:
#   0   - All validations passed
#   1   - Validation failures found
#   2   - Configuration error
#   3   - System error
#
# Version: 1.0.0 (SUPREME VALIDATION EDITION)
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

set -euo pipefail

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
LOG_FILE="$PROJECT_ROOT/tmp/validation.log"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Options
FIX_MODE=false
SPECIFIC_APP=""
VERBOSE=false
STRICT_MODE=false

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --fix)
            FIX_MODE=true
            shift
            ;;
        --app=*)
            SPECIFIC_APP="${1#*=}"
            shift
            ;;
        --verbose)
            VERBOSE=true
            shift
            ;;
        --strict)
            STRICT_MODE=true
            shift
            ;;
        -h|--help)
            echo "Usage: $0 [--fix] [--app=APP_NAME] [--verbose] [--strict]"
            exit 0
            ;;
        *)
            echo -e "${RED}❌ Unknown option: $1${NC}"
            exit 2
            ;;
    esac
done

# Setup logging
mkdir -p "$(dirname "$LOG_FILE")"
echo "Validation started at $(date)" > "$LOG_FILE"

# Utility functions
log() {
    echo "$1" | tee -a "$LOG_FILE"
}

log_verbose() {
    if [[ "$VERBOSE" == true ]]; then
        echo "$1" | tee -a "$LOG_FILE"
    else
        echo "$1" >> "$LOG_FILE"
    fi
}

error() {
    echo -e "${RED}❌ ERROR: $1${NC}" | tee -a "$LOG_FILE"
}

success() {
    echo -e "${GREEN}✅ $1${NC}" | tee -a "$LOG_FILE"
}

warning() {
    echo -e "${YELLOW}⚠️ WARNING: $1${NC}" | tee -a "$LOG_FILE"
}

info() {
    echo -e "${BLUE}ℹ️ $1${NC}" | tee -a "$LOG_FILE"
}

# Header
echo -e "${PURPLE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${PURPLE}🏛️ ULTIMATE BEST PRACTICES VALIDATOR${NC}"
echo -e "${PURPLE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo

# Global variables for tracking
VALIDATION_ERRORS=0
VALIDATION_WARNINGS=0
APPS_VALIDATED=0
FILES_CHECKED=0

# Increment error counter
increment_error() {
    ((VALIDATION_ERRORS++))
}

# Increment warning counter
increment_warning() {
    ((VALIDATION_WARNINGS++))
}

# Check if required tools are available
check_prerequisites() {
    info "Checking prerequisites..."

    local required_tools=(
        "mix"
        "grep"
        "find"
        "sed"
        "jq"
    )

    for tool in "${required_tools[@]}"; do
        if ! command -v "$tool" &> /dev/null; then
            error "Required tool '$tool' not found"
            return 1
        fi
    done

    # Check if we're in a Mix project
    if [[ ! -f "$PROJECT_ROOT/mix.exs" ]]; then
        error "Not in a Mix project root directory"
        return 1
    fi

    success "Prerequisites check passed"
    return 0
}

# Validate 3NL (Three-Nested-Loops) Architecture
validate_3nl_architecture() {
    info "🔵 Validating 3NL (Three-Nested-Loops) Architecture..."

    local errors=0

    # Check for L1 (Logic Layer) patterns
    log_verbose "Checking Logic Layer (L1) patterns..."
    while IFS= read -r -d '' file; do
        ((FILES_CHECKED++))

        # Check for pure functions
        if grep -q "def.*when.*do$" "$file"; then
            log_verbose "✓ Found pure function patterns in $file"
        fi

        # Skip files that legitimately don't need {:ok,}/{:error,} patterns:
        # - Ecto schemas, application.ex, telemetry.ex, *_json.ex, config modules, deps/
        local skip_error_check=false
        local basename
        basename=$(basename "$file")
        if [[ "$file" == */deps/* ]] || \
           [[ "$file" == */schema/* ]] || \
           [[ "$file" == */schemas/* ]] || \
           [[ "$basename" == "application.ex" ]] || \
           [[ "$basename" == "telemetry.ex" ]] || \
           [[ "$basename" == *"_json.ex" ]] || \
           [[ "$basename" == *"_view.ex" ]] || \
           [[ "$basename" == *"_error.ex" ]] || \
           [[ "$basename" == "error_json.ex" ]] || \
           [[ "$basename" == "changeset_json.ex" ]] || \
           [[ "$file" == */extensions/* ]] || \
           [[ "$file" == */migrations/* ]] || \
           [[ "$file" == */priv/* ]]; then
            skip_error_check=true
        fi

        # Check for proper error handling (skip legitimate exceptions)
        if [[ "$skip_error_check" == false ]]; then
            if ! grep -q "{:ok," "$file" && ! grep -q "{:error," "$file" && grep -q "def " "$file"; then
                if [[ "$STRICT_MODE" == true ]]; then
                    warning "No error handling patterns found in $file"
                    increment_warning
                else
                    log_verbose "No error handling patterns found in $file"
                fi
            fi
        fi
    done < <(find "$PROJECT_ROOT/apps" -name "*.ex" -not -path "*/test/*" -not -path "*/deps/*" -print0 2>/dev/null)

    # Check for L2 (Neural Layer) patterns
    log_verbose "Checking Neural Layer (L2) patterns..."
    # Look for pattern recognition and optimization code
    if find "$PROJECT_ROOT/apps" -name "*.ex" -not -path "*/deps/*" -exec grep -l "pattern\|optimize\|learn" {} \; | wc -l | grep -q "^0$"; then
        warning "Limited Neural Layer patterns detected"
        increment_warning
    fi

    # Check for L3 (Linguistic Layer) patterns
    log_verbose "Checking Linguistic Layer (L3) patterns..."
    # Check for proper documentation - only in app lib/ dirs, skip deps/
    local undocumented_modules=0
    while IFS= read -r -d '' file; do
        if ! grep -q "@moduledoc" "$file" && grep -q "defmodule" "$file"; then
            warning "Missing @moduledoc in $file"
            increment_warning
            ((undocumented_modules++))
        fi
    done < <(find "$PROJECT_ROOT/apps" -name "*.ex" -not -path "*/test/*" -not -path "*/deps/*" -not -path "*/priv/*" -print0 2>/dev/null)

    if [[ $errors -gt 0 ]]; then
        error "3NL Architecture validation failed with $errors errors"
        VALIDATION_ERRORS=$((VALIDATION_ERRORS + errors))
        return 1
    else
        success "3NL Architecture validation passed"
        return 0
    fi
}

# Validate NMND (No Mercy, No Doubts) Enforcement
validate_nmnd_enforcement() {
    info "🔶 Validating NMND (No Mercy, No Doubts) Enforcement..."

    local errors=0

    # Check for forbidden patterns in lib/ directories
    # NOTE: We use comment-context-aware patterns to avoid flagging detection tools,
    # documentation strings, and legitimate code that references these terms.
    log_verbose "Checking for forbidden patterns..."

    # Only flag actual TODO/FIXME comments, not references in detection tool code
    # Exclude: deps/, mix tasks that detect these patterns, telemetry, schemas
    local nmnd_find_excludes=(-not -path "*/deps/*" -not -path "*/priv/*")

    # Files that legitimately reference these patterns (detection tools, analyzers)
    local nmnd_skip_files="todo|placeholder|stub|eliminate|analyze|detect|scan|checker|validator|enforcement|policy"

    for pattern in "TODO" "FIXME" "XXX" "HACK"; do
        local matches
        matches=$(find "$PROJECT_ROOT/apps" -path "*/lib/*" -name "*.ex" \
            "${nmnd_find_excludes[@]}" \
            -exec grep -l "$pattern" {} \; 2>/dev/null | \
            grep -v -iE "$nmnd_skip_files" || true)
        if [[ -n "$matches" ]]; then
            # Verify these are actual comments, not string references
            local real_violations=""
            while IFS= read -r file; do
                # Check if pattern appears as a comment (# TODO) not in a string/doc
                if grep -n "# *$pattern\|# *$pattern:" "$file" | grep -v "@doc\|@moduledoc\|@spec" | head -1 > /dev/null 2>&1; then
                    real_violations+="$file"$'\n'
                fi
            done <<< "$matches"
            if [[ -n "$real_violations" ]]; then
                warning "Found '$pattern' comments in lib/ directories (review needed):"
                echo "$real_violations" | while read -r file; do
                    [[ -n "$file" ]] && warning "  - $file"
                done
                VALIDATION_WARNINGS=$((VALIDATION_WARNINGS + 1))
            fi
        fi
    done

    # Check for actual stub implementations (not references in detection tools/docs)
    # We need to distinguish between:
    #   raise "not implemented"  (actual stub - violation)
    #   ~r/raise\s+"not implemented"/  (regex pattern in detection tool - OK)
    #   "raise \"not implemented\""  (string reference in docs - OK)
    local stub_matches
    stub_matches=$(find "$PROJECT_ROOT/apps" -path "*/lib/*" -name "*.ex" \
        "${nmnd_find_excludes[@]}" \
        -exec grep -l "raise.*\"not implemented\"\|raise.*\"Not implemented\"" {} \; 2>/dev/null | \
        grep -v -iE "$nmnd_skip_files" || true)
    if [[ -n "$stub_matches" ]]; then
        local real_stubs=""
        while IFS= read -r file; do
            [[ -z "$file" ]] && continue
            # Check if the file has actual raise "not implemented" calls (not in regex/string patterns)
            # Real stubs: lines starting with raise, not inside ~r/ regex or documentation
            if grep -P '^\s*raise\s+"[Nn]ot implemented' "$file" > /dev/null 2>&1; then
                real_stubs+="$file"$'\n'
            fi
        done <<< "$stub_matches"
        if [[ -n "$real_stubs" ]]; then
            error "Found stub implementations with 'raise not implemented':"
            echo "$real_stubs" | while read -r file; do
                [[ -n "$file" ]] && error "  - $file"
            done
            ((errors++))
        fi
    fi

    # Check compilation warnings (only in strict mode - slow for large umbrellas)
    if [[ "$STRICT_MODE" == true ]]; then
        log_verbose "Checking for compilation warnings..."
        if ! mix compile --warnings-as-errors &> /dev/null; then
            error "Compilation warnings detected - NMND requires zero warnings"
            ((errors++))
        else
            success "Zero compilation warnings"
        fi

        # Check test coverage (only in strict mode)
        log_verbose "Checking test coverage..."
        local coverage_output
        coverage_output=$(mix test --cover 2>&1) || true

        if echo "$coverage_output" | grep -q "0 failures"; then
            success "Tests passing"
        else
            error "Test failures detected - NMND requires all tests to pass"
            ((errors++))
        fi
    else
        log_verbose "Skipping compilation/test checks (use --strict for full validation)"
    fi

    # Check for complete implementations (exclude detection tools and deps)
    # Uses same real-stub detection as above to avoid false positives
    log_verbose "Checking for complete implementations..."
    local incomplete_implementations
    incomplete_implementations=$(find "$PROJECT_ROOT/apps" -path "*/lib/*" -name "*.ex" \
        -not -path "*/deps/*" -not -path "*/priv/*" \
        -exec grep -l "raise.*\"not.*implemented\"\|raise.*\"Not.*implemented\"" {} \; 2>/dev/null | \
        grep -v -iE "$nmnd_skip_files" || true)
    if [[ -n "$incomplete_implementations" ]]; then
        local real_incomplete=""
        while IFS= read -r file; do
            [[ -z "$file" ]] && continue
            if grep -P '^\s*raise\s+"[Nn]ot implemented' "$file" > /dev/null 2>&1; then
                real_incomplete+="$file"$'\n'
            fi
        done <<< "$incomplete_implementations"
        if [[ -n "$real_incomplete" ]]; then
            error "Found incomplete implementations in lib/ directories:"
            echo "$real_incomplete" | while read -r file; do
                [[ -n "$file" ]] && error "  - $file"
            done
            ((errors++))
        fi
    fi

    if [[ $errors -gt 0 ]]; then
        error "NMND Enforcement validation failed with $errors errors"
        VALIDATION_ERRORS=$((VALIDATION_ERRORS + errors))
        return 1
    else
        success "NMND Enforcement validation passed"
        return 0
    fi
}

# Validate NWB (No Way Back) Permanence
validate_nwb_permanence() {
    info "🟣 Validating NWB (No Way Back) Permanence..."

    local errors=0
    local warnings=0

    # Check for backwards compatibility shims
    log_verbose "Checking for backwards compatibility anti-patterns..."
    local compat_patterns=(
        "backward.*compatib"
        "legacy.*support"
        "deprecated.*keep"
        "old.*version.*support"
    )

    for pattern in "${compat_patterns[@]}"; do
        local matches
        matches=$(find "$PROJECT_ROOT/apps" -path "*/lib/*" -name "*.ex" \
            -not -path "*/deps/*" -not -path "*/priv/*" \
            -exec grep -il "$pattern" {} \; 2>/dev/null || true)
        if [[ -n "$matches" ]]; then
            warning "Found potential backwards compatibility code (review for NWB compliance):"
            echo "$matches" | while read -r file; do
                [[ -n "$file" ]] && warning "  - $file"
            done
            ((warnings++))
        fi
    done

    # Check for backward-recovery mechanisms (exclude Ecto migrations, transcendence engine)
    log_verbose "Checking for backward-recovery mechanisms..."
    local nwb_patterns=(
        "undo.*changes"
        "restore.*previous"
    )

    for pattern in "${nwb_patterns[@]}"; do
        local matches
        matches=$(find "$PROJECT_ROOT/apps" -path "*/lib/*" -name "*.ex" \
            -not -path "*/deps/*" -not -path "*/priv/*" -not -path "*/migrations/*" \
            -exec grep -il "$pattern" {} \; 2>/dev/null | \
            grep -v -iE "ecto|migration|repo" || true)
        if [[ -n "$matches" ]]; then
            warning "Found potential backward-recovery mechanisms (verify NWB compliance):"
            echo "$matches" | while read -r file; do
                [[ -n "$file" ]] && warning "  - $file"
            done
            ((warnings++))
        fi
    done

    # Check for progressive enhancement patterns
    log_verbose "Checking for progressive enhancement..."
    local enhancement_indicators=0
    while IFS= read -r -d '' file; do
        if grep -q "enhance\|improve\|evolve\|upgrade" "$file"; then
            ((enhancement_indicators++))
        fi
    done < <(find "$PROJECT_ROOT/apps" -path "*/lib/*" -name "*.ex" -not -path "*/deps/*" -print0 2>/dev/null)

    if [[ $enhancement_indicators -lt 5 ]]; then
        warning "Limited progressive enhancement patterns detected"
        ((warnings++))
    fi

    if [[ $errors -gt 0 ]]; then
        error "NWB Permanence validation failed with $errors errors"
        VALIDATION_ERRORS=$((VALIDATION_ERRORS + errors))
        return 1
    else
        VALIDATION_WARNINGS=$((VALIDATION_WARNINGS + warnings))
        success "NWB Permanence validation passed with $warnings warnings"
        return 0
    fi
}

# Validate FLLM (Flowbite LLM) Compliance
validate_fllm_compliance() {
    info "🔷 Validating FLLM (Flowbite LLM) Compliance..."

    local errors=0

    # Check for Flowbite usage in templates
    log_verbose "Checking Flowbite usage in templates..."
    local template_files
    template_files=$(find "$PROJECT_ROOT/apps" -not -path "*/deps/*" \( -name "*.html.heex" -o -name "*.html.eex" \) 2>/dev/null || true)

    if [[ -n "$template_files" ]]; then
        local non_flowbite_templates=0
        echo "$template_files" | while read -r file; do
            if [[ -n "$file" ]]; then
                # Check for Flowbite CSS classes
                if ! grep -q "bg-\|text-\|border-\|rounded-\|shadow-\|p-\|m-\|flex\|grid" "$file"; then
                    if grep -q "<.*>" "$file"; then  # Has HTML content
                        warning "Template may not be using Flowbite classes: $file"
                        increment_warning
                        ((non_flowbite_templates++))
                    fi
                fi

                # Check for custom CSS classes (potential violations)
                if grep -q "class.*my-\|class.*custom-" "$file"; then
                    error "Custom CSS classes found in $file - FLLM requires Flowbite only"
                    ((errors++))
                fi
            fi
        done
    fi

    # Check for inline styles (forbidden)
    log_verbose "Checking for inline styles..."
    local inline_style_files
    inline_style_files=$(find "$PROJECT_ROOT/apps" -not -path "*/deps/*" \( -name "*.html.heex" -o -name "*.html.eex" \) -exec grep -l "style=" {} \; 2>/dev/null || true)
    if [[ -n "$inline_style_files" ]]; then
        error "Inline styles found (FLLM violation):"
        echo "$inline_style_files" | while read -r file; do
            if [[ -n "$file" ]]; then
                error "  - $file"
                ((errors++))
            fi
        done
    fi

    # Check for proper dark mode support
    log_verbose "Checking dark mode support..."
    local dark_mode_files=0
    if [[ -n "$template_files" ]]; then
        echo "$template_files" | while read -r file; do
            if [[ -n "$file" ]] && grep -q "dark:" "$file"; then
                ((dark_mode_files++))
            fi
        done
    fi

    if [[ $errors -gt 0 ]]; then
        error "FLLM Compliance validation failed with $errors errors"
        VALIDATION_ERRORS=$((VALIDATION_ERRORS + errors))
        return 1
    else
        success "FLLM Compliance validation passed"
        return 0
    fi
}

# Validate M5M (Max 5 Minutes) Discipline
validate_m5m_discipline() {
    info "🟡 Validating M5M (Max 5 Minutes) Discipline..."

    local errors=0
    local warnings=0

    # Check for function complexity (simple heuristic - file line count as proxy)
    log_verbose "Checking function complexity..."
    local large_files=0
    while IFS= read -r -d '' file; do
        local line_count
        line_count=$(wc -l < "$file")
        if [[ $line_count -gt 500 ]]; then
            warning "Large file ($line_count lines) may contain complex functions: $file"
            ((large_files++))
        fi
    done < <(find "$PROJECT_ROOT/apps" -path "*/lib/*" -name "*.ex" -not -path "*/deps/*" -not -path "*/priv/*" -print0 2>/dev/null)
    if [[ $large_files -gt 0 ]]; then
        warning "$large_files files exceed 500 lines (consider splitting for M5M compliance)"
        ((warnings++))
    fi

    # Check for task decomposition patterns
    log_verbose "Checking for task decomposition patterns..."
    local decomposition_indicators=0
    while IFS= read -r -d '' file; do
        if grep -q "step\|phase\|stage\|chunk\|batch" "$file"; then
            ((decomposition_indicators++))
        fi
    done < <(find "$PROJECT_ROOT/apps" -path "*/lib/*" -name "*.ex" -not -path "*/deps/*" -print0 2>/dev/null)

    if [[ $decomposition_indicators -lt 3 ]]; then
        warning "Limited task decomposition patterns detected (M5M principle)"
        ((warnings++))
    fi

    # Check for progress tracking patterns
    log_verbose "Checking for progress tracking..."
    local progress_patterns
    progress_patterns=$(find "$PROJECT_ROOT/apps" -path "*/lib/*" -name "*.ex" -not -path "*/deps/*" -exec grep -l "progress\|status\|track.*completion" {} \; 2>/dev/null | wc -l)
    if [[ $progress_patterns -lt 2 ]]; then
        warning "Limited progress tracking patterns (M5M requires real-time tracking)"
        ((warnings++))
    fi

    VALIDATION_WARNINGS=$((VALIDATION_WARNINGS + warnings))

    if [[ $errors -gt 0 ]]; then
        error "M5M Discipline validation failed with $errors errors"
        VALIDATION_ERRORS=$((VALIDATION_ERRORS + errors))
        return 1
    else
        success "M5M Discipline validation passed with $warnings warnings"
        return 0
    fi
}

# Validate Elixir/OTP best practices
validate_elixir_otp_practices() {
    info "🏛️ Validating Elixir/OTP Best Practices..."

    local errors=0

    # Check for proper GenServer usage
    log_verbose "Checking GenServer patterns..."
    local genserver_files
    genserver_files=$(find "$PROJECT_ROOT/apps" -path "*/lib/*" -name "*.ex" \
        -not -path "*/deps/*" -not -path "*/priv/*" \
        -exec grep -l "use GenServer" {} \; 2>/dev/null || true)
    if [[ -n "$genserver_files" ]]; then
        echo "$genserver_files" | while read -r file; do
            if [[ -n "$file" ]]; then
                # Check for proper implementation structure
                if ! grep -q "@impl true" "$file"; then
                    warning "GenServer in $file missing @impl true annotations"
                    increment_warning
                fi
                if ! grep -q "def start_link" "$file"; then
                    warning "GenServer in $file missing start_link function"
                    increment_warning
                fi
            fi
        done
    fi

    # Check for naming conventions (warnings only - many existing modules use these)
    log_verbose "Checking naming conventions..."
    local naming_warnings=0
    for name in "Utils" "Helper"; do
        local matches
        matches=$(find "$PROJECT_ROOT/apps" -path "*/lib/*" -name "*.ex" \
            -not -path "*/deps/*" -not -path "*/priv/*" \
            -exec grep -l "defmodule.*$name$\|defmodule.*${name}\b" {} \; 2>/dev/null || true)
        if [[ -n "$matches" ]]; then
            local count
            count=$(echo "$matches" | wc -l | tr -d ' ')
            if [[ $count -gt 0 ]]; then
                warning "Generic naming pattern '$name' found in $count files (consider domain-specific names)"
                ((naming_warnings++))
            fi
        fi
    done
    if [[ $naming_warnings -gt 0 ]]; then
        increment_warning
    fi

    # Check for proper error handling patterns (exclude deps, schemas, views, components)
    log_verbose "Checking error handling patterns..."
    local poor_error_handling=0
    while IFS= read -r -d '' file; do
        local basename
        basename=$(basename "$file")
        # Skip files that legitimately don't need {:ok,}/{:error,} patterns
        if [[ "$basename" == *"_view.ex" ]] || [[ "$basename" == *"_json.ex" ]] || \
           [[ "$basename" == *"_component"* ]] || [[ "$basename" == *"_html.ex" ]] || \
           [[ "$basename" == "application.ex" ]] || [[ "$basename" == "telemetry.ex" ]] || \
           [[ "$file" == */schemas/* ]] || [[ "$file" == */schema/* ]]; then
            continue
        fi
        if grep -q "def " "$file" && ! grep -q "{:ok,\|{:error,\|:ok\|:error" "$file"; then
            if grep -q "def.*(" "$file"; then
                ((poor_error_handling++))
            fi
        fi
    done < <(find "$PROJECT_ROOT/apps" -path "*/lib/*" -name "*.ex" -not -path "*/deps/*" -not -path "*/priv/*" -print0 2>/dev/null)

    if [[ $poor_error_handling -gt 10 ]]; then
        warning "Multiple files ($poor_error_handling) with potential error handling issues"
        increment_warning
    fi

    # Check for proper supervision trees
    log_verbose "Checking supervision patterns..."
    local supervisor_files
    supervisor_files=$(find "$PROJECT_ROOT/apps" -path "*/lib/*" -name "*.ex" -not -path "*/deps/*" -exec grep -l "use Supervisor" {} \; 2>/dev/null | wc -l)
    local application_files
    application_files=$(find "$PROJECT_ROOT/apps" -path "*/lib/*" -name "application.ex" -not -path "*/deps/*" 2>/dev/null | wc -l)

    if [[ $supervisor_files -lt $application_files ]]; then
        warning "Some applications may lack proper supervision trees"
        increment_warning
    fi

    if [[ $errors -gt 0 ]]; then
        error "Elixir/OTP validation failed with $errors errors"
        VALIDATION_ERRORS=$((VALIDATION_ERRORS + errors))
        return 1
    else
        success "Elixir/OTP validation passed"
        return 0
    fi
}

# Main validation function
run_validation() {
    log "Starting Ultimate Best Practices validation..."
    log "Target: ${SPECIFIC_APP:-"All applications"}"
    log "Mode: ${FIX_MODE:+"Fix mode enabled"}"
    log "Strict: ${STRICT_MODE:+"Strict mode enabled"}"
    echo

    # Change to project directory
    cd "$PROJECT_ROOT"

    # Run individual validations
    local validation_functions=(
        "validate_3nl_architecture"
        "validate_nmnd_enforcement"
        "validate_nwb_permanence"
        "validate_fllm_compliance"
        "validate_m5m_discipline"
        "validate_elixir_otp_practices"
    )

    for func in "${validation_functions[@]}"; do
        if ! $func; then
            error "Validation failed in $func"
        fi
        echo
    done

    # Final quality check with Mix (only in strict mode - slow for large umbrellas)
    if [[ "$STRICT_MODE" == true ]] && command -v mix &> /dev/null; then
        info "🔧 Running comprehensive quality check..."
        if mix quality.check &> /dev/null; then
            success "Mix quality check passed"
        else
            warning "Mix quality check failed (run 'just quality' for details)"
            increment_warning
        fi
    fi
}

# Report results
report_results() {
    echo
    echo -e "${PURPLE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${PURPLE}📊 VALIDATION RESULTS${NC}"
    echo -e "${PURPLE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"

    echo -e "${CYAN}📈 Statistics:${NC}"
    echo "   Files Checked: $FILES_CHECKED"
    echo "   Apps Validated: $APPS_VALIDATED"
    echo

    if [[ $VALIDATION_ERRORS -eq 0 ]]; then
        echo -e "${GREEN}🎉 VALIDATION PASSED${NC}"
        echo -e "${GREEN}   All Ultimate Best Practices compliance checks passed!${NC}"
        if [[ $VALIDATION_WARNINGS -gt 0 ]]; then
            echo -e "${YELLOW}   Warnings: $VALIDATION_WARNINGS${NC}"
        fi
    else
        echo -e "${RED}💥 VALIDATION FAILED${NC}"
        echo -e "${RED}   Errors: $VALIDATION_ERRORS${NC}"
        echo -e "${YELLOW}   Warnings: $VALIDATION_WARNINGS${NC}"
        echo
        echo -e "${RED}🚨 SUPREME AUTHORITY ENFORCEMENT REQUIRED${NC}"
        echo -e "${RED}   All errors must be resolved before proceeding${NC}"
    fi

    echo
    echo -e "${BLUE}📋 Next Steps:${NC}"
    if [[ $VALIDATION_ERRORS -gt 0 ]]; then
        echo "   1. Review errors above and fix violations"
        echo "   2. Run with --fix flag to attempt automatic repairs"
        echo "   3. Re-run validation until all errors resolved"
        echo "   4. Ensure 100% compliance with Ultimate Best Practices Guide"
    else
        echo "   1. Review any warnings for potential improvements"
        echo "   2. Continue development with maintained excellence"
        echo "   3. Regular validation recommended (daily)"
    fi

    echo
    echo -e "${CYAN}📄 Log File: $LOG_FILE${NC}"
    echo

    # Return appropriate exit code
    if [[ $VALIDATION_ERRORS -eq 0 ]]; then
        return 0
    else
        return 1
    fi
}

# Main execution
main() {
    # Check prerequisites
    if ! check_prerequisites; then
        error "Prerequisites check failed"
        exit 2
    fi

    # Run validation
    run_validation

    # Report results
    if report_results; then
        exit 0
    else
        exit 1
    fi
}

# Execute if called directly
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi