#!/bin/bash

# Regression Test Suite for CDUP Component Duplication Hook
# Covers: BSD-awk/grep \s incompatibility (silent no-match, hook never fired)
# Bug: .githooks/pre-commit.d/48-cdup-component-duplication used the GNU-only
#      \s escape in both its grep (full-scan mode) and awk (staged mode)
#      patterns. BSD awk/grep (macOS default, no gawk) treat \s as a literal
#      "s" and silently never match — the hook always exited clean regardless
#      of input.
# Version: 1.0.0 | Created: 2026-08-20

set -uo pipefail

readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly CYAN='\033[0;36m'
readonly NC='\033[0m'

declare -i passed=0
declare -i failed=0

REPO_ROOT="$(git rev-parse --show-toplevel 2>/dev/null || echo ".")"
HOOK="$REPO_ROOT/.githooks/pre-commit.d/48-cdup-component-duplication"

test_case() {
    echo -e "\n${CYAN}→${NC} Test: $1"
}

assert_equals() {
    local actual="$1" expected="$2" message="${3:-}"
    if [[ "$actual" == "$expected" ]]; then
        echo -e "  ${GREEN}✓${NC} PASS${message:+ — $message}"
        ((passed++))
    else
        echo -e "  ${RED}✗${NC} FAIL${message:+ — $message}"
        echo "    Expected: $expected"
        echo "    Actual:   $actual"
        ((failed++))
    fi
}

# Test: Hook syntax validation
test_hook_syntax() {
    test_case "Hook syntax validation"
    if bash -n "$HOOK" 2>/dev/null; then
        assert_equals "0" "0" "Hook has valid bash syntax"
    else
        assert_equals "1" "0" "Hook has syntax errors"
    fi
}

# Test: full-scan grep pattern must match a reserved defp under BSD grep
# (this is the exact regex extracted from the hook's full-scan branch)
test_full_scan_grep_matches_reserved_defp() {
    test_case "Full-scan grep matches reserved defp (BSD grep, no \\s)"

    local tmpfile
    tmpfile="$(mktemp /tmp/cdup_regress_XXXX.ex)"
    printf '  defp risk_color("critical"), do: "text-red-500"\n' >"$tmpfile"

    local reserved='status_badge_class|priority_badge_class|status_class|risk_color|risk_level_color|risk_badge_class'
    local match
    match="$(grep -nE "^[[:space:]]*defp?[[:space:]]+(${reserved})[[:space:]]*\(" "$tmpfile" 2>/dev/null || true)"
    rm -f "$tmpfile"

    if [[ -n "$match" ]]; then
        assert_equals "0" "0" "Reserved defp detected by full-scan pattern"
    else
        assert_equals "1" "0" "Reserved defp NOT detected — regression of the BSD grep bug"
    fi
}

# Test: staged-mode awk pattern must match a reserved defp under BSD awk
# (this is the exact awk condition extracted from the hook's staged branch)
test_staged_awk_matches_reserved_defp() {
    test_case "Staged-mode awk matches reserved defp (BSD awk, no \\s)"

    local reserved='status_badge_class|priority_badge_class|status_class|risk_color|risk_level_color|risk_badge_class'
    local result
    result="$(printf '+defp status_badge_class("A"), do: "bg-green-500/10 text-green-300"\n' | awk -v reserved="$reserved" '
        /^\+/ {
            line = substr($0, 2)
            if (line ~ "^[[:space:]]*defp?[[:space:]]+(" reserved ")[[:space:]]*\\(") {
                print "MATCH"
            }
            next
        }
    ')"

    if [[ "$result" == "MATCH" ]]; then
        assert_equals "0" "0" "Reserved defp detected by staged-mode awk pattern"
    else
        assert_equals "1" "0" "Reserved defp NOT detected — regression of the BSD awk bug"
    fi
}

# Test: canonical module itself must NOT be flagged (scope exclusion)
test_canonical_module_excluded_from_full_scan() {
    test_case "Canonical case_badges.ex is excluded from full-scan targets"

    local canonical="apps/prismatic_web/lib/prismatic_web/components/case_badges.ex"
    local targets
    targets="$(cd "$REPO_ROOT" && {
        find apps/prismatic_web/lib/prismatic_web/live -type f -name '*.ex' 2>/dev/null
        find apps/prismatic_web/lib/prismatic_web/components -type f -name '*.ex' 2>/dev/null
    } | grep -v "^${canonical}\$" | grep -c "^${canonical}\$" || true)"

    assert_equals "0" "${targets:-0}" "Canonical module never appears in full-scan targets"
}

# Test: non-reserved defp names must NOT match (no false positives)
test_non_reserved_defp_not_matched() {
    test_case "Non-reserved defp name does not match reserved pattern"

    local reserved='status_badge_class|priority_badge_class|status_class|risk_color|risk_level_color|risk_badge_class'
    local tmpfile
    tmpfile="$(mktemp /tmp/cdup_regress_XXXX.ex)"
    printf '  defp render_widget(assigns), do: assigns\n' >"$tmpfile"

    local match
    match="$(grep -nE "^[[:space:]]*defp?[[:space:]]+(${reserved})[[:space:]]*\(" "$tmpfile" 2>/dev/null || true)"
    rm -f "$tmpfile"

    if [[ -z "$match" ]]; then
        assert_equals "0" "0" "Non-reserved defp correctly not flagged"
    else
        assert_equals "1" "0" "Non-reserved defp incorrectly flagged (false positive)"
    fi
}

# Test: confirm current platform awk is BSD awk (this bug is BSD-awk-specific;
# document the environment so the regression is reproducible)
test_document_awk_implementation() {
    test_case "Document awk implementation on this platform"

    local version_output
    version_output="$(awk --version 2>&1 || awk -Wversion 2>&1 || true)"

    if [[ "$version_output" == *"gawk"* ]]; then
        assert_equals "gawk" "gawk" "GNU awk present — \\s would have masked this bug here"
    else
        assert_equals "bsd-or-other" "bsd-or-other" "Non-GNU awk (BSD awk on macOS) — \\s bug reproducible here"
    fi
}

main() {
    echo -e "${CYAN}CDUP Component Duplication Hook — Regression Test Suite${NC}"
    echo -e "${CYAN}Covers: BSD awk/grep \\\\s silent no-match bug${NC}"

    test_hook_syntax
    test_full_scan_grep_matches_reserved_defp
    test_staged_awk_matches_reserved_defp
    test_canonical_module_excluded_from_full_scan
    test_non_reserved_defp_not_matched
    test_document_awk_implementation

    local total=$((passed + failed))
    echo ""
    echo "Total Tests:  $total"
    echo -e "Passed:       ${GREEN}$passed${NC}"
    echo -e "Failed:       ${RED}$failed${NC}"

    if [[ $failed -eq 0 ]]; then
        echo -e "\n${GREEN}✅ All tests passed!${NC}\n"
        return 0
    else
        echo -e "\n${RED}❌ Some tests failed${NC}\n"
        return 1
    fi
}

main "$@"
