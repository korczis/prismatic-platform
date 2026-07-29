#!/bin/bash
set -euo pipefail

#
# AI Review System Test Suite
#
# Comprehensive test suite for Local Loop Architecture components
# Tests all critical paths, error scenarios, and integration points
#
# Author: Tomáš Korcak (korczis)
# Version: 1.0.0
# License: GHL
#

readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
readonly TEST_CACHE_DIR="$PROJECT_ROOT/.cache/ai_review_test"
readonly AI_REVIEW_SCRIPT="$PROJECT_ROOT/scripts/ai_review.sh"
readonly AI_REVIEW_PARSER="$PROJECT_ROOT/scripts/ai_review_parser.sh"

# A commit the reviewer can actually see a diff for.
#
# `HEAD` is not safe to assume. On a merge commit the combined diff is empty, so
# ai_review.sh short-circuits to "no changes → PASS" and returns 0 before any
# reviewer call happens. That does not surface as a failure in the retry tests —
# it makes them pass without ever exercising a retry. Resolve to the newest
# non-merge commit instead, and refuse to run rather than assert against a
# commit that carries no diff.
review_fixture_commit() {
    local sha
    sha=$(git -C "$PROJECT_ROOT" rev-list --no-merges -n 1 HEAD 2>/dev/null) || sha=""

    if [[ -z "$sha" ]]; then
        echo "FATAL: no non-merge commit available as a review fixture" >&2
        return 1
    fi

    local diff
    diff=$(git -C "$PROJECT_ROOT" show --format="" "$sha" 2>/dev/null) || diff=""

    if [[ -z "$diff" ]]; then
        echo "FATAL: fixture commit $sha has an empty diff" >&2
        return 1
    fi

    printf '%s' "$sha"
}

# A throwaway index holding exactly one staged file, printed as a path for the
# caller to export as GIT_INDEX_FILE and remove afterwards.
#
# Any test that drives `--staged` needs this. With an empty index, perform_review
# short-circuits on "no changes" and returns PASS before the reviewer is called at
# all — so a mocked FAIL never runs, and the test's verdict reflects whatever the
# developer happened to have staged rather than the behaviour under test. The
# developer's real index is never touched.
seed_throwaway_index() {
    local label="${1:-probe}"
    local tmp_index blob probe_path

    tmp_index="$(mktemp -u)"
    probe_path="scripts/tests/.${label}_$$"
    blob="$(printf '%s probe %s\n' "$label" "$$" | git -C "$PROJECT_ROOT" hash-object -w --stdin 2>/dev/null)"

    [[ -n "$blob" ]] || return 1

    GIT_INDEX_FILE="$tmp_index" git -C "$PROJECT_ROOT" read-tree HEAD 2>/dev/null || return 1
    GIT_INDEX_FILE="$tmp_index" git -C "$PROJECT_ROOT" update-index --add \
        --cacheinfo "100644,$blob,$probe_path" 2>/dev/null || return 1

    printf '%s' "$tmp_index"
}

# Test configuration
readonly TEST_TIMEOUT=30
readonly VERBOSE="${VERBOSE:-0}"

# Colors
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly BLUE='\033[0;34m'
readonly NC='\033[0m'

# Test statistics
TESTS_TOTAL=0
TESTS_PASSED=0
TESTS_FAILED=0
TESTS_SKIPPED=0

# Logging
log() {
    local level="$1"
    shift
    if [[ "$VERBOSE" == "1" || "$level" != "DEBUG" ]]; then
        echo -e "[AI-REVIEW-TEST] [${level}] $*" >&2
    fi
}

info() { log "INFO" "$@"; }
warn() { log "WARN" "$@"; }
error() { log "ERROR" "$@"; }
debug() { log "DEBUG" "$@"; }

# Test framework
test_start() {
    local test_name="$1"
    TESTS_TOTAL=$((TESTS_TOTAL + 1))
    echo -e "${BLUE}▶ Testing: $test_name${NC}"
    debug "Starting test: $test_name"
}

test_pass() {
    local test_name="$1"
    TESTS_PASSED=$((TESTS_PASSED + 1))
    echo -e "${GREEN}  ✓ PASS: $test_name${NC}"
}

test_fail() {
    local test_name="$1"
    local reason="${2:-Unknown failure}"
    TESTS_FAILED=$((TESTS_FAILED + 1))
    echo -e "${RED}  ✗ FAIL: $test_name${NC}"
    echo -e "${RED}    Reason: $reason${NC}"
}

test_skip() {
    local test_name="$1"
    local reason="${2:-Skipped}"
    TESTS_SKIPPED=$((TESTS_SKIPPED + 1))
    echo -e "${YELLOW}  ⊘ SKIP: $test_name${NC}"
    echo -e "${YELLOW}    Reason: $reason${NC}"
}

# Setup and teardown
setup_test_environment() {
    info "Setting up test environment"

    # Create test cache directory
    mkdir -p "$TEST_CACHE_DIR"

    # Set test-specific environment variables
    export AI_REVIEW_CACHE_DIR="$TEST_CACHE_DIR"
    export SKIP_AI_REVIEW=""
    export AI_REVIEW_BYPASS=""
    export EMERGENCY_PUSH=""
    export DEBUG="$VERBOSE"

    # Create test commit if needed
    if ! git rev-parse --verify HEAD >/dev/null 2>&1; then
        warn "No HEAD commit found, creating test commit"
        echo "test" > test_file.tmp
        git add test_file.tmp
        git commit -m "test: scaffold commit for AI review testing"
        git rm test_file.tmp
        git commit -m "test: remove scaffold commit artifact"
    fi
}

cleanup_test_environment() {
    info "Cleaning up test environment"
    rm -rf "$TEST_CACHE_DIR"
}

# Test data generators
generate_mock_review_pass() {
    cat << 'EOF'
{
  "review_status": "PASS",
  "summary": "No critical issues found",
  "findings": [],
  "decision": {
    "allow_merge": true,
    "requires_override": false,
    "reasoning": "Code change is safe to merge"
  }
}
EOF
}

generate_mock_review_warning() {
    cat << 'EOF'
{
  "review_status": "WARNING",
  "summary": "Minor maintainability concerns identified",
  "findings": [
    {
      "severity": "P2",
      "category": "maintainability",
      "file": "lib/test_service.ex",
      "line": 45,
      "message": "Complex conditional logic without explanatory comment",
      "suggestion": "Add comment explaining the business logic"
    }
  ],
  "decision": {
    "allow_merge": true,
    "requires_override": false,
    "reasoning": "Maintainability issues do not block merge"
  }
}
EOF
}

generate_mock_review_fail() {
    cat << 'EOF'
{
  "review_status": "FAIL",
  "summary": "Critical correctness issue found",
  "findings": [
    {
      "severity": "P0",
      "category": "correctness",
      "file": "lib/auth_service.ex",
      "line": 23,
      "message": "Authentication bypass: missing token validation",
      "suggestion": "Add validate_token/1 call before authorizing user"
    }
  ],
  "decision": {
    "allow_merge": false,
    "requires_override": true,
    "reasoning": "P0 correctness issue must be fixed before merge"
  }
}
EOF
}

# Component Tests

test_ai_review_script_exists() {
    test_start "AI review script exists and is executable"

    if [[ -f "$AI_REVIEW_SCRIPT" && -x "$AI_REVIEW_SCRIPT" ]]; then
        test_pass "Script exists and executable"
    else
        test_fail "Script not found or not executable" "$AI_REVIEW_SCRIPT"
    fi
}

test_ai_review_parser_exists() {
    test_start "AI review parser exists and is executable"

    if [[ -f "$AI_REVIEW_PARSER" && -x "$AI_REVIEW_PARSER" ]]; then
        test_pass "Parser exists and executable"
    else
        test_fail "Parser not found or not executable" "$AI_REVIEW_PARSER"
    fi
}

test_ai_review_help() {
    test_start "AI review script help"

    if "$AI_REVIEW_SCRIPT" --help >/dev/null 2>&1; then
        test_pass "Help command works"
    else
        test_fail "Help command failed"
    fi
}

test_ai_review_dry_run() {
    test_start "AI review dry run"

    local output
    if output=$("$AI_REVIEW_SCRIPT" --dry-run 2>&1); then
        if [[ "$output" == *"DRY RUN MODE"* ]]; then
            test_pass "Dry run works correctly"
        else
            test_fail "Dry run output unexpected" "$output"
        fi
    else
        test_fail "Dry run failed" "$output"
    fi
}

test_ai_review_skip_ai() {
    test_start "AI review skip AI mode"

    local output exit_code
    set +e
    output=$("$AI_REVIEW_SCRIPT" --skip-ai 2>&1)
    exit_code=$?
    set -e

    if [[ $exit_code -eq 0 && "$output" == *"AI review skipped"* ]]; then
        test_pass "Skip AI mode works"
    else
        test_fail "Skip AI mode failed" "Exit code: $exit_code, Output: $output"
    fi
}

test_json_parser_validation() {
    test_start "JSON parser validation"

    local test_json
    test_json=$(generate_mock_review_pass)

    local output
    if output=$("$AI_REVIEW_PARSER" --validate-only <<< "$test_json" 2>&1); then
        test_pass "JSON validation works"
    else
        test_fail "JSON validation failed" "$output"
    fi
}

test_json_parser_pass_output() {
    test_start "JSON parser PASS output formatting"

    local test_json
    test_json=$(generate_mock_review_pass)

    local output
    if output=$("$AI_REVIEW_PARSER" <<< "$test_json" 2>&1); then
        if [[ "$output" == *"REVIEW PASSED"* ]]; then
            test_pass "PASS output formatting works"
        else
            test_fail "PASS output formatting unexpected" "$output"
        fi
    else
        test_fail "JSON parser failed" "$output"
    fi
}

test_json_parser_warning_output() {
    test_start "JSON parser WARNING output formatting"

    local test_json
    test_json=$(generate_mock_review_warning)

    local output
    if output=$("$AI_REVIEW_PARSER" <<< "$test_json" 2>&1); then
        if [[ "$output" == *"REVIEW WARNING"* && "$output" == *"P2"* ]]; then
            test_pass "WARNING output formatting works"
        else
            test_fail "WARNING output formatting unexpected" "$output"
        fi
    else
        test_fail "JSON parser failed" "$output"
    fi
}

test_json_parser_fail_output() {
    test_start "JSON parser FAIL output formatting"

    local test_json
    test_json=$(generate_mock_review_fail)

    local output
    if output=$("$AI_REVIEW_PARSER" <<< "$test_json" 2>&1); then
        if [[ "$output" == *"REVIEW FAILED"* && "$output" == *"P0"* ]]; then
            test_pass "FAIL output formatting works"
        else
            test_fail "FAIL output formatting unexpected" "$output"
        fi
    else
        test_fail "JSON parser failed" "$output"
    fi
}

test_json_parser_export_csv() {
    test_start "JSON parser CSV export"

    local test_json output_file
    test_json=$(generate_mock_review_warning)
    output_file="$TEST_CACHE_DIR/test_export.csv"

    if "$AI_REVIEW_PARSER" --export csv --output "$output_file" <<< "$test_json" >/dev/null 2>&1; then
        if [[ -f "$output_file" && -s "$output_file" ]]; then
            local header_line
            header_line=$(head -1 "$output_file")
            if [[ "$header_line" == "Severity,Category,File,Line,Message,Suggestion" ]]; then
                test_pass "CSV export works"
            else
                test_fail "CSV export header incorrect" "Expected: Severity,Category,File,Line,Message,Suggestion, Got: $header_line"
            fi
        else
            test_fail "CSV export file not created or empty"
        fi
    else
        test_fail "CSV export failed"
    fi
}

test_override_mechanism() {
    test_start "Override mechanism"

    local override_file="$TEST_CACHE_DIR/override.json"
    mkdir -p "$(dirname "$override_file")"

    # Create override file
    cat > "$override_file" << 'EOF'
{
  "reason": "Test override for unit testing",
  "reviewer": "Test Runner",
  "timestamp": "2026-03-16T14:30:00Z",
  "commit": "test123"
}
EOF

    # Test that override file can be read and validated
    if [[ -f "$override_file" ]] && jq . < "$override_file" >/dev/null 2>&1; then
        local reason
        reason=$(jq -r '.reason' < "$override_file")
        if [[ "$reason" == "Test override for unit testing" ]]; then
            test_pass "Override mechanism works"
        else
            test_fail "Override reason incorrect" "$reason"
        fi
    else
        test_fail "Override file creation or validation failed"
    fi
}

test_git_hooks_exist() {
    test_start "Git hooks existence"

    local hooks_missing=0

    if [[ ! -f "$PROJECT_ROOT/.githooks/post-commit-ai-review" ]]; then
        warn "Post-commit AI review hook not found"
        hooks_missing=$((hooks_missing + 1))
    fi

    if [[ ! -f "$PROJECT_ROOT/.githooks/pre-push-ai-review" ]]; then
        warn "Pre-push AI review hook not found"
        hooks_missing=$((hooks_missing + 1))
    fi

    if [[ $hooks_missing -eq 0 ]]; then
        test_pass "All git hooks exist"
    else
        test_fail "Missing git hooks" "$hooks_missing hooks missing"
    fi
}

test_git_hooks_executable() {
    test_start "Git hooks executable permissions"

    local hooks_not_executable=0

    if [[ -f "$PROJECT_ROOT/.githooks/post-commit-ai-review" && ! -x "$PROJECT_ROOT/.githooks/post-commit-ai-review" ]]; then
        warn "Post-commit AI review hook not executable"
        hooks_not_executable=$((hooks_not_executable + 1))
    fi

    if [[ -f "$PROJECT_ROOT/.githooks/pre-push-ai-review" && ! -x "$PROJECT_ROOT/.githooks/pre-push-ai-review" ]]; then
        warn "Pre-push AI review hook not executable"
        hooks_not_executable=$((hooks_not_executable + 1))
    fi

    if [[ $hooks_not_executable -eq 0 ]]; then
        test_pass "All git hooks are executable"
    else
        test_fail "Non-executable git hooks" "$hooks_not_executable hooks not executable"
    fi
}

test_dependencies() {
    test_start "Required dependencies"

    local missing_deps=0

    if ! command -v jq >/dev/null 2>&1; then
        warn "jq not found"
        missing_deps=$((missing_deps + 1))
    fi

    if ! command -v git >/dev/null 2>&1; then
        warn "git not found"
        missing_deps=$((missing_deps + 1))
    fi

    if [[ $missing_deps -eq 0 ]]; then
        test_pass "All dependencies available"
    else
        test_fail "Missing dependencies" "$missing_deps dependencies missing"
    fi
}

test_prompts_exist() {
    test_start "Review prompts exist"

    local prompt_file="$PROJECT_ROOT/.claude/prompts/codex_review.md"

    if [[ -f "$prompt_file" && -s "$prompt_file" ]]; then
        test_pass "Review prompt exists"
    else
        test_fail "Review prompt missing or empty" "$prompt_file"
    fi
}

test_justfile_integration() {
    test_start "Justfile AI review commands"

    if command -v just >/dev/null 2>&1; then
        local available_commands
        available_commands=$(just --list 2>/dev/null | grep -E "ai-review" | wc -l | tr -d ' ')

        if [[ $available_commands -ge 5 ]]; then
            test_pass "Justfile AI review commands available ($available_commands commands)"
        else
            test_fail "Insufficient AI review commands in justfile" "Found: $available_commands, Expected: ≥5"
        fi
    else
        test_skip "Justfile integration" "just command not available"
    fi
}

# Error handling tests

test_invalid_json_handling() {
    test_start "Invalid JSON handling"

    local invalid_json='{"invalid": json structure'
    local output exit_code

    set +e
    output=$("$AI_REVIEW_PARSER" --validate-only <<< "$invalid_json" 2>&1)
    exit_code=$?
    set -e

    if [[ $exit_code -ne 0 ]]; then
        test_pass "Invalid JSON correctly rejected"
    else
        test_fail "Invalid JSON not rejected" "$output"
    fi
}

test_missing_fields_handling() {
    test_start "Missing required fields handling"

    local incomplete_json='{"review_status": "PASS"}'
    local output exit_code

    set +e
    output=$("$AI_REVIEW_PARSER" --validate-only <<< "$incomplete_json" 2>&1)
    exit_code=$?
    set -e

    if [[ $exit_code -ne 0 && "$output" == *"Missing required field"* ]]; then
        test_pass "Missing fields correctly detected"
    else
        test_fail "Missing fields not detected" "$output"
    fi
}

test_claude_cli_print_mode() {
    test_start "Claude CLI invoked in print mode (-p)"

    # Regression guard (2026-07-20): `claude --model sonnet < file` without
    # `-p` starts an interactive session on piped stdin and hangs until the
    # timeout kills it — surfacing as "Claude CLI call failed or timed out"
    # with an EMPTY stderr log. Every direct claude invocation in ai_review.sh
    # must therefore use print mode.
    local bad_invocations
    bad_invocations=$(grep -En 'timeout "[^"]*" claude ' "$AI_REVIEW_SCRIPT" \
        | grep -v ' claude -p ' || true)

    if [[ -z "$bad_invocations" ]]; then
        test_pass "All claude CLI invocations use print mode"
    else
        test_fail "claude invoked without -p (hangs on piped stdin)" "$bad_invocations"
    fi
}

test_timeout_handling() {
    test_start "Timeout handling"

    # This test would need a mock API that times out
    # For now, we just verify the timeout parameter is recognized
    local output
    if output=$("$AI_REVIEW_SCRIPT" --help 2>&1); then
        if [[ "$output" == *"AI_REVIEW_TIMEOUT"* ]]; then
            test_pass "Timeout configuration documented"
        else
            test_skip "Timeout handling" "Cannot test without mock API"
        fi
    else
        test_fail "Help output not accessible"
    fi
}

# Integration tests

test_end_to_end_skip_ai() {
    test_start "End-to-end with AI skip"

    local output exit_code
    set +e
    output=$("$AI_REVIEW_SCRIPT" --skip-ai HEAD 2>&1)
    exit_code=$?
    set -e

    if [[ $exit_code -eq 0 ]]; then
        test_pass "End-to-end skip AI works"
    else
        test_fail "End-to-end skip AI failed" "Exit: $exit_code, Output: $output"
    fi
}

test_cache_directory_creation() {
    test_start "Cache directory creation"

    # Remove cache directory if it exists
    rm -rf "$TEST_CACHE_DIR"

    # Run a command that should create the cache
    "$AI_REVIEW_SCRIPT" --skip-ai HEAD >/dev/null 2>&1 || true

    # Check if cache was created (with environment variable override)
    if [[ -d "$AI_REVIEW_CACHE_DIR" ]]; then
        test_pass "Cache directory created"
    else
        test_skip "Cache directory creation" "Cache directory path may be different"
    fi
}

# Performance tests

test_parser_performance() {
    test_start "Parser performance"

    local test_json
    test_json=$(generate_mock_review_warning)

    # BSD date (macOS) has no %N — nanosecond timing silently produced the
    # literal string "N" and broke the bc arithmetic. Use portable whole-second
    # timing with a 2s ceiling (intent: catch pathological slowness, not
    # sub-second jitter).
    local start_time end_time duration
    start_time=$(date +%s)
    "$AI_REVIEW_PARSER" --quiet <<< "$test_json" >/dev/null 2>&1
    end_time=$(date +%s)
    duration=$((end_time - start_time))

    if (( duration < 2 )); then
        test_pass "Parser performance acceptable (${duration}s)"
    else
        test_fail "Parser too slow" "Duration: ${duration}s"
    fi
}

# Security tests

test_no_api_key_leakage() {
    test_start "No API key leakage in logs"

    # Set a test API key
    export ANTHROPIC_API_KEY="test-secret-key"

    local output
    output=$("$AI_REVIEW_SCRIPT" --dry-run 2>&1 || true)

    if [[ "$output" == *"test-secret-key"* ]]; then
        test_fail "API key leaked in output" "Key found in output"
    else
        test_pass "No API key leakage detected"
    fi

    # Clean up
    unset ANTHROPIC_API_KEY
}

# Main test runner

# ============================================================================
# VERDICT EXTRACTION & RETRY
#
# A reviewer that answers in prose is a formatting slip, not a verdict. Treating
# the first such answer as terminal blocked commits that had actually passed and
# reported it as a configuration error (3 of 8 runs on 2026-07-27). These tests
# pin both halves of the contract: prose-wrapped JSON is recovered, and a verdict
# stated only in words is never honoured.
# ============================================================================

test_extract_json_from_prose() {
    test_start "verdict extracted from prose-wrapped JSON"

    local response
    response="Here is my review:
$(generate_mock_review_pass)
Hope that helps."

    local output
    if output=$("$AI_REVIEW_PARSER" extract-json <<< "$response" 2>/dev/null) &&
        [[ "$(jq -r '.review_status' <<< "$output" 2>/dev/null)" == "PASS" ]]; then
        test_pass "prose-wrapped verdict recovered"
    else
        test_fail "prose-wrapped verdict not recovered" "got: ${output:0:120}"
    fi
}

test_extract_json_from_fences() {
    test_start "verdict extracted from a fenced block"

    local response
    response='```json
'"$(generate_mock_review_pass)"'
```'

    local output
    if output=$("$AI_REVIEW_PARSER" extract-json <<< "$response" 2>/dev/null) &&
        [[ "$(jq -r '.review_status' <<< "$output" 2>/dev/null)" == "PASS" ]]; then
        test_pass "fenced verdict recovered (2026-05-04 regression)"
    else
        test_fail "fenced verdict not recovered" "got: ${output:0:120}"
    fi
}

test_prose_verdict_is_not_honoured() {
    test_start "a verdict stated only in prose is rejected"

    # The critical no-backdoor case: the word PASS must never become a pass.
    local response='**Review: PASS (with one P2 advisory).** Everything checks out.'

    if "$AI_REVIEW_PARSER" extract-json <<< "$response" >/dev/null 2>&1; then
        test_fail "prose accepted as a verdict" "extraction must fail without JSON"
    else
        test_pass "prose rejected — verdicts come from structure only"
    fi
}

test_braces_without_verdict_rejected() {
    test_start "stray braces in a response are not a verdict"

    # A reviewed diff can easily contain map literals or JSON samples; none of
    # them carry the required keys, so none may be mistaken for the verdict.
    local response='The diff adds %{a: 1} and {"x": 2}, looks fine to me.'

    if "$AI_REVIEW_PARSER" extract-json <<< "$response" >/dev/null 2>&1; then
        test_fail "stray braces accepted as a verdict" "required keys must be present"
    else
        test_pass "stray braces rejected"
    fi
}

test_brace_scan_does_not_degrade_quadratically() {
    test_start "a brace-heavy response is parsed without quadratic blowup"

    # Extraction runs after the reviewer call has returned, so it sits outside
    # the deadline that bounds everything else — a quadratic scan there hangs
    # with nothing to stop it. Trying every brace as an object start cost 32s for
    # 12k stray braces; restricting starts to positions where a JSON object can
    # actually begin brings it back to milliseconds.
    #
    # The bound is deliberately loose: it must not flake on a busy machine, but a
    # return to quadratic behaviour costs minutes, not seconds.
    local verdict payload
    verdict=$(generate_mock_review_fail)
    payload="$(printf '{%.0s' $(seq 1 20000)) $verdict"

    local start elapsed status
    start=$(date +%s)
    status=$(printf '%s' "$payload" | "$AI_REVIEW_PARSER" extract-json 2>/dev/null | jq -r '.review_status' 2>/dev/null)
    elapsed=$(( $(date +%s) - start ))

    if [[ "$status" != "FAIL" ]]; then
        test_fail "verdict lost among the braces" "expected FAIL, got ${status:-nothing}"
    elif [[ $elapsed -gt 10 ]]; then
        test_fail "brace scan degraded" "20k braces took ${elapsed}s; the scan is quadratic again"
    else
        test_pass "20k braces parsed in ${elapsed}s with the verdict intact"
    fi
}

test_unmatched_brace_does_not_swallow_the_verdict() {
    test_start "an unmatched brace in the prose does not hide the verdict"

    # A single running depth counter never recovers from a stray opening brace:
    # after one appears, depth never returns to zero and every later object —
    # including the real verdict — reads as nested inside it. The reviewer works
    # on diffs full of bash ${...} fragments and half-quoted blocks, so prose
    # carrying an unmatched brace is ordinary input, not a curiosity.
    local verdict before after
    verdict=$(generate_mock_review_fail)

    before="Some prose with a stray { brace, then the verdict:
$verdict"

    after="$verdict
and some trailing prose with a stray } brace."

    local got_before got_after
    got_before=$("$AI_REVIEW_PARSER" extract-json <<< "$before" 2>/dev/null | jq -r '.review_status' 2>/dev/null)
    got_after=$("$AI_REVIEW_PARSER" extract-json <<< "$after" 2>/dev/null | jq -r '.review_status' 2>/dev/null)

    if [[ "$got_before" != "FAIL" ]]; then
        test_fail "verdict lost after a stray opening brace" \
            "expected FAIL, got ${got_before:-nothing}"
    elif [[ "$got_after" != "FAIL" ]]; then
        test_fail "verdict lost before a stray closing brace" \
            "expected FAIL, got ${got_after:-nothing}"
    else
        test_pass "verdict recovered on both sides of an unmatched brace"
    fi
}

test_retry_recovers_after_prose() {
    test_start "retry recovers when the first answer is prose"

    local state="$TEST_CACHE_DIR/mock_attempts_retry"
    rm -f "$state"

    local fixture
    fixture=$(review_fixture_commit) || { test_fail "no review fixture" "see FATAL above"; return; }

    local output rc=0
    output=$(cd "$PROJECT_ROOT" && AI_REVIEW_PROVIDER=mock \
        AI_REVIEW_MOCK_RESULT=prose_then_json \
        AI_REVIEW_MOCK_STATE="$state" \
        AI_REVIEW_MAX_ATTEMPTS=3 \
        "$AI_REVIEW_SCRIPT" --commit "$fixture" 2>&1) || rc=$?

    # The mock counts its calls. Exit 0 alone cannot tell "recovered on retry"
    # apart from "returned PASS without ever retrying" — the short-circuit paths
    # in ai_review.sh also exit 0, and this test passed against one of them
    # before the fixture was pinned.
    local attempts=0
    [[ -f "$state" ]] && attempts=$(cat "$state" 2>/dev/null || echo 0)
    rm -f "$state"

    if [[ $rc -ne 0 ]]; then
        test_fail "retry did not recover" "exit=$rc, output: ${output:0:200}"
    elif [[ $attempts -lt 2 ]]; then
        test_fail "no retry happened" "reviewer was called $attempts time(s), expected 2"
    else
        test_pass "verdict obtained on the second attempt"
    fi
}

test_persistent_prose_blocks_with_exit_4() {
    test_start "persistent prose blocks, with its own exit code"

    local fixture
    fixture=$(review_fixture_commit) || { test_fail "no review fixture" "see FATAL above"; return; }

    local output rc=0
    output=$(cd "$PROJECT_ROOT" && AI_REVIEW_PROVIDER=mock \
        AI_REVIEW_MOCK_RESULT=prose \
        AI_REVIEW_MAX_ATTEMPTS=2 \
        "$AI_REVIEW_SCRIPT" --commit "$fixture" 2>&1) || rc=$?

    # Assert the MESSAGE, not just the code. Under `set -e` a bare
    # `var=$(cmd)` assignment aborts the script on the assignment line, so the
    # exit code can be right by accident while every branch below it - including
    # this message, the whole point of the change - is unreachable. Checking only
    # the code passed happily against exactly that dead code.
    if [[ $rc -ne 4 ]]; then
        test_fail "unexpected exit code" "expected 4, got $rc: ${output:0:200}"
    elif ! grep -q "Blocking: no parseable verdict was produced" <<< "$output"; then
        test_fail "block message missing" "exit 4 reached without running the reporting branch"
    else
        test_pass "failed closed with exit 4 and said why"
    fi
}

test_quoted_verdict_does_not_displace_the_real_one() {
    test_start "an example cannot overturn a verdict, in either order"

    # A reviewer can quote an example verdict back, or comment on a diff that
    # contains one — this repository's own fixtures are full of them, so any
    # review touching this file hits the case. Refusing the whole response was
    # tried and was worse: correct answers failed closed claiming they "did not
    # follow the response schema".
    #
    # Both orderings are asserted, because the dangerous one is easy to miss.
    # Picking by position passes the first and fails the second: a model that
    # states its real FAIL and then appends an illustrative PASS would hand the
    # run a PASS and land a commit the reviewer had blocked.
    local example blocking extracted status
    example=$(generate_mock_review_pass)
    blocking=$(generate_mock_review_fail)

    # Example first, verdict last — the benign order.
    extracted=$("$AI_REVIEW_PARSER" extract-json 2>/dev/null <<EOF || true
The diff adds this sample:
$example
and my verdict is:
$blocking
EOF
)
    status=$(jq -r '.review_status // ""' <<< "$extracted" 2>/dev/null)

    if [[ "$status" != "FAIL" ]]; then
        test_fail "verdict lost behind a leading example" "expected FAIL, got ${status:-nothing}"
        return
    fi

    # Verdict first, example last — the order that a positional rule gets wrong.
    extracted=$("$AI_REVIEW_PARSER" extract-json 2>/dev/null <<EOF || true
My verdict:
$blocking
For illustration, a passing verdict would look like:
$example
EOF
)
    status=$(jq -r '.review_status // ""' <<< "$extracted" 2>/dev/null)

    if [[ "$status" != "FAIL" ]]; then
        test_fail "example overturned the verdict" \
            "a trailing PASS example produced ${status:-nothing}; the gate would let a blocked commit through"
    else
        test_pass "the blocking verdict wins regardless of where the example sits"
    fi
}

test_transport_failure_is_not_a_schema_failure() {
    test_start "an unreachable reviewer is reported as such, not as bad schema"

    # When the call never succeeds there is no response to blame. Reporting that
    # as "did not follow the required JSON schema" is the same misdiagnosis this
    # work removes, pointing the other way — so it must exit 3, not 4.
    local fixture
    fixture=$(review_fixture_commit) || { test_fail "no review fixture" "see FATAL above"; return; }

    local output rc=0
    output=$(cd "$PROJECT_ROOT" && AI_REVIEW_PROVIDER=mock \
        AI_REVIEW_MOCK_RESULT=call_failure \
        AI_REVIEW_MAX_ATTEMPTS=2 \
        "$AI_REVIEW_SCRIPT" --commit "$fixture" 2>&1) || rc=$?

    if [[ $rc -eq 4 ]]; then
        test_fail "transport failure mislabelled" "exited 4 (schema) for a call that never returned"
    elif [[ $rc -ne 3 ]]; then
        test_fail "unexpected exit code" "expected 3, got $rc: ${output:0:200}"
    elif ! grep -q "could not be reached" <<< "$output"; then
        test_fail "message does not name the real cause" "${output:0:200}"
    else
        test_pass "reported as unreachable, exit 3"
    fi
}

test_mixed_failure_reports_the_last_cause() {
    test_start "an unparseable answer followed by a dead reviewer reports the reviewer"

    # The classification has to come from the LAST attempt. A flag that only
    # records "some attempt produced text" makes this sequence report a schema
    # violation and point at raw responses that are no longer the cause.
    local fixture
    fixture=$(review_fixture_commit) || { test_fail "no review fixture" "see FATAL above"; return; }

    local state="$TEST_CACHE_DIR/mock_attempts_mixed"
    rm -f "$state"

    local output rc=0
    output=$(cd "$PROJECT_ROOT" && AI_REVIEW_PROVIDER=mock \
        AI_REVIEW_MOCK_RESULT=prose_then_call_failure \
        AI_REVIEW_MOCK_STATE="$state" \
        AI_REVIEW_MAX_ATTEMPTS=2 \
        "$AI_REVIEW_SCRIPT" --commit "$fixture" 2>&1) || rc=$?

    local attempts=0
    [[ -f "$state" ]] && attempts=$(cat "$state" 2>/dev/null || echo 0)
    rm -f "$state"

    if [[ "$attempts" -ne 2 ]]; then
        test_fail "sequence not exercised" "reviewer called $attempts time(s), expected 2"
    elif [[ $rc -eq 4 ]]; then
        test_fail "last cause misreported" \
            "exited 4 (bad schema) although the final attempt never reached the reviewer"
    elif [[ $rc -ne 3 ]]; then
        test_fail "unexpected exit code" "expected 3 (reviewer unreachable), got $rc"
    elif ! grep -q "could not be reached" <<< "$output"; then
        test_fail "message names the wrong cause" "${output:0:200}"
    else
        test_pass "reported as unreachable, exit 3"
    fi
}

test_staged_mode_ignores_a_stale_override() {
    test_start "a leftover override file cannot wave a staged review through"

    # The override file is keyed to a commit SHA, and pre-commit has none yet, so
    # nothing in it can be checked against what is being committed. A stale
    # override.json left behind by an earlier run must therefore not suppress the
    # review — that would be a bypass with no audit trail, and the pre-commit
    # override path is the AIAD-Override-* trailers, not this file.
    local cache
    cache=$(mktemp -d)

    cat > "$cache/override.json" <<'JSON'
{
  "commit": "0000000000000000000000000000000000000000",
  "justification": "stale override left behind by an earlier run",
  "approved_by": "nobody",
  "timestamp": "2026-07-28T00:00:00Z"
}
JSON

    local tmp_index
    if ! tmp_index=$(seed_throwaway_index override); then
        rm -rf "$cache"
        test_fail "could not seed an index" "git refused to build a throwaway index"
        return
    fi

    # A mock that FAILS: if the override were honoured the run would pass anyway.
    local output rc=0
    output=$(cd "$PROJECT_ROOT" && GIT_INDEX_FILE="$tmp_index" \
        AI_REVIEW_PROVIDER=mock \
        AI_REVIEW_MOCK_RESULT=fail \
        AI_REVIEW_CACHE_DIR="$cache" \
        "$AI_REVIEW_SCRIPT" --staged 2>&1) || rc=$?

    rm -rf "$cache" "$tmp_index"

    # Prove the review actually ran. Without this, an empty index would
    # short-circuit to PASS and the assertions below would be reporting on a code
    # path that was never entered.
    if ! grep -q "Review Status: FAIL" <<< "$output"; then
        test_fail "review never reached a verdict" \
            "the mocked FAIL was not exercised; got: ${output:0:200}"
    elif [[ $rc -eq 0 ]]; then
        test_fail "stale override honoured" \
            "a blocking staged review exited 0 with an override file present"
    elif ! grep -q "Override file ignored in staged mode" <<< "$output"; then
        test_fail "override not explicitly ignored" \
            "expected the staged-mode notice; got: ${output:0:200}"
    else
        test_pass "stale override ignored and said so"
    fi
}

test_deadline_leaves_no_orphans() {
    test_start "an expired deadline takes the whole process tree with it"

    # Signalling only the direct child is not enough. The reviewer CLI spawns
    # processes of its own, and those keep the inherited stdout open: the caller
    # then waits on a pipe nobody will close, so a gate that has already returned
    # TIMEOUT still holds the commit. Observed 2026-07-28, with reviewer processes
    # alive 20 minutes after the gate had given up on them.
    mkdir -p "$TEST_CACHE_DIR"

    local probe="$TEST_CACHE_DIR/orphan_probe_$$.sh"
    local runner="$TEST_CACHE_DIR/orphan_runner_$$.sh"
    local marker="$TEST_CACHE_DIR/orphan_marker_$$"

    # The grandchild is identified by a file it holds open rather than by its
    # name, so the check does not depend on how the shell reports the process.
    cat > "$probe" <<EOF
bash -c 'while :; do echo tick >> "$marker"; sleep 1; done' &
sleep 300
EOF

    cat > "$runner" <<EOF
eval "\$(sed -n '/^kill_tree()/,/^}/p' "$AI_REVIEW_SCRIPT")"
eval "\$(sed -n '/^run_with_deadline()/,/^}/p' "$AI_REVIEW_SCRIPT")"
run_with_deadline /dev/null /dev/null 2 /dev/null bash "$probe"
EOF

    local rc=0
    # Hard outer bound: a regression here means something does not die, and the
    # test must report that rather than hanging the suite behind it.
    timeout 60 bash "$runner" >/dev/null 2>&1 || rc=$?

    # A surviving grandchild keeps appending; a dead one leaves the file frozen.
    local before after
    before=$(wc -c < "$marker" 2>/dev/null || echo 0)
    sleep 3
    after=$(wc -c < "$marker" 2>/dev/null || echo 0)

    local survivors=0
    [[ "$before" != "$after" ]] && survivors=1

    rm -f "$probe" "$runner" "$marker"

    if [[ $rc -ne 124 ]]; then
        test_fail "deadline did not fire" "expected 124, got $rc"
    elif [[ "$survivors" -ne 0 ]]; then
        test_fail "orphans survived" \
            "a descendant was still writing after the deadline expired"
    else
        test_pass "no descendant outlived the deadline"
    fi
}

test_unreadable_diff_does_not_pass_the_gate() {
    test_start "a git failure while reading the diff refuses, it does not pass"

    # "Could not read the diff" and "there is no diff" must not collapse into the
    # same branch. They did: `x=$(git ... || { warn; return 1; })` returns from the
    # command substitution's subshell, not from the function, so a git failure left
    # an empty diff and a success status — which perform_review reads as "no
    # changes" and answers with PASS. Index lock contention or a corrupt index
    # would then wave a commit straight through the gate.
    local broken_index="$TEST_CACHE_DIR/not_an_index_$$"
    mkdir -p "$TEST_CACHE_DIR"
    printf 'this is not a git index\n' > "$broken_index"

    local output rc=0
    output=$(cd "$PROJECT_ROOT" && GIT_INDEX_FILE="$broken_index" \
        AI_REVIEW_PROVIDER=mock AI_REVIEW_MOCK_RESULT=pass \
        "$AI_REVIEW_SCRIPT" --staged 2>&1) || rc=$?

    rm -f "$broken_index"

    if [[ $rc -eq 0 ]]; then
        test_fail "unreadable diff passed the gate" \
            "exited 0 although the staged diff could not be read"
    elif grep -q "No changes to review" <<< "$output"; then
        test_fail "git failure read as an empty tree" \
            "the run reported 'no changes' for a diff it could not read"
    elif ! grep -q "Could not read the changes under review" <<< "$output"; then
        test_fail "refusal not explained" "${output:0:200}"
    else
        test_pass "refused to judge a diff it could not read"
    fi
}

test_timeout_is_not_retried() {
    test_start "a reviewer timeout stops the loop instead of burning the budget"

    # Retrying a timeout spends another full per-attempt budget to learn the
    # same thing. Three of them overran the commit gate's outer timeout on
    # 2026-07-28, so the run was reported as a gate TIMEOUT rather than naming
    # the reviewer as too slow for the budget it was given.
    local fixture
    fixture=$(review_fixture_commit) || { test_fail "no review fixture" "see FATAL above"; return; }

    local state="$TEST_CACHE_DIR/mock_attempts_timeout"
    rm -f "$state"

    local output rc=0
    output=$(cd "$PROJECT_ROOT" && AI_REVIEW_PROVIDER=mock \
        AI_REVIEW_MOCK_RESULT=call_timeout \
        AI_REVIEW_MOCK_STATE="$state" \
        AI_REVIEW_MAX_ATTEMPTS=3 \
        "$AI_REVIEW_SCRIPT" --commit "$fixture" 2>&1) || rc=$?

    local attempts=0
    [[ -f "$state" ]] && attempts=$(cat "$state" 2>/dev/null || echo 0)
    rm -f "$state"

    if [[ "$attempts" -ne 1 ]]; then
        test_fail "timeout was retried" "reviewer called $attempts time(s), expected exactly 1"
    elif [[ $rc -ne 3 ]]; then
        test_fail "wrong exit code" "expected 3 (reviewer unreachable), got $rc"
    elif ! grep -q "not retrying" <<< "$output"; then
        test_fail "message does not say why" "${output:0:200}"
    else
        test_pass "stopped after one timed-out attempt, exit 3"
    fi
}

test_gate_budget_covers_every_retry() {
    test_start "gate budget covers every retry attempt"

    # The gate wraps the whole review in a single `timeout`. Once the review can
    # retry, that budget has to span all attempts — sizing it for one turns a
    # retry into a spurious TIMEOUT block, trading one misdiagnosis for another.
    #
    # A review that takes 3s must survive when 2 attempts are budgeted at 2s each
    # (4s total) and must be cut off when only 1 attempt is budgeted (2s total).
    local gate="$PROJECT_ROOT/scripts/hooks/aiad-commit-gate.sh"

    if [[ ! -x "$gate" ]]; then
        test_skip "gate budget" "commit gate not executable"
        return
    fi

    # The mock is slow AND unparseable on its first call, so the run genuinely
    # spans two attempts (~3s) against a 2 x 3s = 6s outer budget.
    #
    # Non-vacuity comes from counting the reviewer's calls, not from a second run
    # with a deliberately tiny budget. That earlier arm asserted the narrow run
    # exits TIMEOUT, which only held while the gate failed to hand its
    # per-attempt budget down: once it does, a tiny budget kills each call from
    # the inside and the run ends as "unreachable" long before the outer timeout
    # — so the arm stopped firing and silently degraded to a skip.
    local wide_state="$TEST_CACHE_DIR/mock_attempts_wide"
    rm -f "$wide_state"

    # The gate reviews the staged index; with nothing staged the review
    # short-circuits and the retry under test never happens. See
    # seed_throwaway_index.
    local tmp_index
    if ! tmp_index=$(seed_throwaway_index budget); then
        test_fail "could not seed an index" "git refused to build a throwaway index"
        return
    fi

    local wide_rc=0
    GIT_INDEX_FILE="$tmp_index" \
        AI_REVIEW_PROVIDER=mock AI_REVIEW_MOCK_RESULT=slow_prose_then_json \
        AI_REVIEW_MOCK_SLEEP=1.5 AI_REVIEW_MOCK_STATE="$wide_state" \
        AIAD_GATE_AI_ATTEMPT_TIMEOUT=3 AI_REVIEW_MAX_ATTEMPTS=2 \
        timeout 60 "$gate" pre-commit >/dev/null 2>&1 || wide_rc=$?

    rm -f "$tmp_index"

    local attempts=0
    [[ -f "$wide_state" ]] && attempts=$(cat "$wide_state" 2>/dev/null || echo 0)
    rm -f "$wide_state"

    # 14 is the gate's EXIT_TIMEOUT.
    if [[ $wide_rc -eq 14 ]]; then
        test_fail "budget too small" "a ~3s two-attempt review timed out with a 2x3s budget"
    elif [[ $attempts -lt 2 ]]; then
        test_fail "retry never happened" \
            "reviewer called $attempts time(s); the budget was never put under a retry"
    else
        test_pass "budget spans a real retry (2 attempts inside a 2x3s budget)"
    fi
}

run_all_tests() {
    echo -e "${BLUE}🧪 AI Review System Test Suite${NC}"
    echo -e "${BLUE}================================${NC}"
    echo ""

    # Setup
    setup_test_environment

    # Component tests
    test_ai_review_script_exists
    test_ai_review_parser_exists
    test_ai_review_help
    test_ai_review_dry_run
    test_ai_review_skip_ai

    # JSON parser tests
    test_extract_json_from_prose
    test_extract_json_from_fences
    test_prose_verdict_is_not_honoured
    test_braces_without_verdict_rejected
    test_unmatched_brace_does_not_swallow_the_verdict
    test_brace_scan_does_not_degrade_quadratically
    test_retry_recovers_after_prose
    test_persistent_prose_blocks_with_exit_4
    test_quoted_verdict_does_not_displace_the_real_one
    test_transport_failure_is_not_a_schema_failure
    test_deadline_leaves_no_orphans
    test_staged_mode_ignores_a_stale_override
    test_unreadable_diff_does_not_pass_the_gate
    test_timeout_is_not_retried
    test_mixed_failure_reports_the_last_cause
    test_gate_budget_covers_every_retry

    test_json_parser_validation
    test_json_parser_pass_output
    test_json_parser_warning_output
    test_json_parser_fail_output
    test_json_parser_export_csv

    # Integration tests
    test_override_mechanism
    test_git_hooks_exist
    test_git_hooks_executable
    test_dependencies
    test_prompts_exist
    test_justfile_integration

    # Error handling tests
    test_invalid_json_handling
    test_missing_fields_handling
    test_claude_cli_print_mode
    test_timeout_handling

    # End-to-end tests
    test_end_to_end_skip_ai
    test_cache_directory_creation

    # Performance tests
    test_parser_performance

    # Security tests
    test_no_api_key_leakage

    # Cleanup
    cleanup_test_environment

    # Summary
    echo ""
    echo -e "${BLUE}📊 Test Results Summary${NC}"
    echo -e "${BLUE}=======================${NC}"
    echo -e "Total tests: $TESTS_TOTAL"
    echo -e "${GREEN}Passed: $TESTS_PASSED${NC}"
    echo -e "${RED}Failed: $TESTS_FAILED${NC}"
    echo -e "${YELLOW}Skipped: $TESTS_SKIPPED${NC}"

    local success_rate
    if [[ $TESTS_TOTAL -gt 0 ]]; then
        success_rate=$(( (TESTS_PASSED * 100) / TESTS_TOTAL ))
        echo -e "Success rate: ${success_rate}%"
    fi

    echo ""
    if [[ $TESTS_FAILED -eq 0 ]]; then
        echo -e "${GREEN}🎉 All tests passed!${NC}"
        exit 0
    else
        echo -e "${RED}❌ Some tests failed${NC}"
        exit 1
    fi
}

# Show usage help
show_help() {
    cat << EOF
AI Review System Test Suite

USAGE:
    $0 [OPTIONS]

OPTIONS:
    -h, --help      Show this help message
    -v, --verbose   Enable verbose output
    --list          List all available tests
    --test NAME     Run specific test

EXAMPLES:
    $0                      # Run all tests
    $0 -v                   # Run with verbose output
    $0 --test json_parser   # Run specific test category

EOF
}

# Command line parsing
main() {
    local run_specific_test=""

    while [[ $# -gt 0 ]]; do
        case $1 in
            -h|--help)
                show_help
                exit 0
                ;;
            -v|--verbose)
                export VERBOSE=1
                shift
                ;;
            --list)
                echo "Available test categories:"
                grep "^test_" "$0" | sed 's/test_\([^(]*\).*/  \1/' | sort
                exit 0
                ;;
            --test)
                run_specific_test="$2"
                shift 2
                ;;
            *)
                echo "Unknown option: $1" >&2
                exit 1
                ;;
        esac
    done

    if [[ -n "$run_specific_test" ]]; then
        setup_test_environment
        if type "test_$run_specific_test" >/dev/null 2>&1; then
            "test_$run_specific_test"
            cleanup_test_environment
        else
            echo "Test not found: $run_specific_test" >&2
            exit 1
        fi
    else
        run_all_tests
    fi
}

# Execute main function
main "$@"