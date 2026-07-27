#!/usr/bin/env bash
#
# Regression test: the AIAD gate marker producer and consumer must stay in sync.
#
# 🇨🇿 Proč tento test existuje:
#   Marker `AIAD-Gate` má jediného výrobce — pre-commit hook `03-ai-review-gate`,
#   který volá kanonickou bránu `scripts/hooks/aiad-commit-gate.sh` a zapisuje záznam
#   do `.aiad/audit/commit-gate-passed.jsonl`. A má jediného spotřebitele —
#   `.githooks/pre-push-aiad-gate-marker`, který marker na každém pushovaném commitu
#   VYŽADUJE a bez něj push zablokuje (contract §4.5, bez env bypassu).
#
#   Od MR !19 do 2026-07-26 byl výrobce zakomentovaný v `.githooks/pre-commit`,
#   zatímco spotřebitel běžel. Repozitář se tím zamkl sám proti sobě: žádný commit
#   nemohl marker získat, takže žádná větev nešla pushnout. Ledger měl za celou dobu
#   3 záznamy a audit log se plnil `push_blocked_no_marker` od května 2026.
#
# The invariant this test enforces: if the push-side sentinel is wired, the
# commit-side gate MUST be wired too. Breaking that pair deadlocks every push.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

PRE_COMMIT="$PROJECT_ROOT/.githooks/pre-commit"
PRE_PUSH="$PROJECT_ROOT/.githooks/pre-push"
GATE_HOOK="$PROJECT_ROOT/.githooks/pre-commit.d/03-ai-review-gate"
GATE_RUNNER="$PROJECT_ROOT/scripts/hooks/aiad-commit-gate.sh"

failures=0

pass() { printf '  ✅ %s\n' "$1"; }

fail() {
  printf '  ❌ %s\n' "$1" >&2
  failures=$((failures + 1))
}

# Is a dispatch line present and NOT commented out?
dispatches_gate() {
  grep -qE '^[[:space:]]*bash[[:space:]]+"?\.githooks/pre-commit\.d/03-ai-review-gate"?' "$PRE_COMMIT"
}

sentinel_wired() {
  grep -qE '\|[[:space:]]*"\$MARKER_HOOK"' "$PRE_PUSH"
}

printf '\n== AIAD commit gate wiring ==\n'

for f in "$PRE_COMMIT" "$PRE_PUSH" "$GATE_HOOK" "$GATE_RUNNER"; do
  [[ -f "$f" ]] || fail "missing file: ${f#"$PROJECT_ROOT"/}"
done

if [[ "$failures" -gt 0 ]]; then
  printf '\n❌ commit gate wiring: %d file(s) missing\n\n' "$failures"
  exit 1
fi

# 1. Both gate artefacts must be executable, otherwise the hook fails closed on
#    every commit (exit 12, EXIT_MISSING_ARTIFACT).
if [[ -x "$GATE_HOOK" ]]; then
  pass "pre-commit.d/03-ai-review-gate is executable"
else
  fail "pre-commit.d/03-ai-review-gate is not executable — gate would fail closed"
fi

if [[ -x "$GATE_RUNNER" ]]; then
  pass "scripts/hooks/aiad-commit-gate.sh is executable"
else
  fail "scripts/hooks/aiad-commit-gate.sh is not executable — gate would fail closed"
fi

# 2. The core invariant: consumer wired => producer wired.
if sentinel_wired; then
  pass "push-side gate marker sentinel is wired (markers are required)"

  if dispatches_gate; then
    pass "pre-commit dispatches the AI review gate (markers are produced)"
  else
    fail "DEADLOCK: push demands AIAD-Gate markers but pre-commit never produces them"
  fi
else
  pass "push-side sentinel is not wired — commit gate is not required to be wired"
fi

# 3. Pre-commit must review the staged index, never HEAD. Reviewing HEAD there
#    inspects the PREVIOUS commit, so a finding on it blocks every later commit —
#    including the one that fixes the finding.
if grep -qE '^\s*--staged\)' "$PROJECT_ROOT/scripts/ai_review.sh"; then
  pass "ai_review.sh supports --staged"
else
  fail "ai_review.sh has no --staged mode — pre-commit cannot review what it is committing"
fi

if grep -qE 'review_target=\(--staged\)' "$PROJECT_ROOT/scripts/hooks/aiad-commit-gate.sh"; then
  pass "commit gate reviews the staged index in pre-commit mode"
else
  fail "commit gate does not select --staged for pre-commit — it would review the previous commit"
fi

if grep -qE '"\$AI_REVIEW_SCRIPT" --commit HEAD' "$PROJECT_ROOT/scripts/hooks/aiad-commit-gate.sh"; then
  fail "commit gate still hard-codes --commit HEAD for every phase"
else
  pass "commit gate no longer hard-codes --commit HEAD"
fi

# 3b. Functional check: the --staged path must actually read the index. The greps
#     above would happily pass on a broken implementation that returns an empty
#     diff. A throwaway GIT_INDEX_FILE keeps the developer's real index untouched.
run_staged_probe() {
  local tmp_index blob probe_path
  tmp_index="$(mktemp -u)"
  probe_path="test/scripts/.staged_probe_$$"
  blob="$(printf 'staged probe %s\n' "$$" | git -C "$PROJECT_ROOT" hash-object -w --stdin 2>/dev/null)"

  [[ -n "$blob" ]] || return 1

  GIT_INDEX_FILE="$tmp_index" git -C "$PROJECT_ROOT" read-tree HEAD 2>/dev/null || return 1
  GIT_INDEX_FILE="$tmp_index" git -C "$PROJECT_ROOT" update-index --add \
    --cacheinfo "100644,$blob,$probe_path" 2>/dev/null || return 1

  GIT_INDEX_FILE="$tmp_index" "$PROJECT_ROOT/scripts/ai_review.sh" --staged --dry-run 2>&1
  local rc=$?
  rm -f "$tmp_index"
  return $rc
}

probe_out="$(run_staged_probe)"

if [[ -z "$probe_out" ]]; then
  fail "could not run the --staged probe at all"
else
  probe_size="$(printf '%s' "$probe_out" | sed -n 's/^Diff size: \([0-9]*\) characters$/\1/p' | head -1)"
  probe_files="$(printf '%s' "$probe_out" | sed -n 's/^Files:[[:space:]]*\([0-9]*\) changed$/\1/p' | head -1)"

  if [[ "${probe_size:-0}" -gt 0 ]]; then
    pass "--staged reads a real staged diff (${probe_size} chars)"
  else
    fail "--staged produced an empty diff for a seeded index — it is not reading the index"
  fi

  if [[ "${probe_files:-0}" == "1" ]]; then
    pass "--staged lists exactly the one seeded file"
  else
    fail "--staged reported '${probe_files:-none}' changed files, expected 1"
  fi

  # describe_subject must not leak a stale COMMIT_EDITMSG subject into the review.
  if printf '%s' "$probe_out" | grep -q 'Message: (staged changes;'; then
    pass "--staged reports no commit message instead of a stale one"
  else
    fail "--staged did not report the no-message placeholder; it may be reading COMMIT_EDITMSG"
  fi
fi

# 4. The dispatch must not be resurrected as a commented-out example only.
if grep -qE '^[[:space:]]*#[[:space:]]*bash[[:space:]]+\.githooks/pre-commit\.d/03-ai-review-gate' "$PRE_COMMIT" &&
  ! dispatches_gate; then
  fail "gate dispatch exists only as a comment — it is dormant"
fi

printf '\n'
if [[ "$failures" -eq 0 ]]; then
  printf '✅ commit gate wiring: all checks passed\n\n'
  exit 0
fi

printf '❌ commit gate wiring: %d check(s) failed\n\n' "$failures"
exit 1
