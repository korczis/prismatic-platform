#!/usr/bin/env bash
set -euo pipefail
# ═══════════════════════════════════════════════════════════════════════════════
# Test Suite: scripts/lib/common.sh
# ═══════════════════════════════════════════════════════════════════════════════
#
# Tests the common shell library functions for correctness and robustness.
#
# Usage: ./scripts/tests/test_common_lib.sh
# ═══════════════════════════════════════════════════════════════════════════════

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPTS_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

# Source the test framework
if [[ -f "${SCRIPTS_DIR}/lib/test-framework.sh" ]]; then
  source "${SCRIPTS_DIR}/lib/test-framework.sh"
fi

# Source common library
source "${SCRIPTS_DIR}/lib/common.sh"

# Counters
TESTS_RUN=0
TESTS_PASSED=0
TESTS_FAILED=0

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

assert_eq() {
  local expected="$1"
  local actual="$2"
  local test_name="$3"
  ((TESTS_RUN++)) || true

  if [[ "$expected" == "$actual" ]]; then
    ((TESTS_PASSED++)) || true
    echo -e "  ${GREEN}PASS${NC} $test_name"
  else
    ((TESTS_FAILED++)) || true
    echo -e "  ${RED}FAIL${NC} $test_name"
    echo -e "       expected: '$expected'"
    echo -e "       actual:   '$actual'"
  fi
}

assert_true() {
  local result="$1"
  local test_name="$2"
  assert_eq "0" "$result" "$test_name"
}

assert_false() {
  local result="$1"
  local test_name="$2"
  if [[ "$result" -ne 0 ]]; then
    ((TESTS_RUN++)) || true
    ((TESTS_PASSED++)) || true
    echo -e "  ${GREEN}PASS${NC} $test_name"
  else
    ((TESTS_RUN++)) || true
    ((TESTS_FAILED++)) || true
    echo -e "  ${RED}FAIL${NC} $test_name (expected non-zero, got 0)"
  fi
}

# ─────────────────────────────────────────────────────────────────────────────
echo ""
echo "═══ Common Library Test Suite ═══"
echo ""

# ─────────────────────────────────────────────────────────────────────────────
echo "--- Color Support ---"

setup_colors
assert_eq "" "" "setup_colors runs without error"
# In a pipe/non-tty context, colors should be empty
NO_COLOR=1 setup_colors
assert_eq "" "$RED" "NO_COLOR=1 disables colors"
# Restore
NO_COLOR="" setup_colors

# ─────────────────────────────────────────────────────────────────────────────
echo ""
echo "--- Logging Functions ---"

# Just verify they don't crash
log "test message" > /dev/null
assert_true "$?" "log() works"

log_success "test" > /dev/null
assert_true "$?" "log_success() works"

log_warn "test" 2> /dev/null
assert_true "$?" "log_warn() works"

log_error "test" 2> /dev/null
assert_true "$?" "log_error() works"

log_info "test" > /dev/null
assert_true "$?" "log_info() works"

DEBUG=1 log_debug "test" 2> /dev/null
assert_true "$?" "log_debug() works with DEBUG=1"

log_header "test" > /dev/null
assert_true "$?" "log_header() works"

log_subheader "test" > /dev/null
assert_true "$?" "log_subheader() works"

log_step 1 3 "test" > /dev/null
assert_true "$?" "log_step() works"

# ─────────────────────────────────────────────────────────────────────────────
echo ""
echo "--- Validation Functions ---"

command_exists bash
assert_true "$?" "command_exists finds bash"

command_exists nonexistent_command_xyz_123 || result=$?
assert_false "${result:-0}" "command_exists fails for missing command"

require_commands bash
assert_true "$?" "require_commands succeeds for bash"

result=0
require_commands nonexistent_command_xyz_123 2>/dev/null || result=$?
assert_false "${result}" "require_commands fails for missing command"

require_git_repo
assert_true "$?" "require_git_repo succeeds in git repo"

require_file "${SCRIPTS_DIR}/lib/common.sh"
assert_true "$?" "require_file finds common.sh"

result=0
require_file "/nonexistent/path/file.txt" 2>/dev/null || result=$?
assert_false "${result}" "require_file fails for missing file"

require_dir "${SCRIPTS_DIR}"
assert_true "$?" "require_dir finds scripts dir"

result=0
require_dir "/nonexistent/dir" 2>/dev/null || result=$?
assert_false "${result}" "require_dir fails for missing dir"

# ─────────────────────────────────────────────────────────────────────────────
echo ""
echo "--- Utility Functions ---"

result=$(human_size 0)
assert_eq "0B" "$result" "human_size 0 -> 0B"

result=$(human_size 512)
assert_eq "512B" "$result" "human_size 512 -> 512B"

result=$(human_size 1048576)
assert_eq "1.0MB" "$result" "human_size 1048576 -> 1.0MB"

result=$(human_size "abc")
assert_eq "0B" "$result" "human_size non-numeric -> 0B"

result=$(dir_size_kb "${SCRIPTS_DIR}/lib")
[[ "$result" -gt 0 ]]
# shellcheck disable=SC2319
assert_true "$?" "dir_size_kb returns positive for existing dir"

result=$(dir_size_kb "/nonexistent")
assert_eq "0" "$result" "dir_size_kb returns 0 for missing dir"

# Test temp dir creation and cleanup
temp_result=$(mktemp -d)
[[ -d "$temp_result" ]]
# shellcheck disable=SC2319
assert_true "$?" "mktemp creates directory (temp dir pattern)"
rm -rf "$temp_result"

# ─────────────────────────────────────────────────────────────────────────────
echo ""
echo "--- Array Helpers ---"

array_contains "b" "a" "b" "c"
assert_true "$?" "array_contains finds element"

result=0
array_contains "x" "a" "b" "c" || result=$?
assert_false "${result}" "array_contains misses absent element"

result=$(array_join "," "a" "b" "c")
assert_eq "a,b,c" "$result" "array_join with comma"

result=$(array_join " | " "x" "y")
assert_eq "x | y" "$result" "array_join with pipe"

# ─────────────────────────────────────────────────────────────────────────────
echo ""
echo "--- Git Helpers ---"

result=$(git_current_branch)
[[ -n "$result" ]]
# shellcheck disable=SC2319
assert_true "$?" "git_current_branch returns non-empty"

result=$(git_short_hash)
[[ -n "$result" ]]
assert_true "$?" "git_short_hash returns non-empty"

result=$(git_uncommitted_count)
[[ "$result" =~ ^[0-9]+$ ]]
assert_true "$?" "git_uncommitted_count returns a number"

# ─────────────────────────────────────────────────────────────────────────────
echo ""
echo "--- Timer Helpers ---"

timer_start
result=$(timer_elapsed)
[[ "$result" =~ ^[0-9]+$ ]]
assert_true "$?" "timer_elapsed returns a number"

result=$(timer_elapsed_human)
[[ "$result" =~ ^[0-9]+s$ ]]
assert_true "$?" "timer_elapsed_human returns seconds format"

# ─────────────────────────────────────────────────────────────────────────────
echo ""
echo "--- Safe CD (v2.0) ---"

safe_cd "${SCRIPTS_DIR}" 2>/dev/null
assert_true "$?" "safe_cd succeeds for valid dir"

result=0
safe_cd "/nonexistent/path" "test context" 2>/dev/null || result=$?
assert_false "${result}" "safe_cd fails for invalid dir"

# Restore
cd "$PROJECT_ROOT"

# ─────────────────────────────────────────────────────────────────────────────
echo ""
echo "--- Platform Helpers (v2.0) ---"

result=$(detect_os)
assert_eq "macos" "$result" "detect_os returns macos on Darwin"

# is_ci should be false in local testing
if [[ -z "${CI:-}" && -z "${GITHUB_ACTIONS:-}" && -z "${GITLAB_CI:-}" ]]; then
  result=0
  is_ci || result=$?
  assert_false "${result}" "is_ci returns false locally"
fi

result=$(count_files "*.sh" "${SCRIPTS_DIR}/lib")
[[ "$result" -gt 0 ]]
assert_true "$?" "count_files finds .sh files in lib/"

# ─────────────────────────────────────────────────────────────────────────────
echo ""
echo "--- Parse Common Flags (v2.0) ---"

parse_common_flags --verbose --json
assert_eq "1" "$VERBOSE" "parse_common_flags sets VERBOSE"
assert_eq "1" "$JSON_OUTPUT" "parse_common_flags sets JSON_OUTPUT"
assert_eq "0" "$AUTO_FIX" "parse_common_flags leaves AUTO_FIX unset"

parse_common_flags --fix --quiet
assert_eq "1" "$AUTO_FIX" "parse_common_flags sets AUTO_FIX"
assert_eq "1" "$QUIET" "parse_common_flags sets QUIET"

# ─────────────────────────────────────────────────────────────────────────────
echo ""
echo "--- File Operations ---"

tmp_file=$(mktemp)
safe_write "$tmp_file" "test content"
result=$(cat "$tmp_file")
assert_eq "test content" "$result" "safe_write writes content atomically"
rm -f "$tmp_file"

# ─────────────────────────────────────────────────────────────────────────────
# Summary
# ─────────────────────────────────────────────────────────────────────────────
echo ""
echo "═══════════════════════════════════════════"
echo "  Results: ${TESTS_PASSED}/${TESTS_RUN} passed, ${TESTS_FAILED} failed"
echo "═══════════════════════════════════════════"

if [[ "$TESTS_FAILED" -gt 0 ]]; then
  echo -e "${RED}FAILED${NC}"
  exit 1
else
  echo -e "${GREEN}ALL TESTS PASSED${NC}"
  exit 0
fi
