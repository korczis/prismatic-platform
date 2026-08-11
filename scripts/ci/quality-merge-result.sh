#!/usr/bin/env bash
# quality-merge-result.sh — Validate actual merge result before push
# Simulates: git merge origin/main into current branch in isolated worktree
# then runs quality-full.sh on the merged result.
#
# This proves: "merged code passes gates", not just "my branch passes gates".
#
# Usage:
#   scripts/ci/quality-merge-result.sh
#   scripts/ci/quality-merge-result.sh --skip-tests
#   SKIP_TESTS=1 scripts/ci/quality-merge-result.sh
#   ALLOW_DIRTY=1 scripts/ci/quality-merge-result.sh   # allow uncommitted changes
#
# On failure: temp worktree is preserved for debugging at tmp/ci-local/merge-result-*
# On success: temp worktree is removed automatically.

set -euo pipefail

REPO_ROOT="$(git rev-parse --show-toplevel)"
cd "$REPO_ROOT"

SKIP_TESTS="${SKIP_TESTS:-0}"
ALLOW_DIRTY="${ALLOW_DIRTY:-0}"
[ "${1:-}" = "--skip-tests" ] && SKIP_TESTS=1

TIMESTAMP="$(date +%Y%m%dT%H%M%S)"
MERGE_WT="$REPO_ROOT/tmp/ci-local/merge-result-$TIMESTAMP"
CURRENT_BRANCH="$(git branch --show-current)"
CURRENT_SHA="$(git rev-parse HEAD)"

section() { echo ""; echo "=== $* ==="; }
info()    { echo "[info] $*"; }
fail_exit() { echo "[FAIL] $*"; exit 1; }

section "quality-merge-result"
info "Branch:    $CURRENT_BRANCH"
info "SHA:       $CURRENT_SHA"
info "Base:      origin/main"
info "Worktree:  $MERGE_WT"
info "Date:      $(date -u +%Y-%m-%dT%H:%M:%SZ)"

# Guard: refuse dirty working tree unless ALLOW_DIRTY=1
if [ "$ALLOW_DIRTY" != "1" ]; then
  DIRTY=$(git status --porcelain 2>/dev/null || true)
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
}
trap cleanup_merge_wt EXIT

# Create isolated merge worktree from origin/main
section "create merge worktree"
mkdir -p "$REPO_ROOT/tmp/ci-local"
git worktree add "$MERGE_WT" "origin/main" 2>&1
MERGE_WT_CREATED=1
info "Worktree created at $MERGE_WT"

# Attempt merge of current branch into the temp worktree
section "simulate merge"
cd "$MERGE_WT"

git config user.email "ci-merge-validation@prismatic.local"
git config user.name "merge-result-validator"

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

info "Merge simulation successful"
echo "  Base:    $BASE_SHA"
echo "  Branch:  $CURRENT_SHA"

# Ensure deps are available in the merge worktree before quality checks
section "deps.get in merge worktree"
mix deps.get 2>&1 || true

# Run full quality gates on merged result
section "run quality-full.sh on merged result"
CANONICAL_SCRIPT="$REPO_ROOT/scripts/ci/quality-full.sh"

if [ ! -x "$CANONICAL_SCRIPT" ]; then
  fail_exit "canonical script not found or not executable: $CANONICAL_SCRIPT"
fi

# Run from within the merge worktree so REPO_ROOT resolves correctly
if SKIP_TESTS="$SKIP_TESTS" bash "$CANONICAL_SCRIPT" 2>&1; then
  info "quality-full.sh PASSED on merged result"
else
  MERGE_RESULT_FAILED=1
  echo ""
  echo "BLOCKED: quality-full.sh FAILED on merged result."
  echo "  This means your branch passes locally but the MERGE with origin/main fails."
  echo "  Debugging worktree preserved: $MERGE_WT"
  echo ""
  echo "  cd $MERGE_WT && scripts/ci/quality-full.sh"
  exit 1
fi

# Success — summary
cd "$REPO_ROOT"
section "merge-result validation PASSED"
echo "  Base SHA:   $BASE_SHA (origin/main)"
echo "  Source SHA: $CURRENT_SHA ($CURRENT_BRANCH)"
echo "  Result:     PASS — safe to push"
exit 0
