#!/usr/bin/env bash
# =============================================================================
# scripts/test-gitl-create-issue-noise-guard.sh
# =============================================================================
# 🇨🇿 Regrese pro noise-prevention guardy přidané 2026-05-31 do
#    scripts/gitl-create-issue.sh (#1832). Pokrývá:
#
#      T1. Flag parsing — `--allow-templated-title` a `--no-dedup` jsou
#          přijímány CLI parserem (žádné "unknown flag")
#      T2. derive_title_from_change refuses (exit 22 + remediation hint)
#          když last commit není conventional-commit a chybí opt-in flag
#      T3. derive_title_from_change EMITUJE templated title když je nastaven
#          --allow-templated-title (ALLOW_TEMPLATED_TITLE=1)
#      T4. Skript syntakticky validní (`bash -n`)
#      T5. Help text se zobrazí bez chyby
#
#    Tyto testy NEPOTŘEBUJÍ glab token — testují čistě lokální parsing
#    a function-level chování, nikoli koncovou interakci s GitLab API.
#    Plný integration test je v scripts/test-gitl-create-issue.sh (T1-T15)
#    a vyžaduje `glab auth status` ok.
#
# Usage:
#   bash scripts/test-gitl-create-issue-noise-guard.sh
#
# Exit codes:
#   0   all tests pass
#   1   ≥1 test failed
# =============================================================================
set -uo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT="$REPO_ROOT/scripts/gitl-create-issue.sh"

C_RED=$'\033[0;31m'; C_GREEN=$'\033[0;32m'; C_BLU=$'\033[0;34m'; C_RST=$'\033[0m'
PASS=0; FAIL=0
pass() { printf '%s  ✓%s %s\n' "$C_GREEN" "$C_RST" "$*"; PASS=$((PASS + 1)); }
fail() { printf '%s  ✗%s %s\n' "$C_RED" "$C_RST" "$*"; FAIL=$((FAIL + 1)); }
hdr()  { printf '\n%s== %s ==%s\n' "$C_BLU" "$*" "$C_RST"; }

[[ -f "$SCRIPT" ]] || { echo "script not found: $SCRIPT"; exit 1; }

# =============================================================================
# T1 — Bash syntax check
# =============================================================================
hdr "T1 — script has valid bash syntax"
if bash -n "$SCRIPT"; then
  pass "bash -n $SCRIPT passes"
else
  fail "bash -n $SCRIPT reports syntax errors"
fi

# =============================================================================
# T2 — Help renders without error
# =============================================================================
hdr "T2 — --help renders without error"
set +e
HELP_OUT=$("$SCRIPT" --help 2>&1)
HELP_RC=$?
set -e
if (( HELP_RC == 0 )) && [[ -n "$HELP_OUT" ]]; then
  pass "--help renders (rc=$HELP_RC, $(echo "$HELP_OUT" | wc -l) lines)"
else
  fail "--help failed: rc=$HELP_RC out=$HELP_OUT"
fi

# =============================================================================
# T3 — New flags --allow-templated-title and --no-dedup parse cleanly
#      (no "unknown flag" rejection from the CLI parser)
# =============================================================================
hdr "T3 — --allow-templated-title and --no-dedup parsed without 'unknown flag' error"
set +e
# Use --dry-run + -t so we short-circuit before any glab/network call.
# We only assert the CLI parser accepts the new flags; downstream behaviour
# (idempotency, templated-title gate) is exercised in T4/T5 directly.
OUT_FLAGS=$("$SCRIPT" --allow-templated-title --no-dedup --dry-run -t "test parse title" 2>&1)
set -e
if echo "$OUT_FLAGS" | grep -qE "unknown flag"; then
  fail "new flags rejected by parser: $OUT_FLAGS"
else
  pass "--allow-templated-title and --no-dedup parsed correctly"
fi

# Helper: build a minimal eval harness that exercises derive_title_from_change/2
# without invoking the full script (and without needing glab). The function's
# only external dependency is git rev-parse on REPO_ROOT — stubbed to a tmp
# repo with no commits so the conv-commit grep returns no match.
make_harness() {
  local allow_flag="$1"
  local empty_repo
  empty_repo=$(mktemp -d)
  git -C "$empty_repo" init -q
  cat <<HARNESS_EOF
REPO_ROOT="$empty_repo"
ALLOW_TEMPLATED_TITLE=$allow_flag
err() { printf '%s\n' "\$*" >&2; }
detect_change_class() { echo repo-hygiene; }
$(awk '/^derive_title_from_change\(\)/,/^}/' "$SCRIPT")
derive_title_from_change ".aiad/foo .githooks/bar" "feat/test-branch"
HARNESS_EOF
}

# =============================================================================
# T4 — Without --allow-templated-title and without conv-commit: refuse (exit 22)
#      Regression: this is exactly the path that produced #1786-#1798.
# =============================================================================
hdr "T4 — derive_title_from_change exits 22 + hint when no conv-commit and no flag"
HARNESS_T4=$(mktemp)
make_harness 0 > "$HARNESS_T4"
set +e
OUT_T4=$(bash "$HARNESS_T4" 2>&1)
RC_T4=$?
set -e
rm -f "$HARNESS_T4"
if (( RC_T4 == 22 )) && echo "$OUT_T4" | grep -qF "No descriptive title derivable"; then
  pass "exits 22 with remediation hint (rc=$RC_T4)"
else
  fail "expected rc=22 + remediation, got rc=$RC_T4, out: $OUT_T4"
fi

# =============================================================================
# T5 — With --allow-templated-title (ALLOW_TEMPLATED_TITLE=1): emit template
# =============================================================================
hdr "T5 — derive_title_from_change emits templated title when opt-in flag set"
HARNESS_T5=$(mktemp)
make_harness 1 > "$HARNESS_T5"
set +e
OUT_T5=$(bash "$HARNESS_T5" 2>/dev/null)
RC_T5=$?
set -e
rm -f "$HARNESS_T5"
if (( RC_T5 == 0 )) && echo "$OUT_T5" | grep -qE "chore\(repo\): repository hygiene update"; then
  pass "templated title emitted under opt-in (out: $OUT_T5)"
else
  fail "expected templated title, got rc=$RC_T5, out: $OUT_T5"
fi

# =============================================================================
# T6 — find_existing_open_issue_by_exact_title function exists in source
#      (structural anti-revert guard; live behaviour needs glab integration test)
# =============================================================================
hdr "T6 — idempotency gate present in source"
if grep -q "find_existing_open_issue_by_exact_title" "$SCRIPT" \
   && grep -q "Open issue with identical title already exists" "$SCRIPT"; then
  pass "idempotency function + guard log line present"
else
  fail "idempotency function or guard log line missing from source"
fi

# =============================================================================
# Summary
# =============================================================================
TOTAL=$((PASS + FAIL))
hdr "Summary: $PASS/$TOTAL passed"
if (( FAIL > 0 )); then
  printf '%s%d failed%s\n' "$C_RED" "$FAIL" "$C_RST"
  exit 1
fi
printf '%sall %d tests passed%s\n' "$C_GREEN" "$PASS" "$C_RST"
exit 0
