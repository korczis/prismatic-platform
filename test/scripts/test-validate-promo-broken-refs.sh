#!/usr/bin/env bash
# Test suite for scripts/validate-promo-broken-refs.sh
#
# Strategy: each test case spins up a throwaway git repo in $TMPDIR that
# mirrors the production layout (apps/prismatic_web/priv/content/ and
# .aiad/baselines/), copies the canonical fixture from
# test/fixtures/nllb_ratchet/, optionally mutates it, then invokes the REAL
# script (no patches, no mocks) and asserts on exit code + stdout.
#
# This guarantees the test exercises the same code path that runs in
# pre-push and CI — refactoring the script will break tests, not silently
# bypass the ratchet.
#
# Invariants verified (1..8):
#   1. check exit 1 when current > baseline
#   2. check exit 0 when current <= baseline
#   3. --update writes current count to baseline files
#   4. --report outputs distribution by section + top targets
#   5. Path-anchoring works from any CWD (mix cmd umbrella context)
#   6. Code-fence stripping (refs in ``` and ~~~ blocks ignored)
#   7. NLLB:ABS_OK marker exempts the file
#   8. Section discovery via `ls $CONTENT` is dynamic (new sections auto-add)
#
# Usage:
#   bash test/scripts/test-validate-promo-broken-refs.sh
#
# Exit code: 0 if all tests pass, 1 if any fail.

set -uo pipefail

# Resolve repo root from this script's location (so tests work from any CWD).
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
SCRIPT_UNDER_TEST="$REPO_ROOT/scripts/validate-promo-broken-refs.sh"
FIXTURE_DIR="$REPO_ROOT/test/fixtures/nllb_ratchet"

if [[ ! -x "$SCRIPT_UNDER_TEST" ]]; then
  echo "FATAL: script not found or not executable: $SCRIPT_UNDER_TEST"
  exit 2
fi
if [[ ! -d "$FIXTURE_DIR" ]]; then
  echo "FATAL: fixture dir missing: $FIXTURE_DIR"
  exit 2
fi

# ---- Test framework ---------------------------------------------------------

TESTS_RUN=0
TESTS_PASSED=0
TESTS_FAILED=0
FAILED_NAMES=()

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

assert_eq() {
  local expected="$1" actual="$2" label="${3:-values}"
  if [[ "$expected" != "$actual" ]]; then
    echo -e "  ${RED}FAIL${NC} $label: expected '$expected', got '$actual'"
    return 1
  fi
  return 0
}

assert_exit_code() {
  local expected="$1" actual="$2"
  if [[ "$expected" != "$actual" ]]; then
    echo -e "  ${RED}FAIL${NC} exit code: expected $expected, got $actual"
    return 1
  fi
  return 0
}

assert_contains() {
  local needle="$1" haystack="$2" label="${3:-output}"
  if ! echo "$haystack" | grep -qF "$needle"; then
    echo -e "  ${RED}FAIL${NC} $label: missing substring '$needle'"
    echo "    Got:"
    echo "$haystack" | sed 's/^/      /'
    return 1
  fi
  return 0
}

assert_not_contains() {
  local needle="$1" haystack="$2" label="${3:-output}"
  if echo "$haystack" | grep -qF "$needle"; then
    echo -e "  ${RED}FAIL${NC} $label: unexpected substring '$needle'"
    return 1
  fi
  return 0
}

run_test() {
  local name="$1"; shift
  TESTS_RUN=$((TESTS_RUN + 1))
  echo -e "${CYAN}[TEST $TESTS_RUN]${NC} $name"
  if "$@"; then
    TESTS_PASSED=$((TESTS_PASSED + 1))
    echo -e "  ${GREEN}PASS${NC}"
  else
    TESTS_FAILED=$((TESTS_FAILED + 1))
    FAILED_NAMES+=("$name")
  fi
}

# ---- Sandbox helpers --------------------------------------------------------

# Build a sandbox: temp git repo with apps/prismatic_web/priv/content + .aiad/baselines,
# pre-seeded with the canonical fixture. Echoes sandbox path.
make_sandbox() {
  local sandbox
  sandbox="$(mktemp -d -t nllb_ratchet_test_XXXXXX)"
  mkdir -p "$sandbox/apps/prismatic_web/priv/content" "$sandbox/.aiad/baselines"
  cp -R "$FIXTURE_DIR/content/." "$sandbox/apps/prismatic_web/priv/content/"
  ( cd "$sandbox" && git init -q && git add -A && git -c user.email=t@t -c user.name=t commit -q -m init ) >/dev/null 2>&1
  echo "$sandbox"
}

destroy_sandbox() {
  local sandbox="$1"
  if [[ -n "$sandbox" && "$sandbox" == *nllb_ratchet_test_* && -d "$sandbox" ]]; then
    rm -rf "$sandbox"
  fi
}

# Run the script inside a sandbox. Args after sandbox path are passed to script.
# Echoes combined stdout+stderr; returns script's exit code.
run_in_sandbox() {
  local sandbox="$1"; shift
  ( cd "$sandbox" && "$SCRIPT_UNDER_TEST" "$@" 2>&1 )
}

# ---- Test cases -------------------------------------------------------------

test_1_baseline_zero_with_one_broken_ref() {
  # Fixture has exactly 1 broken ref (test-with-broken.md). Baseline starts at 0.
  # Expect: check fails (exit 1), output reports 1 occurrence.
  local sandbox; sandbox=$(make_sandbox)
  echo "0" > "$sandbox/.aiad/baselines/promo-broken-refs.count"
  echo "0" > "$sandbox/.aiad/baselines/promo-broken-refs-unique.count"
  local out rc
  out=$(run_in_sandbox "$sandbox" check); rc=$?
  destroy_sandbox "$sandbox"
  assert_exit_code 1 "$rc" || return 1
  assert_contains "Current:   1 occurrences" "$out" "current count" || return 1
  assert_contains "RATCHET FAILED" "$out" "failure message" || return 1
}

test_2_check_passes_at_baseline() {
  # Set baseline to 1 (matches actual). Expect: check exits 0.
  local sandbox; sandbox=$(make_sandbox)
  echo "1" > "$sandbox/.aiad/baselines/promo-broken-refs.count"
  echo "1" > "$sandbox/.aiad/baselines/promo-broken-refs-unique.count"
  local out rc
  out=$(run_in_sandbox "$sandbox" check); rc=$?
  destroy_sandbox "$sandbox"
  assert_exit_code 0 "$rc" || return 1
  assert_contains "at baseline" "$out" "baseline-OK message" || return 1
}

test_3_update_writes_baseline() {
  # --update should overwrite both baseline files with current counts.
  local sandbox; sandbox=$(make_sandbox)
  echo "999" > "$sandbox/.aiad/baselines/promo-broken-refs.count"
  echo "999" > "$sandbox/.aiad/baselines/promo-broken-refs-unique.count"
  local out rc
  out=$(run_in_sandbox "$sandbox" --update); rc=$?
  assert_exit_code 0 "$rc" || { destroy_sandbox "$sandbox"; return 1; }
  local new_occ new_unique
  new_occ=$(cat "$sandbox/.aiad/baselines/promo-broken-refs.count")
  new_unique=$(cat "$sandbox/.aiad/baselines/promo-broken-refs-unique.count")
  destroy_sandbox "$sandbox"
  assert_eq "1" "$new_occ" "occurrences baseline written" || return 1
  assert_eq "1" "$new_unique" "unique baseline written" || return 1
  # And subsequent check must pass.
  local sandbox2; sandbox2=$(make_sandbox)
  run_in_sandbox "$sandbox2" --update >/dev/null
  local rc2; run_in_sandbox "$sandbox2" check >/dev/null; rc2=$?
  destroy_sandbox "$sandbox2"
  assert_exit_code 0 "$rc2" || return 1
}

test_4_nllb_abs_ok_marker_exempts_file() {
  # test-exempt.md has a broken ref but carries NLLB:ABS_OK marker.
  # The fixture's TOTAL broken-ref count is 1 (only test-with-broken.md).
  # If marker stops working, count would jump to 2.
  local sandbox; sandbox=$(make_sandbox)
  echo "1" > "$sandbox/.aiad/baselines/promo-broken-refs.count"
  echo "1" > "$sandbox/.aiad/baselines/promo-broken-refs-unique.count"
  local out rc
  out=$(run_in_sandbox "$sandbox" check); rc=$?
  destroy_sandbox "$sandbox"
  assert_exit_code 0 "$rc" || return 1
  assert_contains "Current:   1 occurrences" "$out" "exempt file ignored" || return 1
  assert_not_contains "another-missing" "$out" "exempt target absent" || return 1
}

test_5_code_fence_excludes_refs() {
  # test-fenced.md has 2 broken refs inside ``` and ~~~ fences.
  # Total count should remain 1; fenced refs MUST NOT be detected.
  local sandbox; sandbox=$(make_sandbox)
  echo "0" > "$sandbox/.aiad/baselines/promo-broken-refs.count"
  echo "0" > "$sandbox/.aiad/baselines/promo-broken-refs-unique.count"
  local out rc
  out=$(run_in_sandbox "$sandbox" --report); rc=$?
  destroy_sandbox "$sandbox"
  assert_exit_code 0 "$rc" || return 1
  assert_contains "Occurrences: 1" "$out" "fence-stripped count" || return 1
  assert_not_contains "fenced-missing" "$out" "backtick-fenced target absent" || return 1
  assert_not_contains "tilde-missing" "$out" "tilde-fenced target absent" || return 1
}

test_6_section_discovery_dynamic() {
  # Add a brand-new section dir (`ops/`) with a broken ref into ops/.
  # Section discovery via `ls $CONTENT` should pick it up — count goes to 2.
  local sandbox; sandbox=$(make_sandbox)
  mkdir -p "$sandbox/apps/prismatic_web/priv/content/ops"
  cat > "$sandbox/apps/prismatic_web/priv/content/ops/runbook.md" <<'EOF'
+++
title = "Ops runbook"
+++

Cross-section broken ref: [missing](/ops/nope/).
EOF
  echo "0" > "$sandbox/.aiad/baselines/promo-broken-refs.count"
  echo "0" > "$sandbox/.aiad/baselines/promo-broken-refs-unique.count"
  local out rc
  out=$(run_in_sandbox "$sandbox" check); rc=$?
  destroy_sandbox "$sandbox"
  assert_exit_code 1 "$rc" || return 1
  assert_contains "Current:   2 occurrences" "$out" "new section discovered" || return 1
}

test_7_path_anchor_from_subdirectory() {
  # Invoke from a deep subdirectory — git rev-parse anchoring must still resolve
  # CONTENT and baseline paths correctly.
  local sandbox; sandbox=$(make_sandbox)
  mkdir -p "$sandbox/apps/prismatic_web/priv/some/deep/path"
  echo "1" > "$sandbox/.aiad/baselines/promo-broken-refs.count"
  echo "1" > "$sandbox/.aiad/baselines/promo-broken-refs-unique.count"
  local out rc
  out=$( cd "$sandbox/apps/prismatic_web/priv/some/deep/path" && "$SCRIPT_UNDER_TEST" check 2>&1 ); rc=$?
  destroy_sandbox "$sandbox"
  assert_exit_code 0 "$rc" || return 1
  assert_contains "at baseline" "$out" "anchored from subdir" || return 1
}

test_8_report_outputs_sections_and_targets() {
  # --report must emit "Distribution by section" and "most-referenced" headers
  # plus the actual broken-target path.
  local sandbox; sandbox=$(make_sandbox)
  local out rc
  out=$(run_in_sandbox "$sandbox" --report); rc=$?
  destroy_sandbox "$sandbox"
  assert_exit_code 0 "$rc" || return 1
  assert_contains "Broken Promo Refs Full Report" "$out" "report header" || return 1
  assert_contains "Distribution by section" "$out" "section header" || return 1
  assert_contains "most-referenced broken targets" "$out" "top-targets header" || return 1
  assert_contains "/glossary/missing-target" "$out" "actual broken target listed" || return 1
  assert_contains "glossary" "$out" "section name in distribution" || return 1
}

# ---- Run all tests ----------------------------------------------------------

echo -e "${CYAN}=== NLLB Ratchet Test Suite ===${NC}"
echo "Script under test: $SCRIPT_UNDER_TEST"
echo "Fixture dir:       $FIXTURE_DIR"
echo ""

run_test "Test 1: baseline 0 + 1 broken ref -> check fails" test_1_baseline_zero_with_one_broken_ref
run_test "Test 2: check passes at baseline" test_2_check_passes_at_baseline
run_test "Test 3: --update writes new baseline + next check passes" test_3_update_writes_baseline
run_test "Test 4: NLLB:ABS_OK marker exempts file" test_4_nllb_abs_ok_marker_exempts_file
run_test "Test 5: code fences exclude refs (\`\`\` and ~~~)" test_5_code_fence_excludes_refs
run_test "Test 6: section discovery picks up new section dirs" test_6_section_discovery_dynamic
run_test "Test 7: path-anchor works from deep subdirectory" test_7_path_anchor_from_subdirectory
run_test "Test 8: --report emits sections + targets" test_8_report_outputs_sections_and_targets

echo ""
echo -e "${CYAN}=== Summary ===${NC}"
echo "  Run:    $TESTS_RUN"
echo -e "  ${GREEN}Passed: $TESTS_PASSED${NC}"
if [[ $TESTS_FAILED -gt 0 ]]; then
  echo -e "  ${RED}Failed: $TESTS_FAILED${NC}"
  for name in "${FAILED_NAMES[@]}"; do
    echo -e "    ${RED}- $name${NC}"
  done
  exit 1
fi
echo -e "  ${GREEN}All tests passed.${NC}"
exit 0
