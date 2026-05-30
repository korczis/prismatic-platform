#!/usr/bin/env bash

# DX Flight Deck Test Suite
# Tests for dx-flight.sh script functionality

set -euo pipefail

# Test configuration
TEST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$TEST_DIR/../../.." && pwd)"
DX_FLIGHT_SCRIPT="$PROJECT_ROOT/scripts/dx-flight.sh"
TEMP_DIR=""

# Colors for test output
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Test counters
TESTS_RUN=0
TESTS_PASSED=0
TESTS_FAILED=0

# Setup and teardown
setup_test() {
  TEMP_DIR=$(mktemp -d)
  export DX_FLIGHT_DEBUG=1
  TESTS_RUN=$((TESTS_RUN + 1))
}

teardown_test() {
  if [[ -n "$TEMP_DIR" && -d "$TEMP_DIR" ]]; then
    rm -rf "$TEMP_DIR"
  fi
}

# Test helper functions
assert_success() {
  local command="$1"
  local description="${2:-$command}"

  echo -n "Testing: $description... "

  local exit_code=0
  eval "$command" >/dev/null 2>&1 || exit_code=$?

  if [[ $exit_code -eq 0 ]]; then
    echo -e "${GREEN}PASS${NC}"
    TESTS_PASSED=$((TESTS_PASSED + 1))
    return 0
  else
    echo -e "${RED}FAIL${NC}"
    echo "  Command: $command"
    echo "  Exit code: $exit_code"
    TESTS_FAILED=$((TESTS_FAILED + 1))
    return 1
  fi
}

assert_failure() {
  local command="$1"
  local description="${2:-$command}"

  echo -n "Testing: $description... "

  if eval "$command" >/dev/null 2>&1; then
    echo -e "${RED}FAIL${NC}"
    echo "  Command should have failed but succeeded: $command"
    TESTS_FAILED=$((TESTS_FAILED + 1))
    return 1
  else
    echo -e "${GREEN}PASS${NC}"
    TESTS_PASSED=$((TESTS_PASSED + 1))
    return 0
  fi
}

assert_contains() {
  local output="$1"
  local expected="$2"
  local description="${3:-Contains check}"

  echo -n "Testing: $description... "

  if echo "$output" | grep -q "$expected"; then
    echo -e "${GREEN}PASS${NC}"
    TESTS_PASSED=$((TESTS_PASSED + 1))
    return 0
  else
    echo -e "${RED}FAIL${NC}"
    echo "  Expected to find: $expected"
    echo "  In output: $output"
    TESTS_FAILED=$((TESTS_FAILED + 1))
    return 1
  fi
}

# Test cases

test_script_exists() {
  setup_test

  assert_success "test -f '$DX_FLIGHT_SCRIPT'" "Script file exists"
  assert_success "test -x '$DX_FLIGHT_SCRIPT'" "Script is executable"

  teardown_test
}

test_help_functionality() {
  setup_test

  # Test help option
  local help_output
  help_output=$("$DX_FLIGHT_SCRIPT" --help 2>/dev/null || true)

  assert_contains "$help_output" "DX Flight Deck" "Help shows title"
  assert_contains "$help_output" "USAGE:" "Help shows usage"
  assert_contains "$help_output" "EXAMPLES:" "Help shows examples"

  teardown_test
}

test_argument_validation() {
  setup_test

  # Test missing target
  assert_failure "'$DX_FLIGHT_SCRIPT' 2>/dev/null" "Fails without target"

  # Test invalid options
  assert_failure "'$DX_FLIGHT_SCRIPT' /test --invalid-option 2>/dev/null" "Fails with invalid option"

  teardown_test
}

test_target_classification() {
  setup_test

  # Test route classification
  local route_output
  route_output=$("$DX_FLIGHT_SCRIPT" "/hub/dashboard" --dry-run 2>&1 || true)
  assert_contains "$route_output" "route" "Route classification"

  # Test app classification
  local app_output
  app_output=$("$DX_FLIGHT_SCRIPT" "apps/test_app" --dry-run 2>&1 || true)
  assert_contains "$app_output" "app" "App classification"

  # Test file classification
  local file_output
  file_output=$("$DX_FLIGHT_SCRIPT" "lib/test.ex" --dry-run 2>&1 || true)
  assert_contains "$file_output" "file" "File classification"

  # Test feature classification
  local feature_output
  feature_output=$("$DX_FLIGHT_SCRIPT" "user-auth" --dry-run 2>&1 || true)
  assert_contains "$feature_output" "feature" "Feature classification"

  teardown_test
}

test_dry_run_mode() {
  setup_test

  local dry_run_output
  dry_run_output=$("$DX_FLIGHT_SCRIPT" "/test" --dry-run 2>&1 || true)

  assert_contains "$dry_run_output" "DRY RUN MODE" "Dry run mode activated"
  assert_contains "$dry_run_output" "Target: /test" "Shows target in dry run"

  teardown_test
}

test_prompt_only_mode() {
  setup_test

  local prompt_output
  prompt_output=$("$DX_FLIGHT_SCRIPT" "/test" --prompt-only 2>&1 || true)

  assert_contains "$prompt_output" "Claude Code Prompt" "Prompt only shows prompt section"
  assert_contains "$prompt_output" "Analyze and enhance" "Contains analysis instructions"

  teardown_test
}

test_report_generation() {
  setup_test

  cd "$PROJECT_ROOT"

  # Test report generation
  local report_output
  report_output=$("$DX_FLIGHT_SCRIPT" "/test" --force-bypass 2>/dev/null || true)

  # Check if report files are generated
  assert_success "test -f '.dx/flight/latest.md'" "Latest report generated"

  # Check report content
  if [[ -f ".dx/flight/latest.md" ]]; then
    local report_content
    report_content=$(cat ".dx/flight/latest.md")
    assert_contains "$report_content" "DX Flight Deck Report" "Report contains header"
    assert_contains "$report_content" "Mission Briefing" "Report contains mission section"
    assert_contains "$report_content" "Claude Code Prompt" "Report contains prompt section"
  fi

  # Cleanup
  rm -rf .dx/flight/ 2>/dev/null || true

  teardown_test
}

test_wos_compliance() {
  setup_test

  # Test WOS compliance in main repository (should warn/fail for features)
  cd "$PROJECT_ROOT"

  local feature_output
  feature_output=$("$DX_FLIGHT_SCRIPT" "complex-feature" --dry-run 2>&1 || true)

  # This should show WOS warning since we're in main repo
  if ! echo "$feature_output" | grep -q "worktree"; then
    echo -e "${YELLOW}WARNING: WOS compliance not properly enforced${NC}"
  fi

  teardown_test
}

test_shellcheck_compliance() {
  setup_test

  if command -v shellcheck >/dev/null 2>&1; then
    echo -n "Testing: Shellcheck compliance... "
    if shellcheck "$DX_FLIGHT_SCRIPT" >/dev/null 2>&1; then
      echo -e "${GREEN}PASS${NC}"
      TESTS_PASSED=$((TESTS_PASSED + 1))
    else
      echo -e "${RED}FAIL${NC}"
      echo "  Shellcheck found issues:"
      shellcheck "$DX_FLIGHT_SCRIPT" || true
      TESTS_FAILED=$((TESTS_FAILED + 1))
    fi
  else
    echo -e "${YELLOW}SKIP: Shellcheck not available${NC}"
  fi

  teardown_test
}

# Integration tests with platform

test_platform_integration() {
  setup_test

  cd "$PROJECT_ROOT"

  # Test with real platform if available
  if command -v mix >/dev/null 2>&1; then
    echo -n "Testing: Platform integration... "

    # Test with a simple route that should exist
    local platform_output
    platform_output=$("$DX_FLIGHT_SCRIPT" "/" --prompt-only --force-bypass 2>/dev/null || echo "failed")

    if [[ "$platform_output" != "failed" ]] && echo "$platform_output" | grep -q "Claude Code Prompt"; then
      echo -e "${GREEN}PASS${NC}"
      TESTS_PASSED=$((TESTS_PASSED + 1))
    else
      echo -e "${RED}FAIL${NC}"
      echo "  Platform integration failed"
      TESTS_FAILED=$((TESTS_FAILED + 1))
    fi
  else
    echo -e "${YELLOW}SKIP: Mix not available${NC}"
  fi

  teardown_test
}

# Main test runner
main() {
  echo "=========================================="
  echo "DX Flight Deck Test Suite"
  echo "=========================================="
  echo ""

  # Verify script exists
  if [[ ! -f "$DX_FLIGHT_SCRIPT" ]]; then
    echo -e "${RED}ERROR: DX Flight script not found at $DX_FLIGHT_SCRIPT${NC}"
    exit 1
  fi

  # Run tests
  echo "Running basic functionality tests..."
  test_script_exists
  test_help_functionality
  test_argument_validation

  echo ""
  echo "Running target classification tests..."
  test_target_classification
  test_dry_run_mode
  test_prompt_only_mode

  echo ""
  echo "Running integration tests..."
  test_report_generation
  test_wos_compliance
  test_shellcheck_compliance
  test_platform_integration

  echo ""
  echo "=========================================="
  echo "Test Results"
  echo "=========================================="
  echo "Tests run: $TESTS_RUN"
  echo -e "Passed: ${GREEN}$TESTS_PASSED${NC}"
  echo -e "Failed: ${RED}$TESTS_FAILED${NC}"

  if [[ $TESTS_FAILED -eq 0 ]]; then
    echo -e "${GREEN}All tests passed!${NC}"
    exit 0
  else
    echo -e "${RED}Some tests failed!${NC}"
    exit 1
  fi
}

# Run tests if script is executed directly
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  main "$@"
fi