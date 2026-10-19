#!/usr/bin/env bash
#
# scripts/wt/sweep-integrate.sh — integrate ONE session branch into $MAIN without rebase,
# producing history that .githooks/pre-push-aiad-gate-marker accepts.
#
# Why not rebase / `just wt-merge`: the sentinel accepts a commit only with an exact
# ledger SHA or a gate record bound to its tree and parent (#2099; the ±30 min window
# now applies only to pre-GC-2 rows). Rebase changes the parent and usually the tree,
# so no record binds. Merge commits get no marker at all (pre-commit skips on MERGE_HEAD) and
# pass only when `git diff-tree -c --name-only` is EMPTY, i.e. no path changed on both
# sides. Conflict resolution inside a merge commit therefore blocks the push.
#
# Procedure ("pre-resolve"), run inside the branch worktree:
#   1. M1 = throwaway `git merge main` with hand resolution (operator step when conflicts).
#   2. F  = paths changed on both sides since merge-base(T, main).
#   3. reset to the branch tip T; restore F from M1; NORMAL gated commit -> C (gets marker).
#   4. M2 = `git merge -X ours main` from C. For F, result == C; elsewhere == a parent.
#   5. assert diff-tree -c on M2 is empty; else roll back to C and stop.
#   6. in the repo root: `git merge --ff-only <branch>` (main is an ancestor of M2).
# The worktree is NOT removed and nothing is pushed: do that after `git push origin main`.
#
# Usage: scripts/wt/sweep-integrate.sh <worktree-path> [--main BRANCH] [--dry-run]
#   Exits 3 when M1 has conflicts: resolve them in the worktree, then re-run with --resume.
#   Union-merge the append-only ledgers in .aiad/audit/*.jsonl (keep both sides).
set -euo pipefail

MAIN=main
DRY=0
RESUME=0
WT=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --main) MAIN="$2"; shift 2 ;;
    --dry-run) DRY=1; shift ;;
    --resume) RESUME=1; shift ;;
    -h|--help) sed -n '2,25p' "$0"; exit 0 ;;
    -*) echo "unknown arg: $1" >&2; exit 64 ;;
    *) WT="$1"; shift ;;
  esac
done
[[ -n "$WT" && -d "$WT" ]] || { echo "usage: $0 <worktree-path> [--main BRANCH] [--dry-run] [--resume]" >&2; exit 64; }

REPO_ROOT="$(cd "$(git rev-parse --git-common-dir)/.." && pwd)"
[[ -f "$WT/.git" ]] || { echo "not a linked worktree: $WT" >&2; exit 1; }
# state lives in the worktree's private git dir, never in the tree (it must not end up in M1)
STATE_DIR="$(git -C "$WT" rev-parse --absolute-git-dir)/sweep"

g() { git -C "$WT" "$@"; }
say() { printf '[sweep] %s\n' "$*" >&2; }
die() { say "ERROR: $*"; exit 1; }

# Append-only audit ledgers: both sides always append at EOF, which git reports as a
# conflict. The correct resolution is the union of both sides (stage 2 + stage 3 lines).
union_ledgers() {
  local p
  while IFS= read -r p; do
    case "$p" in .aiad/audit/*.jsonl) ;; *) continue ;; esac
    g show ":1:$p" > "$WT/$p.base" 2>/dev/null || : > "$WT/$p.base"
    g show ":2:$p" > "$WT/$p.ours"; g show ":3:$p" > "$WT/$p.theirs"
    git merge-file --union -p "$WT/$p.ours" "$WT/$p.base" "$WT/$p.theirs" > "$WT/$p" || true
    rm -f "$WT/$p.base" "$WT/$p.ours" "$WT/$p.theirs"
    g add -- "$p"
    say "union-merged ledger $p"
  done < <(g diff --name-only --diff-filter=U)
}

BRANCH="$(g branch --show-current)"
[[ -n "$BRANCH" ]] || die "detached HEAD in $WT"
[[ "$BRANCH" != "$MAIN" ]] || die "worktree is on $MAIN"
case "$BRANCH" in claude/push-main-*) die "branch $BRANCH is on the exclusion list" ;; esac

# ---------------------------------------------------------------- phase 1: M1
if [[ "$RESUME" == "0" ]]; then
  dirty_n="$(g status --porcelain | wc -l | tr -d ' ')"
  if [[ "$dirty_n" != "0" ]]; then
    [[ "$DRY" == "1" ]] && say "note: worktree dirty ($dirty_n paths); a real run refuses this" || die "worktree dirty ($dirty_n paths) — commit or stash first"
  fi
  ahead="$(git -C "$REPO_ROOT" rev-list --count "$MAIN..$BRANCH")"
  [[ "$ahead" -gt 0 ]] || die "$BRANCH has no commits ahead of $MAIN — nothing to integrate"
  if git -C "$REPO_ROOT" merge-base --is-ancestor "$MAIN" "$BRANCH"; then
    say "$MAIN is already an ancestor of $BRANCH — plain fast-forward is enough"
    [[ "$DRY" == "1" ]] || git -C "$REPO_ROOT" merge --ff-only "$BRANCH"
    exit 0
  fi

  T="$(g rev-parse HEAD)"
  say "branch=$BRANCH tip=$T ahead=$ahead"
  if [[ "$DRY" == "1" ]]; then
    if git -C "$REPO_ROOT" merge-tree --write-tree --name-only "$MAIN" "$BRANCH" >/dev/null 2>&1; then
      say "dry-run: merge preview clean"
    else
      say "dry-run: conflicts:"
      # merge-tree exits 1 on conflicts by design; that is the expected path here
      { git -C "$REPO_ROOT" merge-tree --write-tree --name-only "$MAIN" "$BRANCH" 2>/dev/null || true; } | sed -n '2,/^$/p' >&2
    fi
    exit 0
  fi
  mkdir -p "$STATE_DIR"
  printf '%s\n' "$T" > "$STATE_DIR/tip"
  printf '%s\n' "$BRANCH" > "$STATE_DIR/branch"
  git -C "$REPO_ROOT" rev-parse "$MAIN" > "$STATE_DIR/main"

  say "creating throwaway merge M1 ($MAIN -> $BRANCH)"
  if ! g merge --no-edit "$MAIN"; then
    union_ledgers
    if [[ -z "$(g diff --name-only --diff-filter=U)" ]]; then
      say "only append-only ledgers conflicted; union-merged them, committing M1"
      g commit -q --no-edit
    else
      say "M1 has conflicts. Resolve them in $WT, then:"
    say "  git -C $WT add -A && git -C $WT commit -m 'throwaway: M1 resolution'"
      say "  $0 $WT --resume"
      exit 3
    fi
  fi
fi

# ---------------------------------------------------------------- phase 2: C
T="$(cat "$STATE_DIR/tip" 2>/dev/null || true)"
[[ -n "$T" ]] || die "no saved tip in $STATE_DIR/tip — start without --resume"
[[ "$(cat "$STATE_DIR/branch" 2>/dev/null)" == "$BRANCH" ]] || die "resume on a different branch than the one started ($(cat "$STATE_DIR/branch" 2>/dev/null) vs $BRANCH)"
[[ "$(cat "$STATE_DIR/main" 2>/dev/null)" == "$(git -C "$REPO_ROOT" rev-parse "$MAIN")" ]] || die "$MAIN moved since M1 was created; run: git -C $WT reset --hard $T && rm -rf $STATE_DIR, then start again"
[[ -z "$(g status --porcelain)" ]] || die "worktree still dirty; finish the M1 commit first"
M1="$(g rev-parse HEAD)"
[[ "$(g rev-parse "$M1^1")" == "$T" ]] || die "HEAD ($M1) is not a merge on top of saved tip $T"

# F = paths changed on BOTH sides since the merge base. Deliberately NOT `diff-tree -c` on M1:
# combined diff omits a path whose merge result equals one parent (e.g. modify/delete resolved
# by deleting), and such a path would then re-conflict in M2. --no-renames keeps paths literal.
# A path also counts when it collides by PREFIX with the other side (file `x` here vs
# directory `x/inner` there): both sides' paths are emitted so C carries M1's resolution
# for the whole collision.
BASE="$(g merge-base "$T" "$MAIN")"
mapfile -t F < <(awk '
  function ancestors_hit(path, set,   i, n, parts, acc) {
    n = split(path, parts, "/"); acc = ""
    for (i = 1; i < n; i++) { acc = (i == 1) ? parts[1] : acc "/" parts[i]; if (acc in set) return acc }
    return ""
  }
  NR == FNR { ours[$0] = 1; next }
  { theirs[$0] = 1 }
  END {
    for (p in ours) {
      if (p in theirs) { out[p] = 1; continue }
      h = ancestors_hit(p, theirs); if (h != "") { out[p] = 1; out[h] = 1 }
    }
    for (q in theirs) { h = ancestors_hit(q, ours); if (h != "") { out[q] = 1; out[h] = 1 } }
    for (k in out) print k
  }' <(g diff --name-only --no-renames "$BASE" "$T") <(g diff --name-only --no-renames "$BASE" "$MAIN") | sort)
say "M1=$M1 base=$BASE both-sides paths: ${#F[@]}"
printf '%s\n' "${F[@]}" > "$STATE_DIR/F"

g reset -q --hard "$T"
if [[ "${#F[@]}" -gt 0 ]]; then
  for p in "${F[@]}"; do
    # SWEEP_INTEGRATE_TEST_DROP_PATH: test-only hook to leave one path out of C so the
    # M2 clean-merge assertion below can be exercised. Never set it in real runs.
    [[ -n "${SWEEP_INTEGRATE_TEST_DROP_PATH:-}" && "$p" == "$SWEEP_INTEGRATE_TEST_DROP_PATH" ]] && continue
    # clear whatever $T has at $p first (file, dir, or symlink) so type changes apply cleanly
    g rm -r -q --cached --ignore-unmatch -- "$p" || die "index removal failed for $p"
    rm -rf "${WT:?}/$p"
    if g cat-file -e "$M1:$p" 2>/dev/null; then
      g checkout -q "$M1" -- "$p" || die "restore from M1 failed for $p"
    fi
  done
  say "staged ${#F[@]} pre-resolved paths; committing C through the normal gate (this runs the full pre-commit gate)"
  g commit -q -m "chore(integration): pre-resolve $BRANCH against $MAIN

Both-sides-touched paths carry the resolution from throwaway merge $M1 so
that the following merge of $MAIN is a clean merge (empty diff-tree -c) and
passes .githooks/pre-push-aiad-gate-marker. Ledgers under .aiad/audit are
union-merged. Paths: ${#F[@]} (list kept in the worktree git dir, sweep/F, until integration ends)."
  C="$(g rev-parse HEAD)"
  say "C=$C"
else
  C="$T"; say "no both-sides paths; skipping C"
fi

# ---------------------------------------------------------------- phase 3: M2
say "merging $MAIN with -X ours -> M2"
g -c rerere.enabled=false merge -X ours --no-edit "$MAIN" || { g merge --abort || true; die "M2 failed; branch left at C=$C"; }
M2="$(g rev-parse HEAD)"
leftover="$(g diff-tree -c --no-commit-id --name-only -r "$M2" | wc -l | tr -d ' ')"
if [[ "$leftover" != "0" ]]; then
  g reset -q --hard "$C"
  die "M2 is not a clean merge ($leftover both-sides paths remain); branch reset to C=$C. Inspect: git diff-tree -c --name-only $M2"
fi
say "M2=$M2 clean (diff-tree -c empty)"

# ---------------------------------------------------------------- phase 4: ff main
if ! git -C "$REPO_ROOT" merge --ff-only "$BRANCH"; then
  if [[ "$(git -C "$REPO_ROOT" rev-parse "$MAIN")" != "$(cat "$STATE_DIR/main")" ]]; then
    rm -rf "$STATE_DIR"
    die "$MAIN moved while integrating. M2=$M2 is a valid tip: re-run this script with no flags; it treats M2 as the new branch tip and merges the new $MAIN on top"
  fi
  die "ff-only into $MAIN failed for another reason; branch left at M2=$M2"
fi
rm -rf "$STATE_DIR"
say "DONE: $MAIN -> $(git -C "$REPO_ROOT" rev-parse --short "$MAIN"). Push, then remove the worktree."
