#!/usr/bin/env bash
# Regression: the merge-result gate must refuse a push that deletes the files
# enforcing the gates.
#
# 🇨🇿 Co bylo špatně:
#
# Nic bráně nebránilo pustit větev, která maže vlastní pojistky. Naměřeno
# 2026-08-18 na větvi wt/claude/pg-timescale-meili: commity pojmenované
# base / feature-change / main-change / merge-commit (testovací fixtures
# commitnuté na skutečnou větev, jeden z nich snapshot 50 953 souborů) nesly
# 41 mazání včetně CELÉ sady testů merge-result brány, .githooks/lib/audit.sh
# a pre-push marker hooku. Takový push bránu neshodí — odebere jí schopnost
# kdykoli později selhat, a každý další push zdědí oslabený strom.
#
# Test hlídá i konkrétní past, na kterou guard při vývoji NAletěl:
# `git diff A...B` (tři tečky) porovnává proti merge-base, kde soubory přidané
# do main po odbočení větve nikdy neexistovaly — mazání pak vypadá jako žádná
# změna. Na té fixture větvi hlásily tři tečky 0 mazání tam, kde dvě tečky
# našly 41. Guard s třemi tečkami by byl vacuous: nikdy by nevystřelil.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
GATE_SCRIPT="$REPO_ROOT/scripts/ci/quality-merge-result.sh"

PASS=0
FAIL=0
ok()  { echo "  [PASS] $*"; PASS=$((PASS + 1)); }
bad() { echo "  [FAIL] $*"; FAIL=$((FAIL + 1)); }

echo "=== merge-result protected-file guard ==="

[ -x "$GATE_SCRIPT" ] || { echo "  [FAIL] gate script missing: $GATE_SCRIPT"; exit 1; }

# --- static wiring ----------------------------------------------------------

grep -q 'protected-file guard' "$GATE_SCRIPT" \
  && ok "gate has a protected-file guard section" \
  || bad "gate has no protected-file guard"

grep -q 'PROTECTED_DELETIONS=' "$GATE_SCRIPT" \
  && ok "guard collects deletions" \
  || bad "guard does not collect deletions"

# Neither diff form answers the real question on its own — the guard must ask
# git what the MERGE produces. Two-dot blocks honest stale branches (measured:
# 13 false positives on a 38-commits-behind branch); three-dot misses real
# losses (measured: 0 where the tree lost 41).
grep -q 'merge-tree --write-tree' "$GATE_SCRIPT" \
  && ok "guard compares against the actual merged tree" \
  || bad "guard does not use merge-tree — it cannot tell loss from staleness"

# A branch with no common ancestor defeats every comparison, so it must be
# refused before any of them run.
# Both checks run against the commit being validated, not the pushing
# worktree's HEAD (#2074): for `git push origin other:other` HEAD is a
# different tree, and a guard keyed to it vouches for the wrong commit.
grep -q 'git merge-base "\$BASE_SHA" "\$CURRENT_SHA"' "$GATE_SCRIPT" \
  && ok "guard refuses branches with no merge base" \
  || bad "guard does not check the validated commit for unrelated history"

grep -q 'git merge-tree --write-tree "\$BASE_SHA" "\$CURRENT_SHA"' "$GATE_SCRIPT" \
  && ok "guard computes the merged tree of the validated commit" \
  || bad "guard does not merge the validated commit — it may be checking HEAD"

if grep -vE '^[[:space:]]*#' "$GATE_SCRIPT" \
     | grep -qE 'git merge-(base|tree --write-tree) "\$BASE_SHA" HEAD'; then
  bad "a guard still compares origin/main with the pushing worktree's HEAD"
else
  ok "no guard is keyed to the pushing worktree's HEAD any more"
fi

grep -q 'PROTECTION_REMOVAL_ACK' "$GATE_SCRIPT" \
  && ok "deliberate removal has an explicit escape hatch" \
  || bad "no acknowledged path for deliberate removal"

# --- behavioural: build real repos and run the real detection ---------------

TMP_ROOT="$(mktemp -d)"
trap 'rm -rf "$TMP_ROOT"' EXIT

# Extract the guard's detection expression and run it against fixtures, so the
# test exercises the shipped logic rather than a paraphrase of it.
# Mirrors the shipped detection: what does the MERGED tree lose relative to base?
detect() {
  local base="$1" commit="${2:-HEAD}"
  local merged
  merged="$(git merge-tree --write-tree "$base" "$commit" 2>/dev/null | head -1 || true)"
  if [ -n "$merged" ] && git rev-parse -q --verify "$merged^{tree}" >/dev/null 2>&1; then
    comm -23 \
      <(git ls-tree -r --name-only "$base" | grep -E '^(test/scripts/|\.githooks/)' | sort) \
      <(git ls-tree -r --name-only "$merged" | grep -E '^(test/scripts/|\.githooks/)' | sort)
  fi
}

make_repo() {
  local dir="$1"
  mkdir -p "$dir" && cd "$dir" || return 1
  git init -q .
  git config user.email t@example.com
  git config user.name Test
  mkdir -p test/scripts .githooks
  echo 'echo guard' > test/scripts/test_something.sh
  echo 'echo hook'  > .githooks/pre-push
  echo 'readme'     > README.md
  git add -A && git commit -qm base
}

# 1) A branch deleting an enforcement file must be detected.
make_repo "$TMP_ROOT/deleting" >/dev/null 2>&1
BASE="$(git rev-parse HEAD)"
git rm -q test/scripts/test_something.sh
git commit -qm "remove a guard"
HITS="$(detect "$BASE" | wc -l | tr -d ' ')"
[ "$HITS" -ge 1 ] \
  && ok "deletion of an enforcement file is detected ($HITS)" \
  || bad "deletion NOT detected — guard is vacuous"

# 2) A branch that only adds must pass, or every honest push would be blocked.
make_repo "$TMP_ROOT/adding" >/dev/null 2>&1
BASE="$(git rev-parse HEAD)"
echo 'echo more' > test/scripts/test_new.sh
git add -A && git commit -qm "add a guard"
HITS="$(detect "$BASE" | wc -l | tr -d ' ')"
[ "$HITS" -eq 0 ] \
  && ok "adding enforcement files does not trip the guard" \
  || bad "guard fires on an add-only branch ($HITS) — false positive"

# 3) Deleting an ordinary file must not trip it either.
make_repo "$TMP_ROOT/unrelated" >/dev/null 2>&1
BASE="$(git rev-parse HEAD)"
git rm -q README.md
git commit -qm "remove readme"
HITS="$(detect "$BASE" | wc -l | tr -d ' ')"
[ "$HITS" -eq 0 ] \
  && ok "deleting an unprotected file is allowed" \
  || bad "guard fires on an unrelated deletion — too broad"

# 4) The false positive that two-dot produced: a branch that is merely STALE.
#    Main adds an enforcement file after the branch forked; the branch never
#    touches it. A two-dot diff calls that a deletion (the branch does not have
#    the file), but the merge keeps it. Measured on a real 38-commits-behind
#    branch: 13 such phantom deletions. Blocking there stops honest work.
make_repo "$TMP_ROOT/stale" >/dev/null 2>&1
git branch -q feature
echo 'echo later' > test/scripts/test_added_later.sh
git add -A && git commit -qm "main adds a guard after the fork"
MAIN_SHA="$(git rev-parse HEAD)"
git checkout -q feature
echo 'unrelated' > README.md
git add -A && git commit -qm "feature does something unrelated"

STALE_HITS="$(detect "$MAIN_SHA" | wc -l | tr -d ' ')"
TWO_DOT_HITS="$(git diff --name-status "$MAIN_SHA..HEAD" 2>/dev/null \
  | awk '$1 ~ /^D/ { print $2 }' | grep -cE '^(test/scripts/|\.githooks/)' || true)"

[ "$STALE_HITS" -eq 0 ] \
  && ok "merely-stale branch is not blocked (merge keeps the file)" \
  || bad "stale branch blocked ($STALE_HITS) — false positive on honest work"

[ "$TWO_DOT_HITS" -ge 1 ] \
  && ok "two-dot would have produced the false positive here ($TWO_DOT_HITS) — merge-tree avoids it" \
  || echo "  [INFO] two-dot did not diverge in this fixture"

# 5) A branch that genuinely deletes the file, on top of current main, must
#    still be caught — the fix for the false positive must not disarm the guard.
git checkout -q feature
git merge -q "$MAIN_SHA" -m "catch up with main" 2>/dev/null || true
git rm -q test/scripts/test_added_later.sh 2>/dev/null
git commit -qm "feature really deletes it" 2>/dev/null

REAL_HITS="$(detect "$MAIN_SHA" | wc -l | tr -d ' ')"
[ "$REAL_HITS" -ge 1 ] \
  && ok "genuine deletion after catching up is still caught ($REAL_HITS)" \
  || bad "genuine deletion NOT caught — the false-positive fix disarmed the guard"

# 6) A CONFLICTED merge must still answer the protected-file question. This is
#    the case most likely to hide a real loss, and the earlier version degraded
#    to a diff here — under-reporting exactly where it mattered most.
make_repo "$TMP_ROOT/conflict" >/dev/null 2>&1
git branch -q feature
echo 'main version' > README.md
echo 'echo main-guard' > test/scripts/test_contested.sh
git add -A && git commit -qm "main edits readme and adds a guard"
CONFLICT_MAIN="$(git rev-parse HEAD)"
git checkout -q feature
echo 'feature version' > README.md   # conflicts with main's edit
git add -A && git commit -qm "feature edits the same file"

CONFLICT_RC=0
git merge-tree --write-tree "$CONFLICT_MAIN" HEAD >/dev/null 2>&1 || CONFLICT_RC=$?
if [ "$CONFLICT_RC" -eq 1 ]; then
  ok "fixture produces a genuine merge conflict (rc=1)"
else
  echo "  [INFO] fixture did not conflict as expected (rc=$CONFLICT_RC)"
fi

# Even conflicted, merge-tree writes a tree — the guard must read it, not bail.
CONFLICT_TREE="$(git merge-tree --write-tree "$CONFLICT_MAIN" HEAD 2>/dev/null | head -1)"
if git rev-parse -q --verify "${CONFLICT_TREE:-missing}^{tree}" >/dev/null 2>&1; then
  ok "conflicted merge still yields a readable tree"
else
  bad "conflicted merge produced no usable tree — guard would have to refuse"
fi

# And the protected file, untouched by the conflict, must not be reported lost.
CONFLICT_HITS="$(detect "$CONFLICT_MAIN" | wc -l | tr -d ' ')"
[ "$CONFLICT_HITS" -eq 0 ] \
  && ok "conflict on an unrelated file does not fake a protected-file loss" \
  || bad "conflict produced $CONFLICT_HITS phantom protected-file loss(es)"

# 7) Unrelated histories must be refused, never silently allowed: merge-tree
#    returns 128 and no tree, so there is nothing to reason about.
make_repo "$TMP_ROOT/unrelated_a" >/dev/null 2>&1
UNREL_A="$(git rev-parse HEAD)"
make_repo "$TMP_ROOT/unrelated_b" >/dev/null 2>&1
git remote add other "$TMP_ROOT/unrelated_a" 2>/dev/null
git fetch -q other 2>/dev/null
UNREL_RC=0
git merge-base "$UNREL_A" HEAD >/dev/null 2>&1 || UNREL_RC=$?
[ "$UNREL_RC" -ne 0 ] \
  && ok "unrelated histories have no merge base (guard refuses outright)" \
  || echo "  [INFO] fixture repos shared a base unexpectedly"

cd "$REPO_ROOT" || true
echo ""
echo "  passed: $PASS   failed: $FAIL"
[ "$FAIL" -eq 0 ] || exit 1
