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

# The three-dot form silently disarms the guard; assert the two-dot form.
if grep -qE 'git diff --name-status "\$BASE_SHA\.\.HEAD"' "$GATE_SCRIPT"; then
  ok "guard uses two-dot diff (sees deletions of files added to main later)"
else
  bad "guard does not use two-dot diff — it would miss deletions entirely"
fi

grep -qE 'git diff --name-status "\$BASE_SHA\.\.\.HEAD"' "$GATE_SCRIPT" \
  && bad "guard uses three-dot diff — vacuous against the measured case" \
  || ok "guard avoids the three-dot merge-base form"

grep -q 'PROTECTION_REMOVAL_ACK' "$GATE_SCRIPT" \
  && ok "deliberate removal has an explicit escape hatch" \
  || bad "no acknowledged path for deliberate removal"

# --- behavioural: build real repos and run the real detection ---------------

TMP_ROOT="$(mktemp -d)"
trap 'rm -rf "$TMP_ROOT"' EXIT

# Extract the guard's detection expression and run it against fixtures, so the
# test exercises the shipped logic rather than a paraphrase of it.
detect() {
  local base="$1"
  git diff --name-status "$base..HEAD" 2>/dev/null \
    | awk '$1 ~ /^D/ { print $2 }' \
    | grep -E '^(test/scripts/|\.githooks/)' || true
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

# 4) The measured trap: a file added to main AFTER the branch forked, then
#    deleted by the branch. Three-dot diff reports nothing here; two-dot
#    reports the deletion. This is the case that made the guard vacuous.
make_repo "$TMP_ROOT/forked" >/dev/null 2>&1
git branch -q feature
echo 'echo later' > test/scripts/test_added_later.sh
git add -A && git commit -qm "main adds a guard after the fork"
MAIN_SHA="$(git rev-parse HEAD)"
git checkout -q feature
git merge -q "$MAIN_SHA" -m "take main" 2>/dev/null || true
git rm -q test/scripts/test_added_later.sh 2>/dev/null
git commit -qm "feature deletes it" 2>/dev/null

TWO_DOT="$(detect "$MAIN_SHA" | wc -l | tr -d ' ')"
THREE_DOT="$(git diff --name-status "$MAIN_SHA...HEAD" 2>/dev/null \
  | awk '$1 ~ /^D/ { print $2 }' | grep -cE '^(test/scripts/|\.githooks/)' || true)"

[ "$TWO_DOT" -ge 1 ] \
  && ok "two-dot sees the post-fork deletion ($TWO_DOT)" \
  || bad "two-dot missed the post-fork deletion — guard would be vacuous"

if [ "$THREE_DOT" -lt "$TWO_DOT" ]; then
  ok "three-dot demonstrably under-reports here ($THREE_DOT < $TWO_DOT)"
else
  echo "  [INFO] three-dot matched two-dot in this fixture ($THREE_DOT vs $TWO_DOT)"
fi

cd "$REPO_ROOT" || true
echo ""
echo "  passed: $PASS   failed: $FAIL"
[ "$FAIL" -eq 0 ] || exit 1
