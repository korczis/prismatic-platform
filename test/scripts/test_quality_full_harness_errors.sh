#!/usr/bin/env bash
# Regression test for quality-full.sh's run_mix_step / harness_error.
#
# A push was blocked with "mix sobelow — security issues found" when the real
# output was `** (Mix) The task "sobelow" could not be found`. The merge worktree
# had no project in scope, so every step failed environmentally, and the script
# reported those failures as findings about the code. The differential gate then
# saw a failure absent from the baseline and called it a new regression.
#
# The three cases below are the three distinct outcomes that were previously
# collapsed into two. Case 1 is the bug: it must abort as a harness error and
# must never be reported as a finding.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
TARGET="$REPO_ROOT/scripts/ci/quality-full.sh"

PASSED=0
FAILED=0

ok()   { echo "[ok]   $*"; PASSED=$((PASSED + 1)); }
bad()  { echo "[FAIL] $*"; FAILED=$((FAILED + 1)); }

[ -f "$TARGET" ] || { echo "[FAIL] missing $TARGET"; exit 1; }

# Build a harness containing only the two functions under test plus the
# counters they touch, so the real script's side effects stay out of the way.
make_harness() {
  local tmp="$1"
  {
    echo 'set -uo pipefail'
    echo 'PASS=0; FAIL=0; FAILED_STEPS=()'
    echo 'pass() { echo "[step-ok] $*"; PASS=$((PASS+1)); }'
    echo 'fail() { echo "[step-fail] $*"; FAIL=$((FAIL+1)); FAILED_STEPS+=("$*"); }'
    sed -n '/^harness_error()/,/^}/p' "$TARGET"
    sed -n '/^run_mix_step()/,/^}/p' "$TARGET"
  } > "$tmp"
}

TMPDIR_T="$(mktemp -d)"
trap 'rm -rf "$TMPDIR_T"' EXIT

# ── Case 1: the task cannot run at all ────────────────────────────────────────
# This is the regression. It must abort with a harness error, must not call
# fail(), and must not continue to the next step.
H="$TMPDIR_T/case1.sh"; make_harness "$H"
cat >> "$H" <<'EOF'
missing_task() { echo '** (Mix) The task "sobelow" could not be found'; return 1; }
run_mix_step "mix sobelow" "mix sobelow — security issues found" missing_task
echo "REACHED-NEXT-STEP"
EOF
out="$(bash "$H" 2>&1)"; rc=$?

case "$out" in
  *"[HARNESS]"*) ok "missing task reports a harness error" ;;
  *)             bad "missing task did not report a harness error: $out" ;;
esac
case "$out" in
  *"security issues found"*) bad "missing task was still reported as a security finding" ;;
  *)                         ok "missing task is not reported as a finding" ;;
esac
case "$out" in
  *"REACHED-NEXT-STEP"*) bad "harness error did not abort the run" ;;
  *)                     ok "harness error aborts before the next step" ;;
esac
[ "$rc" -eq 2 ] && ok "harness error exits 2" || bad "expected exit 2, got $rc"

# ── Case 2: the task ran and found something ─────────────────────────────────
# Still a genuine failure. Must be reported, and must not be mistaken for a
# broken environment.
H="$TMPDIR_T/case2.sh"; make_harness "$H"
cat >> "$H" <<'EOF'
real_finding() { echo 'Sobelow: 3 potential vulnerabilities found'; return 1; }
run_mix_step "mix sobelow" "mix sobelow — security issues found" real_finding
echo "FAILCOUNT=$FAIL"
EOF
out="$(bash "$H" 2>&1)"

case "$out" in
  *"[step-fail] mix sobelow — security issues found"*) ok "a real finding is still reported as a failure" ;;
  *)                                                   bad "real finding was not reported: $out" ;;
esac
case "$out" in
  *"[HARNESS]"*) bad "a real finding was misclassified as a harness error" ;;
  *)             ok "a real finding is not treated as a harness error" ;;
esac
case "$out" in
  *"FAILCOUNT=1"*) ok "a real finding increments the failure count" ;;
  *)               bad "failure count not incremented: $out" ;;
esac

# ── Case 3: the task ran cleanly ─────────────────────────────────────────────
H="$TMPDIR_T/case3.sh"; make_harness "$H"
cat >> "$H" <<'EOF'
clean_run() { echo 'No vulnerabilities found'; return 0; }
run_mix_step "mix sobelow" "mix sobelow — security issues found" clean_run
echo "PASSCOUNT=$PASS FAILCOUNT=$FAIL"
EOF
out="$(bash "$H" 2>&1)"

case "$out" in
  *"PASSCOUNT=1 FAILCOUNT=0"*) ok "a clean run passes" ;;
  *)                           bad "clean run did not pass cleanly: $out" ;;
esac

# ── Case 4: the other signature, a missing project ───────────────────────────
H="$TMPDIR_T/case4.sh"; make_harness "$H"
cat >> "$H" <<'EOF'
no_project() { echo 'Note no mix.exs was found in the current directory'; return 1; }
run_mix_step "mix deps.audit" "mix deps.audit — vulnerable dependencies" no_project
echo "REACHED-NEXT-STEP"
EOF
out="$(bash "$H" 2>&1)"

case "$out" in
  *"[HARNESS]"*) ok "a missing project reports a harness error" ;;
  *)             bad "missing project was not caught: $out" ;;
esac
case "$out" in
  *"vulnerable dependencies"*) bad "missing project was reported as vulnerable dependencies" ;;
  *)                           ok "missing project is not reported as a dependency finding" ;;
esac

# ── Case 5: a real finding under `set -e` must not abort the run ─────────────
# The cases above build the harness with `set -uo pipefail`, but the real script
# runs under `set -euo pipefail` (quality-full.sh:13). That difference hid a
# live bug: `out="$(...)"` is its own command to `set -e`, so a non-zero step
# killed the script before `rc=$?` was read. The run died mid-step, the status
# file was never written, and the differential gate blocked the push with
# "unknown-failure (quality-full produced no status file)" — a real failure
# already in the baseline, misreported as a NEW regression.
#
# This case must run with `-e` to have any force; without it, it passes
# vacuously against the very bug it exists to catch.
H="$TMPDIR_T/case5.sh"
{
  echo 'set -euo pipefail'
  echo 'PASS=0; FAIL=0; FAILED_STEPS=()'
  echo 'pass() { echo "[step-ok] $*"; PASS=$((PASS+1)); }'
  echo 'fail() { echo "[step-fail] $*"; FAIL=$((FAIL+1)); FAILED_STEPS+=("$*"); }'
  sed -n '/^harness_error()/,/^}/p' "$TARGET"
  sed -n '/^run_mix_step()/,/^}/p' "$TARGET"
} > "$H"
cat >> "$H" <<'EOF'
real_finding() { echo 'found 2 vulnerable dependencies'; return 1; }
run_mix_step "mix deps.audit" "mix deps.audit — vulnerable dependencies" real_finding
echo "REACHED-STATUS-WRITE"
EOF
out="$(bash "$H" 2>&1)" || true

case "$out" in
  *"REACHED-STATUS-WRITE"*) ok "a failing step under set -e does not abort the run" ;;
  *)                        bad "set -e aborted before the status file could be written: $out" ;;
esac
case "$out" in
  *"vulnerable dependencies"*) ok "the failing step is recorded as a finding" ;;
  *)                           bad "the finding was lost: $out" ;;
esac
case "$out" in
  *"[HARNESS]"*) bad "a real finding was misreported as a harness error: $out" ;;
  *)             ok "a real finding is not confused with a harness error" ;;
esac

echo ""
echo "passed: $PASSED   failed: $FAILED"
[ "$FAILED" -eq 0 ]
