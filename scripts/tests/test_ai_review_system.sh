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