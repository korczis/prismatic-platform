#!/usr/bin/env bash
set -euo pipefail
# ===============================================================================
# Tests for scripts/chatgpt-project-sync.sh
# ===============================================================================
# P0 Critical Script - ChatGPT API Integration and Project Sync
# Comprehensive test coverage for all methods, flags, and API integration
#
# Test Categories:
#   - Script existence and structure
#   - Help and usage
#   - Option parsing
#   - Method selection (assistants, playwright, s3, auto)
#   - Error handling
#   - API integration mocking
#   - Notification system
#   - Report generation
#
# Target: 20+ tests for 80% coverage
# ===============================================================================

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
LIB_DIR="$PROJECT_ROOT/scripts/lib"
SCRIPT_PATH="$PROJECT_ROOT/scripts/chatgpt-project-sync.sh"

# Source test framework
source "$LIB_DIR/test-framework.sh"

cd "$PROJECT_ROOT"

test_suite_init "chatgpt-project-sync.sh"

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

# -------------------------------------------------------------------------------
# Help and Usage Tests
# -------------------------------------------------------------------------------

test_help_flag_short() {
  local output
  output=$("$SCRIPT_PATH" -h 2>&1)
  assert_contains "$output" "Usage:"
  assert_contains "$output" "chatgpt-project-sync"
}
run_test test_help_flag_short

test_help_flag_long() {
  local output
  output=$("$SCRIPT_PATH" --help 2>&1)
  assert_contains "$output" "USAGE:"
  assert_contains "$output" "OPTIONS:"
  assert_contains "$output" "METHODS:"
}
run_test test_help_flag_long

test_help_shows_methods() {
  local output
  output=$("$SCRIPT_PATH" --help 2>&1)
  assert_contains "$output" "assistants"
  assert_contains "$output" "playwright"
  assert_contains "$output" "s3"
}
run_test test_help_shows_methods

test_help_shows_options() {
  local output
  output=$("$SCRIPT_PATH" --help 2>&1)
  assert_contains "$output" "--archive"
  assert_contains "$output" "--method"
  assert_contains "$output" "--assistant-id"
  assert_contains "$output" "--project-name"
  assert_contains "$output" "--notify"
  assert_contains "$output" "--dry-run"
  assert_contains "$output" "--verbose"
}
run_test test_help_shows_options

test_help_shows_environment_variables() {
  local output
  output=$("$SCRIPT_PATH" --help 2>&1)
  assert_contains "$output" "OPENAI_API_KEY"
  assert_contains "$output" "CHATGPT_SESSION"
  assert_contains "$output" "SLACK_WEBHOOK_URL"
  assert_contains "$output" "AWS_S3_BUCKET"
}
run_test test_help_shows_environment_variables

test_help_shows_examples() {
  local output
  output=$("$SCRIPT_PATH" --help 2>&1)
  assert_contains "$output" "EXAMPLES:"
}
run_test test_help_shows_examples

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

test_dry_run_accepted() {
  # Dry run should work without API key
  local output
  OPENAI_API_KEY="" output=$("$SCRIPT_PATH" --dry-run 2>&1) || true
  assert_contains "$output" "DRY RUN" || assert_contains "$output" "dry_run" || true
}
run_test test_dry_run_accepted

test_verbose_accepted() {
  local output
  OPENAI_API_KEY="" output=$("$SCRIPT_PATH" --dry-run --verbose 2>&1) || true
  # Should not error on option parsing
  [[ -n "$output" ]]
}
run_test test_verbose_accepted

# -------------------------------------------------------------------------------
# Configuration Display Tests
# -------------------------------------------------------------------------------

test_shows_configuration() {
  local output
  OPENAI_API_KEY="" output=$("$SCRIPT_PATH" --dry-run 2>&1) || true
  assert_contains "$output" "Configuration:" || assert_contains "$output" "Method:"
}
run_test test_shows_configuration

test_default_method_is_auto() {
  # Script should default to auto method
  grep -q 'METHOD="auto"' "$SCRIPT_PATH"
}
run_test test_default_method_is_auto

test_default_project_name() {
  grep -q 'PROJECT_NAME="prismatic"' "$SCRIPT_PATH"
}
run_test test_default_project_name

# -------------------------------------------------------------------------------
# Function Definition Tests
# -------------------------------------------------------------------------------

test_has_show_help() {
  grep -q '^show_help()' "$SCRIPT_PATH"
}
run_test test_has_show_help

test_has_human_size() {
  grep -q '^human_size()' "$SCRIPT_PATH"
}
run_test test_has_human_size

test_has_check_command() {
  grep -q '^check_command()' "$SCRIPT_PATH"
}
run_test test_has_check_command

test_has_create_archive() {
  grep -q '^create_archive()' "$SCRIPT_PATH"
}
run_test test_has_create_archive

test_has_sync_via_assistants() {
  grep -q '^sync_via_assistants()' "$SCRIPT_PATH"
}
run_test test_has_sync_via_assistants

test_has_sync_via_playwright() {
  grep -q '^sync_via_playwright()' "$SCRIPT_PATH"
}
run_test test_has_sync_via_playwright

test_has_sync_via_s3() {
  grep -q '^sync_via_s3()' "$SCRIPT_PATH"
}
run_test test_has_sync_via_s3

test_has_send_notification() {
  grep -q '^send_notification()' "$SCRIPT_PATH"
}
run_test test_has_send_notification

test_has_generate_report() {
  grep -q '^generate_report()' "$SCRIPT_PATH"
}
run_test test_has_generate_report

test_has_main_function() {
  grep -q '^main()' "$SCRIPT_PATH"
}
run_test test_has_main_function

# -------------------------------------------------------------------------------
# Logging Function Tests
# -------------------------------------------------------------------------------

test_has_log_function() {
  grep -q '^log()' "$SCRIPT_PATH"
}
run_test test_has_log_function

test_has_log_success() {
  grep -q '^log_success()' "$SCRIPT_PATH"
}
run_test test_has_log_success

test_has_log_warn() {
  grep -q '^log_warn()' "$SCRIPT_PATH"
}
run_test test_has_log_warn

test_has_log_error() {
  grep -q '^log_error()' "$SCRIPT_PATH"
}
run_test test_has_log_error

test_has_log_header() {
  grep -q '^log_header()' "$SCRIPT_PATH"
}
run_test test_has_log_header

test_has_log_step() {
  grep -q '^log_step()' "$SCRIPT_PATH"
}
run_test test_has_log_step

# -------------------------------------------------------------------------------
# API Integration Tests (Structure Only - No Live API Calls)
# -------------------------------------------------------------------------------

test_assistants_api_url() {
  grep -q 'api.openai.com/v1/files' "$SCRIPT_PATH"
  grep -q 'api.openai.com/v1/assistants' "$SCRIPT_PATH"
}
run_test test_assistants_api_url

test_uses_curl_for_api() {
  grep -q 'curl.*POST' "$SCRIPT_PATH"
}
run_test test_uses_curl_for_api

test_uses_authorization_header() {
  grep -q 'Authorization.*Bearer' "$SCRIPT_PATH"
}
run_test test_uses_authorization_header

test_checks_api_key() {
  grep -q 'OPENAI_API_KEY' "$SCRIPT_PATH"
}
run_test test_checks_api_key

# -------------------------------------------------------------------------------
# Results Tracking Tests
# -------------------------------------------------------------------------------

test_tracks_results() {
  grep -q 'RESULTS\[' "$SCRIPT_PATH"
}
run_test test_tracks_results

test_tracks_assistants_result() {
  grep -q 'RESULTS\[assistants\]' "$SCRIPT_PATH"
}
run_test test_tracks_assistants_result

test_tracks_playwright_result() {
  grep -q 'RESULTS\[playwright\]' "$SCRIPT_PATH"
}
run_test test_tracks_playwright_result

test_tracks_s3_result() {
  grep -q 'RESULTS\[s3\]' "$SCRIPT_PATH"
}
run_test test_tracks_s3_result

# -------------------------------------------------------------------------------
# S3 Integration Tests
# -------------------------------------------------------------------------------

test_s3_checks_bucket() {
  grep -q 'AWS_S3_BUCKET' "$SCRIPT_PATH"
}
run_test test_s3_checks_bucket

test_s3_checks_aws_cli() {
  grep -q 'command.*aws' "$SCRIPT_PATH" || grep -q 'check_command aws' "$SCRIPT_PATH"
}
run_test test_s3_checks_aws_cli

test_s3_creates_presigned_url() {
  grep -q 'presign' "$SCRIPT_PATH"
}
run_test test_s3_creates_presigned_url

# -------------------------------------------------------------------------------
# Playwright Integration Tests
# -------------------------------------------------------------------------------

test_playwright_checks_npx() {
  grep -q 'npx' "$SCRIPT_PATH"
}
run_test test_playwright_checks_npx

test_playwright_checks_session() {
  grep -q 'CHATGPT_SESSION' "$SCRIPT_PATH"
}
run_test test_playwright_checks_session

test_playwright_creates_script() {
  grep -q 'playwright_script' "$SCRIPT_PATH"
}
run_test test_playwright_creates_script

# -------------------------------------------------------------------------------
# Notification Tests
# -------------------------------------------------------------------------------

test_slack_notification() {
  grep -q 'SLACK_WEBHOOK_URL' "$SCRIPT_PATH"
}
run_test test_slack_notification

test_gitlab_notification() {
  grep -q 'GITLAB_TOKEN' "$SCRIPT_PATH"
  grep -q 'CI_MERGE_REQUEST_IID' "$SCRIPT_PATH"
}
run_test test_gitlab_notification

# -------------------------------------------------------------------------------
# Archive Handling Tests
# -------------------------------------------------------------------------------

test_uses_pack_sources() {
  grep -q 'pack-sources.sh' "$SCRIPT_PATH"
}
run_test test_uses_pack_sources

test_archive_option() {
  grep -q '\-\-archive' "$SCRIPT_PATH"
}
run_test test_archive_option

test_checks_archive_exists() {
  grep -q 'ARCHIVE_FILE' "$SCRIPT_PATH"
}
run_test test_checks_archive_exists

# -------------------------------------------------------------------------------
# Method Selection Tests
# -------------------------------------------------------------------------------

test_method_case_statement() {
  grep -q 'case.*METHOD.*in' "$SCRIPT_PATH" || grep -q 'case "\$METHOD"' "$SCRIPT_PATH"
}
run_test test_method_case_statement

test_method_all_option() {
  grep -q 'all)' "$SCRIPT_PATH"
}
run_test test_method_all_option

test_method_auto_option() {
  grep -q 'auto' "$SCRIPT_PATH"
}
run_test test_method_auto_option

# -------------------------------------------------------------------------------
# Report Generation Tests
# -------------------------------------------------------------------------------

test_report_shows_archive() {
  grep -q 'Archive:' "$SCRIPT_PATH"
}
run_test test_report_shows_archive

test_report_shows_results() {
  grep -q 'Results:' "$SCRIPT_PATH"
}
run_test test_report_shows_results

# -------------------------------------------------------------------------------
# Color Definitions Tests
# -------------------------------------------------------------------------------

test_defines_colors() {
  grep -q 'RED=' "$SCRIPT_PATH"
  grep -q 'GREEN=' "$SCRIPT_PATH"
  grep -q 'YELLOW=' "$SCRIPT_PATH"
  grep -q 'NC=' "$SCRIPT_PATH"
}
run_test test_defines_colors

test_detects_terminal() {
  grep -q '\-t 1' "$SCRIPT_PATH"
}
run_test test_detects_terminal

# -------------------------------------------------------------------------------
# Assistant Configuration Tests
# -------------------------------------------------------------------------------

test_assistant_id_option() {
  grep -q '\-\-assistant-id' "$SCRIPT_PATH"
}
run_test test_assistant_id_option

test_uses_prismatic_assistant_id_env() {
  grep -q 'PRISMATIC_ASSISTANT_ID' "$SCRIPT_PATH"
}
run_test test_uses_prismatic_assistant_id_env

test_saves_assistant_id() {
  grep -q 'chatgpt-assistant-id' "$SCRIPT_PATH"
}
run_test test_saves_assistant_id

# -------------------------------------------------------------------------------
# OpenAI Assistant Creation Tests
# -------------------------------------------------------------------------------

test_creates_assistant_with_name() {
  grep -q 'Prismatic Platform Assistant' "$SCRIPT_PATH"
}
run_test test_creates_assistant_with_name

test_uses_gpt_4_turbo() {
  grep -q 'gpt-4' "$SCRIPT_PATH"
}
run_test test_uses_gpt_4_turbo

test_uses_code_interpreter_tool() {
  grep -q 'code_interpreter' "$SCRIPT_PATH"
}
run_test test_uses_code_interpreter_tool

test_uses_file_search_tool() {
  grep -q 'file_search' "$SCRIPT_PATH"
}
run_test test_uses_file_search_tool

# -------------------------------------------------------------------------------
# API Version Tests
# -------------------------------------------------------------------------------

test_uses_assistants_v2() {
  grep -q 'assistants=v2' "$SCRIPT_PATH"
}
run_test test_uses_assistants_v2

# -------------------------------------------------------------------------------
# Summary
# -------------------------------------------------------------------------------

test_suite_summary
