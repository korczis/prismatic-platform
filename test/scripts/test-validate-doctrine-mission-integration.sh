#!/usr/bin/env bash
# Test suite for scripts/validate-doctrine-mission-integration.sh
#
# Strategy: each test case spins up a throwaway git repo in $TMPDIR that
# mirrors the production layout for the 4 /doctrine-mission integration
# files (.claude/skills/doctrine-mission/SKILL.md, .aiad/commands/
# doctrine-mission.md, .aiad/workflows/doctrine-mission.workflow.md,
# .aiad/prompts/full-repo-doctrine-enforcement-mission.prompt.md) plus a
# minimal CLAUDE.md, seeds a KNOWN-GOOD baseline, then mutates exactly one
# thing per test and invokes the REAL script under test (no patches, no
# mocks) asserting on exit code + stdout.
#
# This guarantees the test exercises the same code path that runs via
# `just validate-doctrine-mission` and in CI — refactoring the script will
# break tests, not silently bypass the check.
#
# Usage:
#   bash test/scripts/test-validate-doctrine-mission-integration.sh
#
# Exit code: 0 if all tests pass, 1 if any fail.

set -uo pipefail

# Resolve repo root from this script's location (so tests work from any CWD).
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
SCRIPT_UNDER_TEST="$REPO_ROOT/scripts/validate-doctrine-mission-integration.sh"

if [[ ! -f "$SCRIPT_UNDER_TEST" ]]; then
  echo "FATAL: script not found: $SCRIPT_UNDER_TEST"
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
  if ! grep -qF "$needle" <<<"$haystack"; then
    echo -e "  ${RED}FAIL${NC} $label: missing substring '$needle'"
    echo "    Got:"
    echo "$haystack" | sed 's/^/      /'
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

# Build a sandbox: temp git repo with a KNOWN-GOOD copy of all 4
# /doctrine-mission integration files plus a minimal CLAUDE.md carrying the
# matching "Functional layer" cross-reference line. Echoes sandbox path.
make_good_sandbox() {
  local sandbox
  sandbox="$(mktemp -d -t doctrine_mission_integration_test_XXXXXX)"

  mkdir -p "$sandbox/.claude/skills/doctrine-mission"
  mkdir -p "$sandbox/.aiad/commands"
  mkdir -p "$sandbox/.aiad/workflows"
  mkdir -p "$sandbox/.aiad/prompts"

  cat > "$sandbox/.claude/skills/doctrine-mission/SKILL.md" <<'EOF'
# doctrine-mission skill

Dispatches the full-repository doctrine enforcement mission prompt.
EOF

  cat > "$sandbox/.aiad/commands/doctrine-mission.md" <<'EOF'
# AIAD Command Specification: doctrine-mission

```yaml
command-spec:
  id: "doctrine-mission"
  name: "Full-Repository Doctrine Enforcement Mission"
  version: "1.0.0"
```

Dispatches `.aiad/prompts/full-repo-doctrine-enforcement-mission.prompt.md`.
EOF

  cat > "$sandbox/.aiad/workflows/doctrine-mission.workflow.md" <<'EOF'
# doctrine-mission workflow

Stage 0: baseline. Stage 1: contract. Stage 2: implement. Stage 3: validate.
EOF

  cat > "$sandbox/.aiad/prompts/full-repo-doctrine-enforcement-mission.prompt.md" <<'EOF'
# Full-Repository Doctrine Enforcement Mission

## 19. TASK-SPECIFIC INPUT

```
[INSERT THE ACTUAL IMPLEMENTATION TASK HERE]
```

```
[INSERT REQUIRED FEATURES, BUGS, FILES, ROUTES, CONTRACTS, OR ACCEPTANCE CRITERIA HERE]
```

```
[INSERT TRUE OUT-OF-SCOPE ITEMS HERE, OR WRITE "NONE"]
```

```
[INSERT DEPLOYMENT, COMPATIBILITY, DATA, SECURITY, OR DEADLINE CONSTRAINTS HERE]
```
EOF

  cat > "$sandbox/CLAUDE.md" <<'EOF'
# CLAUDE.md

### Full-Repository Doctrine Enforcement Mission (`/doctrine-mission`)

Functional layer: skill `.claude/skills/doctrine-mission/` · spec `.aiad/commands/doctrine-mission.md` ·
prompt `.aiad/prompts/full-repo-doctrine-enforcement-mission.prompt.md` · workflow `.aiad/workflows/doctrine-mission.workflow.md`.
EOF

  ( cd "$sandbox" && git init -q && git add -A && git -c user.email=t@t -c user.name=t commit -q -m init ) >/dev/null 2>&1
  echo "$sandbox"
}

destroy_sandbox() {
  local sandbox="$1"
  if [[ -n "$sandbox" && "$sandbox" == *doctrine_mission_integration_test_* && -d "$sandbox" ]]; then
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

test_1_known_good_passes() {
  local sandbox; sandbox=$(make_good_sandbox)
  local out rc
  out=$(run_in_sandbox "$sandbox" check); rc=$?
  destroy_sandbox "$sandbox"
  assert_exit_code 0 "$rc" || return 1
  assert_contains "PASSED — 6/6 checks passed" "$out" "all-pass summary" || return 1
}

test_2_missing_skill_file_fails() {
  local sandbox; sandbox=$(make_good_sandbox)
  rm -f "$sandbox/.claude/skills/doctrine-mission/SKILL.md"
  local out rc
  out=$(run_in_sandbox "$sandbox" check); rc=$?
  destroy_sandbox "$sandbox"
  assert_exit_code 1 "$rc" || return 1
  assert_contains "SKILL.md missing" "$out" "missing skill message" || return 1
}

test_3_empty_command_spec_fails() {
  local sandbox; sandbox=$(make_good_sandbox)
  : > "$sandbox/.aiad/commands/doctrine-mission.md"
  local out rc
  out=$(run_in_sandbox "$sandbox" check); rc=$?
  destroy_sandbox "$sandbox"
  assert_exit_code 1 "$rc" || return 1
  assert_contains "command spec is empty" "$out" "empty command spec message" || return 1
}

test_4_command_spec_missing_id_fails() {
  local sandbox; sandbox=$(make_good_sandbox)
  cat > "$sandbox/.aiad/commands/doctrine-mission.md" <<'EOF'
```yaml
command-spec:
  id: "some-other-command"
```

Dispatches `.aiad/prompts/full-repo-doctrine-enforcement-mission.prompt.md`.
EOF
  local out rc
  out=$(run_in_sandbox "$sandbox" check); rc=$?
  destroy_sandbox "$sandbox"
  assert_exit_code 1 "$rc" || return 1
  assert_contains 'missing '"'"'id: "doctrine-mission"'"'" "$out" "wrong id message" || return 1
}

test_5_missing_workflow_fails() {
  local sandbox; sandbox=$(make_good_sandbox)
  rm -f "$sandbox/.aiad/workflows/doctrine-mission.workflow.md"
  local out rc
  out=$(run_in_sandbox "$sandbox" check); rc=$?
  destroy_sandbox "$sandbox"
  assert_exit_code 1 "$rc" || return 1
  assert_contains "workflow missing" "$out" "missing workflow message" || return 1
}

test_6_prompt_filled_in_loses_markers_fails() {
  # Simulate the STORED template being accidentally filled in with one
  # task's concrete answers and committed that way — the placeholder
  # markers disappear. This is the exact regression this check exists to
  # catch.
  local sandbox; sandbox=$(make_good_sandbox)
  cat > "$sandbox/.aiad/prompts/full-repo-doctrine-enforcement-mission.prompt.md" <<'EOF'
## 19. TASK-SPECIFIC INPUT

```
Fix the login bug in apps/prismatic_web.
```
EOF
  local out rc
  out=$(run_in_sandbox "$sandbox" check); rc=$?
  destroy_sandbox "$sandbox"
  assert_exit_code 1 "$rc" || return 1
  assert_contains "no longer generic" "$out" "filled-in template message" || return 1
}

test_7_command_spec_missing_prompt_xref_fails() {
  local sandbox; sandbox=$(make_good_sandbox)
  cat > "$sandbox/.aiad/commands/doctrine-mission.md" <<'EOF'
```yaml
command-spec:
  id: "doctrine-mission"
```

No prompt reference here.
EOF
  local out rc
  out=$(run_in_sandbox "$sandbox" check); rc=$?
  destroy_sandbox "$sandbox"
  assert_exit_code 1 "$rc" || return 1
  assert_contains "does not reference prompt file path" "$out" "missing prompt xref message" || return 1
}

test_8_claude_md_missing_functional_layer_fails() {
  local sandbox; sandbox=$(make_good_sandbox)
  cat > "$sandbox/CLAUDE.md" <<'EOF'
# CLAUDE.md

No functional layer line here at all.
EOF
  local out rc
  out=$(run_in_sandbox "$sandbox" check); rc=$?
  destroy_sandbox "$sandbox"
  assert_exit_code 1 "$rc" || return 1
  assert_contains "no 'Functional layer' line" "$out" "missing functional-layer message" || return 1
}

test_9_report_mode_prints_counts() {
  local sandbox; sandbox=$(make_good_sandbox)
  local out rc
  out=$(run_in_sandbox "$sandbox" --report); rc=$?
  destroy_sandbox "$sandbox"
  assert_exit_code 0 "$rc" || return 1
  assert_contains "Checks run:    6" "$out" "report checks-run count" || return 1
  assert_contains "Checks passed: 6" "$out" "report checks-passed count" || return 1
}

test_10_path_anchor_from_subdirectory() {
  # Invoke from a deep subdirectory — git rev-parse anchoring must still
  # resolve all 4 file paths + CLAUDE.md correctly (mix cmd umbrella
  # context invokes scripts from per-app CWDs).
  local sandbox; sandbox=$(make_good_sandbox)
  mkdir -p "$sandbox/.aiad/some/deep/path"
  local out rc
  out=$( cd "$sandbox/.aiad/some/deep/path" && "$SCRIPT_UNDER_TEST" check 2>&1 ); rc=$?
  destroy_sandbox "$sandbox"
  assert_exit_code 0 "$rc" || return 1
  assert_contains "PASSED — 6/6 checks passed" "$out" "anchored from subdir" || return 1
}

# ---- Run all tests ----------------------------------------------------------

echo -e "${CYAN}=== doctrine-mission Integration Validator Test Suite ===${NC}"
echo "Script under test: $SCRIPT_UNDER_TEST"
echo ""

run_test "Test 1: known-good sandbox -> check passes" test_1_known_good_passes
run_test "Test 2: missing SKILL.md -> check fails" test_2_missing_skill_file_fails
run_test "Test 3: empty command spec -> check fails" test_3_empty_command_spec_fails
run_test "Test 4: command spec with wrong id -> check fails" test_4_command_spec_missing_id_fails
run_test "Test 5: missing workflow file -> check fails" test_5_missing_workflow_fails
run_test "Test 6: prompt template filled in (markers lost) -> check fails" test_6_prompt_filled_in_loses_markers_fails
run_test "Test 7: command spec missing prompt cross-reference -> check fails" test_7_command_spec_missing_prompt_xref_fails
run_test "Test 8: CLAUDE.md missing Functional layer line -> check fails" test_8_claude_md_missing_functional_layer_fails
run_test "Test 9: --report prints check counts" test_9_report_mode_prints_counts
run_test "Test 10: path-anchor works from deep subdirectory" test_10_path_anchor_from_subdirectory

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
