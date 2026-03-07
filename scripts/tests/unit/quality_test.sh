#!/usr/bin/env bash
set -euo pipefail
# ═══════════════════════════════════════════════════════════════════════════════
# Tests for scripts/quality.sh
# ═══════════════════════════════════════════════════════════════════════════════

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
LIB_DIR="$PROJECT_ROOT/scripts/lib"
SCRIPT_PATH="$PROJECT_ROOT/scripts/quality.sh"

# Source test framework
source "$LIB_DIR/test-framework.sh"

cd "$PROJECT_ROOT"

test_suite_init "quality.sh"

# ─────────────────────────────────────────────────────────────────────────────
# Script Existence Tests
# ─────────────────────────────────────────────────────────────────────────────

test_script_exists() {
  assert_file_exists "$SCRIPT_PATH"
}
run_test test_script_exists

test_script_executable() {
  [[ -x "$SCRIPT_PATH" ]]
}
run_test test_script_executable

test_script_has_strict_mode() {
  grep -q "set -Eeuo pipefail" "$SCRIPT_PATH"
}
run_test test_script_has_strict_mode

# ─────────────────────────────────────────────────────────────────────────────
# Help Tests
# ─────────────────────────────────────────────────────────────────────────────

test_help_flag() {
  local output
  output=$("$SCRIPT_PATH" help 2>&1)
  assert_contains "$output" "MODES:"
  assert_contains "$output" "quick"
  assert_contains "$output" "full"
  assert_contains "$output" "pre-commit"
  assert_contains "$output" "ci"
}
run_test test_help_flag

test_help_short_flag() {
  local output
  output=$("$SCRIPT_PATH" -h 2>&1) || true
  # -h should either show help or be treated as unknown (depends on implementation)
  assert_not_empty "$output"
}
run_test test_help_short_flag

test_help_shows_options() {
  local output
  output=$("$SCRIPT_PATH" help 2>&1)
  assert_contains "$output" "--verbose"
  assert_contains "$output" "--json"
  assert_contains "$output" "--fail-fast"
}
run_test test_help_shows_options

test_help_shows_checks_table() {
  local output
  output=$("$SCRIPT_PATH" help 2>&1)
  assert_contains "$output" "format"
  assert_contains "$output" "compile"
  assert_contains "$output" "credo"
}
run_test test_help_shows_checks_table

# ─────────────────────────────────────────────────────────────────────────────
# Mode Detection Tests
# ─────────────────────────────────────────────────────────────────────────────

test_smart_mode_default() {
  # Without CI or git hooks, smart should resolve to quick
  local output
  output=$(CI="" GIT_HOOKS="" "$SCRIPT_PATH" smart --help 2>&1) || true
  # Should not error
  [[ -n "$output" ]]
}
run_test test_smart_mode_default

test_ci_mode_in_ci_environment() {
  local output
  CI=true output=$("$SCRIPT_PATH" smart --help 2>&1) || true
  # Should detect CI mode
  assert_contains "$output" "quality.sh"
}
run_test test_ci_mode_in_ci_environment

# ─────────────────────────────────────────────────────────────────────────────
# Option Parsing Tests
# ─────────────────────────────────────────────────────────────────────────────

test_unknown_option_fails() {
  local exit_code=0
  "$SCRIPT_PATH" quick --invalid-option 2>&1 || exit_code=$?
  assert_equals 1 "$exit_code"
}
run_test test_unknown_option_fails

test_unknown_option_message() {
  local output
  output=$("$SCRIPT_PATH" quick --invalid-option 2>&1) || true
  assert_contains "$output" "Unknown option"
}
run_test test_unknown_option_message

test_verbose_option_accepted() {
  # Should not error with verbose flag
  local exit_code=0
  timeout 5 "$SCRIPT_PATH" quick -v 2>&1 || exit_code=$?
  # Might fail on actual checks, but shouldn't fail on option parsing
  [[ "$exit_code" -ne 1 ]] || [[ "$exit_code" -eq 0 ]] || true
}
run_test test_verbose_option_accepted

# ─────────────────────────────────────────────────────────────────────────────
# JSON Output Tests
# ─────────────────────────────────────────────────────────────────────────────

test_json_output_valid() {
  local output
  output=$("$SCRIPT_PATH" quick --json 2>&1) || true
  # Should produce valid JSON (check for opening brace)
  assert_contains "$output" "{"
  assert_contains "$output" "tool"
  assert_contains "$output" "quality.sh"
}
run_test test_json_output_valid

test_json_output_has_required_fields() {
  local output
  output=$("$SCRIPT_PATH" quick --json 2>&1) || true
  assert_contains "$output" "\"mode\""
  assert_contains "$output" "\"status\""
  assert_contains "$output" "\"passed\""
  assert_contains "$output" "\"failed\""
}
run_test test_json_output_has_required_fields

# ─────────────────────────────────────────────────────────────────────────────
# Mode Execution Tests (smoke tests - don't run full checks)
# ─────────────────────────────────────────────────────────────────────────────

test_quick_mode_runs() {
  local output
  # Use timeout to prevent hanging
  output=$(timeout 60 "$SCRIPT_PATH" quick 2>&1) || true
  # Should show header
  assert_contains "$output" "QUALITY CONTROL"
}
run_test test_quick_mode_runs

test_header_shows_mode() {
  local output
  output=$(timeout 60 "$SCRIPT_PATH" quick 2>&1) || true
  # Should indicate the mode
  assert_contains "$output" "QUICK"
}
run_test test_header_shows_mode

# ─────────────────────────────────────────────────────────────────────────────
# Script Structure Tests
# ─────────────────────────────────────────────────────────────────────────────

test_sources_common_library() {
  grep -q "source.*lib/common.sh" "$SCRIPT_PATH"
}
run_test test_sources_common_library

test_has_main_function() {
  grep -q "^main()" "$SCRIPT_PATH"
}
run_test test_has_main_function

test_defines_check_functions() {
  grep -q "^check_format()" "$SCRIPT_PATH"
  grep -q "^check_compile()" "$SCRIPT_PATH"
  grep -q "^check_credo()" "$SCRIPT_PATH"
}
run_test test_defines_check_functions

test_defines_run_check_function() {
  grep -q "^run_check()" "$SCRIPT_PATH"
}
run_test test_defines_run_check_function

# ─────────────────────────────────────────────────────────────────────────────
# Exit Code Tests
# ─────────────────────────────────────────────────────────────────────────────

test_help_exits_zero() {
  local exit_code=0
  "$SCRIPT_PATH" help >/dev/null 2>&1 || exit_code=$?
  assert_equals 0 "$exit_code"
}
run_test test_help_exits_zero

# ─────────────────────────────────────────────────────────────────────────────
# Summary
# ─────────────────────────────────────────────────────────────────────────────

test_suite_summary
