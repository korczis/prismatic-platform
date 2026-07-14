#!/usr/bin/env bash
set -euo pipefail
# ═══════════════════════════════════════════════════════════════════════════════
# Prismatic Shell Script Test Framework
# ═══════════════════════════════════════════════════════════════════════════════
#
# A lightweight, BATS-inspired testing framework for shell scripts.
# Provides assertion functions, test organization, and reporting.
#
# Usage:
#   source "path/to/lib/test-framework.sh"
#   test_suite_init "My Test Suite"
#
#   test_my_function() {
#     assert_equals "expected" "actual"
#   }
#   run_test test_my_function
#
#   test_suite_summary
#
# Features:
#   - Colored output with terminal detection
#   - Temporary directory per test suite
#   - Assertion library
#   - Skip support
#   - JSON report generation
#   - Timing information
#
# Version: 1.0.0
# ═══════════════════════════════════════════════════════════════════════════════

set -Eeuo pipefail

# ─────────────────────────────────────────────────────────────────────────────
# Test State
# ─────────────────────────────────────────────────────────────────────────────

declare -g TEST_FRAMEWORK_VERSION="1.0.0"
declare -g TEST_COUNT=0
declare -g PASS_COUNT=0
declare -g FAIL_COUNT=0
declare -g SKIP_COUNT=0
declare -g CURRENT_TEST=""
declare -g TEST_TMPDIR=""
declare -g TEST_SUITE_NAME=""
declare -g TEST_SUITE_START=0
declare -g TEST_VERBOSE="${TEST_VERBOSE:-false}"
declare -g TEST_JSON_OUTPUT="${TEST_JSON_OUTPUT:-false}"
declare -ga TEST_RESULTS=()
declare -ga FAILED_TESTS=()

# ─────────────────────────────────────────────────────────────────────────────
# Colors
# ─────────────────────────────────────────────────────────────────────────────

if [[ -t 1 ]] && [[ "${NO_COLOR:-}" != "1" ]] && [[ "${TERM:-}" != "dumb" ]]; then
  declare -g RED='\033[0;31m'
  declare -g GREEN='\033[0;32m'
  declare -g YELLOW='\033[1;33m'
  declare -g BLUE='\033[0;34m'
  declare -g CYAN='\033[0;36m'
  declare -g BOLD='\033[1m'
  declare -g DIM='\033[2m'
  declare -g NC='\033[0m'
else
  declare -g RED='' GREEN='' YELLOW='' BLUE='' CYAN='' BOLD='' DIM='' NC=''
fi

# ─────────────────────────────────────────────────────────────────────────────
# Suite Lifecycle
# ─────────────────────────────────────────────────────────────────────────────

# Initialize test suite
# Usage: test_suite_init "Suite Name"
test_suite_init() {
  TEST_SUITE_NAME="${1:-Unnamed Test Suite}"
  TEST_SUITE_START=$(date +%s)
  TEST_COUNT=0
  PASS_COUNT=0
  FAIL_COUNT=0
  SKIP_COUNT=0
  TEST_RESULTS=()
  FAILED_TESTS=()

  # Create temporary directory for tests
  TEST_TMPDIR=$(mktemp -d "${TMPDIR:-/tmp}/test-suite-XXXXXX")

  # Set cleanup trap (only if not already set by outer script)
  if [[ -z "${TEST_CLEANUP_TRAP_SET:-}" ]]; then
    trap '_test_cleanup' EXIT
    export TEST_CLEANUP_TRAP_SET=1
  fi

  if [[ "$TEST_JSON_OUTPUT" != "true" ]]; then
    echo ""
    echo -e "${BOLD}${CYAN}═══════════════════════════════════════════════════════════════${NC}"
    echo -e "${BOLD}${CYAN}  Test Suite: ${TEST_SUITE_NAME}${NC}"
    echo -e "${BOLD}${CYAN}═══════════════════════════════════════════════════════════════${NC}"
    echo ""
  fi
}

# Setup function (override in test file)
# Called before each test
setup() {
  :
}

# Teardown function (override in test file)
# Called after each test
teardown() {
  :
}

# Suite setup (override in test file)
# Called once before all tests
suite_setup() {
  :
}

# Suite teardown (override in test file)
# Called once after all tests
suite_teardown() {
  :
}

# ─────────────────────────────────────────────────────────────────────────────
# Test Execution
# ─────────────────────────────────────────────────────────────────────────────

# Portable nanosecond-ish timestamp for duration measurement.
# GNU date supports `%N`; BSD/macOS date silently emits a literal "N"
# suffix instead of erroring, which previously corrupted the duration
# arithmetic below on every macOS run. Detect that case explicitly and
# fall back to second resolution (padded to nanosecond scale) instead.
_test_framework_now_ns() {
  local ts
  ts=$(date +%s%N 2>/dev/null)
  if [[ "$ts" =~ ^[0-9]+$ ]]; then
    echo "$ts"
  else
    echo "$(date +%s)000000000"
  fi
}

# Define and run a test case
# Usage: test_case "test name" && { assertions } && pass || fail
test_case() {
  local name="$1"
  CURRENT_TEST="$name"
  TEST_COUNT=$((TEST_COUNT + 1))

  if [[ "$TEST_JSON_OUTPUT" != "true" ]]; then
    echo -ne "  ${DIM}○${NC} $name... "
  fi

  # Run setup
  setup
}

# Run a test function
# Usage: run_test test_function_name
run_test() {
  local test_func="$1"
  local test_start test_end duration

  test_start=$(_test_framework_now_ns)
  CURRENT_TEST="$test_func"
  TEST_COUNT=$((TEST_COUNT + 1))

  if [[ "$TEST_JSON_OUTPUT" != "true" ]]; then
    echo -ne "  ${DIM}○${NC} $test_func... "
  fi

  # Run setup
  setup

  # Run test
  local result=0
  if $test_func; then
    result=0
  else
    result=1
  fi

  # Run teardown
  teardown

  test_end=$(_test_framework_now_ns)
  if [[ ${#test_start} -gt 10 ]]; then
    duration=$(( (test_end - test_start) / 1000000 ))  # ms
  else
    duration=0
  fi

  if [[ $result -eq 0 ]]; then
    _test_pass "$duration"
  else
    _test_fail "" "$duration"
  fi
}

# Run all test functions matching pattern
# Usage: run_all_tests [pattern]
run_all_tests() {
  local pattern="${1:-^test_}"

  # Get all functions matching pattern
  local funcs
  funcs=$(declare -F | awk '{print $3}' | grep -E "$pattern" || true)

  for func in $funcs; do
    run_test "$func"
  done
}

# ─────────────────────────────────────────────────────────────────────────────
# Test Results
# ─────────────────────────────────────────────────────────────────────────────

# Internal: Mark test as passed
_test_pass() {
  local duration="${1:-0}"
  PASS_COUNT=$((PASS_COUNT + 1))
  TEST_RESULTS+=("{\"name\":\"$CURRENT_TEST\",\"status\":\"pass\",\"duration_ms\":$duration}")

  if [[ "$TEST_JSON_OUTPUT" != "true" ]]; then
    if [[ "$duration" -gt 0 ]]; then
      echo -e "${GREEN}PASS${NC} ${DIM}(${duration}ms)${NC}"
    else
      echo -e "${GREEN}PASS${NC}"
    fi
  fi
}

# Internal: Mark test as failed
_test_fail() {
  local message="${1:-}"
  local duration="${2:-0}"
  FAIL_COUNT=$((FAIL_COUNT + 1))
  FAILED_TESTS+=("$CURRENT_TEST")
  TEST_RESULTS+=("{\"name\":\"$CURRENT_TEST\",\"status\":\"fail\",\"message\":\"$message\",\"duration_ms\":$duration}")

  if [[ "$TEST_JSON_OUTPUT" != "true" ]]; then
    echo -e "${RED}FAIL${NC}"
    if [[ -n "$message" ]]; then
      echo -e "    ${DIM}→ $message${NC}"
    fi
  fi
}

# Mark test as passed (manual)
pass() {
  _test_pass 0
}

# Mark test as failed (manual)
# Usage: fail [message]
fail() {
  local message="${1:-}"
  _test_fail "$message" 0
}

# Skip a test
# Usage: skip [reason]
skip() {
  local reason="${1:-}"
  SKIP_COUNT=$((SKIP_COUNT + 1))
  TEST_RESULTS+=("{\"name\":\"$CURRENT_TEST\",\"status\":\"skip\",\"reason\":\"$reason\"}")

  if [[ "$TEST_JSON_OUTPUT" != "true" ]]; then
    echo -e "${YELLOW}SKIP${NC} ${DIM}$reason${NC}"
  fi
}

# ─────────────────────────────────────────────────────────────────────────────
# Assertions
# ─────────────────────────────────────────────────────────────────────────────

# Assert two values are equal
# Usage: assert_equals expected actual [message]
assert_equals() {
  local expected="$1"
  local actual="$2"
  local message="${3:-Values should be equal}"

  if [[ "$expected" == "$actual" ]]; then
    return 0
  else
    if [[ "$TEST_VERBOSE" == "true" ]]; then
      echo "Assertion failed: $message" >&2
      echo "  Expected: '$expected'" >&2
      echo "  Actual:   '$actual'" >&2
    fi
    return 1
  fi
}

# Assert two values are not equal
# Usage: assert_not_equals unexpected actual [message]
assert_not_equals() {
  local unexpected="$1"
  local actual="$2"
  local message="${3:-Values should not be equal}"

  if [[ "$unexpected" != "$actual" ]]; then
    return 0
  else
    if [[ "$TEST_VERBOSE" == "true" ]]; then
      echo "Assertion failed: $message" >&2
      echo "  Should not equal: '$unexpected'" >&2
    fi
    return 1
  fi
}

# Assert string contains substring
# Usage: assert_contains haystack needle [message]
assert_contains() {
  local haystack="$1"
  local needle="$2"
  local message="${3:-String should contain substring}"

  if [[ "$haystack" == *"$needle"* ]]; then
    return 0
  else
    if [[ "$TEST_VERBOSE" == "true" ]]; then
      echo "Assertion failed: $message" >&2
      echo "  String: '${haystack:0:100}...'" >&2
      echo "  Expected to contain: '$needle'" >&2
    fi
    return 1
  fi
}

# Assert string does not contain substring
# Usage: assert_not_contains haystack needle [message]
assert_not_contains() {
  local haystack="$1"
  local needle="$2"
  local message="${3:-String should not contain substring}"

  if [[ "$haystack" != *"$needle"* ]]; then
    return 0
  else
    if [[ "$TEST_VERBOSE" == "true" ]]; then
      echo "Assertion failed: $message" >&2
      echo "  String should not contain: '$needle'" >&2
    fi
    return 1
  fi
}

# Assert string matches regex
# Usage: assert_matches string pattern [message]
assert_matches() {
  local string="$1"
  local pattern="$2"
  local message="${3:-String should match pattern}"

  if [[ "$string" =~ $pattern ]]; then
    return 0
  else
    if [[ "$TEST_VERBOSE" == "true" ]]; then
      echo "Assertion failed: $message" >&2
      echo "  String: '$string'" >&2
      echo "  Pattern: '$pattern'" >&2
    fi
    return 1
  fi
}

# Assert file exists
# Usage: assert_file_exists path [message]
assert_file_exists() {
  local path="$1"
  local message="${2:-File should exist}"

  if [[ -f "$path" ]]; then
    return 0
  else
    if [[ "$TEST_VERBOSE" == "true" ]]; then
      echo "Assertion failed: $message" >&2
      echo "  File not found: '$path'" >&2
    fi
    return 1
  fi
}

# Assert file does not exist
# Usage: assert_file_not_exists path [message]
assert_file_not_exists() {
  local path="$1"
  local message="${2:-File should not exist}"

  if [[ ! -f "$path" ]]; then
    return 0
  else
    if [[ "$TEST_VERBOSE" == "true" ]]; then
      echo "Assertion failed: $message" >&2
      echo "  File exists: '$path'" >&2
    fi
    return 1
  fi
}

# Assert directory exists
# Usage: assert_dir_exists path [message]
assert_dir_exists() {
  local path="$1"
  local message="${2:-Directory should exist}"

  if [[ -d "$path" ]]; then
    return 0
  else
    if [[ "$TEST_VERBOSE" == "true" ]]; then
      echo "Assertion failed: $message" >&2
      echo "  Directory not found: '$path'" >&2
    fi
    return 1
  fi
}

# Assert exit code
# Usage: assert_exit_code expected actual [message]
assert_exit_code() {
  local expected="$1"
  local actual="$2"
  local message="${3:-Exit code should match}"

  if [[ "$expected" -eq "$actual" ]]; then
    return 0
  else
    if [[ "$TEST_VERBOSE" == "true" ]]; then
      echo "Assertion failed: $message" >&2
      echo "  Expected exit code: $expected" >&2
      echo "  Actual exit code: $actual" >&2
    fi
    return 1
  fi
}

# Assert command succeeds
# Usage: assert_success command [args...]
assert_success() {
  if "$@" >/dev/null 2>&1; then
    return 0
  else
    local code=$?
    if [[ "$TEST_VERBOSE" == "true" ]]; then
      echo "Assertion failed: Command should succeed" >&2
      echo "  Command: $*" >&2
      echo "  Exit code: $code" >&2
    fi
    return 1
  fi
}

# Assert command fails
# Usage: assert_fails command [args...]
assert_fails() {
  if "$@" >/dev/null 2>&1; then
    if [[ "$TEST_VERBOSE" == "true" ]]; then
      echo "Assertion failed: Command should fail" >&2
      echo "  Command: $*" >&2
    fi
    return 1
  fi
  return 0
}

# Assert command output contains string
# Usage: assert_output_contains command needle
assert_output_contains() {
  local cmd="$1"
  local needle="$2"
  local output

  output=$(eval "$cmd" 2>&1) || true

  if [[ "$output" == *"$needle"* ]]; then
    return 0
  else
    if [[ "$TEST_VERBOSE" == "true" ]]; then
      echo "Assertion failed: Output should contain string" >&2
      echo "  Command: $cmd" >&2
      echo "  Expected: '$needle'" >&2
      echo "  Output: '${output:0:200}...'" >&2
    fi
    return 1
  fi
}

# Assert true (value is truthy)
# Usage: assert_true value [message]
assert_true() {
  local value="$1"
  local message="${2:-Value should be true}"

  if [[ "$value" == "true" ]] || [[ "$value" == "1" ]] || [[ "$value" == "yes" ]]; then
    return 0
  else
    if [[ "$TEST_VERBOSE" == "true" ]]; then
      echo "Assertion failed: $message" >&2
      echo "  Value: '$value'" >&2
    fi
    return 1
  fi
}

# Assert false (value is falsy)
# Usage: assert_false value [message]
assert_false() {
  local value="$1"
  local message="${2:-Value should be false}"

  if [[ "$value" == "false" ]] || [[ "$value" == "0" ]] || [[ "$value" == "no" ]] || [[ -z "$value" ]]; then
    return 0
  else
    if [[ "$TEST_VERBOSE" == "true" ]]; then
      echo "Assertion failed: $message" >&2
      echo "  Value: '$value'" >&2
    fi
    return 1
  fi
}

# Assert empty
# Usage: assert_empty value [message]
assert_empty() {
  local value="$1"
  local message="${2:-Value should be empty}"

  if [[ -z "$value" ]]; then
    return 0
  else
    if [[ "$TEST_VERBOSE" == "true" ]]; then
      echo "Assertion failed: $message" >&2
      echo "  Value: '$value'" >&2
    fi
    return 1
  fi
}

# Assert not empty
# Usage: assert_not_empty value [message]
assert_not_empty() {
  local value="$1"
  local message="${2:-Value should not be empty}"

  if [[ -n "$value" ]]; then
    return 0
  else
    if [[ "$TEST_VERBOSE" == "true" ]]; then
      echo "Assertion failed: $message" >&2
    fi
    return 1
  fi
}

# Assert arrays are equal
# Usage: assert_array_equals expected_array actual_array [message]
assert_array_equals() {
  local -n expected_ref=$1
  local -n actual_ref=$2
  local message="${3:-Arrays should be equal}"

  if [[ "${#expected_ref[@]}" -ne "${#actual_ref[@]}" ]]; then
    if [[ "$TEST_VERBOSE" == "true" ]]; then
      echo "Assertion failed: $message" >&2
      echo "  Length mismatch: ${#expected_ref[@]} vs ${#actual_ref[@]}" >&2
    fi
    return 1
  fi

  for i in "${!expected_ref[@]}"; do
    if [[ "${expected_ref[$i]}" != "${actual_ref[$i]}" ]]; then
      if [[ "$TEST_VERBOSE" == "true" ]]; then
        echo "Assertion failed: $message" >&2
        echo "  At index $i: '${expected_ref[$i]}' vs '${actual_ref[$i]}'" >&2
      fi
      return 1
    fi
  done

  return 0
}

# ─────────────────────────────────────────────────────────────────────────────
# Test Helpers
# ─────────────────────────────────────────────────────────────────────────────

# Create a temporary file in test directory
# Usage: temp_file=$(create_temp_file)
create_temp_file() {
  local prefix="${1:-test}"
  mktemp "$TEST_TMPDIR/${prefix}-XXXXXX"
}

# Create a temporary directory in test directory
# Usage: temp_dir=$(create_temp_dir)
create_temp_dir() {
  local prefix="${1:-test}"
  mktemp -d "$TEST_TMPDIR/${prefix}-XXXXXX"
}

# Run command and capture output
# Usage: output=$(run_command command args...)
run_command() {
  "$@" 2>&1
}

# Run command and capture exit code
# Usage: code=$(run_command_exit_code command args...)
run_command_exit_code() {
  "$@" >/dev/null 2>&1
  echo $?
}

# ─────────────────────────────────────────────────────────────────────────────
# Summary & Reporting
# ─────────────────────────────────────────────────────────────────────────────

# Cleanup function for trap
_test_cleanup() {
  if [[ -n "${TEST_TMPDIR:-}" ]] && [[ -d "$TEST_TMPDIR" ]]; then
    rm -rf "$TEST_TMPDIR"
  fi
}

# Print test suite summary
test_suite_summary() {
  local end_time total_time

  end_time=$(date +%s)
  total_time=$((end_time - TEST_SUITE_START))

  # Run suite teardown
  suite_teardown

  if [[ "$TEST_JSON_OUTPUT" == "true" ]]; then
    _output_json "$total_time"
  else
    echo ""
    echo -e "${BOLD}─────────────────────────────────────────────────────────────────${NC}"

    if [[ $FAIL_COUNT -eq 0 ]]; then
      echo -e "  ${GREEN}${BOLD}ALL TESTS PASSED${NC}  ${DIM}(${total_time}s)${NC}"
    else
      echo -e "  ${RED}${BOLD}${FAIL_COUNT} TEST(S) FAILED${NC}  ${DIM}(${total_time}s)${NC}"
      echo ""
      echo -e "  ${DIM}Failed tests:${NC}"
      for test in "${FAILED_TESTS[@]}"; do
        echo -e "    ${RED}${NC} $test"
      done
    fi

    echo ""
    echo -e "  ${DIM}Passed:${NC}  ${GREEN}$PASS_COUNT${NC}"
    echo -e "  ${DIM}Failed:${NC}  ${RED}$FAIL_COUNT${NC}"
    echo -e "  ${DIM}Skipped:${NC} ${YELLOW}$SKIP_COUNT${NC}"
    echo -e "  ${DIM}Total:${NC}   $TEST_COUNT"
    echo -e "${BOLD}─────────────────────────────────────────────────────────────────${NC}"
    echo ""
  fi

  # Return success only if no tests failed
  [[ $FAIL_COUNT -eq 0 ]]
}

# Output JSON report
_output_json() {
  local duration="$1"
  local results_json

  # Join test results
  results_json=$(printf '%s,' "${TEST_RESULTS[@]}")
  results_json="[${results_json%,}]"

  cat << EOF
{
  "suite": "$TEST_SUITE_NAME",
  "timestamp": "$(date -u +"%Y-%m-%dT%H:%M:%SZ")",
  "duration_seconds": $duration,
  "passed": $PASS_COUNT,
  "failed": $FAIL_COUNT,
  "skipped": $SKIP_COUNT,
  "total": $TEST_COUNT,
  "success": $([ $FAIL_COUNT -eq 0 ] && echo "true" || echo "false"),
  "tests": $results_json
}
EOF
}

# ─────────────────────────────────────────────────────────────────────────────
# Exports
# ─────────────────────────────────────────────────────────────────────────────

export TEST_FRAMEWORK_VERSION
export -f test_suite_init test_suite_summary
export -f test_case run_test run_all_tests
export -f pass fail skip setup teardown suite_setup suite_teardown
export -f assert_equals assert_not_equals
export -f assert_contains assert_not_contains assert_matches
export -f assert_file_exists assert_file_not_exists assert_dir_exists
export -f assert_exit_code assert_success assert_fails
export -f assert_output_contains
export -f assert_true assert_false assert_empty assert_not_empty
export -f create_temp_file create_temp_dir run_command run_command_exit_code
