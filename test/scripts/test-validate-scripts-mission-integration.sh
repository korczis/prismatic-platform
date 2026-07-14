#!/usr/bin/env bash
# Test suite for scripts/validate-scripts-mission-integration.sh
#
# Strategy (mirrors test/scripts/test-validate-promo-broken-refs.sh): each
# test case spins up a throwaway git repo in $TMPDIR that mirrors the
# production layout for the four /scripts-mission artifacts (skill,
# command spec, workflow, prompt) plus a root CLAUDE.md, writes fixture
# content inline via heredoc, optionally mutates one artifact to trigger a
# specific failure mode, then invokes the REAL script under test (no mocks,
# no patches) and asserts on exit code + stdout.
#
# This guarantees the test exercises the same code path that would run in
# pre-commit/CI — refactoring the validator will break these tests, not
# silently bypass them.
#
# Usage:
#   bash test/scripts/test-validate-scripts-mission-integration.sh
#
# Exit code: 0 if all tests pass, 1 if any fail.

set -uo pipefail

# Resolve repo root from this script's location (so tests work from any CWD).
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
SCRIPT_UNDER_TEST="$REPO_ROOT/scripts/validate-scripts-mission-integration.sh"

if [[ ! -x "$SCRIPT_UNDER_TEST" ]]; then
  echo "FATAL: script not found or not executable: $SCRIPT_UNDER_TEST"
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

SKILL_REL=".claude/skills/scripts-mission/SKILL.md"
COMMAND_SPEC_REL=".aiad/commands/scripts-mission.md"
WORKFLOW_REL=".aiad/workflows/scripts-mission.workflow.md"
PROMPT_REL=".aiad/prompts/scripts-consolidation-mission.prompt.md"

# Build a sandbox: temp git repo pre-seeded with all four VALID artifacts
# plus a CLAUDE.md that already carries the functional-layer cross-reference.
# Individual tests mutate/remove pieces after calling this. Echoes sandbox path.
make_valid_sandbox() {
  local sandbox
  sandbox="$(mktemp -d -t scripts_mission_integration_test_XXXXXX)"

  mkdir -p "$sandbox/$(dirname "$SKILL_REL")"
  mkdir -p "$sandbox/$(dirname "$COMMAND_SPEC_REL")"
  mkdir -p "$sandbox/$(dirname "$WORKFLOW_REL")"
  mkdir -p "$sandbox/$(dirname "$PROMPT_REL")"

  cat > "$sandbox/$SKILL_REL" <<'EOF'
---
name: scripts-mission
description: Consolidate and modernize the platform's bash/mix validation scripts.
---

# Scripts Mission Skill

Fixture skill body for test purposes.
EOF

  cat > "$sandbox/$COMMAND_SPEC_REL" <<EOF
# /scripts-mission

Consolidate the platform's scripts/ directory into a coherent, doctrine-aligned surface.

## Command Specification

\`\`\`yaml
command-spec:
  id: "scripts-mission"
  name: "/scripts-mission"
  version: "1.0.0"
  category: infrastructure
\`\`\`

Prompt template: \`$PROMPT_REL\`
Workflow: \`$WORKFLOW_REL\`
EOF

  cat > "$sandbox/$WORKFLOW_REL" <<'EOF'
# /scripts-mission workflow

1. Inventory
2. Consolidate
3. Validate
EOF

  # Prompt fixture: real headers pulled from the actual prompt template plus
  # enough filler to make the sanity check meaningful.
  {
    echo "# Scripts Consolidation Mission Prompt (fixture)"
    echo ""
    for i in $(seq 1 26); do
      echo "## $i. SECTION $i"
      echo "filler"
      echo ""
    done
    echo "## 27. MIGRATION STRATEGY"
    echo "filler"
    echo ""
    for i in $(seq 28 38); do
      echo "## $i. SECTION $i"
      echo "filler"
      echo ""
    done
    echo "## 39. FIRST ACTIONS"
    echo "filler"
  } > "$sandbox/$PROMPT_REL"

  cat > "$sandbox/CLAUDE.md" <<EOF
Functional layer: skill \`$SKILL_REL\` . spec \`$COMMAND_SPEC_REL\` . prompt \`$PROMPT_REL\` . workflow \`$WORKFLOW_REL\`.
EOF

  ( cd "$sandbox" && git init -q && git add -A && git -c user.email=t@t -c user.name=t commit -q -m init ) >/dev/null 2>&1
  echo "$sandbox"
}

destroy_sandbox() {
  local sandbox="$1"
  if [[ -n "$sandbox" && "$sandbox" == *scripts_mission_integration_test_* && -d "$sandbox" ]]; then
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

test_1_happy_path_all_valid() {
  local sandbox; sandbox=$(make_valid_sandbox)
  local out rc
  out=$(run_in_sandbox "$sandbox" check); rc=$?
  destroy_sandbox "$sandbox"
  assert_exit_code 0 "$rc" || return 1
  assert_contains "Violations:  0" "$out" "zero violations" || return 1
  assert_contains "Warnings:    0" "$out" "zero warnings (CLAUDE.md ref present)" || return 1
  assert_contains "integration validated" "$out" "success banner" || return 1
}

test_2_claude_md_missing_ref_is_warning_not_failure() {
  # Soft check: CLAUDE.md cross-reference absent must WARN, never fail the run.
  local sandbox; sandbox=$(make_valid_sandbox)
  rm -f "$sandbox/CLAUDE.md"
  local out rc
  out=$(run_in_sandbox "$sandbox" check); rc=$?
  destroy_sandbox "$sandbox"
  assert_exit_code 0 "$rc" || return 1
  assert_contains "Violations:  0" "$out" "still zero violations" || return 1
  assert_contains "not (yet) present -- informational only" "$out" "soft-check warning message" || return 1
  assert_contains "passed with 1 warning" "$out" "warning banner" || return 1
}

test_3_skill_missing_fails() {
  local sandbox; sandbox=$(make_valid_sandbox)
  rm -f "$sandbox/$SKILL_REL"
  local out rc
  out=$(run_in_sandbox "$sandbox" check); rc=$?
  destroy_sandbox "$sandbox"
  assert_exit_code 1 "$rc" || return 1
  assert_contains "SKILL.md missing" "$out" "skill missing message" || return 1
  assert_contains "INTEGRATION FAILED" "$out" "failure banner" || return 1
}

test_4_skill_empty_fails() {
  local sandbox; sandbox=$(make_valid_sandbox)
  : > "$sandbox/$SKILL_REL"
  local out rc
  out=$(run_in_sandbox "$sandbox" check); rc=$?
  destroy_sandbox "$sandbox"
  assert_exit_code 1 "$rc" || return 1
  assert_contains "SKILL.md is empty" "$out" "skill empty message" || return 1
}

test_5_command_spec_missing_fails() {
  local sandbox; sandbox=$(make_valid_sandbox)
  rm -f "$sandbox/$COMMAND_SPEC_REL"
  local out rc
  out=$(run_in_sandbox "$sandbox" check); rc=$?
  destroy_sandbox "$sandbox"
  assert_exit_code 1 "$rc" || return 1
  assert_contains "Command spec missing" "$out" "command spec missing message" || return 1
  assert_contains "Skipping command-spec content check" "$out" "downstream check skipped" || return 1
}

test_6_command_spec_missing_id_fails() {
  local sandbox; sandbox=$(make_valid_sandbox)
  cat > "$sandbox/$COMMAND_SPEC_REL" <<EOF
## Command Specification

\`\`\`yaml
command-spec:
  id: "some-other-command"
  name: "/scripts-mission"
\`\`\`

Prompt template: \`$PROMPT_REL\`
EOF
  ( cd "$sandbox" && git add -A && git -c user.email=t@t -c user.name=t commit -q -m mutate ) >/dev/null 2>&1
  local out rc
  out=$(run_in_sandbox "$sandbox" check); rc=$?
  destroy_sandbox "$sandbox"
  assert_exit_code 1 "$rc" || return 1
  assert_contains "missing 'command-spec:' block with" "$out" "missing id message" || return 1
}

test_7_command_spec_missing_key_entirely_fails() {
  local sandbox; sandbox=$(make_valid_sandbox)
  cat > "$sandbox/$COMMAND_SPEC_REL" <<EOF
# /scripts-mission

Just prose, no command-spec key at all.

Prompt template: \`$PROMPT_REL\`
EOF
  ( cd "$sandbox" && git add -A && git -c user.email=t@t -c user.name=t commit -q -m mutate ) >/dev/null 2>&1
  local out rc
  out=$(run_in_sandbox "$sandbox" check); rc=$?
  destroy_sandbox "$sandbox"
  assert_exit_code 1 "$rc" || return 1
  assert_contains "missing 'command-spec:' block with" "$out" "missing key message" || return 1
}

test_8_workflow_missing_fails() {
  local sandbox; sandbox=$(make_valid_sandbox)
  rm -f "$sandbox/$WORKFLOW_REL"
  local out rc
  out=$(run_in_sandbox "$sandbox" check); rc=$?
  destroy_sandbox "$sandbox"
  assert_exit_code 1 "$rc" || return 1
  assert_contains "Workflow missing" "$out" "workflow missing message" || return 1
}

test_9_workflow_empty_fails() {
  local sandbox; sandbox=$(make_valid_sandbox)
  : > "$sandbox/$WORKFLOW_REL"
  local out rc
  out=$(run_in_sandbox "$sandbox" check); rc=$?
  destroy_sandbox "$sandbox"
  assert_exit_code 1 "$rc" || return 1
  assert_contains "Workflow is empty" "$out" "workflow empty message" || return 1
}

test_10_prompt_missing_fails() {
  local sandbox; sandbox=$(make_valid_sandbox)
  rm -f "$sandbox/$PROMPT_REL"
  local out rc
  out=$(run_in_sandbox "$sandbox" check); rc=$?
  destroy_sandbox "$sandbox"
  assert_exit_code 1 "$rc" || return 1
  assert_contains "Prompt missing" "$out" "prompt missing message" || return 1
  assert_contains "Skipping prompt integrity check" "$out" "downstream header check skipped" || return 1
}

test_11_prompt_truncated_missing_header_fails() {
  # Simulate truncation/corruption: drop "## 39. FIRST ACTIONS" section.
  local sandbox; sandbox=$(make_valid_sandbox)
  grep -v "FIRST ACTIONS" "$sandbox/$PROMPT_REL" > "$sandbox/$PROMPT_REL.tmp"
  mv "$sandbox/$PROMPT_REL.tmp" "$sandbox/$PROMPT_REL"
  local out rc
  out=$(run_in_sandbox "$sandbox" check); rc=$?
  destroy_sandbox "$sandbox"
  assert_exit_code 1 "$rc" || return 1
  assert_contains "missing expected section header: ## 39. FIRST ACTIONS" "$out" "missing header message" || return 1
}

test_12_command_spec_missing_prompt_xref_fails() {
  # Valid command-spec/id but no mention of the prompt file's path anywhere.
  local sandbox; sandbox=$(make_valid_sandbox)
  cat > "$sandbox/$COMMAND_SPEC_REL" <<'EOF'
## Command Specification

```yaml
command-spec:
  id: "scripts-mission"
  name: "/scripts-mission"
```

No prompt reference here at all.
EOF
  ( cd "$sandbox" && git add -A && git -c user.email=t@t -c user.name=t commit -q -m mutate ) >/dev/null 2>&1
  local out rc
  out=$(run_in_sandbox "$sandbox" check); rc=$?
  destroy_sandbox "$sandbox"
  assert_exit_code 1 "$rc" || return 1
  assert_contains "does not mention prompt path" "$out" "missing xref message" || return 1
}

test_13_report_mode_always_exits_zero() {
  # --report is a diagnostic dump; must exit 0 even with everything missing.
  local sandbox
  sandbox="$(mktemp -d -t scripts_mission_integration_test_XXXXXX)"
  ( cd "$sandbox" && git init -q && git -c user.email=t@t -c user.name=t commit -q --allow-empty -m init ) >/dev/null 2>&1
  local out rc
  out=$(run_in_sandbox "$sandbox" --report); rc=$?
  destroy_sandbox "$sandbox"
  assert_exit_code 0 "$rc" || return 1
  assert_contains "Full Diagnostic Report" "$out" "report header" || return 1
  assert_contains "MISSING" "$out" "missing files listed" || return 1
  assert_contains "exiting 0 regardless of findings above" "$out" "report exit note" || return 1
}

test_14_path_anchor_from_subdirectory() {
  # Invoke from a deep subdirectory — git rev-parse anchoring must still
  # resolve the four artifact paths correctly (mix cmd umbrella context).
  local sandbox; sandbox=$(make_valid_sandbox)
  mkdir -p "$sandbox/apps/some/deep/path"
  local out rc
  out=$( cd "$sandbox/apps/some/deep/path" && "$SCRIPT_UNDER_TEST" check 2>&1 ); rc=$?
  destroy_sandbox "$sandbox"
  assert_exit_code 0 "$rc" || return 1
  assert_contains "integration validated" "$out" "anchored from subdir" || return 1
}

test_15_usage_error_on_bad_arg() {
  local sandbox; sandbox=$(make_valid_sandbox)
  local out rc
  out=$(run_in_sandbox "$sandbox" --bogus-flag); rc=$?
  destroy_sandbox "$sandbox"
  assert_exit_code 2 "$rc" || return 1
  assert_contains "Usage:" "$out" "usage message" || return 1
}

# ---- Run all tests ----------------------------------------------------------

echo -e "${CYAN}=== /scripts-mission Integration Validator Test Suite ===${NC}"
echo "Script under test: $SCRIPT_UNDER_TEST"
echo ""

run_test "Test 1: happy path, all artifacts valid" test_1_happy_path_all_valid
run_test "Test 2: CLAUDE.md ref missing -> warning, not failure" test_2_claude_md_missing_ref_is_warning_not_failure
run_test "Test 3: SKILL.md missing -> fail" test_3_skill_missing_fails
run_test "Test 4: SKILL.md empty -> fail" test_4_skill_empty_fails
run_test "Test 5: command spec missing -> fail" test_5_command_spec_missing_fails
run_test "Test 6: command spec missing required id -> fail" test_6_command_spec_missing_id_fails
run_test "Test 7: command spec missing command-spec key entirely -> fail" test_7_command_spec_missing_key_entirely_fails
run_test "Test 8: workflow missing -> fail" test_8_workflow_missing_fails
run_test "Test 9: workflow empty -> fail" test_9_workflow_empty_fails
run_test "Test 10: prompt missing -> fail" test_10_prompt_missing_fails
run_test "Test 11: prompt truncated (missing header) -> fail" test_11_prompt_truncated_missing_header_fails
run_test "Test 12: command spec missing prompt cross-reference -> fail" test_12_command_spec_missing_prompt_xref_fails
run_test "Test 13: --report always exits 0" test_13_report_mode_always_exits_zero
run_test "Test 14: path-anchor works from deep subdirectory" test_14_path_anchor_from_subdirectory
run_test "Test 15: unknown flag -> usage error (exit 2)" test_15_usage_error_on_bad_arg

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
