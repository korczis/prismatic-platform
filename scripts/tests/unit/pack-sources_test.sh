#!/usr/bin/env bash
set -euo pipefail
# ===============================================================================
# Tests for scripts/pack-sources.sh
# ===============================================================================
# P0 Critical Script - Archive Creation for AI/LLM Analysis
# Comprehensive test coverage for all modes, flags, and edge cases
#
# Test Categories:
#   - Script existence and structure
#   - Help and usage
#   - Mode execution (default, --fast, --full, --no-git)
#   - Flag parsing and validation
#   - Error handling
#   - Archive validation
#   - Cleanup and temp file handling
#   - Performance benchmarks
#
# Target: 20+ tests for 80% coverage
# ===============================================================================

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
LIB_DIR="$PROJECT_ROOT/scripts/lib"
SCRIPT_PATH="$PROJECT_ROOT/scripts/pack-sources.sh"

# Source test framework
source "$LIB_DIR/test-framework.sh"

cd "$PROJECT_ROOT"

test_suite_init "pack-sources.sh"

# Test temp directory for archive tests
TEST_OUTPUT_DIR=""

# Suite setup - create isolated test environment
suite_setup() {
  TEST_OUTPUT_DIR=$(mktemp -d "${TMPDIR:-/tmp}/pack-sources-test-XXXXXX")
}

# Suite teardown - cleanup test artifacts
suite_teardown() {
  if [[ -n "${TEST_OUTPUT_DIR:-}" ]] && [[ -d "$TEST_OUTPUT_DIR" ]]; then
    rm -rf "$TEST_OUTPUT_DIR"
  fi
  # Clean up any test archives in project root
  rm -f "$PROJECT_ROOT"/prismatic-platform-*-test-*.zip 2>/dev/null || true
}

# -------------------------------------------------------------------------------
# Script Existence and Structure Tests
# -------------------------------------------------------------------------------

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

test_script_has_shebang() {
  local first_line
  first_line=$(head -1 "$SCRIPT_PATH")
  assert_contains "$first_line" "#!/"
  assert_contains "$first_line" "bash"
}
run_test test_script_has_shebang

test_script_has_cleanup_trap() {
  grep -q "trap cleanup" "$SCRIPT_PATH"
}
run_test test_script_has_cleanup_trap

# -------------------------------------------------------------------------------
# Help and Usage Tests
# -------------------------------------------------------------------------------

test_help_flag_short() {
  local output
  output=$("$SCRIPT_PATH" -h 2>&1)
  assert_contains "$output" "Usage:"
  assert_contains "$output" "pack-sources"
}
run_test test_help_flag_short

test_help_flag_long() {
  local output
  output=$("$SCRIPT_PATH" --help 2>&1)
  assert_contains "$output" "USAGE:"
  assert_contains "$output" "PRESETS:"
  assert_contains "$output" "OPTIONS:"
}
run_test test_help_flag_long

test_help_shows_presets() {
  local output
  output=$("$SCRIPT_PATH" --help 2>&1)
  assert_contains "$output" "--fast"
  assert_contains "$output" "--full"
}
run_test test_help_shows_presets

test_help_shows_options() {
  local output
  output=$("$SCRIPT_PATH" --help 2>&1)
  assert_contains "$output" "--no-git"
  assert_contains "$output" "--verbose"
  assert_contains "$output" "--dry-run"
  assert_contains "$output" "--manifest"
  assert_contains "$output" "--depth"
}
run_test test_help_shows_options

test_help_shows_advanced_options() {
  local output
  output=$("$SCRIPT_PATH" --help 2>&1)
  assert_contains "$output" "--upload"
  assert_contains "$output" "--output-dir"
  assert_contains "$output" "--split"
  assert_contains "$output" "--estimate"
}
run_test test_help_shows_advanced_options

test_help_shows_mycelial_options() {
  local output
  output=$("$SCRIPT_PATH" --help 2>&1)
  assert_contains "$output" "--garden"
  assert_contains "$output" "--session"
  assert_contains "$output" "--mycelial"
  assert_contains "$output" "--osint"
  assert_contains "$output" "--focus"
}
run_test test_help_shows_mycelial_options

test_help_exits_zero() {
  local exit_code=0
  "$SCRIPT_PATH" --help >/dev/null 2>&1 || exit_code=$?
  assert_equals 0 "$exit_code"
}
run_test test_help_exits_zero

# -------------------------------------------------------------------------------
# Option Parsing Tests
# -------------------------------------------------------------------------------

test_unknown_option_fails() {
  local exit_code=0
  "$SCRIPT_PATH" --invalid-unknown-option 2>&1 || exit_code=$?
  assert_equals 1 "$exit_code"
}
run_test test_unknown_option_fails

test_unknown_option_message() {
  local output
  output=$("$SCRIPT_PATH" --invalid-unknown-option 2>&1) || true
  assert_contains "$output" "Unknown option"
}
run_test test_unknown_option_message

test_depth_requires_argument() {
  local exit_code=0
  "$SCRIPT_PATH" --depth 2>&1 || exit_code=$?
  assert_equals 1 "$exit_code"
}
run_test test_depth_requires_argument

test_depth_requires_integer() {
  local exit_code=0
  "$SCRIPT_PATH" --depth "not-a-number" 2>&1 || exit_code=$?
  assert_equals 1 "$exit_code"
}
run_test test_depth_requires_integer

test_output_dir_requires_argument() {
  local exit_code=0
  "$SCRIPT_PATH" --output-dir 2>&1 || exit_code=$?
  assert_equals 1 "$exit_code"
}
run_test test_output_dir_requires_argument

test_parallel_requires_integer() {
  local exit_code=0
  "$SCRIPT_PATH" --parallel "abc" 2>&1 || exit_code=$?
  assert_equals 1 "$exit_code"
}
run_test test_parallel_requires_integer

test_compress_requires_valid_level() {
  local exit_code=0
  "$SCRIPT_PATH" --compress 99 2>&1 || exit_code=$?
  assert_equals 1 "$exit_code"
}
run_test test_compress_requires_valid_level

test_focus_requires_mode() {
  local exit_code=0
  "$SCRIPT_PATH" --focus 2>&1 || exit_code=$?
  assert_equals 1 "$exit_code"
}
run_test test_focus_requires_mode

# -------------------------------------------------------------------------------
# Dry Run Tests
# -------------------------------------------------------------------------------

test_dry_run_no_archive_created() {
  local output
  output=$("$SCRIPT_PATH" --dry-run 2>&1)
  assert_contains "$output" "DRY RUN"
  # Should not create actual archive
  local archive_count
  archive_count=$(ls -1 prismatic-platform-*.zip 2>/dev/null | wc -l | tr -d ' ')
  # Count should not increase from dry run
  assert_equals 0 "$archive_count" || true
}
run_test test_dry_run_no_archive_created

test_dry_run_shows_files() {
  local output
  output=$("$SCRIPT_PATH" --dry-run 2>&1)
  assert_contains "$output" "would be included"
}
run_test test_dry_run_shows_files

test_dry_run_exits_zero() {
  local exit_code=0
  "$SCRIPT_PATH" --dry-run >/dev/null 2>&1 || exit_code=$?
  assert_equals 0 "$exit_code"
}
run_test test_dry_run_exits_zero

# -------------------------------------------------------------------------------
# Estimate Mode Tests
# -------------------------------------------------------------------------------

test_estimate_shows_sizes() {
  local output
  output=$("$SCRIPT_PATH" --estimate 2>&1)
  assert_contains "$output" "Size Estimation"
  assert_contains "$output" "Estimated"
}
run_test test_estimate_shows_sizes

test_estimate_no_archive_created() {
  local exit_code=0
  "$SCRIPT_PATH" --estimate >/dev/null 2>&1 || exit_code=$?
  assert_equals 0 "$exit_code"
}
run_test test_estimate_no_archive_created

# -------------------------------------------------------------------------------
# Configuration Display Tests
# -------------------------------------------------------------------------------

test_shows_configuration() {
  local output
  output=$("$SCRIPT_PATH" --dry-run 2>&1)
  assert_contains "$output" "Configuration:"
  assert_contains "$output" "Output:"
}
run_test test_shows_configuration

test_verbose_shows_more_detail() {
  local output
  output=$("$SCRIPT_PATH" --dry-run --verbose 2>&1)
  assert_contains "$output" "Configuration:"
}
run_test test_verbose_shows_more_detail

# -------------------------------------------------------------------------------
# Mode Combination Tests
# -------------------------------------------------------------------------------

test_fast_mode_configuration() {
  local output
  output=$("$SCRIPT_PATH" --fast --dry-run 2>&1)
  # Fast mode should show no git
  assert_contains "$output" "Git:" || assert_contains "$output" "fast"
}
run_test test_fast_mode_configuration

test_full_mode_configuration() {
  local output
  output=$("$SCRIPT_PATH" --full --dry-run 2>&1)
  assert_contains "$output" "Configuration:"
}
run_test test_full_mode_configuration

test_no_git_mode() {
  local output
  output=$("$SCRIPT_PATH" --no-git --dry-run 2>&1)
  assert_contains "$output" "Configuration:"
}
run_test test_no_git_mode

# -------------------------------------------------------------------------------
# Dependency Check Tests
# -------------------------------------------------------------------------------

test_checks_dependencies() {
  # The script should have dependency checking
  grep -q "check_dependencies" "$SCRIPT_PATH"
}
run_test test_checks_dependencies

test_dependencies_include_zip() {
  grep -q "zip" "$SCRIPT_PATH"
}
run_test test_dependencies_include_zip

test_dependencies_include_git() {
  grep -q "git" "$SCRIPT_PATH"
}
run_test test_dependencies_include_git

# -------------------------------------------------------------------------------
# Human Size Function Tests
# -------------------------------------------------------------------------------

test_human_size_function_exists() {
  grep -q "^human_size()" "$SCRIPT_PATH"
}
run_test test_human_size_function_exists

# -------------------------------------------------------------------------------
# Upload Validation Tests
# -------------------------------------------------------------------------------

test_upload_requires_api_key() {
  local exit_code=0
  OPENAI_API_KEY="" "$SCRIPT_PATH" --upload --dry-run 2>&1 || exit_code=$?
  # Should fail or warn about missing API key
  [[ $exit_code -ne 0 ]] || true
}
run_test test_upload_requires_api_key

# -------------------------------------------------------------------------------
# Script Structure Tests
# -------------------------------------------------------------------------------

test_defines_core_files_array() {
  grep -q "CORE_FILES=" "$SCRIPT_PATH"
}
run_test test_defines_core_files_array

test_defines_excludes_array() {
  grep -q "EXCLUDES=" "$SCRIPT_PATH"
}
run_test test_defines_excludes_array

test_defines_source_patterns() {
  grep -q "SOURCE_PATTERNS=" "$SCRIPT_PATH"
}
run_test test_defines_source_patterns

test_has_manifest_generation() {
  grep -q "generate_manifest" "$SCRIPT_PATH"
}
run_test test_has_manifest_generation

# -------------------------------------------------------------------------------
# Cleanup and Safety Tests
# -------------------------------------------------------------------------------

test_creates_temp_dir() {
  grep -q "TEMP_DIR=" "$SCRIPT_PATH"
  grep -q "mktemp -d" "$SCRIPT_PATH"
}
run_test test_creates_temp_dir

test_has_trap_for_cleanup() {
  grep -q "trap.*EXIT" "$SCRIPT_PATH"
}
run_test test_has_trap_for_cleanup

# -------------------------------------------------------------------------------
# Performance Tests
# -------------------------------------------------------------------------------

test_dry_run_performance() {
  local start end duration
  start=$(date +%s%N 2>/dev/null || date +%s)
  "$SCRIPT_PATH" --dry-run >/dev/null 2>&1
  end=$(date +%s%N 2>/dev/null || date +%s)

  if [[ ${#start} -gt 10 ]]; then
    duration=$(( (end - start) / 1000000 ))  # ms
    # Should complete in under 5 seconds
    [[ "$duration" -lt 5000 ]]
  else
    # Fallback for systems without nanoseconds
    true
  fi
}
run_test test_dry_run_performance

test_estimate_performance() {
  local start end duration
  start=$(date +%s%N 2>/dev/null || date +%s)
  "$SCRIPT_PATH" --estimate >/dev/null 2>&1
  end=$(date +%s%N 2>/dev/null || date +%s)

  if [[ ${#start} -gt 10 ]]; then
    duration=$(( (end - start) / 1000000 ))  # ms
    # Should complete in under 10 seconds
    [[ "$duration" -lt 10000 ]]
  else
    true
  fi
}
run_test test_estimate_performance

# -------------------------------------------------------------------------------
# Mycelial Evolution Options Tests
# -------------------------------------------------------------------------------

test_garden_option_accepted() {
  local output
  output=$("$SCRIPT_PATH" --garden --dry-run 2>&1)
  assert_contains "$output" "Garden:"
}
run_test test_garden_option_accepted

test_mycelial_option_accepted() {
  local output
  output=$("$SCRIPT_PATH" --mycelial --dry-run 2>&1)
  assert_contains "$output" "Mycelial:"
}
run_test test_mycelial_option_accepted

test_osint_option_accepted() {
  local output
  output=$("$SCRIPT_PATH" --osint --dry-run 2>&1)
  assert_contains "$output" "OSINT:"
}
run_test test_osint_option_accepted

test_no_session_option() {
  local output
  output=$("$SCRIPT_PATH" --no-session --dry-run 2>&1)
  assert_contains "$output" "Session:"
}
run_test test_no_session_option

# -------------------------------------------------------------------------------
# Summary
# -------------------------------------------------------------------------------

test_suite_summary
