#!/usr/bin/env bash
# test/scripts/test_quality_merge_result_conflict_path.sh — regression test for the
# errexit bug in scripts/ci/quality-merge-result.sh: under `set -euo pipefail` the
# plain assignment MERGE_TREE_OUT="$(git merge-tree ...)" exited the whole gate on
# rc=1 (conflicts) before any diagnostic was printed. The gate then blocked with no
# reason, which reads as infrastructure failure instead of "your branch conflicts".
# This drives the real script over a throwaway conflicting repo and asserts the
# conflict path stays on the scripted rails: the protected-file guard still runs
# after merge-tree reports conflicts, and the block message names the conflict.
set -euo pipefail

HERE="$(cd "$(dirname "$0")/../.." && pwd)"
SCRIPT="$HERE/scripts/ci/quality-merge-result.sh"
TMP="$(mktemp -d "${TMPDIR:-/tmp}/qmr-conflict.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT

fail() { echo "FAIL: $*" >&2; exit 1; }
pass() { echo "ok: $*"; }

export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
R="$TMP/origin"; C="$TMP/clone"
git init -q --bare "$R"
git init -q -b main "$TMP/seed"
( cd "$TMP/seed"
  printf 'base\n' > shared.txt
  git add -A && git commit -qm base
  git remote add origin "$R" && git push -q origin main )
git clone -q "$R" "$C"
( cd "$C"
  git checkout -q -b feature
  printf 'branch\n' > shared.txt
  git commit -qam "feat: branch side"
  git checkout -q main
  printf 'main\n' > shared.txt
  git commit -qam "main side"
  git push -q origin main
  git checkout -q feature )

set +e
OUT="$(cd "$C" && bash "$SCRIPT" 2>&1)"
RC=$?
set -e

[ "$RC" -ne 0 ] || fail "conflicting branch must be blocked (rc=0)"
# The line printed AFTER the merge-tree rc capture: proves the assignment no
# longer kills the script under errexit when merge-tree exits 1.
printf '%s\n' "$OUT" | grep -q "protected-file check still applies" \
  || fail "script died at the merge-tree assignment; conflict info line missing:
$OUT"
printf '%s\n' "$OUT" | grep -q "Merge conflict detected" \
  || fail "conflict path did not reach the scripted block message:
$OUT"
pass "conflicting branch is blocked with the scripted diagnostics, not an errexit death"
echo "ALL PASSED"
