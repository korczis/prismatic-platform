#!/usr/bin/env bash
#
# Regression test: provision-local-services.sh must survive a fresh machine.
#
# 🇨🇿 Proč tento test existuje:
#   Optimalizace „restartuj službu jen když se změnil config" (3b11a5d227) zavedla
#   fingerprint nainstalované timescaledb knihovny. Fingerprint četl soubor přes
#   `cat ... | shasum | cut`, jenže na čistém stroji ten .dylib ještě neexistuje —
#   `cat` skončí nenulově, `pipefail` to protáhne celou rourou do přiřazení a
#   `set -e` zabije skript. Tiše, bez jediného výpisu, JEŠTĚ NEŽ se zapíše
#   pg_hba.conf, conf.d/prismatic.conf nebo než se nastartuje jakákoli služba.
#
#   Rozbitá byla tím přesně ta cesta, kvůli které skript existuje: první
#   provisioning. Na už nastaveném stroji se to neprojevilo, protože tam knihovna
#   je — proto to neodhalilo ani opakované spouštění skriptu.
#
#   Druhá vada ze stejného commitu: kontrola existence databáze proti pg_database
#   následovaná `createdb` je TOCTOU. Dvě paralelní worktree session mohly obě
#   vidět databázi jako chybějící, obě zavolat createdb, a poražený spadl přes
#   `fail`. Předtím to bylo neškodné. Regrese ve scénáři, kvůli kterému ten samý
#   commit vznikl.
#
# The invariants:
#   1. The library fingerprint yields an empty digest, not a fatal error, when no
#      .dylib is present — under the same `set -euo pipefail` the script uses.
#   2. A createdb race is resolved by re-checking existence, not by aborting.
#   3. The script parses.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
TARGET="$PROJECT_ROOT/scripts/dev/provision-local-services.sh"

failures=0
pass() { printf '  ✅ %s\n' "$1"; }
fail() { printf '  ❌ %s\n' "$1" >&2; failures=$((failures + 1)); }

printf '\n=== provision-local-services.sh fail-safe regression ===\n\n'

# --- 0. The script must exist and parse ------------------------------------
if [[ ! -f "$TARGET" ]]; then
  fail "missing: $TARGET"
  exit 1
fi
if bash -n "$TARGET" 2>/dev/null; then
  pass "script parses"
else
  fail "script has a syntax error"
fi

# --- 1. Fingerprint must not abort when the library is absent --------------
# Runs the exact guarded pipeline from the script against a path that cannot
# exist, under the script's own shell options.
if fingerprint_out="$(
      bash -c '
        set -euo pipefail
        BREW_PREFIX=/nonexistent-prefix-for-test
        PG_FORMULA=postgresql@18
        _ts_lib_fingerprint() {
          { cat "${BREW_PREFIX}/lib/${PG_FORMULA}"/timescaledb*.dylib 2>/dev/null || true; } |
            shasum | cut -d" " -f1
        }
        v="$(_ts_lib_fingerprint)"
        printf "%s" "$v"
      ' 2>/dev/null
    )"; then
  # shasum of empty input — the digest of "nothing", not a failure.
  if [[ "$fingerprint_out" == "da39a3ee5e6b4b0d3255bfef95601890afd80709" ]]; then
    pass "fingerprint survives a missing .dylib and returns the empty digest"
  else
    fail "fingerprint survived but returned an unexpected digest: [$fingerprint_out]"
  fi
else
  fail "fingerprint ABORTED on a missing .dylib — fresh provisioning is broken"
fi

# --- 1b. Guard against the regression returning -----------------------------
# The unguarded form must genuinely fail, otherwise test 1 proves nothing.
if bash -c '
      set -euo pipefail
      _f() { cat /nonexistent-prefix-for-test/timescaledb*.dylib 2>/dev/null | shasum | cut -d" " -f1; }
      v="$(_f)"
    ' 2>/dev/null; then
  fail "control: the UNGUARDED form did not fail — this test can no longer detect the bug"
else
  pass "control: the unguarded form still aborts, so the guard is what is being tested"
fi

# --- 2. The live script must carry the guard and the race re-check ----------
if grep -q '|| true; } |' "$TARGET" && grep -q '_ts_lib_fingerprint' "$TARGET"; then
  pass "library fingerprint is guarded in the script"
else
  fail "library fingerprint in the script is missing its guard"
fi

if grep -q '_db_exists "$db" || fail' "$TARGET"; then
  pass "createdb failure re-checks existence instead of aborting (TOCTOU race)"
else
  fail "createdb failure path does not re-check existence — concurrent runs can abort"
fi

# A genuine createdb failure must still say WHY. The race re-check must not
# come at the cost of the stderr that explains a non-race failure.
if grep -q 'createdb_err="$(.*createdb.*2>&1)"' "$TARGET" &&
   grep -q 'fail "createdb ${db} failed: ${createdb_err}"' "$TARGET"; then
  pass "createdb stderr is preserved and reported on genuine failure"
else
  fail "createdb stderr is discarded — a real failure would give no reason"
fi

# The failure text must be reported, never pattern-matched: matching localized
# Postgres messages is the locale bug the catalog check replaced.
if grep -qE 'case[[:space:]]+"\$createdb_err"' "$TARGET"; then
  fail "createdb error text is being matched again — breaks under non-English LC_MESSAGES"
else
  pass "createdb error text is reported, not matched (locale-independent)"
fi

# --- 3. --check must not mutate anything ------------------------------------
if grep -qE '^CHECK_ONLY=0' "$TARGET" && grep -qE 'CHECK_ONLY -eq 0' "$TARGET"; then
  pass "--check is gated on CHECK_ONLY throughout"
else
  fail "--check gating is missing"
fi

printf '\n'
if (( failures == 0 )); then
  printf '✅ all checks passed\n\n'
  exit 0
fi
printf '❌ %d check(s) failed\n\n' "$failures"
exit 1
