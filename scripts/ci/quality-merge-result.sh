#!/usr/bin/env bash
# quality-merge-result.sh — Validate actual merge result before push
# Simulates: merging the validated commit (HEAD, or the pushed commit) with
# origin/main in an isolated worktree, then runs the merged tree's
# quality-full.sh on the merged result.
#
# This proves: "merged code passes gates", not just "my branch passes gates".
#
# Usage:
#   scripts/ci/quality-merge-result.sh
#   scripts/ci/quality-merge-result.sh --skip-tests
#   scripts/ci/quality-merge-result.sh --sha <commit> [--ref <local_ref>]
#   SKIP_TESTS=1 scripts/ci/quality-merge-result.sh
#   ALLOW_DIRTY=1 scripts/ci/quality-merge-result.sh   # allow uncommitted changes
#   MERGE_RESULT_SHA=<commit> MERGE_RESULT_REF=<local_ref> scripts/ci/quality-merge-result.sh
#
# The commit under validation defaults to HEAD. The pre-push hook passes the
# PUSHED commit instead (#2074): `git push origin other:other`, a refspec push
# of a sha, or a push from a worktree whose HEAD has moved on all push
# something other than this worktree's HEAD, and validating HEAD validated the
# wrong tree, protected-file guard included.
#
# On failure: temp worktree is preserved for debugging at tmp/ci-local/merge-result-*
# On success: temp worktree is removed automatically.

set -euo pipefail

# Git exports GIT_DIR to the pre-push hook when — and only when — the push
# originates from a linked worktree. Measured on git 2.54.0:
#
#   push from an ordinary clone   -> GIT_DIR unset
#   push from a linked worktree   -> GIT_DIR=<repo>/.git/worktrees/<name>
#
# GIT_DIR overrides repository discovery, so it survives the `cd "$MERGE_WT"`
# below and every git command in this script keeps reading HEAD from the
# PUSHING worktree. The merge then merges the branch tip into itself and says
# "Already up to date." — which exits 0, so the conflict guard passes and the
# whole gate runs against a pristine checkout of origin/main, reporting main's
# own failures as if they belonged to the branch being pushed. Worse, a branch
# that breaks something is never examined at all.
#
# GIT_WORK_TREE is unset in this case, which is why `git rev-parse
# --show-toplevel` still resolves to the merge worktree and the output looks
# convincingly like merge-result output.
#
# This is invisible from an ordinary clone, so it only ever fails under the
# workflow the WOS doctrine mandates. See GitLab #1929.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE

REPO_ROOT="$(git rev-parse --show-toplevel)"
cd "$REPO_ROOT"

SKIP_TESTS="${SKIP_TESTS:-0}"
ALLOW_DIRTY="${ALLOW_DIRTY:-0}"
REQUESTED_SHA="${MERGE_RESULT_SHA:-}"
REQUESTED_REF="${MERGE_RESULT_REF:-}"
while [ $# -gt 0 ]; do
  case "$1" in
    --skip-tests) SKIP_TESTS=1 ;;
    --sha)
      [ $# -ge 2 ] || { echo "[FAIL] --sha needs a commit argument"; exit 2; }
      REQUESTED_SHA="$2"; shift ;;
    --ref)
      [ $# -ge 2 ] || { echo "[FAIL] --ref needs a ref argument"; exit 2; }
      REQUESTED_REF="$2"; shift ;;
    *)
      # Unknown arguments used to be ignored silently. A typo in --sha would
      # then have validated HEAD while the caller believed it chose the commit.
      echo "[FAIL] unknown argument: $1 (expected --skip-tests, --sha <commit>, --ref <ref>)"
      exit 2 ;;
  esac
  shift
done

TIMESTAMP="$(date +%Y%m%dT%H%M%S)"
MERGE_WT="$REPO_ROOT/tmp/ci-local/merge-result-$TIMESTAMP"
HEAD_SHA="$(git rev-parse HEAD)"

# Resolve the commit under validation. `^{commit}` peels an annotated tag to
# the commit it names, so a tag push validates that commit and nothing else.
# A value that does not resolve to a commit is refused: falling back to HEAD
# here would quietly bring back the defect this input exists to fix.
if ! CURRENT_SHA="$(git rev-parse --verify --quiet "${REQUESTED_SHA:-HEAD}^{commit}")"; then
  echo ""
  echo "BLOCKED: '${REQUESTED_SHA}' does not resolve to a commit in this repository."
  echo "  The merge-result gate cannot validate a commit it cannot find."
  exit 1
fi

# A name for the lock file and the messages. local_ref from a push is not
# always a branch: `git push origin <sha>:main` or `HEAD:main` hand over a sha
# or HEAD, and a tag push hands over refs/tags/<name>.
case "$REQUESTED_REF" in
  refs/heads/*) CURRENT_BRANCH="${REQUESTED_REF#refs/heads/}" ;;
  ""|HEAD)
    if [ "$CURRENT_SHA" = "$HEAD_SHA" ]; then
      CURRENT_BRANCH="$(git branch --show-current)"
      CURRENT_BRANCH="${CURRENT_BRANCH:-detached at ${CURRENT_SHA:0:12}}"
    else
      CURRENT_BRANCH="${REQUESTED_REF:-sha} ${CURRENT_SHA:0:12}"
    fi
    ;;
  *) CURRENT_BRANCH="$REQUESTED_REF (${CURRENT_SHA:0:12})" ;;
esac

section() { echo ""; echo "=== $* ==="; }
info()    { echo "[info] $*"; }
fail_exit() { echo "[FAIL] $*"; exit 1; }

# Serialize gate runs across ALL sessions and worktrees.
#
# This gate runs `mix compile --force` over 2030 files plus the full test suite,
# so one run saturates the machine on its own. Concurrent runs do not finish
# sooner — they starve each other. Measured 2026-08-18 with five in parallel:
# load average 26-34, the oldest run's BEAM down to 8.6% CPU, no file written
# for five minutes. Killing two brought the load to 12.6 and the survivor
# immediately jumped to 127% CPU. Starvation is indistinguishable from a hang
# from the outside, which is what makes it expensive: it invites killing runs
# that were making progress, and deleting `compile.lock` files that were live.
#
# Sessions cannot coordinate this between themselves — a peer's run is not
# visible until it already competes for the CPU — so the serialization lives
# here, in the one place every run passes through. Waiters queue instead of
# racing; the lock carries its holder's pid, branch and start time so an
# operator can see who is ahead of them.
GATE_LOCK_DIR="$REPO_ROOT/tmp/ci-local/.gate.lock"
GATE_LOCK_HELD=0
GATE_LOCK_WAIT_SECONDS="${GATE_LOCK_WAIT_SECONDS:-5400}"

release_gate_lock() {
  [ "$GATE_LOCK_HELD" = "1" ] && rm -rf "$GATE_LOCK_DIR" 2>/dev/null || true
}

acquire_gate_lock() {
  mkdir -p "$REPO_ROOT/tmp/ci-local"
  local waited=0 owner_pid

  # `mkdir` is the atomic primitive here: it either creates the directory or
  # fails, with no window between test and create. `flock` is not portable to
  # this macOS toolchain and a lockfile written with `>` is not atomic.
  while ! mkdir "$GATE_LOCK_DIR" 2>/dev/null; do
    owner_pid="$(cat "$GATE_LOCK_DIR/pid" 2>/dev/null || true)"

    # Reclaim a lock whose holder died (SIGKILL skips the EXIT trap). Absent
    # this, one killed run would block every future run permanently.
    if [ -n "$owner_pid" ] && ! kill -0 "$owner_pid" 2>/dev/null; then
      echo "[gate-lock] reclaiming lock from dead pid $owner_pid"
      rm -rf "$GATE_LOCK_DIR" 2>/dev/null || true
      continue
    fi

    if [ "$waited" -ge "$GATE_LOCK_WAIT_SECONDS" ]; then
      echo ""
      echo "BLOCKED: another merge-result gate has held the lock for ${waited}s."
      echo "  Holder: pid ${owner_pid:-unknown} $(cat "$GATE_LOCK_DIR/branch" 2>/dev/null || true)"
      echo "  Started: $(cat "$GATE_LOCK_DIR/started" 2>/dev/null || true)"
      echo ""
      echo "A gate run takes 25-40 minutes; several queued runs take proportionally"
      echo "longer. Raise the ceiling with GATE_LOCK_WAIT_SECONDS if that is expected."
      exit 1
    fi

    if [ "$waited" = "0" ]; then
      echo "[gate-lock] waiting for pid ${owner_pid:-unknown} ($(cat "$GATE_LOCK_DIR/branch" 2>/dev/null || echo 'unknown branch')) to finish…"
    fi

    sleep 15
    waited=$((waited + 15))
  done

  GATE_LOCK_HELD=1
  echo "$$" > "$GATE_LOCK_DIR/pid"
  echo "$CURRENT_BRANCH" > "$GATE_LOCK_DIR/branch"
  date -u +%Y-%m-%dT%H:%M:%SZ > "$GATE_LOCK_DIR/started"
  [ "$waited" -gt 0 ] && echo "[gate-lock] acquired after ${waited}s"
  return 0
}

section "quality-merge-result"
info "Branch:    $CURRENT_BRANCH"
info "SHA:       $CURRENT_SHA"
info "Base:      origin/main"
info "Worktree:  $MERGE_WT"
info "Date:      $(date -u +%Y-%m-%dT%H:%M:%SZ)"

# Guard: refuse dirty working tree unless ALLOW_DIRTY=1
#
# Only when the commit under validation is the one checked out here. A pushed
# commit that is not HEAD has no working tree in this checkout to be dirty;
# the merge below reads it from the object store, so this checkout's
# uncommitted files cannot leak into it.
if [ "$CURRENT_SHA" != "$HEAD_SHA" ]; then
  info "Validated commit is not this worktree's HEAD ($HEAD_SHA); dirty-tree check does not apply"
elif [ "$ALLOW_DIRTY" != "1" ]; then
  # Exclude .aiad/audit/*.jsonl append-only audit ledgers from the dirtiness check:
  # the pre-commit gate (aiad-commit-gate.sh) and the bypass detector append
  # their audit lines AFTER staging (commit-gate-passed.jsonl,
  # bypass_attempts.jsonl), so these tracked files are dirty immediately after
  # every commit. They cannot affect merge-result validation, which runs from
  # the committed SHA in a fresh worktree under tmp/ci-local/. Without this
  # exclusion, every push after a commit would be blocked (catch-22).
  DIRTY=$(git status --porcelain -- . ':!.aiad/audit/*.jsonl' 2>/dev/null || true)
  if [ -n "$DIRTY" ]; then
    echo ""
    echo "BLOCKED: Working tree is dirty. Commit or stash changes before merge-result validation."
    echo "  Dirty files:"
    echo "$DIRTY" | head -20
    echo ""
    echo "To force (risky): ALLOW_DIRTY=1 scripts/ci/quality-merge-result.sh"
    exit 1
  fi
fi

# Fetch latest main
section "fetch origin/main"
git fetch origin main 2>&1
BASE_SHA="$(git rev-parse origin/main)"
info "Base SHA: $BASE_SHA"

# Refuse a push that deletes the machinery holding this gate honest.
#
# Every check below — fail-closed behaviour, marker scope, audit append, the
# differential baseline — is asserted by a script under test/scripts/ or a hook
# under .githooks/. A branch that deletes those files does not fail this gate;
# it removes the gate's ability to fail at all, and every later push inherits
# the weakened tree. That is the one change this script cannot validate after
# the fact, so it is refused before the merge worktree is even built.
#
# This is not hypothetical. Measured 2026-08-18: a branch whose commits were
# named `base` / `feature-change` / `main-change` / `merge-commit` — test
# fixtures committed onto a real branch, one of them a 50,953-file snapshot of
# the whole tree — carried 41 deletions including the entire merge-result test
# suite, .githooks/lib/audit.sh and the pre-push marker hook. It had not
# reached origin, and this guard is what makes that outcome structural rather
# than lucky.
#
# Deliberate removals still have a path: PROTECTION_REMOVAL_ACK=1 states the
# intent explicitly and is recorded in the run's output.
section "protected-file guard"
# The question is what MAIN LOSES once this lands — which neither diff form
# answers on its own.
#
#   `A...HEAD` (merge-base) reports only what the branch itself changed. On the
#   fixture branch it reported 0 deletions where the tree really did drop 41.
#
#   `A..HEAD` reports every file main has that the branch does not — including
#   files main added after the branch forked, which a merge would simply keep.
#   Measured on a 38-commits-behind branch: 13 "deletions" that a real merge
#   preserves. Blocking on that would stop honest, merely-stale work.
#
# So ask git what the merge actually produces: files present in main and absent
# from the merged tree are the real losses. `merge-tree` computes this without
# touching the working tree or creating a commit.
# A branch with no common ancestor is refused outright. Nothing downstream can
# reason about it: there is no merge base, so `A...HEAD` errors out and
# merge-tree refuses, which would leave the guard silently permissive on the
# very shape most likely to be wrong. Measured 2026-08-18 — the fixture branch
# carrying 41 enforcement-file deletions was exactly this: an unrelated history
# whose first commit was a 50,953-file snapshot of the whole tree.
if ! git merge-base "$BASE_SHA" "$CURRENT_SHA" >/dev/null 2>&1; then
  echo ""
  echo "BLOCKED: this branch shares no history with origin/main."
  echo ""
  echo "  Validated commit: $CURRENT_SHA"
  echo "  origin/main: $BASE_SHA"
  echo ""
  echo "Without a merge base nothing can be compared: the gate cannot tell what"
  echo "the merge would keep or lose, so it cannot vouch for the result."
  echo ""
  echo "This usually means fixture commits were made on a real branch, or the"
  echo "branch was created from an unrelated repository state. Inspect it with:"
  echo "    git log --oneline -5 $CURRENT_SHA"
  exit 1
fi

# merge-tree's exit status is the signal, not the shape of its output. Measured
# on git 2.54: 0 = clean merge, first line is the tree OID; 1 = conflicts, the
# tree OID is still first but conflict sections follow; 128 = fatal (unrelated
# histories, unsupported flag). Distinguishing these matters because each wants
# a different answer, and inferring them from whether `rev-parse` happens to
# accept the first line collapses all three into one silent path.
# Under `set -e` a plain VAR="$(cmd)" assignment exits the script when cmd
# fails, so rc=1 (conflicts) killed the whole gate here with no message at
# all. Capture the status on the same compound command instead.
MERGE_TREE_RC=0
MERGE_TREE_OUT="$(git merge-tree --write-tree "$BASE_SHA" "$CURRENT_SHA" 2>/dev/null)" || MERGE_TREE_RC=$?
MERGED_TREE="$(printf '%s\n' "$MERGE_TREE_OUT" | head -1)"

if [ "$MERGE_TREE_RC" -ge 128 ] || ! git rev-parse --quiet --verify "${MERGED_TREE:-missing}^{tree}" >/dev/null 2>&1; then
  # No usable merged tree. Falling back to a diff here would under-report
  # exactly where the risk is highest, so refuse instead: the gate cannot see
  # what the merge would produce, and therefore cannot vouch for it.
  echo ""
  echo "BLOCKED: cannot compute the merged tree (git merge-tree rc=$MERGE_TREE_RC)."
  echo ""
  echo "Without it the gate cannot tell which enforcement files the merge would"
  echo "keep, and guessing from a diff under-reports precisely in this case."
  echo ""
  echo "Reproduce with:"
  echo "    git merge-tree --write-tree $BASE_SHA $CURRENT_SHA"
  exit 1
fi

if [ "$MERGE_TREE_RC" -ne 0 ]; then
  # Conflicts do not stop the protected-file question from being answerable:
  # merge-tree still wrote a tree, and a file missing from it is missing
  # regardless of how the conflicting hunks get resolved. The conflict itself
  # is reported by the merge step further down.
  info "merge-tree reported conflicts (rc=$MERGE_TREE_RC); protected-file check still applies"
fi

PROTECTED_DELETIONS="$(
  comm -23 \
    <(git ls-tree -r --name-only "$BASE_SHA" | grep -E '^(test/scripts/|\.githooks/)' | sort) \
    <(git ls-tree -r --name-only "$MERGED_TREE" | grep -E '^(test/scripts/|\.githooks/)' | sort)
)"

if [ -n "$PROTECTED_DELETIONS" ]; then
  PROTECTED_COUNT="$(printf '%s\n' "$PROTECTED_DELETIONS" | wc -l | tr -d ' ')"

  if [ "${PROTECTION_REMOVAL_ACK:-0}" = "1" ]; then
    echo "[protected-guard] ${PROTECTED_COUNT} enforcement file(s) deleted, acknowledged via PROTECTION_REMOVAL_ACK=1:"
    printf '%s\n' "$PROTECTED_DELETIONS" | sed 's/^/  - /'
  else
    echo ""
    echo "BLOCKED: this branch deletes ${PROTECTED_COUNT} file(s) that enforce the gates."
    echo ""
    printf '%s\n' "$PROTECTED_DELETIONS" | sed 's/^/  - /'
    echo ""
    echo "These are the checks that keep this gate able to fail. Removing them"
    echo "cannot be validated by the run that follows, so the push stops here."
    echo ""
    echo "If a branch reached this state by accident — fixture commits landing on"
    echo "a real branch is the usual way — inspect it before pushing:"
    echo "    git diff --name-status $BASE_SHA...$CURRENT_SHA | grep '^D'"
    echo ""
    echo "If the removal is deliberate, say so explicitly:"
    echo "    PROTECTION_REMOVAL_ACK=1 git push …"
    exit 1
  fi
else
  info "No enforcement files deleted"
fi

# #2072: $MERGE_WT inherits the pushing shell's MIX_BUILD_ROOT/MIX_BUILD_PATH,
# so its `mix format` reads and writes the format cache of the pushing
# worktree's build directory. That cache holds absolute paths and is reused
# without comparing the cwd: before the run it would make the merged tree be
# judged by the pusher's files, and after it the pusher's own format checks
# would judge $MERGE_WT's (deleted) files. Purge it on both sides. --purge-only:
# the build directory is the pusher's by design, so ownership is not checked.
# A failed purge is reported, not fatal: this also runs from the cleanup trap,
# and the format checks themselves run the guard again before reading the cache.
purge_shared_format_cache() {
  if [ -n "${MIX_BUILD_PATH:-}" ] || [ -n "${MIX_BUILD_ROOT:-}" ]; then
    if ! (cd "$REPO_ROOT" && bash scripts/dev/format-cache-guard.sh --purge-only); then
      info "format cache purge failed; the guarded format checks purge again (#2072)"
    fi
  fi
}

# Cleanup function — called on success AND failure
MERGE_WT_CREATED=0
cleanup_merge_wt() {
  if [ $MERGE_WT_CREATED -eq 1 ] && [ -d "$MERGE_WT" ]; then
    if [ "${MERGE_RESULT_FAILED:-0}" = "1" ]; then
      echo ""
      echo "[preserve] Merge worktree preserved for debugging: $MERGE_WT"
      echo "  To remove: git worktree remove --force $MERGE_WT"
    else
      git worktree remove --force "$MERGE_WT" 2>/dev/null || true
      echo "[cleanup] Merge worktree removed"
    fi
  fi
  purge_shared_format_cache
  [ -n "${QUALITY_BASELINE_FILE:-}" ] && rm -f "$QUALITY_BASELINE_FILE"
  release_gate_lock
}
trap cleanup_merge_wt EXIT

# Take the machine-wide lock before doing any expensive work. This is placed
# after the dirty-tree and fetch checks deliberately: those are cheap and fail
# fast, so a run that cannot possibly succeed should not first spend half an
# hour queueing behind someone else's gate.
section "acquire gate lock"
acquire_gate_lock

# Create isolated merge worktree from origin/main
section "create merge worktree"
mkdir -p "$REPO_ROOT/tmp/ci-local"

# GC stale merge worktrees: failure-preserved or orphaned by killed runs
# (SIGKILL skips the EXIT trap). Prune only dirs older than 24h so a live
# or debugging-fresh worktree is never touched.
#
# The sweep is repository-wide, not confined to "$REPO_ROOT/tmp/ci-local".
# $REPO_ROOT is `git rev-parse --show-toplevel`, which resolves per worktree,
# so a $REPO_ROOT-scoped GC only ever sees debris it created itself. Every
# other worktree's tmp/ci-local stays untouched, and a worktree nobody runs
# the gate from again is never swept at all.
#
# Measured 2026-08-19: 18 merge-result-* worktrees totalling 39.1 GB, spread
# across 7 worktrees, with the root worktree clean. The disk was 88% full.
#
# Two enumerations are needed, because neither alone is complete:
#
#   1. `git worktree list` finds registered worktrees wherever they live, but
#      misses a directory whose administrative entry is already gone. Those
#      exist: measured the same day, merge-result-20260818T233116 held 1.5 GB
#      with a valid .git file and no registration — precisely the orphan a
#      killed run leaves behind, and precisely what `prune` used to reap
#      before it was removed for deleting live peers' trees.
#   2. `find` over each worktree's tmp/ci-local catches those orphans, but
#      only under paths we already know to look at.
#
# Union of both, de-duplicated, is the only complete sweep.
#
# `git worktree list` only ever lists worktrees of the repository it's run
# from (git guarantees this), so the enumeration source is trustworthy. The
# `find` under each worktree's tmp/ci-local is a plain filesystem walk,
# though, and does not itself confirm that a matched directory still
# administratively belongs to this repo (e.g. left behind after a worktree
# was manually removed but its tmp/ dir survived, or nested under a garden/
# submodule checkout). `gc_owning_repo` below re-derives ownership from the
# candidate's own `.git` before anything is removed.
gc_sweep_candidates() {
  git worktree list --porcelain 2>/dev/null | sed -n 's/^worktree //p' \
    | while IFS= read -r wt; do
        printf '%s\n' "$wt"
        [ -d "$wt/tmp/ci-local" ] || continue
        find "$wt/tmp/ci-local" -maxdepth 1 -type d -name 'merge-result-*' 2>/dev/null
      done
}

# A candidate's `.git` file/dir points back at its repo's common dir. If it
# does not resolve, or resolves to a different repo than the one running
# this GC, the candidate is not ours to remove — leave it alone rather than
# guess.
gc_owning_repo() {
  git -C "$1" rev-parse --git-common-dir 2>/dev/null
}

GC_COMMON_DIR="$(git rev-parse --git-common-dir 2>/dev/null)"
GC_COMMON_DIR="$(cd "$GC_COMMON_DIR" 2>/dev/null && pwd -P || true)"

# The GC sweep below is repository-wide by design (see comment above
# gc_sweep_candidates), which means it can run concurrently from every
# worktree of this repo, each with its own $REPO_ROOT-scoped gate lock
# (acquire_gate_lock above) — that lock does not protect this sweep. Two
# such runs racing the same stale directory is not hypothetical: this repo
# has measured concurrent gate contention across worktrees before. Wrap the
# sweep in its own short-lived, repo-common-dir-scoped lock (mkdir is
# atomic, same primitive as acquire_gate_lock) so only one sweep executes
# at a time; a run that can't acquire it within a few seconds skips the
# sweep rather than blocking the whole gate on GC housekeeping.
GC_LOCK_DIR="${GC_COMMON_DIR:-$REPO_ROOT}/.merge-result-gc.lock"
gc_lock_acquired=0
gc_lock_wait=0
while [ "$gc_lock_wait" -lt 10 ]; do
  if mkdir "$GC_LOCK_DIR" 2>/dev/null; then
    gc_lock_acquired=1
    break
  fi
  # Same reclaim rule as acquire_gate_lock above: a lock directory with no
  # live holder is not contention, it's a crashed/SIGKILLed sweep (the EXIT
  # trap that would rmdir it never ran). Without this, one killed sweep
  # wedges GC forever for every future gate run — a log line, never an
  # error, so it would go unnoticed until disk pressure surfaced it.
  gc_owner_pid="$(cat "$GC_LOCK_DIR/pid" 2>/dev/null || true)"
  if [ -n "$gc_owner_pid" ] && ! kill -0 "$gc_owner_pid" 2>/dev/null; then
    echo "[gc-lock] reclaiming lock from dead pid $gc_owner_pid"
    rm -rf "$GC_LOCK_DIR" 2>/dev/null || true
    continue
  fi
  sleep 1
  gc_lock_wait=$((gc_lock_wait + 1))
done
if [ "$gc_lock_acquired" = "1" ]; then
  echo "$$" > "$GC_LOCK_DIR/pid"
fi

if [ "$gc_lock_acquired" = "1" ]; then
  gc_sweep_candidates | sort -u | while IFS= read -r stale_wt; do
    [ -n "$stale_wt" ] || continue
    case "$stale_wt" in */tmp/ci-local/merge-result-*) ;; *) continue ;; esac
    # Age is the safety guard: never reap a live or debugging-fresh worktree.
    # Test the directory itself; a registered worktree may already be gone
    # from disk (administrative entry only) and those cost nothing to leave.
    [ -d "$stale_wt" ] || continue
    [ -n "$(find "$stale_wt" -maxdepth 0 -mmin +1440 2>/dev/null)" ] || continue
    # Age alone is not proof of abandonment: a genuinely slow (not stuck)
    # gate run in the OWNING worktree can outlive the 24h guard, and this
    # sweep now reaches into peer worktrees it does not execute in — before
    # this fix it could delete that peer's still-in-use merge-result dir out
    # from under its own running gate. Each gate run holds
    # <owning-worktree>/tmp/ci-local/.gate.lock (see acquire_gate_lock)
    # for its entire duration; a live PID there means someone is still using
    # this exact merge-result directory tree right now, age guard or not.
    stale_wt_owner="${stale_wt%/tmp/ci-local/merge-result-*}"
    # `%pattern` is a glob-shaped suffix trim, not a guaranteed match: a
    # trailing slash, a symlink-resolved path, or any shape that doesn't end
    # in exactly /tmp/ci-local/merge-result-* makes it a silent no-op —
    # $stale_wt_owner then equals $stale_wt itself, the lock-file lookup
    # below points at a path that can't exist, peer_lock_pid comes back
    # empty, and the liveness check silently passes through to an
    # UNGUARDED delete. That defeats the exact protection this block exists
    # to add, with nothing logged to explain why. Assert the trim actually
    # fired before trusting its result; treat a non-match as "can't prove
    # this peer's gate is idle" and skip, the same fail-safe stance already
    # used for gc_owning_repo returning empty above.
    if [ "$stale_wt_owner" = "$stale_wt" ]; then
      echo "[gc] skipping $(basename "$stale_wt"): could not derive its owning worktree path"
      continue
    fi
    peer_lock_pid="$(cat "$stale_wt_owner/tmp/ci-local/.gate.lock/pid" 2>/dev/null || true)"
    if [ -n "$peer_lock_pid" ] && kill -0 "$peer_lock_pid" 2>/dev/null; then
      echo "[gc] skipping $(basename "$stale_wt"): owning worktree's gate is still running (pid $peer_lock_pid)"
      continue
    fi
    # Confirm the candidate still belongs to THIS repository before removing
    # it — protects against `git worktree remove` acting on an
    # administrative record it does not own (see gc_owning_repo above).
    #
    # An unresolvable owner (empty result) is treated as "leave it alone",
    # not "safe to delete": a `.git` that fails to resolve right now could
    # equally be a transient permissions/filesystem hiccup or a worktree
    # mid-creation as it could be a genuine orphan, and this sweep has no
    # way to tell those apart. Reaping on the ambiguous case would recreate
    # exactly the over-eager deletion this check exists to prevent. A true
    # orphan is not lost by skipping it — it stays on disk to be swept on a
    # later run once its `.git` resolves cleanly (or investigated by hand;
    # the 24h age guard means it is never a live worktree).
    candidate_common_dir="$(gc_owning_repo "$stale_wt")"
    if [ -z "$candidate_common_dir" ]; then
      echo "[gc] skipping $(basename "$stale_wt"): could not resolve an owning repository"
      continue
    fi
    candidate_common_dir="$(cd "$candidate_common_dir" 2>/dev/null && pwd -P || true)"
    if [ -n "$GC_COMMON_DIR" ] && [ "$candidate_common_dir" != "$GC_COMMON_DIR" ]; then
      echo "[gc] skipping $(basename "$stale_wt"): belongs to a different repository"
      continue
    fi
    git worktree remove --force "$stale_wt" 2>/dev/null || rm -rf "$stale_wt"
    echo "[gc] removed stale merge worktree: $(basename "$stale_wt")"
  done
  rmdir "$GC_LOCK_DIR" 2>/dev/null || true
else
  echo "[gc] skipping sweep: another run holds the GC lock"
fi

# `git worktree prune` is NOT run here, and the 24h guard above is the reason
# it must not be: prune has no age threshold. It drops the administrative entry
# for any worktree whose directory it cannot stat right now, and a concurrent
# run's directory is exactly that whenever the filesystem is slow or the peer
# is mid-checkout. The next `git worktree add` then reuses the path, and the
# running gate loses its own working directory underneath itself.
#
# Measured 2026-08-19: three queued pushes ran in sequence, and each new run's
# prune killed the previous one's tree. The victim died in step 8 with
#   getcwd: cannot access parent directories: No such file or directory
#   {"cannot start loader",{error,invalid_current_directory}}
# reported as "[FAIL] mix sobelow — security issues found" and exit 141. The
# gate blamed a security step for a deleted directory, which is the worst kind
# of failure: it points the next person at code that was never the problem.
#
# Stale administrative entries are harmless: they cost a line in `git worktree
# list` and nothing else. Their directories are reclaimed by the 24h GC above,
# which is why that GC must stay repository-wide — scoped to $REPO_ROOT it
# would only ever reclaim this worktree's own debris, and the entry left by a
# worktree nobody returns to would keep its gigabytes forever.
# Correctness beats tidiness here.
git worktree add "$MERGE_WT" "origin/main" 2>&1
MERGE_WT_CREATED=1
info "Worktree created at $MERGE_WT"

# Attempt merge of current branch into the temp worktree
section "simulate merge"
cd "$MERGE_WT"

# Prove git is actually operating on THIS worktree before trusting anything it
# says about the merge. The worktree was created at origin/main one step ago, so
# HEAD here must be BASE_SHA; when it is not, git is reading some other
# repository and every command below — including the merge — acts on that one.
#
# This is checked directly rather than inferred from the merge's result. The
# tempting inference (a merge that stages nothing must have gone wrong) is not
# sound: a three-way merge legitimately resolves to base's tree whenever the
# branch's changes already reached base by another path, which is what happens
# every time someone cherry-picks your fix while your branch is open. Blocking
# that would be a false positive, and would send whoever hit it looking for a
# GIT_DIR leak that was never there.
WT_HEAD="$(git rev-parse HEAD)"
if [ "$WT_HEAD" != "$BASE_SHA" ]; then
  MERGE_RESULT_FAILED=1
  echo ""
  echo "BLOCKED: git is not operating on the merge worktree."
  echo ""
  echo "  Worktree:     $MERGE_WT"
  echo "  HEAD here:    $WT_HEAD"
  echo "  expected:     $BASE_SHA (origin/main, checked out one step ago)"
  echo ""
  echo "Everything below this point, the merge included, would act on whatever"
  echo "repository git is reading instead — so the gate would validate a tree"
  echo "that has nothing to do with this push, and report that tree's failures"
  echo "against this branch."
  echo ""
  echo "The known cause is a GIT_DIR inherited from the pre-push hook when the"
  echo "push originates from a linked worktree; it overrides discovery and"
  echo "survives the cd above. This script unsets it, so look for another"
  echo "exporter of GIT_DIR / GIT_WORK_TREE / GIT_INDEX_FILE in the hook chain."
  echo "See GitLab #1929."
  exit 1
fi

# No identity is configured here, deliberately. This gate creates no commit
# object: its only git-object-producing command is the `git merge --no-commit`
# below, which succeeds with no user.name/user.email set anywhere — verified,
# not assumed. The identity this script used to write was dead code.
#
# It was also actively harmful. The write was a bare `git config` inside a
# linked worktree, on the assumption that a linked worktree isolates config. It
# does not: the write lands in the SHARED .git/config and re-stamps every commit
# made anywhere in the repository — including the developer's own — as the CI
# fixture. That is how this repository came to be attributed to
# merge-result-validator, and hand-repairing .git/config did not stick because
# the next push wrote it again.
#
# `git config --worktree` was considered and rejected as insufficient. Neither a
# bare nor a --worktree-scoped write targets $MERGE_WT literally; both resolve
# against whatever repository git currently sees through GIT_DIR and cwd. In the
# exact leak scenario this file exists to catch (#1929), a scoped write still
# corrupts the LEAKED worktree's config — usually the developer's own. Scoping
# narrows the blast radius from "poisons the shared config for everyone" to
# "poisons one innocent worktree"; it does not remove the corruption.
#
# Deleting the write removes the failure mode instead of confining it. Do not
# reintroduce an identity here: if some future change genuinely needs to commit,
# give that commit an identity through `git -c user.name=... -c user.email=...`
# on the single command that needs it, which mutates no config file at all.

# Attempt merge (--no-commit to inspect result before committing)
set +e
git merge --no-commit --no-ff "$CURRENT_SHA" 2>&1
MERGE_EXIT=$?
set -e

if [ $MERGE_EXIT -ne 0 ]; then
  MERGE_RESULT_FAILED=1
  echo ""
  echo "BLOCKED: Merge conflict detected. Cannot validate merge result."
  echo "  Base:    $BASE_SHA"
  echo "  Branch:  $CURRENT_SHA ($CURRENT_BRANCH)"
  echo ""
  echo "Resolve conflicts manually:"
  echo "  cd $MERGE_WT"
  echo "  git status"
  echo "  # resolve conflicts"
  echo "  git merge --abort   # to cancel"
  exit 1
fi

AHEAD="$(git rev-list --count "$BASE_SHA".."$CURRENT_SHA")"

info "Merge simulation successful"
echo "  Base:    $BASE_SHA"
echo "  Branch:  $CURRENT_SHA"
echo "  Ahead:   $AHEAD commit(s)"

# An empty result is reported, never blocked. It is a normal outcome — the
# branch's changes already reached base by another path, or its history cancels
# out — and the identity check before the merge is what rules out the failure
# mode this gate cares about. Saying so here keeps the quiet case legible: a run
# that validates base's tree because that IS the merge result should not look
# like a run that validated the wrong tree.
if git diff --cached --quiet; then
  echo "  Result:  identical to base — nothing to merge in"
  echo "           (the branch's changes are already present in $BASE_SHA, or"
  echo "            its history cancels out; the tree below is base's, and that"
  echo "            is the correct merge result, not a failed merge)"
else
  echo "  Result:  merged, $(git diff --cached --numstat | wc -l | tr -d ' ') file(s) differ from base"
fi

# Ensure deps are available in the merge worktree before quality checks
section "deps.get in merge worktree"
if ! mix deps.get 2>&1; then
  echo ""
  echo "BLOCKED: mix deps.get failed in merge worktree (registry issue, lockfile conflict, or connectivity problem)."
  echo "This is a prerequisite for all downstream quality checks; fix the deps before retrying."
  exit 1
fi

# Run full quality gates on merged result
section "run quality-full.sh on merged result"
# Which tree each input comes from (#2074). They used to come from $REPO_ROOT,
# the pushing worktree, which is a different tree whenever the validated
# commit is not its HEAD:
#
#   quality-full.sh       the MERGED tree: the steps the merged code has to
#                         pass are the ones that tree defines, which is what CI
#                         runs after landing. When the validated commit is HEAD
#                         this differs from the old source only by origin/main's
#                         own later edits to the script.
#   main baseline         origin/main (BASE_SHA), read further down: it lists
#                         main's known failures, and a branch adding rows to its
#                         own copy must not be able to excuse its regressions.
#   lib-differential.sh   stays beside this script. It is the gate's comparison
#                         logic, the same as this file, and the gate runs from
#                         the pushing worktree by construction (the hook calls
#                         it from there).
CANONICAL_SCRIPT="$MERGE_WT/scripts/ci/quality-full.sh"

if [ ! -x "$CANONICAL_SCRIPT" ]; then
  fail_exit "canonical script not found or not executable: $CANONICAL_SCRIPT"
fi

# Re-entrancy guard: once quality-full.sh delegates to the canonical graph
# (mix dev.validate full), its MERGE/FULL profile contains a merge_result node
# that invokes this script. The export makes that node self-exclude.
export PRISMATIC_DEV_IN_MERGE_RESULT=1

# Differential gate (#1930): block only REGRESSIONS against the known failure
# baseline of origin/main, never its pre-existing debt. The baseline file is a
# committed ratchet (one quality-full failed-step line per row) and may only
# shrink as main starts passing steps. Missing baseline = absolute mode
# (fail-closed, every failure blocks).
# Source the differential comparison; fall back to absolute mode (every
# failure is "new") if the lib is unreachable — fail-closed, never fail-open.
_DIFF_LIB="$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd)/lib-differential.sh"
if [ -f "$_DIFF_LIB" ]; then
  . "$_DIFF_LIB"
elif [ -f "$REPO_ROOT/scripts/ci/lib-differential.sh" ]; then
  . "$REPO_ROOT/scripts/ci/lib-differential.sh"
else
  differential_new_failures() { grep -v '^[[:space:]]*$' "$2" 2>/dev/null || true; }
  differential_verdict() {
    if [ ! -s "$2" ]; then echo "unknown-failure (quality-full produced no status file)"; return 0; fi
    differential_new_failures "$1" "$2"
  }
fi
QUALITY_BASELINE_PATH=".aiad/baselines/quality-full-main-failures.txt"
QUALITY_BASELINE_LABEL="origin/main:$QUALITY_BASELINE_PATH"
QUALITY_BASELINE_FILE="$(mktemp)"
# Absent at BASE_SHA = no baseline = absolute mode: the file is removed, so the
# differential library treats every failure as new (fail closed).
if ! git show "$BASE_SHA:$QUALITY_BASELINE_PATH" > "$QUALITY_BASELINE_FILE" 2>/dev/null; then
  rm -f "$QUALITY_BASELINE_FILE"
  info "No main baseline at $QUALITY_BASELINE_LABEL; absolute mode (every failure blocks)"
fi
QUALITY_STATUS_TMP="$(mktemp)"

purge_shared_format_cache

# Run from within the merge worktree so REPO_ROOT resolves correctly
if SKIP_TESTS="$SKIP_TESTS" QUALITY_STATUS_FILE="$QUALITY_STATUS_TMP" bash "$CANONICAL_SCRIPT" 2>&1; then
  info "quality-full.sh PASSED on merged result"
  rm -f "$QUALITY_STATUS_TMP" "$QUALITY_BASELINE_FILE"
else
  NEW_FAILURES="$(differential_verdict "$QUALITY_BASELINE_FILE" "$QUALITY_STATUS_TMP")"
  rm -f "$QUALITY_STATUS_TMP"

  if [ -z "$NEW_FAILURES" ]; then
    echo ""
    echo "[differential] quality-full FAILED, but every failing step is already in"
    echo "[differential] the committed main baseline ($QUALITY_BASELINE_LABEL):"
    grep -v '^#' "$QUALITY_BASELINE_FILE" | grep -v '^[[:space:]]*$' | sed 's/^/[differential]   - /'
    echo "[differential] Pre-existing debt tolerated; NO regression introduced — PASS."
    rm -f "$QUALITY_BASELINE_FILE"
  else
    MERGE_RESULT_FAILED=1
    echo ""
    echo "BLOCKED: quality-full.sh FAILED on merged result with NEW failures"
    echo "  (not present in the main baseline — this push introduces a regression):"
    printf '%s\n' "$NEW_FAILURES" | sed 's/^/    - /'
    echo ""
    echo "  Debugging worktree preserved: $MERGE_WT"
    rm -f "$QUALITY_BASELINE_FILE"
    echo "  cd $MERGE_WT && scripts/ci/quality-full.sh"
    exit 1
  fi
fi

# Success — summary
cd "$REPO_ROOT"
section "merge-result validation PASSED"
echo "  Base SHA:   $BASE_SHA (origin/main)"
echo "  Source SHA: $CURRENT_SHA ($CURRENT_BRANCH)"
echo "  Result:     PASS — safe to push"
exit 0
