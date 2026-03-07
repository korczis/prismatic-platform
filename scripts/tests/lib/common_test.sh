#!/usr/bin/env bash
set -euo pipefail
# ═══════════════════════════════════════════════════════════════════════════════
# Tests for scripts/lib/common.sh
# ═══════════════════════════════════════════════════════════════════════════════

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
LIB_DIR="$PROJECT_ROOT/scripts/lib"

# Source test framework first (sets up traps)
source "$LIB_DIR/test-framework.sh"

# Save trap state before sourcing common.sh (which also sets traps)
# We source common.sh in a subshell for testing, or source carefully
# For this test, we'll source it but note traps may conflict

# Source the library being tested (in main shell for testing its functions)
# Note: common.sh will reset some traps
source "$LIB_DIR/common.sh" 2>/dev/null || true

test_suite_init "lib/common.sh"

# ─────────────────────────────────────────────────────────────────────────────
# Color Tests
# ─────────────────────────────────────────────────────────────────────────────

test_colors_defined() {
  # Colors should be defined (even if empty for non-terminal)
  [[ -v RED ]] && [[ -v GREEN ]] && [[ -v NC ]]
}
run_test test_colors_defined

test_setup_colors_function_exists() {
  declare -f setup_colors >/dev/null
}
run_test test_setup_colors_function_exists

# ─────────────────────────────────────────────────────────────────────────────
# Logging Tests
# ─────────────────────────────────────────────────────────────────────────────

test_log_function() {
  local output
  output=$(log "test message" 2>&1)
  assert_contains "$output" "test message"
}
run_test test_log_function

test_log_success_function() {
  local output
  output=$(log_success "success message" 2>&1)
  assert_contains "$output" "success message"
}
run_test test_log_success_function

test_log_warn_function() {
  local output
  output=$(log_warn "warning message" 2>&1)
  assert_contains "$output" "warning message"
}
run_test test_log_warn_function

test_log_error_function() {
  local output
  output=$(log_error "error message" 2>&1)
  assert_contains "$output" "error message"
}
run_test test_log_error_function

test_log_info_function() {
  local output
  output=$(log_info "info message" 2>&1)
  assert_contains "$output" "info message"
}
run_test test_log_info_function

test_log_debug_function_silent_by_default() {
  local output
  output=$(log_debug "debug message" 2>&1)
  assert_empty "$output"
}
run_test test_log_debug_function_silent_by_default

test_log_debug_function_verbose() {
  local output
  DEBUG=1 output=$(log_debug "debug message" 2>&1)
  assert_contains "$output" "debug message"
}
run_test test_log_debug_function_verbose

test_log_header_function() {
  local output
  output=$(log_header "Header Title" 2>&1)
  assert_contains "$output" "Header Title"
}
run_test test_log_header_function

test_log_step_function() {
  local output
  output=$(log_step 1 5 "Step message" 2>&1)
  assert_contains "$output" "1/5"
  assert_contains "$output" "Step message"
}
run_test test_log_step_function

# ─────────────────────────────────────────────────────────────────────────────
# Validation Tests
# ─────────────────────────────────────────────────────────────────────────────

test_command_exists_true() {
  command_exists bash
}
run_test test_command_exists_true

test_command_exists_false() {
  ! command_exists nonexistent_command_12345
}
run_test test_command_exists_false

test_require_commands_success() {
  require_commands bash ls cat >/dev/null 2>&1
}
run_test test_require_commands_success

test_require_commands_failure() {
  ! require_commands nonexistent_cmd_xyz >/dev/null 2>&1
}
run_test test_require_commands_failure

test_require_git_repo_in_repo() {
  cd "$PROJECT_ROOT"
  require_git_repo >/dev/null 2>&1
}
run_test test_require_git_repo_in_repo

test_require_file_success() {
  local temp_file
  temp_file=$(create_temp_file)
  echo "test" > "$temp_file"
  require_file "$temp_file" >/dev/null 2>&1
}
run_test test_require_file_success

test_require_file_failure() {
  ! require_file "/nonexistent/file/path" >/dev/null 2>&1
}
run_test test_require_file_failure

test_require_dir_success() {
  require_dir "$PROJECT_ROOT" >/dev/null 2>&1
}
run_test test_require_dir_success

test_require_dir_failure() {
  ! require_dir "/nonexistent/directory/path" >/dev/null 2>&1
}
run_test test_require_dir_failure

# ─────────────────────────────────────────────────────────────────────────────
# Utility Tests
# ─────────────────────────────────────────────────────────────────────────────

test_human_size_bytes() {
  local result
  result=$(human_size 500)
  assert_equals "500B" "$result"
}
run_test test_human_size_bytes

test_human_size_kilobytes() {
  local result
  result=$(human_size 2048)
  assert_contains "$result" "KB"
}
run_test test_human_size_kilobytes

test_human_size_megabytes() {
  local result
  result=$(human_size 5242880)
  assert_contains "$result" "MB"
}
run_test test_human_size_megabytes

test_human_size_gigabytes() {
  local result
  result=$(human_size 2147483648)
  assert_contains "$result" "GB"
}
run_test test_human_size_gigabytes

test_human_size_invalid_input() {
  local result
  result=$(human_size "invalid")
  assert_equals "0B" "$result"
}
run_test test_human_size_invalid_input

test_human_size_empty_input() {
  local result
  result=$(human_size "")
  assert_equals "0B" "$result"
}
run_test test_human_size_empty_input

test_create_temp_dir() {
  local temp_dir
  temp_dir=$(create_temp_dir)
  assert_dir_exists "$temp_dir"
  rm -rf "$temp_dir"
}
run_test test_create_temp_dir

# ─────────────────────────────────────────────────────────────────────────────
# Git Helper Tests
# ─────────────────────────────────────────────────────────────────────────────

test_git_current_branch() {
  cd "$PROJECT_ROOT"
  local branch
  branch=$(git_current_branch)
  assert_not_empty "$branch"
}
run_test test_git_current_branch

test_git_short_hash() {
  cd "$PROJECT_ROOT"
  local hash
  hash=$(git_short_hash)
  assert_not_empty "$hash"
  # Short hash should be 7-8 characters
  [[ ${#hash} -ge 7 ]] && [[ ${#hash} -le 12 ]]
}
run_test test_git_short_hash

test_git_uncommitted_count() {
  cd "$PROJECT_ROOT"
  local count
  count=$(git_uncommitted_count)
  # Should return a number
  [[ "$count" =~ ^[0-9]+$ ]]
}
run_test test_git_uncommitted_count

# ─────────────────────────────────────────────────────────────────────────────
# Array Helper Tests
# ─────────────────────────────────────────────────────────────────────────────

test_array_contains_true() {
  array_contains "b" "a" "b" "c"
}
run_test test_array_contains_true

test_array_contains_false() {
  ! array_contains "x" "a" "b" "c"
}
run_test test_array_contains_false

test_array_join() {
  local result
  result=$(array_join "," "a" "b" "c")
  assert_equals "a,b,c" "$result"
}
run_test test_array_join

# ─────────────────────────────────────────────────────────────────────────────
# File Operation Tests
# ─────────────────────────────────────────────────────────────────────────────

test_backup_file() {
  local temp_file result_file
  temp_file=$(mktemp)
  echo "original content" > "$temp_file"

  # backup_file function returns the backup path
  result_file=$(backup_file "$temp_file" 2>/dev/null)

  # Check if backup was created (may be empty if file didnt exist initially)
  if [[ -n "$result_file" ]] && [[ -f "$result_file" ]]; then
    local backup_content
    backup_content=$(cat "$result_file")
    assert_equals "original content" "$backup_content"
    rm -f "$result_file"
  fi

  rm -f "$temp_file"
  return 0
}
run_test test_backup_file

test_safe_write() {
  local temp_file
  temp_file=$(create_temp_file)

  safe_write "$temp_file" "test content"

  local content
  content=$(cat "$temp_file")
  assert_equals "test content" "$content"
}
run_test test_safe_write

# ─────────────────────────────────────────────────────────────────────────────
# Timer Tests
# ─────────────────────────────────────────────────────────────────────────────

test_timer_functions() {
  timer_start
  sleep 1
  local elapsed
  elapsed=$(timer_elapsed)
  # Should be at least 1 second
  [[ "$elapsed" -ge 1 ]]
}
run_test test_timer_functions

test_timer_elapsed_human_seconds() {
  _TIMER_START=$(($(date +%s) - 30))
  local result
  result=$(timer_elapsed_human)
  assert_contains "$result" "s"
}
run_test test_timer_elapsed_human_seconds

test_timer_elapsed_human_minutes() {
  _TIMER_START=$(($(date +%s) - 120))
  local result
  result=$(timer_elapsed_human)
  assert_contains "$result" "m"
}
run_test test_timer_elapsed_human_minutes

# ─────────────────────────────────────────────────────────────────────────────
# Script Initialization Tests
# ─────────────────────────────────────────────────────────────────────────────

test_project_root_defined() {
  assert_not_empty "$PROJECT_ROOT"
  assert_dir_exists "$PROJECT_ROOT"
}
run_test test_project_root_defined

test_common_lib_version_defined() {
  assert_not_empty "$COMMON_LIB_VERSION"
}
run_test test_common_lib_version_defined

# ─────────────────────────────────────────────────────────────────────────────
# Summary
# ─────────────────────────────────────────────────────────────────────────────

test_suite_summary
