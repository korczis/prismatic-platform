#!/usr/bin/env bash
# quality-full.sh — Full local quality gate (canonical, mirrors CI)
# Must cover all required GitLab CI quality job logic.
# Exit non-zero if any required step fails. No masking with || true.
#
# Corresponds to CI jobs: quality:unified, doctrine:enforcement, quality:comprehensive
#
# Usage:
#   scripts/ci/quality-full.sh
#   scripts/ci/quality-full.sh --skip-tests    # skip test suite (faster iteration)
#   SKIP_TESTS=1 scripts/ci/quality-full.sh

set -euo pipefail

REPO_ROOT="$(git rev-parse --show-toplevel)"
cd "$REPO_ROOT"

SKIP_TESTS="${SKIP_TESTS:-0}"
[ "${1:-}" = "--skip-tests" ] && SKIP_TESTS=1

PASS=0
FAIL=0
FAILED_STEPS=()
START_TIME=$(date +%s)

section() { echo ""; echo "========================================"; echo "  $*"; echo "========================================"; }
pass()    { echo "[ok]   $*"; PASS=$((PASS + 1)); }
# fail() is the single writer of FAILED_STEPS: each entry is the exact literal
# later emitted into QUALITY_STATUS_FILE and matched (verbatim) against the
# differential baseline — see lib-differential.sh and test_differential_gate.sh.
fail()    { echo "[FAIL] $*"; FAIL=$((FAIL + 1)); FAILED_STEPS+=("$*"); }

# ── Baseline-failing steps in differential mode ──────────────────────────────
# The merge-result gate (#1930) compares this script's fail() literals against
# .aiad/baselines/quality-full-main-failures.txt and blocks only literals absent
# from that baseline. A step whose literal is already IN the baseline cannot
# change the verdict whether it passes or fails — yet `mix quality.gates` alone
# runs a full-umbrella Dialyzer (measured: >40 min on a docs-only push).
# In differential mode (QUALITY_STATUS_FILE set) such steps are not executed;
# they are recorded as still failing, which is the conservative reading and
# keeps the status-file contract and the ratchet unchanged. Set
# QUALITY_FULL_RUN_BASELINED=1 to execute them anyway — that is how the baseline
# is regenerated and how a step is proven to pass before its line is removed.
BASELINE_FILE="${QUALITY_BASELINE_FILE:-$REPO_ROOT/.aiad/baselines/quality-full-main-failures.txt}"
baselined() {
  [ -n "${QUALITY_STATUS_FILE:-}" ] || return 1
  [ "${QUALITY_FULL_RUN_BASELINED:-0}" != "1" ] || return 1
  [ -f "$BASELINE_FILE" ] || return 1
  grep -v '^#' "$BASELINE_FILE" | grep -Fxq -- "$1"
}
# Records a baselined step as still failing without running it.
skip_baselined() {
  echo "[SKIP] $1"
  echo "  Already in the main failure baseline; its result cannot change the"
  echo "  differential verdict. QUALITY_FULL_RUN_BASELINED=1 runs it."
  FAIL=$((FAIL + 1)); FAILED_STEPS+=("$1")
}

# A tool that cannot run tells us nothing about the code. Reporting that as a
# finding manufactures a regression: a push was once blocked for "security issues
# found" when the real output was `** (Mix) The task "sobelow" could not be found`.
# The differential gate then saw a failure absent from the baseline and called it
# new. Environmental breakage must abort, not masquerade as a result.
harness_error() {
  echo ""
  echo "[HARNESS] $*"
  echo "  This is a broken environment, not a finding about the code."
  echo "  Working directory: $(pwd)"
  echo "  mix.exs present:   $([ -f mix.exs ] && echo yes || echo NO)"
  exit 2
}

# Run a mix task, separating "task is missing" from "task reported findings".
run_mix_step() {
  local task_desc="$1" fail_msg="$2"
  shift 2
  local out rc
  # `set -e` treats an assignment from command substitution as its own command,
  # so `out=$(...)` on a non-zero exit aborts the whole script before `rc=$?`
  # is ever read. That killed the run mid-step, so no status file was written
  # and the differential gate reported "unknown-failure" as a NEW regression.
  # Splitting the capture from the status check with `|| rc=$?` keeps both.
  rc=0
  out="$("$@" 2>&1)" || rc=$?
  printf '%s\n' "$out"

  if [ $rc -eq 0 ]; then
    pass "$task_desc"
    return 0
  fi

  case "$out" in
    *"could not be found"*|*"no mix.exs was found"*|*"Could not find a Mix.Project"*)
      harness_error "$task_desc could not run: the task or project is unavailable." ;;
  esac

  # Returns 0 even on a finding: `fail` already recorded it in FAILED_STEPS, and
  # both call sites invoke this bare, so a non-zero return would trip `set -e`
  # and abort before the summary and status file are written. The exit code of
  # the whole script still comes from the FAIL count at the end.
  fail "$fail_msg"
  return 0
}

section "quality-full — canonical full gate"
echo "Repo: $REPO_ROOT"
echo "Date: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
echo "Skip tests: $SKIP_TESTS"

# The former standalone format and compile steps were removed: `mix check.precommit`
# (Step 2) runs both verbatim, and its compile carries --force, so any build produced
# by a separate earlier step was discarded and recompiled from scratch.

# Step 1: Doctrine — every pillar over the whole tree. NOT a duplicate of Step 2:
# check.precommit runs eight pillars over changed files only.
section "Step 1: doctrine (mix check.doctrines)"
if baselined "mix check.doctrines — doctrine violations found"; then
  skip_baselined "mix check.doctrines — doctrine violations found"
elif mix check.doctrines 2>&1; then
  pass "mix check.doctrines"
else
  fail "mix check.doctrines — doctrine violations found"
fi

# Step 2: Pre-commit gate (mix check.precommit = format + compile + truth + doctrines --changed)
section "Step 2: mix check.precommit"
if mix check.precommit 2>&1; then
  pass "mix check.precommit"
else
  fail "mix check.precommit"
fi

# Step 3: Credo strict
section "Step 3: credo strict"
if baselined "mix credo --strict — code style violations"; then
  skip_baselined "mix credo --strict — code style violations"
elif mix credo --strict 2>&1; then
  pass "mix credo --strict"
else
  fail "mix credo --strict — code style violations"
fi

# The former truth-validation step was removed: it is the final step of
# `mix check.precommit`, already run above.

# Step 4: Quality gates
section "Step 4: quality gates"
if baselined "mix quality.gates"; then
  skip_baselined "mix quality.gates"
elif mix quality.gates 2>&1; then
  pass "mix quality.gates"
else
  fail "mix quality.gates"
fi

# Step 5: Security — Sobelow
section "Step 5: security (sobelow)"
# Sobelow exits non-zero for real findings; run_mix_step separates that from the
# task being absent.
run_mix_step "mix sobelow" "mix sobelow — security issues found" mix sobelow --config

# Step 6: Dependency audit
section "Step 6: dependency audit"
if baselined "mix deps.audit — vulnerable dependencies"; then
  skip_baselined "mix deps.audit — vulnerable dependencies"
else
  run_mix_step "mix deps.audit" "mix deps.audit — vulnerable dependencies" mix deps.audit
fi

# Step 7: Tests (optional skip)
if [ "$SKIP_TESTS" = "1" ]; then
  echo "[skip] Step 7: test suite (SKIP_TESTS=1)"
else
  section "Step 7: test suite"
  # Match the canonical exclusions in mix.exs check.ci. A bare `mix test` here runs
  # 307 Benchee suites (~2.7h measured 2026-08-19) that CI never runs, because the
  # :benchmark tag was on no exclusion list.
  if baselined "mix test — test failures"; then
    skip_baselined "mix test — test failures"
  elif mix test --exclude integration --exclude e2e --exclude slow --exclude property \
      --exclude performance --exclude benchmark --exclude external 2>&1; then
    pass "mix test"
  else
    fail "mix test — test failures"
  fi
fi

# Summary
section "summary"
END_TIME=$(date +%s)
ELAPSED=$((END_TIME - START_TIME))
echo "Elapsed: ${ELAPSED}s"
echo "Passed:  $PASS"
echo "Failed:  $FAIL"

# Machine-readable step status for the differential merge-result gate (#1930):
# when QUALITY_STATUS_FILE is set, write one failed-step line per failure
# (empty file on full pass) so callers can diff failures against a baseline.
if [ -n "${QUALITY_STATUS_FILE:-}" ]; then
  : > "$QUALITY_STATUS_FILE"
  if [ $FAIL -gt 0 ]; then
    printf '%s\n' ${FAILED_STEPS[@]+"${FAILED_STEPS[@]}"} > "$QUALITY_STATUS_FILE"
  fi
fi

if [ $FAIL -gt 0 ]; then
  echo ""
  echo "FAILED steps:"
  for s in "${FAILED_STEPS[@]}"; do echo "  - $s"; done
  echo ""
  echo "This gate mirrors GitLab CI. Failures here WILL fail remote CI."
  echo "Fix all failures before pushing."
  exit 1
fi

echo ""
echo "quality-full PASSED (${ELAPSED}s)"
exit 0
