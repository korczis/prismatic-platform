#!/usr/bin/env bash
# Regression: .githooks/pre-commit must detect an in-progress merge in a LINKED
# WORKTREE, not only in the main working copy.
#
# 🇨🇿 Proč: guard „Skip during merge/rebase" testoval `[ -f .git/MERGE_HEAD ]`.
# V linked worktree je `.git` SOUBOR ukazující na
# `<main>/.git/worktrees/<id>/`, takže ten test byl vždy nepravdivý — guard
# přestal platit přesně tam, kde WOS doktrína vyžaduje veškerou netriviální
# práci. Důsledkem nebylo chybějící přeskočení, ale blokující: commit řešící
# konflikt spustil plnou AI-review gate (vlastní strop ~22 min) nad stromem,
# jehož obsah už byl zrevidován na slučovaných větvích.
#
# The fix resolves both paths through `git rev-parse --git-path`. This test
# pins that behaviour from the outside: it builds a real repo, adds a real
# linked worktree, drives a real conflicted merge in it, and runs the real hook.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
HOOK="$PROJECT_ROOT/.githooks/pre-commit"

PASS=0
FAIL=0

pass() { printf '  ✅ %s\n' "$1"; PASS=$((PASS + 1)); }
fail() { printf '  ❌ %s\n' "$1"; FAIL=$((FAIL + 1)); }

SANDBOX=""
cleanup() { [[ -n "$SANDBOX" && -d "$SANDBOX" ]] && rm -rf "$SANDBOX"; }
trap cleanup EXIT

# The hook inspects the repository it is invoked in; inherited git location vars
# would point it back at this repo instead of the fixture.
unset GIT_INDEX_FILE GIT_DIR GIT_WORK_TREE GIT_OBJECT_DIRECTORY

printf '\n🔀 pre-commit merge guard — linked worktree\n\n'

SANDBOX="$(mktemp -d)"
MAIN="$SANDBOX/main"
mkdir -p "$MAIN"

git -C "$MAIN" init -q -b main
git -C "$MAIN" config user.email "test@example.com"
git -C "$MAIN" config user.name "Test"

printf 'base\n' > "$MAIN/conflicted.txt"
git -C "$MAIN" add conflicted.txt
git -C "$MAIN" commit -q -m "base"

# Two branches that touch the same line, so the merge is guaranteed to conflict
# and therefore to require a hook-run `git commit` to finish.
git -C "$MAIN" checkout -q -b side
printf 'side\n' > "$MAIN/conflicted.txt"
git -C "$MAIN" commit -q -am "side"

git -C "$MAIN" checkout -q main
printf 'main\n' > "$MAIN/conflicted.txt"
git -C "$MAIN" commit -q -am "main"

# The linked worktree: this is the configuration the guard used to miss.
WT="$SANDBOX/wt"
git -C "$MAIN" worktree add -q -b integration "$WT" main

if [[ -f "$WT/.git" ]]; then
  pass "fixture reproduces the real shape: worktree .git is a file, not a directory"
else
  fail "fixture is not representative: worktree .git is not a file"
fi

git -C "$WT" merge --no-commit side >/dev/null 2>&1
git -C "$WT" checkout --ours conflicted.txt >/dev/null 2>&1
git -C "$WT" add conflicted.txt

if [[ -f "$(git -C "$WT" rev-parse --git-path MERGE_HEAD)" ]]; then
  pass "fixture is mid-merge (MERGE_HEAD present in the worktree's git dir)"
else
  fail "fixture failed to enter a merge state"
fi

# Run the real hook from inside the worktree, exactly as git would.
OUT="$(cd "$WT" && bash "$HOOK" 2>&1)"
RC=$?

if [[ "$RC" -eq 0 ]]; then
  pass "hook exits 0 during a worktree merge"
else
  fail "hook exited $RC during a worktree merge; expected 0"
fi

if printf '%s' "$OUT" | grep -q 'Merge/rebase detected'; then
  pass "hook skipped via the merge guard (not by accident)"
else
  fail "hook did not report the merge guard; output was: $OUT"
fi

# The guard must NOT swallow ordinary commits: a clean worktree with no merge in
# progress has to fall through to the enforcement layers.
git -C "$WT" commit -q --no-verify -m "resolve"
printf 'later\n' >> "$WT/conflicted.txt"
git -C "$WT" add conflicted.txt

OUT2="$(cd "$WT" && bash "$HOOK" 2>&1)"

if printf '%s' "$OUT2" | grep -q 'Merge/rebase detected'; then
  fail "guard fired outside a merge — enforcement would be skipped for normal commits"
else
  pass "guard does not fire outside a merge"
fi

printf '\n  passed: %s   failed: %s\n\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
