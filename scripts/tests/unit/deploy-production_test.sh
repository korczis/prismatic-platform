#!/usr/bin/env bash
set -euo pipefail
# ===============================================================================
# Tests for scripts/deploy-production.sh
# ===============================================================================
# P0 Critical Script - Production Deployment Safety
# Comprehensive test coverage for deployment modes, prerequisites, and safety
#
# Test Categories:
#   - Script existence and structure
#   - Help and usage
#   - Mode parsing (staging, production, rollback, status)
#   - Prerequisite checking
#   - Safety mechanisms
#   - Configuration validation
#   - Error handling
#   - Function definitions
#
# Target: 20+ tests for 80% coverage
# ===============================================================================

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
LIB_DIR="$PROJECT_ROOT/scripts/lib"
SCRIPT_PATH="$PROJECT_ROOT/scripts/deploy-production.sh"

# Source test framework
source "$LIB_DIR/test-framework.sh"

cd "$PROJECT_ROOT"

test_suite_init "deploy-production.sh"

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
  grep -q "set -.*euo pipefail" "$SCRIPT_PATH"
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

test_invalid_command_shows_usage() {
  local output
  output=$("$SCRIPT_PATH" invalid_command 2>&1) || true
  assert_contains "$output" "Usage:"
}
run_test test_invalid_command_shows_usage

test_usage_shows_commands() {
  local output
  output=$("$SCRIPT_PATH" invalid 2>&1) || true
  assert_contains "$output" "staging"
  assert_contains "$output" "production"
  assert_contains "$output" "rollback"
  assert_contains "$output" "status"
}
run_test test_usage_shows_commands

test_usage_shows_examples() {
  local output
  output=$("$SCRIPT_PATH" invalid 2>&1) || true
  assert_contains "$output" "Examples:"
}
run_test test_usage_shows_examples

test_usage_exits_nonzero() {
  local exit_code=0
  "$SCRIPT_PATH" invalid 2>&1 || exit_code=$?
  assert_equals 1 "$exit_code"
}
run_test test_usage_exits_nonzero

# -------------------------------------------------------------------------------
# Configuration Tests
# -------------------------------------------------------------------------------

test_defines_staging_app() {
  grep -q 'STAGING_APP=' "$SCRIPT_PATH"
}
run_test test_defines_staging_app

test_defines_production_app() {
  grep -q 'PRODUCTION_APP=' "$SCRIPT_PATH"
}
run_test test_defines_production_app

test_defines_region() {
  grep -q 'REGION=' "$SCRIPT_PATH"
}
run_test test_defines_region

test_defines_health_check_retries() {
  grep -q 'HEALTH_CHECK_RETRIES=' "$SCRIPT_PATH"
}
run_test test_defines_health_check_retries

test_defines_health_check_interval() {
  grep -q 'HEALTH_CHECK_INTERVAL=' "$SCRIPT_PATH"
}
run_test test_defines_health_check_interval

test_defines_post_deploy_monitoring() {
  grep -q 'POST_DEPLOY_MONITORING=' "$SCRIPT_PATH"
}
run_test test_defines_post_deploy_monitoring

# -------------------------------------------------------------------------------
# Function Definition Tests
# -------------------------------------------------------------------------------

test_has_check_prerequisites() {
  grep -q '^check_prerequisites()' "$SCRIPT_PATH"
}
run_test test_has_check_prerequisites

test_has_verify_local_build() {
  grep -q '^verify_local_build()' "$SCRIPT_PATH"
}
run_test test_has_verify_local_build

test_has_run_tests() {
  grep -q '^run_tests()' "$SCRIPT_PATH"
}
run_test test_has_run_tests

test_has_deploy_staging() {
  grep -q '^deploy_staging()' "$SCRIPT_PATH"
}
run_test test_has_deploy_staging

test_has_deploy_production() {
  grep -q '^deploy_production()' "$SCRIPT_PATH"
}
run_test test_has_deploy_production

test_has_show_status() {
  grep -q '^show_status()' "$SCRIPT_PATH"
}
run_test test_has_show_status

test_has_verify_secrets() {
  grep -q '^verify_secrets()' "$SCRIPT_PATH"
}
run_test test_has_verify_secrets

test_has_perform_rollback() {
  grep -q '^perform_rollback()' "$SCRIPT_PATH"
}
run_test test_has_perform_rollback

test_has_monitor_deployment() {
  grep -q '^monitor_deployment()' "$SCRIPT_PATH"
}
run_test test_has_monitor_deployment

test_has_main_function() {
  grep -q '^main()' "$SCRIPT_PATH"
}
run_test test_has_main_function

# -------------------------------------------------------------------------------
# Logging Function Tests
# -------------------------------------------------------------------------------

test_has_print_step() {
  grep -q '^print_step()' "$SCRIPT_PATH"
}
run_test test_has_print_step

test_has_print_success() {
  grep -q '^print_success()' "$SCRIPT_PATH"
}
run_test test_has_print_success

test_has_print_warning() {
  grep -q '^print_warning()' "$SCRIPT_PATH"
}
run_test test_has_print_warning

test_has_print_error() {
  grep -q '^print_error()' "$SCRIPT_PATH"
}
run_test test_has_print_error

test_has_print_header() {
  grep -q '^print_header()' "$SCRIPT_PATH"
}
run_test test_has_print_header

# -------------------------------------------------------------------------------
# Safety Mechanism Tests
# -------------------------------------------------------------------------------

test_production_requires_confirmation() {
  # Production deployment should have user confirmation
  grep -q 'PRODUCTION' "$SCRIPT_PATH"
  grep -q 'read -r' "$SCRIPT_PATH"
}
run_test test_production_requires_confirmation

test_checks_fly_cli() {
  grep -q 'command -v fly' "$SCRIPT_PATH"
}
run_test test_checks_fly_cli

test_checks_fly_auth() {
  grep -q 'fly auth whoami' "$SCRIPT_PATH"
}
run_test test_checks_fly_auth

test_checks_required_secrets() {
  grep -q 'SECRET_KEY_BASE' "$SCRIPT_PATH"
  grep -q 'DATABASE_URL' "$SCRIPT_PATH"
}
run_test test_checks_required_secrets

# -------------------------------------------------------------------------------
# Health Check Tests
# -------------------------------------------------------------------------------

test_has_health_check_loop() {
  grep -q 'for i in' "$SCRIPT_PATH"
  grep -q 'health' "$SCRIPT_PATH"
}
run_test test_has_health_check_loop

test_uses_curl_for_health() {
  grep -q 'curl.*health' "$SCRIPT_PATH"
}
run_test test_uses_curl_for_health

# -------------------------------------------------------------------------------
# Fly.io Integration Tests
# -------------------------------------------------------------------------------

test_uses_fly_deploy() {
  grep -q 'fly deploy' "$SCRIPT_PATH"
}
run_test test_uses_fly_deploy

test_uses_fly_status() {
  grep -q 'fly status' "$SCRIPT_PATH"
}
run_test test_uses_fly_status

test_uses_fly_logs() {
  grep -q 'fly logs' "$SCRIPT_PATH"
}
run_test test_uses_fly_logs

test_uses_fly_scale() {
  grep -q 'fly scale' "$SCRIPT_PATH"
}
run_test test_uses_fly_scale

test_uses_fly_secrets() {
  grep -q 'fly secrets' "$SCRIPT_PATH"
}
run_test test_uses_fly_secrets

test_uses_fly_releases() {
  grep -q 'fly releases' "$SCRIPT_PATH"
}
run_test test_uses_fly_releases

# -------------------------------------------------------------------------------
# Deployment Strategy Tests
# -------------------------------------------------------------------------------

test_uses_rolling_strategy() {
  grep -q 'rolling' "$SCRIPT_PATH"
}
run_test test_uses_rolling_strategy

test_uses_wait_timeout() {
  grep -q 'wait-timeout' "$SCRIPT_PATH"
}
run_test test_uses_wait_timeout

test_uses_staging_config() {
  grep -q 'fly.staging.toml' "$SCRIPT_PATH"
}
run_test test_uses_staging_config

test_uses_production_config() {
  grep -q 'fly.prod.toml' "$SCRIPT_PATH"
}
run_test test_uses_production_config

# -------------------------------------------------------------------------------
# Color Output Tests
# -------------------------------------------------------------------------------

test_defines_colors() {
  grep -q 'RED=' "$SCRIPT_PATH"
  grep -q 'GREEN=' "$SCRIPT_PATH"
  grep -q 'YELLOW=' "$SCRIPT_PATH"
  grep -q 'NC=' "$SCRIPT_PATH"
}
run_test test_defines_colors

# -------------------------------------------------------------------------------
# Error Handling Tests
# -------------------------------------------------------------------------------

test_handles_unknown_command() {
  local exit_code=0
  "$SCRIPT_PATH" unknown_command_xyz 2>&1 || exit_code=$?
  assert_equals 1 "$exit_code"
}
run_test test_handles_unknown_command

# -------------------------------------------------------------------------------
# Case Statement Tests
# -------------------------------------------------------------------------------

test_has_case_statement() {
  grep -q 'case.*in' "$SCRIPT_PATH"
  grep -q 'staging)' "$SCRIPT_PATH"
  grep -q 'production)' "$SCRIPT_PATH"
  grep -q 'rollback)' "$SCRIPT_PATH"
  grep -q 'status)' "$SCRIPT_PATH"
}
run_test test_has_case_statement

# -------------------------------------------------------------------------------
# Next Steps Output Tests
# -------------------------------------------------------------------------------

test_shows_next_steps() {
  grep -q 'Next steps:' "$SCRIPT_PATH"
}
run_test test_shows_next_steps

test_mentions_health_endpoint() {
  grep -q '/health' "$SCRIPT_PATH"
}
run_test test_mentions_health_endpoint

test_mentions_deep_health() {
  grep -q '/health/deep' "$SCRIPT_PATH"
}
run_test test_mentions_deep_health

# -------------------------------------------------------------------------------
# Scaling Tests
# -------------------------------------------------------------------------------

test_scales_to_ha() {
  # Should scale to 2 machines for high availability
  grep -q 'scale count 2' "$SCRIPT_PATH"
}
run_test test_scales_to_ha

# -------------------------------------------------------------------------------
# Rollback Safety Tests
# -------------------------------------------------------------------------------

test_rollback_shows_releases() {
  grep -q 'releases list' "$SCRIPT_PATH"
}
run_test test_rollback_shows_releases

test_rollback_prompts_for_version() {
  grep -q 'read.*VERSION' "$SCRIPT_PATH" || grep -q 'read -p' "$SCRIPT_PATH"
}
run_test test_rollback_prompts_for_version

# -------------------------------------------------------------------------------
# Monitoring Tests
# -------------------------------------------------------------------------------

test_monitoring_uses_intervals() {
  grep -q 'interval=' "$SCRIPT_PATH" || grep -q 'sleep' "$SCRIPT_PATH"
}
run_test test_monitoring_uses_intervals

test_monitoring_counts_errors() {
  grep -q 'errors=' "$SCRIPT_PATH"
}
run_test test_monitoring_counts_errors

# -------------------------------------------------------------------------------
# Summary
# -------------------------------------------------------------------------------

test_suite_summary
