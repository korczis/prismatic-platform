#!/usr/bin/env bash
set -Eeuo pipefail
# ===============================================================================
# Regression tests: production-default-safety fix for
#   - scripts/seed-dd-cases-production.sh
#   - scripts/seed-dd-full-production.sh
#
# Bug: both scripts defaulted BASE_URL to https://prismatic-platform.com
# (the real production domain) when invoked with zero arguments, POSTing
# real due-diligence data to production with no confirmation and no
# dry-run mode. Fixed to require an explicit BASE_URL argument, and to
# require CONFIRM_PRODUCTION_SEED=yes when that URL targets production.
#
# These tests exercise only the pre-flight guard clauses (both scripts
# `exit` before any curl/network call is made in the failure paths below),
# so they run offline and make no real HTTP requests.
# ===============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
LIB_DIR="$PROJECT_ROOT/scripts/lib"

source "$LIB_DIR/test-framework.sh"

cd "$PROJECT_ROOT"

test_suite_init "seed-dd-production (production-default-safety regression)"

for SCRIPT_NAME in seed-dd-cases-production.sh seed-dd-full-production.sh; do
  SCRIPT_PATH="$PROJECT_ROOT/scripts/$SCRIPT_NAME"

  eval "test_${SCRIPT_NAME//[-.]/_}_requires_base_url() {
    local exit_code=0
    \"$SCRIPT_PATH\" >/dev/null 2>&1 || exit_code=\$?
    assert_equals 2 \"\$exit_code\"
  }"
  run_test "test_${SCRIPT_NAME//[-.]/_}_requires_base_url"

  eval "test_${SCRIPT_NAME//[-.]/_}_rejects_production_without_confirmation() {
    local exit_code=0
    CONFIRM_PRODUCTION_SEED= \"$SCRIPT_PATH\" 'https://prismatic-platform.com' >/dev/null 2>&1 || exit_code=\$?
    assert_equals 8 \"\$exit_code\"
  }"
  run_test "test_${SCRIPT_NAME//[-.]/_}_rejects_production_without_confirmation"

  eval "test_${SCRIPT_NAME//[-.]/_}_has_no_implicit_default_base_url() {
    ! grep -q 'BASE_URL=\"\${1:-https://prismatic-platform.com}\"' \"$SCRIPT_PATH\"
  }"
  run_test "test_${SCRIPT_NAME//[-.]/_}_has_no_implicit_default_base_url"
done

test_suite_summary
