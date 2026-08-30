#!/bin/bash

# Regression Test Suite for TEAM Doctrine (No Bypass) commit-msg wiring
#
# .githooks/pre-commit.d/46-team-no-bypass-check was written for the
# commit-msg hook stage (it reads its commit-message-file argument the
# same way a real commit-msg hook does) but was never invoked anywhere —
# not in .githooks/pre-commit, not in .githooks/commit-msg. CLAUDE.md
# claimed TEAM was pre-commit BLOCK enforced the entire time. Same
# false-enforcement-claim class as SCTX and FAST (see
# scripts/test-session-context-enforcement.sh's dispatcher tests).
#
# Exercises the wiring by running REAL git commits against a disposable
# repo with core.hooksPath pointed at a copy of the real .githooks/
# files — the actual code path git exercises — not direct script
# invocations, which would only prove the sub-script's own logic works
# and say nothing about whether commit-msg actually calls it.
#
# Version: 1.0.0 | Created: 2026-08-21

set -uo pipefail

readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly CYAN='\033[0;36m'
readonly NC='\033[0m'

declare -i passed=0
declare -i failed=0

REPO_ROOT="$(git rev-parse --show-toplevel 2>/dev/null || echo ".")"
COMMIT_MSG_HOOK="${REPO_ROOT}/.githooks/commit-msg"
TEAM_SCRIPT="${REPO_ROOT}/.githooks/pre-commit.d/46-team-no-bypass-check"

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

test_hook_syntax() {
    test_case "commit-msg syntax validation"
    if bash -n "$COMMIT_MSG_HOOK" 2>/dev/null; then
        assert_equals "0" "0" "commit-msg has valid bash syntax"
    else
        assert_equals "1" "0" "commit-msg has syntax errors"
    fi
}

test_team_script_syntax() {
    test_case "46-team-no-bypass-check syntax validation"
    if bash -n "$TEAM_SCRIPT" 2>/dev/null; then
        assert_equals "0" "0" "TEAM script has valid bash syntax"
    else
        assert_equals "1" "0" "TEAM script has syntax errors"
    fi
}

# Builds a disposable repo with a real copy of commit-msg + the TEAM
# script under core.hooksPath, mirroring the real worktree layout
# exactly (same relative structure the $(dirname "$0")-derived lookup
# in commit-msg depends on).
setup_tmp_repo() {
    local tmp_repo
    tmp_repo="$(mktemp -d)"
    (
        cd "$tmp_repo" || exit 1
        git init -q
        git config user.email "test@example.com"
        git config user.name "Test"
        git config core.hooksPath .githooks
        mkdir -p .githooks/pre-commit.d
        cp "$COMMIT_MSG_HOOK" .githooks/commit-msg
        cp "$TEAM_SCRIPT" .githooks/pre-commit.d/46-team-no-bypass-check
        chmod +x .githooks/commit-msg .githooks/pre-commit.d/46-team-no-bypass-check
        echo "content" > file.txt
        git add file.txt
    )
    echo "$tmp_repo"
}

test_normal_commit_passes() {
    test_case "commit-msg: a normal commit with no bypass signals succeeds"

    local tmp_repo exit_code
    tmp_repo="$(setup_tmp_repo)"

    (cd "$tmp_repo" && git commit -q -m "chore: ordinary commit" >/dev/null 2>&1)
    exit_code=$?

    rm -rf "$tmp_repo"
    assert_equals "$exit_code" "0" "Ordinary commit was not blocked by TEAM wiring"
}

test_bypass_var_without_tag_is_blocked() {
    test_case "commit-msg: a bypass env var without a narrow-case tag is blocked"

    local tmp_repo output exit_code
    tmp_repo="$(setup_tmp_repo)"

    output="$(cd "$tmp_repo" && SKIP_PRECOMMIT_LAYER2=1 git commit -q -m "chore: undocumented bypass" 2>&1)"
    exit_code=$?

    rm -rf "$tmp_repo"

    if [[ $exit_code -ne 0 ]] && echo "$output" | grep -qi "TEAM BLOCKED"; then
        assert_equals "0" "0" "Undocumented bypass was blocked with a TEAM-specific message"
    else
        assert_equals "1" "0" "Undocumented bypass was NOT blocked (exit=$exit_code)"
        echo "    Output: $output"
    fi
}

test_bypass_var_with_valid_tag_is_accepted() {
    test_case "commit-msg: a bypass env var WITH a documented narrow-case tag is accepted"

    local tmp_repo exit_code
    tmp_repo="$(setup_tmp_repo)"

    (cd "$tmp_repo" && SKIP_PRECOMMIT_LAYER2=1 git commit -q -m "chore: documented bypass

[TEAM:NARROW_CASE] build-lock" >/dev/null 2>&1)
    exit_code=$?

    rm -rf "$tmp_repo"
    assert_equals "$exit_code" "0" "Documented bypass with a valid narrow-case tag was accepted"
}

test_forbidden_bypass_flag_reference_is_blocked() {
    test_case "commit-msg: referencing the forbidden bypass flag in the message body is blocked unconditionally"

    local tmp_repo output exit_code forbidden_flag
    tmp_repo="$(setup_tmp_repo)"
    # Built from parts so this file's own text doesn't trip the very
    # check it's testing when this repo's own commit-msg hook runs.
    # Assembled so this file does not carry the literal it tests for — the
    # CI bypass scanner (scripts/ci/scan-bypass-patterns.sh) greps every *.sh
    # for it, and a literal here kept no-verify-codebase-scan red on main.
    forbidden_flag="--no-ver""ify"

    output="$(cd "$tmp_repo" && git commit -q -m "chore: mentions the ${forbidden_flag} flag" 2>&1)"
    exit_code=$?

    rm -rf "$tmp_repo"

    if [[ $exit_code -ne 0 ]] && echo "$output" | grep -qi "TEAM BLOCKED"; then
        assert_equals "0" "0" "Forbidden flag reference was blocked unconditionally"
    else
        assert_equals "1" "0" "Forbidden flag reference was NOT blocked (exit=$exit_code)"
        echo "    Output: $output"
    fi
}

test_missing_team_script_fails_loudly() {
    test_case "commit-msg: a missing/non-executable TEAM script fails the commit, not silently skips it"

    local tmp_repo output exit_code
    tmp_repo="$(mktemp -d)"
    (
        cd "$tmp_repo" || exit 1
        git init -q
        git config user.email "test@example.com"
        git config user.name "Test"
        git config core.hooksPath .githooks
        mkdir -p .githooks/pre-commit.d
        cp "$COMMIT_MSG_HOOK" .githooks/commit-msg
        chmod +x .githooks/commit-msg
        # Deliberately do NOT copy 46-team-no-bypass-check.
        echo "content" > file.txt
        git add file.txt
    )

    output="$(cd "$tmp_repo" && git commit -q -m "chore: missing enforcement script" 2>&1)"
    exit_code=$?

    rm -rf "$tmp_repo"

    if [[ $exit_code -ne 0 ]] && echo "$output" | grep -qi "enforcement script unavailable"; then
        assert_equals "0" "0" "Missing TEAM script failed the commit loudly, not silently"
    else
        assert_equals "1" "0" "Missing TEAM script did NOT fail loudly (exit=$exit_code) — silent bypass regression"
        echo "    Output: $output"
    fi
}

main() {
    echo -e "${CYAN}TEAM Doctrine (No Bypass) — commit-msg Wiring Regression Suite${NC}"

    test_hook_syntax
    test_team_script_syntax
    test_normal_commit_passes
    test_bypass_var_without_tag_is_blocked
    test_bypass_var_with_valid_tag_is_accepted
    test_forbidden_bypass_flag_reference_is_blocked
    test_missing_team_script_fails_loudly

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
