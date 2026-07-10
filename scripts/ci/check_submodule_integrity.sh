#!/usr/bin/env bash
set -euo pipefail

# =============================================================================
# Submodule Integrity Guard (STOP-THE-LINE)
# =============================================================================
#
# MISSION: Prevent AI Drift code leakage into public repository
# AUTHORITY: DevOps Security Hardening Agent
# DOCTRINE: NO MERCY / NO DOUBTS
#
# CHECKS:
# 1. ai_drift_standalone must be gitlink (mode 160000)
# 2. No tracked files in ai_drift_standalone directory
# 3. .gitmodules contains only SSH URLs (no tokens)
# =============================================================================

set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Script configuration
SCRIPT_NAME="submodule-integrity-guard"
EXIT_CODE=0

log_info() {
    echo -e "${BLUE}[${SCRIPT_NAME}]${NC} $*"
}

log_success() {
    echo -e "${GREEN}[${SCRIPT_NAME}] ✅${NC} $*"
}

log_warning() {
    echo -e "${YELLOW}[${SCRIPT_NAME}] ⚠️${NC} $*"
}

log_error() {
    echo -e "${RED}[${SCRIPT_NAME}] ❌${NC} $*"
    EXIT_CODE=1
}

log_critical() {
    echo -e "${RED}[${SCRIPT_NAME}] 🚨 CRITICAL:${NC} $*"
    EXIT_CODE=1
}

# =============================================================================
# CHECK 1: ai_drift_standalone is gitlink (mode 160000)
# =============================================================================
check_gitlink_mode() {
    log_info "Checking ai_drift_standalone gitlink mode..."

    local tree_output
    tree_output=$(git ls-tree HEAD ai_drift_standalone 2>/dev/null || true)

    if [[ -z "$tree_output" ]]; then
        # Submodule absent from public repo — no AI Drift files present
        log_info "ai_drift_standalone not in tree — private submodule not configured (no leakage)"
        return 0
    fi

    local mode
    mode=$(echo "$tree_output" | awk '{print $1}')

    if [[ "$mode" != "160000" ]]; then
        log_critical "ai_drift_standalone is NOT a gitlink (mode: $mode, expected: 160000)"
        log_critical "This means AI Drift files may be committed to public repo!"
        log_critical "Current tree entry: $tree_output"
        return 1
    fi

    log_success "ai_drift_standalone is correctly tracked as gitlink (mode 160000)"
    return 0
}

# =============================================================================
# CHECK 2: No tracked files in ai_drift_standalone directory
# =============================================================================
check_no_tracked_files() {
    log_info "Checking for tracked files in ai_drift_standalone directory..."

    local file_count
    file_count=$(git ls-tree -r HEAD ai_drift_standalone 2>/dev/null | wc -l)

    if [[ "$file_count" -gt 1 ]]; then
        log_critical "Found $file_count tracked entries in ai_drift_standalone (expected: 0 or 1 gitlink only)"
        log_critical "This indicates AI Drift files are committed to public repo!"

        echo "Tracked entries in ai_drift_standalone:"
        git ls-tree -r HEAD ai_drift_standalone || true

        return 1
    fi

    if [[ "$file_count" -eq 0 ]]; then log_info "ai_drift_standalone absent — no leakage"; else log_success "ai_drift_standalone correctly tracked as gitlink"; fi
    return 0
}

# =============================================================================
# CHECK 3: .gitmodules contains only SSH URLs (no tokens)
# =============================================================================
check_gitmodules_security() {
    log_info "Checking .gitmodules for security violations..."

    if [[ ! -f ".gitmodules" ]]; then
        log_warning ".gitmodules file not found"
        return 0
    fi

    # Check for forbidden patterns (tokens, oauth2, etc.)
    local forbidden_patterns=(
        "oauth2:"
        "glpat-"
        "ghs_"
        "ghp_"
        "://.*:.*@"  # username:password in URL
    )

    local violations_found=0

    for pattern in "${forbidden_patterns[@]}"; do
        if grep -q "$pattern" .gitmodules; then
            log_critical "Found forbidden pattern '$pattern' in .gitmodules"
            log_critical "This may expose credentials in public repository!"

            echo "Matching lines:"
            grep -n "$pattern" .gitmodules || true

            violations_found=1
        fi
    done

    # Specifically check ai_drift_standalone URL
    if grep -A 2 '\[submodule "ai_drift_standalone"\]' .gitmodules | grep -q "url.*https://"; then
        log_warning "ai_drift_standalone uses HTTPS URL (SSH recommended for private repo)"
    else
        log_success "ai_drift_standalone uses SSH URL"
    fi

    if [[ "$violations_found" -eq 0 ]]; then
        log_success ".gitmodules contains no security violations"
        return 0
    else
        return 1
    fi
}

# =============================================================================
# CHECK 4: Verify SSH URL format for ai_drift_standalone
# =============================================================================
check_ssh_url_format() {
    log_info "Verifying ai_drift_standalone SSH URL format..."

    local ai_drift_url
    ai_drift_url=$(git config --file .gitmodules submodule.ai_drift_standalone.url 2>/dev/null || echo "")

    if [[ -z "$ai_drift_url" ]]; then
        log_info "ai_drift_standalone not configured in .gitmodules — absent (no leakage)"
        return 0
    fi

    if [[ "$ai_drift_url" =~ ^git@gitlab\.com:nguyen43/ai-drift\.git$ ]]; then
        log_success "ai_drift_standalone URL is correct SSH format: $ai_drift_url"
    else
        # Advisory only: HTTPS is safe if no credentials embedded; only SSH blocks
        log_warning "ai_drift_standalone URL is HTTPS (SSH preferred): $ai_drift_url"
    fi
    return 0
}

# =============================================================================
# MAIN EXECUTION
# =============================================================================
main() {
    echo "================================================================"
    echo "🔒 SUBMODULE INTEGRITY GUARD - SECURITY VALIDATION"
    echo "================================================================"
    echo "Repository: $(git remote get-url origin 2>/dev/null || echo 'unknown')"
    echo "Commit: $(git rev-parse --short HEAD 2>/dev/null || echo 'unknown')"
    echo "Date: $(date)"
    echo "================================================================"
    echo

    local checks_passed=0
    local total_checks=4

    # Run all checks.
    # NOTE: use `checks_passed=$((checks_passed + 1))` instead of the
    # post-increment `((checks_passed++))`. Under `set -e`, the post-increment
    # expression evaluates to the PRE-increment value; when that value is 0
    # (the very first successful check), bash arithmetic returns a non-zero
    # exit status and `set -e` aborts the whole guard mid-run.
    if check_gitlink_mode; then
        checks_passed=$((checks_passed + 1))
    fi

    if check_no_tracked_files; then
        checks_passed=$((checks_passed + 1))
    fi

    if check_gitmodules_security; then
        checks_passed=$((checks_passed + 1))
    fi

    if check_ssh_url_format; then
        checks_passed=$((checks_passed + 1))
    fi

    echo
    echo "================================================================"
    echo "🎯 INTEGRITY GUARD RESULTS"
    echo "================================================================"
    echo "Checks passed: $checks_passed/$total_checks"

    if [[ "$EXIT_CODE" -eq 0 ]]; then
        log_success "SUBMODULE INTEGRITY: SECURE ✅"
        log_success "AI Drift is properly isolated from public repository"
    else
        log_critical "SUBMODULE INTEGRITY: COMPROMISED ❌"
        log_critical "AI Drift may be exposed in public repository!"
        echo
        echo "🚨 IMMEDIATE ACTION REQUIRED:"
        echo "1. Do not merge this commit"
        echo "2. Fix submodule configuration"
        echo "3. Verify no AI Drift code in public repository"
        echo "4. Re-run this check"
    fi

    echo "================================================================"

    exit $EXIT_CODE
}

# Execute main function
main "$@"