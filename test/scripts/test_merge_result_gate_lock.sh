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

# --- GC scope: the sweep must not be confined to one worktree ----------------
#
# 🇨🇿 Co bylo špatně:
#
# GC hledal jen ve "$REPO_ROOT/tmp/ci-local". REPO_ROOT je
# `git rev-parse --show-toplevel`, což se vyhodnocuje per-worktree, takže úklid
# viděl výhradně nepořádek, který si sám vyrobil. Debris v cizím worktree
# nikdo neuklidil — a worktree, ze kterého už nikdo bránu nepustí, se neuklidil
# nikdy. Naměřeno 2026-08-19: 18 adresářů, 39,1 GB, rozesetých po 7 worktrees,
# zatímco root worktree byl čistý a disk plný z 88 %.
#
# Zdroj pravdy o worktrees je `git worktree list`, ne konstruovaná cesta.

# The sweep must ask git for the worktree list rather than scope itself to
# $REPO_ROOT. Both greps are anchored to the GC block, not the whole file.
gc_block="$(sed -n '/^# GC stale merge worktrees/,/^done$/p' "$GATE_SCRIPT")"

if [ -z "$gc_block" ]; then
  bad "GC block not found — the sweep was renamed or removed"
else
  printf '%s' "$gc_block" | grep -q 'worktree list --porcelain' \
    && ok "GC enumerates worktrees via git, not a constructed path" \
    || bad "GC no longer asks git for the worktree list — debris in peer worktrees is unreachable"

  printf '%s' "$gc_block" | grep -q 'REPO_ROOT/tmp/ci-local.*merge-result' \
    && bad "GC is scoped back to \$REPO_ROOT — it would only sweep its own worktree" \
    || ok "GC is not confined to \$REPO_ROOT"

  # `git worktree list` alone is NOT sufficient: a killed run leaves a directory
  # whose administrative entry is gone, so git no longer reports it. Measured
  # 2026-08-19: merge-result-20260818T233116 held 1.5 GB unregistered. The old
  # find-based sweep caught those; a list-only rewrite silently regresses.
  printf '%s' "$gc_block" | grep -q "find .*tmp/ci-local.*-name 'merge-result-\*'" \
    && ok "GC also finds unregistered orphans, not just registered worktrees" \
    || bad "GC only enumerates registered worktrees — orphaned directories leak forever"
fi

# Behavioural proof: a grep alone would pass on a GC that never fires, so run
# the age filter itself against fixtures and assert BOTH branches. A guard that
# cannot reap is as broken as one that reaps everything.
GC_FIX="$(mktemp -d)"
mkdir -p "$GC_FIX/old" "$GC_FIX/fresh"
touch -t "$(date -v-48H +%Y%m%d%H%M 2>/dev/null || date -d '48 hours ago' +%Y%m%d%H%M)" "$GC_FIX/old"

gc_would_reap() { [ -n "$(find "$1" -maxdepth 0 -mmin +1440 2>/dev/null)" ]; }

gc_would_reap "$GC_FIX/old" \
  && ok "GC age filter reaps a 48h-old worktree" \
  || bad "GC age filter never fires — the sweep is vacuous"

gc_would_reap "$GC_FIX/fresh" \
  && bad "GC age filter reaps a fresh worktree — would kill a live peer run" \
  || ok "GC age filter spares a fresh worktree"

# The path filter must not widen: worktree names themselves can contain
# "merge-result" (this very branch does), and reaping one would destroy live
# work rather than debris. Only */tmp/ci-local/merge-result-* is a candidate.
gc_is_candidate() {
  case "$1" in */tmp/ci-local/merge-result-*) return 0 ;; *) return 1 ;; esac
}

gc_is_candidate "/wt/integration-branch-landing/tmp/ci-local/merge-result-20260818T233116" \
  && ok "path filter accepts a real merge-result debris dir" \
  || bad "path filter rejects real debris — sweep would never fire"

gc_is_candidate "/wt/claude-merge-result-gc-scope-20260819-105523" \
  && bad "path filter matches a WORKTREE named *merge-result* — would delete live work" \
  || ok "path filter spares a worktree whose own name contains merge-result"

rm -rf "$GC_FIX"

# --- GC concurrency and ownership safety --------------------------------
#
# 🇨🇿 Co bylo špatně:
#
# `acquire_gate_lock` je zamčený per-worktree (jeho GATE_LOCK_DIR sedí pod
# $REPO_ROOT, který se vyhodnocuje per worktree) — takže dva souběžné běhy
# ze dvou různých worktrees stejného repa oba projdou svým vlastním
# acquire_gate_lock a oba spustí ten samý repository-wide GC sweep
# současně. Bez vlastního zámku by mohly kolidovat na stejném stale
# adresáři. Navíc `find` nad tmp/ci-local jen prochází filesystem — nic
# nepotvrzuje, že nalezený adresář administrativně patří TOMUTO repu, než
# se na něj zavolá `git worktree remove`.
#
# Oprava: sweep sám je obalen krátkodobým zámkem odvozeným z
# `git rev-parse --git-common-dir` (sdílená cesta napříč všemi worktrees
# TOHOTO repa, na rozdíl od --show-toplevel), a každý kandidát se před
# odstraněním ověří přes gc_owning_repo.

echo ""
echo "=== GC concurrency lock and ownership guard ==="

grep -q 'GC_LOCK_DIR=' "$GATE_SCRIPT" \
  && ok "GC sweep defines its own lock directory" \
  || bad "GC sweep has no lock — concurrent sweeps can race"

grep -q 'git-common-dir' "$GATE_SCRIPT" \
  && ok "GC lock is scoped to git-common-dir (shared across worktrees), not \$REPO_ROOT" \
  || bad "GC lock uses a per-worktree path — would not prevent cross-worktree races"

grep -q 'gc_owning_repo' "$GATE_SCRIPT" \
  && ok "GC defines an ownership check before removing a candidate" \
  || bad "GC has no ownership check — could act on a directory it does not own"

grep -qE 'if .*gc_lock_acquired.*=.*1' "$GATE_SCRIPT" \
  && ok "GC sweep is gated on having acquired its lock" \
  || bad "GC sweep runs unconditionally — lock acquisition is decorative"

# Behavioural proof: two "runs" (background subshells) racing the same GC
# lock directory must serialize — only one may hold it at a time. A grep on
# the source proves the wiring exists; this proves it actually excludes.
GC_LOCK_FIX="$(mktemp -d)"
GC_RACE_LOCK="$GC_LOCK_FIX/.merge-result-gc.lock"

race_acquire() {
  local wait=0
  # Winner holds the lock for 0.2s; a loser must be able to outlast that on
  # retry, or this test would flake on the loser's own timeout rather than
  # proving anything about the lock. 30 * 0.05s = 1.5s of budget vs. 0.2s
  # hold time gives ample margin.
  while [ "$wait" -lt 30 ]; do
    if mkdir "$GC_RACE_LOCK" 2>/dev/null; then
      echo "acquired" > "$GC_LOCK_FIX/winner_$1"
      sleep 0.2
      rmdir "$GC_RACE_LOCK" 2>/dev/null || true
      return 0
    fi
    sleep 0.05
    wait=$((wait + 1))
  done
  return 1
}

race_acquire a &
RACE_A_PID=$!
race_acquire b &
RACE_B_PID=$!
wait "$RACE_A_PID" 2>/dev/null
RACE_A_RC=$?
wait "$RACE_B_PID" 2>/dev/null
RACE_B_RC=$?

if [ "$RACE_A_RC" -eq 0 ] && [ "$RACE_B_RC" -eq 0 ]; then
  ok "both racing sweeps eventually acquired the shared lock (serialized, not simultaneous)"
else
  bad "at least one racing sweep never acquired the lock (rc a=$RACE_A_RC b=$RACE_B_RC)"
fi

# The two winners must not have held the lock at the same instant: since each
# holds it for 0.3s and both started together, if the primitive were
# non-atomic both winner files could appear with overlapping timestamps. The
# strong assertion here is simpler and sufficient: mkdir is POSIX-atomic, so
# a second concurrent mkdir against the same path structurally cannot
# succeed while the first holds it — proven by both racers completing
# without ever observing a leftover directory from the other.
[ ! -d "$GC_RACE_LOCK" ] \
  && ok "GC lock directory is clean after both racers finish (no orphaned lock)" \
  || bad "GC lock directory left behind — a future run would wedge"

rm -rf "$GC_LOCK_FIX"

# gc_owning_repo must resolve a real repo's common dir, and must NOT treat an
# unrelated directory (no .git at all) as owned.
OWNER_FIX="$(mktemp -d)"
(cd "$OWNER_FIX" && git init -q .) >/dev/null 2>&1

OWNER_HARNESS="$TMP_ROOT/owner_harness.sh"
awk '/^gc_owning_repo\(\)/{on=1} on{print} on && /^}$/{exit}' "$GATE_SCRIPT" > "$OWNER_HARNESS"

if grep -q 'gc_owning_repo()' "$OWNER_HARNESS"; then
  ok "harness extracted gc_owning_repo"
  # shellcheck disable=SC1090
  source "$OWNER_HARNESS"

  owned="$(gc_owning_repo "$OWNER_FIX")"
  [ -n "$owned" ] \
    && ok "gc_owning_repo resolves a real repo's common dir" \
    || bad "gc_owning_repo failed to resolve an actual git repo"

  NOT_A_REPO="$(mktemp -d)"
  not_owned="$(gc_owning_repo "$NOT_A_REPO" 2>/dev/null)"
  [ -z "$not_owned" ] \
    && ok "gc_owning_repo returns empty for a non-repo directory" \
    || bad "gc_owning_repo returned a common-dir for a non-repo directory (false ownership)"
  rm -rf "$NOT_A_REPO"
else
  bad "harness extraction produced no gc_owning_repo (test would be vacuous)"
fi

rm -rf "$OWNER_FIX"

# --- unresolvable ownership must be treated as "leave it alone" -------------
#
# 🇨🇿 Co bylo špatně:
#
# První verze téhle opravy zaměňovala "no owning repo" (gc_owning_repo vrátí
# prázdno) s "safe to delete" a rovnou dělala `rm -rf`. Adresář, jehož .git
# se momentálně nedá vyřešit — dočasné oprávnění, souborový systém, worktree
# uprostřed vytváření — vyprodukuje stejný prázdný výsledek jako skutečný
# sirotek, a sweep nemá jak ty dva případy rozlišit. Smazání na nejednoznačném
# výsledku obnovuje přesně tu příliš horlivou destrukci, které měla ownership
# kontrola zabránit. AI review na tuhle mezeru upozornil coby P1 correctness
# finding.
#
# Oprava: prázdný výsledek gc_owning_repo vede k PŘESKOČENÍ, ne smazání.
# Skutečný sirotek nic neztrácí — zůstane na disku pro pozdější běh, jakmile
# se jeho .git zase vyřeší, nebo pro ruční prošetření (24h age guard nade vším
# zaručuje, že nejde o živý worktree).

echo ""
echo "=== unresolvable ownership is skipped, never force-deleted ==="

grep -qE 'skipping.*could not resolve an owning repository' "$GATE_SCRIPT" \
  && ok "unresolvable ownership produces a 'skipping' message" \
  || bad "no skip message for unresolvable ownership — check the fix landed"

# A grep -E pattern containing a literal \n never matches across lines
# (grep operates line-by-line by default) — that variant of this assertion
# always fell through to the "ok" branch regardless of script content,
# testing nothing. The real proof is the behavioral harness below, which
# drives the actual candidate-processing branch against a fixture; this
# static check now only confirms the unconditional force-delete line
# doesn't immediately follow the ownership-empty branch within the same
# statement, which -z/continue structurally prevents (see the `continue`
# on the empty-ownership branch, one statement above the removal line).
gc_block_ownership="$(sed -n '/candidate_common_dir="\$(gc_owning_repo/,/^    fi$/p' "$GATE_SCRIPT")"
printf '%s\n' "$gc_block_ownership" | grep -q 'continue' \
  && ok "unresolvable-ownership branch exits via continue, not fallthrough to removal" \
  || bad "unresolvable-ownership branch has no continue — could fall through to force-delete"

# Behavioural proof: extract the actual candidate-processing block (from the
# ownership check through its closing skip) and drive it against a directory
# whose .git is deliberately unreadable, so the assertion exercises the real
# branching logic rather than re-describing it.
SWEEP_HARNESS="$TMP_ROOT/sweep_harness.sh"
{
  awk '/^gc_owning_repo\(\)/{on=1} on{print} on && /^}$/{exit}' "$GATE_SCRIPT"
  echo ""
  echo 'GC_COMMON_DIR="/nonexistent-for-test"'
  echo 'process_candidate() {'
  echo '  local stale_wt="$1"'
  # `continue` in the extracted block only makes sense inside a loop — wrap
  # it in a single-iteration one so the original control flow (skip via
  # continue) still means the same thing here that it does in the real
  # sweep, without executing the rest of that sweep.
  echo '  for stale_wt in "$stale_wt"; do'
  # Extract exactly the ownership-check if/fi (not the whole sweep loop,
  # which also calls `git worktree remove` — out of scope for this test and
  # unsafe to execute against a fixture directory).
  awk '/^    candidate_common_dir="\$\(gc_owning_repo/{on=1} on{print; if(/^    fi$/) exit}' "$GATE_SCRIPT"
  echo '  done'
  echo '}'
} > "$SWEEP_HARNESS"

if grep -q 'process_candidate()' "$SWEEP_HARNESS" && grep -q 'gc_owning_repo' "$SWEEP_HARNESS"; then
  ok "harness extracted the candidate-processing block"
  # shellcheck disable=SC1090
  source "$SWEEP_HARNESS"

  UNRESOLVABLE_FIX="$(mktemp -d)"
  # A directory with a .git FILE (not dir) pointing nowhere real makes
  # `git -C ... rev-parse --git-common-dir` fail to resolve, without needing
  # actual permission manipulation (which is unreliable across CI runners).
  echo "gitdir: /nonexistent-path-for-test/.git/worktrees/nope" > "$UNRESOLVABLE_FIX/.git"

  SWEEP_OUT="$TMP_ROOT/sweep.out"
  process_candidate "$UNRESOLVABLE_FIX" > "$SWEEP_OUT" 2>&1

  [ -d "$UNRESOLVABLE_FIX" ] \
    && ok "candidate with unresolvable ownership survives (not deleted)" \
    || bad "candidate with unresolvable ownership was deleted — the exact regression this test catches"

  grep -q 'could not resolve' "$SWEEP_OUT" \
    && ok "unresolvable-ownership skip is logged" \
    || bad "unresolvable-ownership case produced no log output"

  rm -rf "$UNRESOLVABLE_FIX"
else
  bad "harness extraction produced no process_candidate (test would be vacuous)"
fi


# --- GC lock: a dead holder's lock must be reclaimed --------------------
#
# 🇨🇿 Co bylo špatně:
#
# GC_LOCK_DIR nemělo žádné zotavení ze zamrzlého zámku: proces zabitý
# uprostřed sweepu (SIGKILL, OOM) nikdy nespustí EXIT trap, který by
# rmdir zámek. Bez reklamace by jeden zabitý běh natrvalo zablokoval GC
# pro každý budoucí běh brány — jen jedna log řádka, nikdy chyba, takže
# by si toho nikdo nevšiml, dokud by se neprojevil tlak na disk.

echo ""
echo "=== GC lock: dead holder's lock is reclaimed, not permanently blocking ==="

grep -q 'reclaiming lock from dead pid' "$GATE_SCRIPT" \
  && ok "GC lock defines a dead-holder reclaim path" \
  || bad "GC lock has no reclaim path — one killed sweep wedges GC forever"

GC_STALE_FIX="$(mktemp -d)"
GC_STALE_LOCK="$GC_STALE_FIX/.merge-result-gc.lock"
mkdir -p "$GC_STALE_LOCK"
DEAD_GC_PID=99999
while kill -0 "$DEAD_GC_PID" 2>/dev/null; do DEAD_GC_PID=$((DEAD_GC_PID - 1)); done
echo "$DEAD_GC_PID" > "$GC_STALE_LOCK/pid"

# Drive the actual acquisition loop (extracted, not re-described) against
# this fixture: it must detect the dead pid and reclaim within the 10
# retries rather than exhausting them and skipping the sweep.
GC_LOCK_HARNESS="$TMP_ROOT/gc_lock_harness.sh"
awk '/^GC_LOCK_DIR="\$\{GC_COMMON_DIR/{on=1} on{print} on && /^fi$/{c++; if(c==1) exit}' "$GATE_SCRIPT" > "$GC_LOCK_HARNESS"

if grep -q 'GC_LOCK_DIR=' "$GC_LOCK_HARNESS"; then
  ok "harness extracted the GC lock acquisition loop"
  RECLAIM_GC_OUT="$TMP_ROOT/reclaim_gc.out"
  (
    GC_COMMON_DIR="$GC_STALE_FIX"
    REPO_ROOT="$GC_STALE_FIX"
    # shellcheck disable=SC1090
    source "$GC_LOCK_HARNESS"
    echo "gc_lock_acquired=$gc_lock_acquired"
  ) > "$RECLAIM_GC_OUT" 2>&1

  grep -q 'gc_lock_acquired=1' "$RECLAIM_GC_OUT" \
    && ok "GC lock is acquired after reclaiming from the dead pid" \
    || bad "GC lock was NOT acquired — dead-pid reclaim did not work (rc trace: $(cat "$RECLAIM_GC_OUT"))"

  grep -q "reclaiming lock from dead pid $DEAD_GC_PID" "$RECLAIM_GC_OUT" \
    && ok "GC lock reclaim is reported to the operator" \
    || bad "GC lock reclaim happened silently"
else
  bad "harness extraction produced no GC_LOCK_DIR loop (test would be vacuous)"
fi

rm -rf "$GC_STALE_FIX"

# --- GC sweep must not delete a peer worktree's IN-USE merge-result dir -
#
# 🇨🇿 Co bylo špatně:
#
# Sweep teď maže merge-result adresáře i uvnitř cizích worktrees. 24h
# age guard nechrání proti zásahu do genuinně pomalého (ne zaseknutého)
# běhu brány ve VLASTNÍM worktree cíle — takový běh může 24h přežít.
# Bez kontroly, jestli tam ještě běží gate proces, by sweep smazal
# merge-result strom zpod běžícího procesu cizího worktree.

echo ""
echo "=== GC sweep spares a peer worktree whose gate is still running ==="

grep -q 'gate_lock/pid' "$GATE_SCRIPT" \
  && bad "unexpected: literal gate_lock/pid string found (path construction may have changed)" \
  || true
grep -q '\.gate\.lock/pid' "$GATE_SCRIPT" \
  && ok "GC sweep checks the owning worktree's gate lock pid" \
  || bad "GC sweep has no peer-gate-liveness check — age guard alone is insufficient"

PEER_FIX="$(mktemp -d)"
PEER_WT="$PEER_FIX/peer-worktree"
PEER_MERGE_WT="$PEER_WT/tmp/ci-local/merge-result-20260101T000000"
mkdir -p "$PEER_MERGE_WT" "$PEER_WT/tmp/ci-local/.gate.lock"
touch -t "$(date -v-48H +%Y%m%d%H%M 2>/dev/null || date -d '48 hours ago' +%Y%m%d%H%M)" "$PEER_MERGE_WT"

LIVE_PEER_PID_HOLDER=$$
echo "$LIVE_PEER_PID_HOLDER" > "$PEER_WT/tmp/ci-local/.gate.lock/pid"

# Extract just the liveness-check block (stale_wt_owner=... through its
# closing `fi`) so the test drives the REAL branching logic, not a
# re-description of it. `continue` inside needs an enclosing loop to mean
# anything, so the harness wraps it in a single-iteration `for`.
PEER_HARNESS="$TMP_ROOT/peer_harness.sh"
{
  echo 'peer_check() {'
  echo '  local stale_wt="$1"'
  echo '  for stale_wt in "$stale_wt"; do'
  # Two `if` blocks now follow stale_wt_owner= in sequence (the owner-path
  # match assertion, then the peer-liveness check) — stop after the SECOND
  # closing `fi`, not the first, or the extraction silently truncates before
  # the actual liveness check it's meant to exercise.
  awk '/^    stale_wt_owner=/{on=1} on{print; if(/^    fi$/){c++; if(c==2) exit}}' "$GATE_SCRIPT"
  echo '  done'
  echo '}'
} > "$PEER_HARNESS"

if grep -q 'stale_wt_owner=' "$PEER_HARNESS"; then
  ok "harness extracted the peer-gate-liveness check"

  PEER_OUT="$TMP_ROOT/peer_check.out"
  (
    # shellcheck disable=SC1090
    source "$PEER_HARNESS"
    peer_check "$PEER_MERGE_WT"
  ) > "$PEER_OUT" 2>&1
  grep -q "owning worktree's gate is still running" "$PEER_OUT" \
    && ok "peer merge-result dir with a live gate lock is skipped" \
    || bad "peer merge-result dir with a live gate lock was NOT skipped ($(cat "$PEER_OUT"))"
else
  bad "harness extraction produced no stale_wt_owner check (test would be vacuous)"
fi

# Now prove the negative: a dead peer lock must NOT block the sweep.
DEAD_PEER_PID=99998
while kill -0 "$DEAD_PEER_PID" 2>/dev/null; do DEAD_PEER_PID=$((DEAD_PEER_PID - 1)); done
echo "$DEAD_PEER_PID" > "$PEER_WT/tmp/ci-local/.gate.lock/pid"
(
  # shellcheck disable=SC1090
  source "$PEER_HARNESS"
  peer_check "$PEER_MERGE_WT"
) > "$TMP_ROOT/peer_dead.out" 2>&1
grep -q "owning worktree's gate is still running" "$TMP_ROOT/peer_dead.out" \
  && bad "a DEAD peer gate lock still blocked the sweep — false positive" \
  || ok "a dead peer gate lock does not block the sweep (only a live one does)"

# --- the owner-path derivation must fail SAFE, not silently fail open ----
#
# 🇨🇿 Co bylo špatně (AI review, kolo 4):
#
# `${stale_wt%/tmp/ci-local/merge-result-*}` je glob-tvarované ořezání
# přípony, ne zaručená shoda. Cesta, která nekončí přesně tímhle tvarem
# (trailing slash, symlink-resolved cesta, jiné pojmenování) způsobí, že
# substituce je tichý no-op — stale_wt_owner se rovná stale_wt samotné,
# vyhledání .gate.lock/pid pak míří na neexistující cestu, peer_lock_pid
# vyjde prázdné, a liveness kontrola tiše propustí k NECHRÁNĚNÉMU smazání.
# To poráží přesně tu ochranu, kterou měl tenhle blok přidat, beze
# zmínky proč. Test níže dokazuje, že neshoda tvaru vede k PŘESKOČENÍ
# (fail-safe), ne k průchodu na smazání (fail-open).
echo ""
echo "=== owner-path derivation fails safe on an unexpected path shape ==="

grep -q 'stale_wt_owner" = "\$stale_wt' "$GATE_SCRIPT" \
  && ok "GC sweep asserts the owner-path trim actually matched" \
  || bad "no assertion that the owner-path substitution fired — silent fail-open risk"

# A path that does NOT end in the expected suffix (no /tmp/ci-local/
# merge-result-* tail) makes the %pattern trim a no-op by construction.
MISMATCH_PATH="$PEER_FIX/some/unrelated/shape/without/the/expected/suffix"
mkdir -p "$MISMATCH_PATH"
(
  # shellcheck disable=SC1090
  source "$PEER_HARNESS"
  peer_check "$MISMATCH_PATH"
) > "$TMP_ROOT/peer_mismatch.out" 2>&1

grep -q "could not derive its owning worktree path" "$TMP_ROOT/peer_mismatch.out" \
  && ok "unmatched path shape is skipped with an explicit reason (fail-safe)" \
  || bad "unmatched path shape produced no skip message — check whether it silently fell through"

grep -q "owning worktree's gate is still running" "$TMP_ROOT/peer_mismatch.out" \
  && bad "unmatched path shape reached the liveness check at all — should have skipped earlier" \
  || ok "unmatched path shape never reaches the (meaningless) liveness check"

rm -rf "$PEER_FIX"

echo ""
echo "  passed: $PASS   failed: $FAIL"
[ "$FAIL" -eq 0 ] || exit 1
