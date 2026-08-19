#!/usr/bin/env bash
# Regression: the merge-result gate must serialize across sessions and worktrees.
#
# 🇨🇿 Co bylo špatně:
#
# Brána neměla žádný mezisession zámek. Každá session ji pouštěla, kdy chtěla,
# protože cizí běh není vidět, dokud už nesoupeří o CPU. Naměřeno 2026-08-18:
# pět souběžných běhů, load average 26-34, BEAM nejstaršího běhu na 8,6 % CPU,
# pět minut bez zápisu jediného souboru. Hladovění je zvenčí k nerozeznání od
# zaseknutí — což svádí zabíjet běhy, které postupovaly, a maza compile.lock
# soubory, které byly živé.
#
# Tento test ověřuje OBĚ větve zámku, ne jen tu příjemnou:
#   1) držený zámek čekatele skutečně zastaví (jinak by byl zámek vacuous)
#   2) zámek po mrtvém držiteli se uvolní (jinak by jeden SIGKILL zablokoval
#      všechny budoucí běhy natrvalo)
#
# Testuje se izolovaně proti dočasnému adresáři — skutečnou bránu spustit
# nelze, trvá 25-40 minut.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
GATE_SCRIPT="$REPO_ROOT/scripts/ci/quality-merge-result.sh"

PASS=0
FAIL=0

ok()   { echo "  [PASS] $*"; PASS=$((PASS + 1)); }
bad()  { echo "  [FAIL] $*"; FAIL=$((FAIL + 1)); }

echo "=== merge-result gate lock ==="

# --- static checks: the wiring must exist at all ----------------------------

if [ ! -x "$GATE_SCRIPT" ]; then
  echo "  [FAIL] gate script not executable: $GATE_SCRIPT"
  exit 1
fi

grep -q 'acquire_gate_lock' "$GATE_SCRIPT" \
  && ok "gate defines acquire_gate_lock" \
  || bad "gate has no acquire_gate_lock"

grep -q 'release_gate_lock' "$GATE_SCRIPT" \
  && ok "gate defines release_gate_lock" \
  || bad "gate has no release_gate_lock"

# The lock is worthless if it is never taken, or never released on the failure
# path. Both call sites are asserted, not just the definitions.
grep -qE '^acquire_gate_lock$' "$GATE_SCRIPT" \
  && ok "gate calls acquire_gate_lock" \
  || bad "acquire_gate_lock defined but never called"

awk '/^cleanup_merge_wt\(\)/,/^}/' "$GATE_SCRIPT" | grep -q 'release_gate_lock' \
  && ok "cleanup path releases the lock" \
  || bad "cleanup_merge_wt does not release the lock"

# `mkdir` is the only atomic create-or-fail primitive available here; a plain
# `>` lockfile would race between test and create.
grep -q 'mkdir "\$GATE_LOCK_DIR"' "$GATE_SCRIPT" \
  && ok "lock uses atomic mkdir" \
  || bad "lock does not use atomic mkdir"

# --- behavioural checks: prove the lock actually fires -----------------------

TMP_ROOT="$(mktemp -d)"
trap 'rm -rf "$TMP_ROOT"' EXIT

# Extract the two lock functions and drive them against a scratch directory,
# so the assertions exercise the real code rather than a re-implementation.
LOCK_HARNESS="$TMP_ROOT/harness.sh"
{
  echo 'set -uo pipefail'
  echo "REPO_ROOT='$TMP_ROOT'"
  echo "CURRENT_BRANCH='test-branch'"
  # Range must end at the close of acquire_gate_lock, not at the first `}` in
  # the file — that one belongs to release_gate_lock and would truncate the
  # extraction to a harness with no acquirer in it.
  awk '/^GATE_LOCK_DIR=/{on=1} on{print} /^acquire_gate_lock\(\)/{in_acq=1} in_acq && /^}$/{exit}' "$GATE_SCRIPT"
} > "$LOCK_HARNESS"

# Guard against the harness silently extracting nothing — a test that sources an
# empty file would "pass" every assertion below by never blocking.
if ! grep -q 'acquire_gate_lock()' "$LOCK_HARNESS"; then
  bad "harness extraction produced no acquire_gate_lock (test would be vacuous)"
  echo ""
  echo "  passed: $PASS   failed: $FAIL"
  exit 1
fi
ok "harness extracted the real lock functions"

# 1) A lock held by a LIVE process must block a second acquirer.
mkdir -p "$TMP_ROOT/tmp/ci-local/.gate.lock"
sleep 600 &
LIVE_PID=$!
echo "$LIVE_PID" > "$TMP_ROOT/tmp/ci-local/.gate.lock/pid"
echo "held-branch" > "$TMP_ROOT/tmp/ci-local/.gate.lock/branch"

BLOCK_OUT="$TMP_ROOT/blocked.out"
(
  # shellcheck disable=SC1090
  source "$LOCK_HARNESS"
  GATE_LOCK_WAIT_SECONDS=1
  acquire_gate_lock
) > "$BLOCK_OUT" 2>&1
BLOCK_RC=$?

if [ "$BLOCK_RC" -ne 0 ]; then
  ok "live holder blocks a second run (rc=$BLOCK_RC)"
else
  bad "live holder did NOT block — lock is vacuous"
fi

grep -q 'BLOCKED' "$BLOCK_OUT" \
  && ok "blocked run explains itself" \
  || bad "blocked run produced no BLOCKED message"

kill "$LIVE_PID" 2>/dev/null || true
wait "$LIVE_PID" 2>/dev/null || true

# 2) A lock left behind by a DEAD process must be reclaimed, or one SIGKILL
#    would wedge every future run.
rm -rf "$TMP_ROOT/tmp/ci-local/.gate.lock"
mkdir -p "$TMP_ROOT/tmp/ci-local/.gate.lock"
sleep 60 &
DEAD_PID=$!
kill -9 "$DEAD_PID" 2>/dev/null || true
wait "$DEAD_PID" 2>/dev/null || true
echo "$DEAD_PID" > "$TMP_ROOT/tmp/ci-local/.gate.lock/pid"
echo "dead-branch" > "$TMP_ROOT/tmp/ci-local/.gate.lock/branch"

RECLAIM_OUT="$TMP_ROOT/reclaim.out"
(
  # shellcheck disable=SC1090
  source "$LOCK_HARNESS"
  GATE_LOCK_WAIT_SECONDS=30
  acquire_gate_lock
) > "$RECLAIM_OUT" 2>&1
RECLAIM_RC=$?

if [ "$RECLAIM_RC" -eq 0 ]; then
  ok "dead holder's lock is reclaimed"
else
  bad "dead holder wedged the lock permanently (rc=$RECLAIM_RC)"
fi

grep -q 'reclaiming lock from dead pid' "$RECLAIM_OUT" \
  && ok "reclaim is reported to the operator" \
  || bad "reclaim happened silently"

# 3) A free lock must be acquired immediately, or the gate would queue behind
#    nothing on every single run.
rm -rf "$TMP_ROOT/tmp/ci-local/.gate.lock"
FREE_OUT="$TMP_ROOT/free.out"
(
  # shellcheck disable=SC1090
  source "$LOCK_HARNESS"
  GATE_LOCK_WAIT_SECONDS=1
  acquire_gate_lock
) > "$FREE_OUT" 2>&1
FREE_RC=$?

if [ "$FREE_RC" -eq 0 ]; then
  ok "free lock is acquired without waiting"
else
  bad "free lock was not acquired (rc=$FREE_RC)"
fi

[ -f "$TMP_ROOT/tmp/ci-local/.gate.lock/pid" ] \
  && ok "acquired lock records its holder pid" \
  || bad "acquired lock has no pid file"

# --- concurrent-run safety: prune must not be reintroduced -------------------
#
# `git worktree prune` has no age threshold: it drops the entry for any worktree
# it cannot stat at that instant, including a peer run's live directory. The
# victim then loses its own cwd mid-run and reports the failure as whatever step
# happened to be executing. Measured 2026-08-19: reported as
# "[FAIL] mix sobelow — security issues found" (exit 141) when the real cause was
# a deleted directory.
echo ""
echo "=== concurrent-run safety ==="

if grep -qE '^git worktree prune' "$GATE_SCRIPT"; then
  bad "gate runs unguarded 'git worktree prune' — can delete a peer run's live worktree"
else
  ok "gate does not run unguarded 'git worktree prune'"
fi

grep -q 'mmin +1440' "$GATE_SCRIPT" \
  && ok "stale-worktree GC keeps its 24h age guard" \
  || bad "GC lost its age threshold — would reap live worktrees"

echo ""
echo "  passed: $PASS   failed: $FAIL"
[ "$FAIL" -eq 0 ] || exit 1
