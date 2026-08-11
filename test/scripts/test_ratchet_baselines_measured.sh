#!/usr/bin/env bash
#
# Regression test: ratchet baselines must not be looser than the measured count.
#
# 🇨🇿 Proč tento test existuje:
#   ZERO a TACH ratchet blokují commit teprve tehdy, když počet porušení překročí
#   baseline. Když je baseline VYŠŠÍ než skutečnost, brána mlčky propustí rozdíl —
#   nová porušení se dají přidávat, dokud se nedosáhne staré hodnoty, a nikdo si
#   ničeho nevšimne.
#
#   Přesně to nastalo 2026-07-27: main převzal hodnoty, které o sobě uvedla
#   remediační větev (ZERO 3963, TACH 2437), místo počtu změřeného na sloučeném
#   stromě (3934, 2396). Ratchety tak měly vůli 29 bare rescues a 41 chybějících
#   testů. AI review to na merge commitu označila jako P1 regression a měla pravdu.
#
# The invariant: baseline == measured. A baseline BELOW the measured count is the
# validators' own job (they block on it); this test guards the other direction,
# which nothing else checks.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

failures=0

pass() { printf '  ✅ %s\n' "$1"; }

fail() {
  printf '  ❌ %s\n' "$1" >&2
  failures=$((failures + 1))
}

# Extract "Baseline: <n>" / "Current:  <n>" from a validator's output.
# Strips ANSI colour so the numbers parse on a TTY as well as in CI.
check_ratchet() {
  local label="$1" script="$2" out baseline current

  if [[ ! -x "$PROJECT_ROOT/$script" ]]; then
    fail "$label: validator not executable: $script"
    return
  fi

  out="$("$PROJECT_ROOT/$script" 2>&1 | sed $'s/\033\\[[0-9;]*m//g')"

  baseline="$(printf '%s' "$out" | sed -n 's/^[[:space:]]*Baseline:[[:space:]]*\([0-9][0-9]*\).*/\1/p' | head -1)"
  current="$(printf '%s' "$out" | sed -n 's/^[[:space:]]*Current:[[:space:]]*\([0-9][0-9]*\).*/\1/p' | head -1)"

  if [[ -z "$baseline" || -z "$current" ]]; then
    fail "$label: could not parse Baseline/Current from validator output"
    return
  fi

  if [[ "$baseline" -gt "$current" ]]; then
    fail "$label: baseline $baseline is looser than the measured $current — the gate silently absorbs $((baseline - current)) new violation(s). Set the baseline to $current."
  elif [[ "$baseline" -lt "$current" ]]; then
    # The validator itself blocks this; report it so the cause is obvious here too.
    fail "$label: measured $current exceeds baseline $baseline — a real regression was introduced."
  else
    pass "$label: baseline == measured ($current)"
  fi
}

printf '\n== ratchet baselines track the measured counts ==\n'

check_ratchet "ZERO bare-rescue" "scripts/validate-zero-bare-rescue.sh"
check_ratchet "TACH missing-tests" "scripts/validate-tach-missing-tests.sh"

printf '\n'
if [[ "$failures" -eq 0 ]]; then
  printf '✅ ratchet baselines: all checks passed\n\n'
  exit 0
fi

printf '❌ ratchet baselines: %d check(s) failed\n\n' "$failures"
exit 1
