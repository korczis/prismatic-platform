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
# 1. No tracked files under ai_drift_standalone/ (leakage of a private third-party
#    repository into this public one)
# 2. .gitmodules embeds no credentials (tokens, oauth2, user:password URLs)
#
# The ai_drift_standalone submodule itself was retired with the ai_drift
# application; its gitlink and .gitmodules entry are gone. The two checks that
# asserted properties OF that entry (gitlink mode 160000, SSH URL format) were
# removed with it rather than left behind: both already returned 0 when the entry
# was absent, so keeping them would have meant two checks that can no longer fail.
# The path check above is deliberately kept — it is what actually prevents the
# private source from being committed here, and it works whether or not a
# submodule is declared.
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

# Run from the repository root, and refuse to answer at all if git cannot.
#
# Every check below measures the repository through git. `git ls-tree ... 2>/dev/null
# | wc -l` yields 0 both when the path is genuinely clean AND when git could not
# answer (no repo, unborn HEAD, git absent, wrong CWD) — and `wc` always exits 0, so
# `set -e` never sees it. The guard then printed "SUBMODULE INTEGRITY: SECURE" on a
# measurement it never took. Reproduce on the old version with:
#     cd /tmp && bash scripts/ci/check_submodule_integrity.sh   # -> SECURE, exit 0
# A guard that cannot tell "clean" from "could not look" is worse than no guard,
# because it is reported as proof. Establish both preconditions up front instead.
command -v git >/dev/null 2>&1 || {
    printf '\033[0;31m[%s] CRITICAL\033[0m git is not on PATH — cannot verify anything\n' \
        "$SCRIPT_NAME" >&2
    exit 2
}

REPO_ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" || {
    printf '\033[0;31m[%s] CRITICAL\033[0m not inside a git repository — cannot verify anything\n' \
        "$SCRIPT_NAME" >&2
    exit 2
}

git rev-parse --verify HEAD >/dev/null 2>&1 || {
    printf '\033[0;31m[%s] CRITICAL\033[0m no HEAD commit — cannot verify anything\n' \
        "$SCRIPT_NAME" >&2
    exit 2
}

# The pathspec and the .gitmodules test below are both CWD-relative; pin them to the
# root so invocation from a subdirectory cannot silently make every check vacuous.
cd "$REPO_ROOT"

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
# CHECK 2: No tracked files in ai_drift_standalone directory
# =============================================================================
check_no_tracked_files() {
    log_info "Checking for tracked files in ai_drift_standalone directory..."

    # Threshold is > 0, not > 1. The old allowance of one entry existed to tolerate
    # the ai_drift_standalone GITLINK; that submodule has been retired, so nothing
    # legitimate is tracked at this path any more and a single file is already
    # leakage. The previous `-gt 1` let exactly one private file through this check —
    # it was the separate gitlink-mode check that happened to catch that case, so
    # tightening here is what keeps the guard able to fail now that mode check is gone.
    local file_count
    file_count=$(git ls-tree -r HEAD ai_drift_standalone 2>/dev/null | wc -l | tr -d ' ')

    if [[ "$file_count" -gt 0 ]]; then
        log_critical "Found $file_count tracked entrie(s) under ai_drift_standalone (expected: 0)"
        log_critical "This indicates AI Drift files are committed to public repo!"

        echo "Tracked entries in ai_drift_standalone:"
        git ls-tree -r HEAD ai_drift_standalone || true

        return 1
    fi

    log_info "ai_drift_standalone absent — no leakage"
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

    if [[ "$violations_found" -eq 0 ]]; then
        log_success ".gitmodules contains no security violations"
        return 0
    else
        return 1
    fi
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
    local total_checks=2

    # Run all checks.
    # NOTE: use `checks_passed=$((checks_passed + 1))` instead of the
    # post-increment `((checks_passed++))`. Under `set -e`, the post-increment
    # expression evaluates to the PRE-increment value; when that value is 0
    # (the very first successful check), bash arithmetic returns a non-zero
    # exit status and `set -e` aborts the whole guard mid-run.
    if check_no_tracked_files; then
        checks_passed=$((checks_passed + 1))
    fi

    if check_gitmodules_security; then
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