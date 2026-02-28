#!/bin/bash
# =============================================================================
# PRE-COMMIT CODEOWNERS GUARD
# =============================================================================
#
# Validates that modifications to protected files are authorized based on
# CODEOWNERS rules and authority levels.
#
# Authority Levels:
#   L1: Regular developers      - Cannot modify quality infrastructure
#   L2: Quality engineers       - Can modify gates but not enforcement
#   L3: Platform architects     - Can modify contracts and enforcement
#   L4: Supreme authority       - Can modify core tamper detection
#
# Version: 1.0.0
# Doctrine: NO MERCY, NO DOUBTS
# =============================================================================

set -euo pipefail

# =============================================================================
# CONFIGURATION
# =============================================================================

QUALITY_DIR=".aiad/quality"
CODEOWNERS=".github/CODEOWNERS"
GUARDS_DIR=".aiad/quality/guards"

# Color codes
RED='\033[0;31m'
YELLOW='\033[1;33m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
BOLD='\033[1m'
NC='\033[0m' # No Color

# Protected file patterns and their required authority levels
declare -A L4_FILES=(
    [".aiad/quality/contract.yml"]=1
    [".aiad/quality/contract.sha256"]=1
    [".aiad/quality/lib/prismatic/aiad/quality/tamper_detector.ex"]=1
    [".aiad/quality/lib/prismatic/aiad/quality/digest_calculator.ex"]=1
    [".github/CODEOWNERS"]=1
)

declare -A L3_FILES=(
    [".aiad/quality/guards/"]=1
    [".githooks/pre-commit"]=1
    [".githooks/pre-push"]=1
    [".gitlab-ci.yml"]=1
    [".gitlab-ci/quality.yml"]=1
    [".gitlab-ci/six-sigma.yml"]=1
)

# =============================================================================
# FUNCTIONS
# =============================================================================

print_header() {
    echo ""
    echo -e "${BOLD}================================================================================${NC}"
    echo -e "${BOLD}CODEOWNERS GUARD - Quality Infrastructure Protection${NC}"
    echo -e "${BOLD}================================================================================${NC}"
    echo ""
}

print_separator() {
    echo -e "${BLUE}--------------------------------------------------------------------------------${NC}"
}

log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[OK]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

log_critical() {
    echo -e "${RED}${BOLD}[CRITICAL]${NC} $1"
}

get_staged_files() {
    git diff --cached --name-only 2>/dev/null || echo ""
}

check_l4_files() {
    local staged_files="$1"
    local violations=()

    for file in $staged_files; do
        # Check exact matches
        if [[ -n "${L4_FILES[$file]:-}" ]]; then
            violations+=("$file")
            continue
        fi

        # Check prefix matches
        for pattern in "${!L4_FILES[@]}"; do
            if [[ "$pattern" == */ ]] && [[ "$file" == "$pattern"* ]]; then
                violations+=("$file")
                break
            fi
        done
    done

    echo "${violations[@]:-}"
}

check_l3_files() {
    local staged_files="$1"
    local violations=()

    for file in $staged_files; do
        # Check exact matches
        if [[ -n "${L3_FILES[$file]:-}" ]]; then
            violations+=("$file")
            continue
        fi

        # Check prefix matches
        for pattern in "${!L3_FILES[@]}"; do
            if [[ "$pattern" == */ ]] && [[ "$file" == "$pattern"* ]]; then
                violations+=("$file")
                break
            fi
        done
    done

    echo "${violations[@]:-}"
}

check_bypass_environment() {
    local bypass_vars=(
        "SKIP_QUALITY_GATES"
        "NO_VERIFY"
        "BYPASS_QUALITY"
        "SKIP_QUALITY"
        "DISABLE_QUALITY"
        "SKIP_GATES"
        "NO_GATES"
        "FORCE_COMMIT"
    )

    local detected=()

    for var in "${bypass_vars[@]}"; do
        if [[ -n "${!var:-}" ]]; then
            detected+=("$var=${!var}")
        fi
    done

    echo "${detected[@]:-}"
}

check_contract_integrity() {
    local contract_file=".aiad/quality/contract.yml"
    local digest_file=".aiad/quality/contract.sha256"

    if [[ ! -f "$contract_file" ]]; then
        echo "CONTRACT_MISSING"
        return
    fi

    if [[ ! -f "$digest_file" ]]; then
        echo "DIGEST_MISSING"
        return
    fi

    # Calculate current digest
    local current_digest
    current_digest=$(shasum -a 256 "$contract_file" | awk '{print $1}')

    # Read expected digest (first field of the file)
    local expected_digest
    expected_digest=$(awk '{print $1}' "$digest_file")

    if [[ "$current_digest" != "$expected_digest" ]]; then
        echo "DIGEST_MISMATCH"
        return
    fi

    echo "OK"
}

# =============================================================================
# MAIN EXECUTION
# =============================================================================

main() {
    print_header

    local exit_code=0
    local staged_files
    staged_files=$(get_staged_files)

    if [[ -z "$staged_files" ]]; then
        log_info "No files staged for commit"
        exit 0
    fi

    # Check for bypass environment variables
    log_info "Checking for bypass environment variables..."
    local bypass_detected
    bypass_detected=$(check_bypass_environment)

    if [[ -n "$bypass_detected" ]]; then
        log_critical "BYPASS ENVIRONMENT VARIABLES DETECTED!"
        for bypass in $bypass_detected; do
            log_error "  - $bypass"
        done
        echo ""
        log_error "Quality bypass attempts are forbidden."
        log_error "Contact L4 (Supreme Authority) for emergency procedures."
        exit_code=1
    else
        log_success "No bypass environment variables detected"
    fi

    print_separator

    # Check contract integrity
    log_info "Checking contract integrity..."
    local contract_status
    contract_status=$(check_contract_integrity)

    case "$contract_status" in
        "OK")
            log_success "Contract integrity verified"
            ;;
        "CONTRACT_MISSING")
            log_error "Contract file missing: .aiad/quality/contract.yml"
            exit_code=1
            ;;
        "DIGEST_MISSING")
            log_error "Contract digest missing: .aiad/quality/contract.sha256"
            exit_code=1
            ;;
        "DIGEST_MISMATCH")
            log_critical "CONTRACT TAMPERING DETECTED!"
            log_error "Contract digest does not match stored value"
            log_error "This requires L4 (Supreme Authority) authorization"
            exit_code=1
            ;;
    esac

    print_separator

    # Check L4 protected files
    log_info "Checking L4 (Supreme Authority) protected files..."
    local l4_violations
    l4_violations=$(check_l4_files "$staged_files")

    if [[ -n "$l4_violations" ]]; then
        log_critical "L4 PROTECTED FILES MODIFIED!"
        for file in $l4_violations; do
            log_error "  - $file"
        done
        echo ""
        log_error "These files require L4 (Supreme Authority) authorization."
        log_error "Contact @prismatic/supreme-authority for review."
        exit_code=1
    else
        log_success "No L4 protected files in staged changes"
    fi

    print_separator

    # Check L3 protected files
    log_info "Checking L3 (Platform Architect) protected files..."
    local l3_violations
    l3_violations=$(check_l3_files "$staged_files")

    if [[ -n "$l3_violations" ]]; then
        log_warning "L3 PROTECTED FILES MODIFIED!"
        for file in $l3_violations; do
            log_warning "  - $file"
        done
        echo ""
        log_warning "These files require L3 (Platform Architect) authorization."
        log_warning "Ensure CODEOWNERS approval is obtained before pushing."
        # Note: L3 violations are warnings at pre-commit, enforced at push
    else
        log_success "No L3 protected files in staged changes"
    fi

    print_separator

    # Summary
    if [[ $exit_code -eq 0 ]]; then
        echo ""
        log_success "CODEOWNERS GUARD: All checks passed"
        echo ""
    else
        echo ""
        log_critical "CODEOWNERS GUARD: Commit BLOCKED"
        log_error "Resolve the above issues before committing"
        echo ""
        echo -e "${BOLD}Authority Levels:${NC}"
        echo "  L1: Regular developers      - Cannot modify quality infrastructure"
        echo "  L2: Quality engineers       - Can modify gates but not enforcement"
        echo "  L3: Platform architects     - Can modify contracts and enforcement"
        echo "  L4: Supreme authority       - Can modify core tamper detection"
        echo ""
    fi

    exit $exit_code
}

main "$@"
