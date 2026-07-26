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

# 3. The dispatch must not be resurrected as a commented-out example only.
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
