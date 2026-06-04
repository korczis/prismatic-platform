#!/usr/bin/env bash
set -euo pipefail
# ═══════════════════════════════════════════════════════════════════════════════
# Test Suite: scripts/validate-scripts.sh
# ═══════════════════════════════════════════════════════════════════════════════
#
# Tests the script validator against known good and bad scripts.
#
# Usage: ./scripts/tests/test_validate_scripts.sh
# ═══════════════════════════════════════════════════════════════════════════════

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPTS_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
VALIDATOR="${SCRIPTS_DIR}/validate-scripts.sh"
TEST_DIR=""

# Counters
TESTS_RUN=0
TESTS_PASSED=0
TESTS_FAILED=0

RED='\033[0;31m'
GREEN='\033[0;32m'
NC='\033[0m'

assert_exit_code() {
  local expected="$1"
  local actual="$2"
  local test_name="$3"
  ((TESTS_RUN++)) || true
  if [[ "$expected" -eq "$actual" ]]; then
    ((TESTS_PASSED++)) || true
    echo -e "  ${GREEN}PASS${NC} $test_name"
  else
    ((TESTS_FAILED++)) || true
    echo -e "  ${RED}FAIL${NC} $test_name (expected exit $expected, got $actual)"
  fi
}

setup() {
  TEST_DIR=$(mktemp -d)
  trap 'rm -rf "$TEST_DIR"' EXIT INT TERM
}

teardown() {
  # shellcheck disable=SC2115
  rm -rf "$TEST_DIR"/*
}

create_good_script() {
  local file="${TEST_DIR}/$1"
  cat > "$file" << 'SCRIPT'
#!/usr/bin/env bash
set -euo pipefail
echo "Hello world"
SCRIPT
  chmod +x "$file"
}

create_bad_script_no_strict() {
  local file="${TEST_DIR}/$1"
  cat > "$file" << 'SCRIPT'
#!/usr/bin/env bash
echo "No strict mode"
SCRIPT
  chmod +x "$file"
}

create_bad_script_hardcoded_path() {
  local file="${TEST_DIR}/$1"
  cat > "$file" << 'SCRIPT'
#!/usr/bin/env bash
set -euo pipefail
cd /Users/testuser/dev/project
SCRIPT
  chmod +x "$file"
}

create_bad_script_not_executable() {
  local file="${TEST_DIR}/$1"
  cat > "$file" << 'SCRIPT'
#!/usr/bin/env bash
set -euo pipefail
echo "Not executable"
SCRIPT
  chmod -x "$file"
}

create_bad_script_syntax_error() {
  local file="${TEST_DIR}/$1"
  cat > "$file" << 'SCRIPT'
#!/usr/bin/env bash
set -euo pipefail
if [[ true; then
  echo "syntax error"
fi
SCRIPT
  chmod +x "$file"
}

# ─────────────────────────────────────────────────────────────────────────────
echo ""
echo "═══ Script Validator Test Suite ═══"
echo ""
setup

# ─────────────────────────────────────────────────────────────────────────────
echo "--- Good Script Tests ---"

teardown
create_good_script "good.sh"
"$VALIDATOR" --scope "$TEST_DIR" --quiet 2>/dev/null
assert_exit_code 0 "$?" "Good script passes validation"

# ─────────────────────────────────────────────────────────────────────────────
echo ""
echo "--- Missing Strict Mode ---"

teardown
create_bad_script_no_strict "no_strict.sh"
"$VALIDATOR" --scope "$TEST_DIR" --quiet 2>/dev/null || result=$?
assert_exit_code 1 "${result:-0}" "Script without strict mode fails"

# ─────────────────────────────────────────────────────────────────────────────
echo ""
echo "--- Hardcoded Paths ---"

teardown
create_bad_script_hardcoded_path "hardcoded.sh"
"$VALIDATOR" --scope "$TEST_DIR" --quiet 2>/dev/null || result=$?
assert_exit_code 1 "${result:-0}" "Script with hardcoded paths fails"

# ─────────────────────────────────────────────────────────────────────────────
echo ""
echo "--- Not Executable ---"

teardown
create_bad_script_not_executable "not_exec.sh"
"$VALIDATOR" --scope "$TEST_DIR" --quiet 2>/dev/null || result=$?
assert_exit_code 1 "${result:-0}" "Non-executable script fails"

# ─────────────────────────────────────────────────────────────────────────────
echo ""
echo "--- Syntax Errors ---"

teardown
create_bad_script_syntax_error "syntax_err.sh"
"$VALIDATOR" --scope "$TEST_DIR" --quiet 2>/dev/null || result=$?
assert_exit_code 1 "${result:-0}" "Script with syntax error fails"

# ─────────────────────────────────────────────────────────────────────────────
echo ""
echo "--- Auto-Fix Mode ---"

teardown
create_bad_script_no_strict "fixable.sh"
"$VALIDATOR" --scope "$TEST_DIR" --fix --quiet 2>/dev/null || true
# After fix, should pass
"$VALIDATOR" --scope "$TEST_DIR" --quiet 2>/dev/null
assert_exit_code 0 "$?" "Fixed script passes re-validation"

teardown
create_bad_script_not_executable "fixable_exec.sh"
"$VALIDATOR" --scope "$TEST_DIR" --fix --quiet 2>/dev/null || true
[[ -x "${TEST_DIR}/fixable_exec.sh" ]]
# shellcheck disable=SC2319
assert_exit_code 0 "$?" "Auto-fix makes script executable"

# ─────────────────────────────────────────────────────────────────────────────
echo ""
echo "--- JSON Output ---"

teardown
create_good_script "json_test.sh"
output=$("$VALIDATOR" --scope "$TEST_DIR" --json 2>/dev/null)
echo "$output" | grep -q '"status": "pass"'
assert_exit_code 0 "$?" "JSON output contains pass status"

echo "$output" | grep -q '"total_scripts": 1'
assert_exit_code 0 "$?" "JSON output shows correct script count"

# ─────────────────────────────────────────────────────────────────────────────
echo ""
echo "--- Help Flag ---"

output=$("$VALIDATOR" --help 2>/dev/null || true)
echo "$output" | grep -q "Usage:"
assert_exit_code 0 "$?" "--help shows usage information"

# ─────────────────────────────────────────────────────────────────────────────
echo ""
echo "--- Multiple Scripts Mixed ---"

teardown
create_good_script "a_good.sh"
create_good_script "b_good.sh"
create_bad_script_no_strict "c_bad.sh"
"$VALIDATOR" --scope "$TEST_DIR" --quiet 2>/dev/null || result=$?
assert_exit_code 1 "${result:-0}" "Mixed good/bad scripts fails overall"

# ─────────────────────────────────────────────────────────────────────────────
# Summary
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
