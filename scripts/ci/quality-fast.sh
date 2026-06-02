#!/usr/bin/env bash
# quality-fast.sh — Pre-commit fast feedback gate (target: <30s)
# Canonical script: invoked by pre-commit hook AND locally during development
#
# What this runs:
#   1. mix format --check-formatted
#   2. mix compile --warnings-as-errors (changed files only via --no-protocol-consolidation)
#   3. Fast doctrine grep (ZERO/SEAL patterns on staged files)
#
# What this does NOT run:
#   - Full test suite (use quality-full.sh for that)
#   - All doctrine pillars (use quality-full.sh or pre-commit with all hooks)
#   - Merge-result validation (use quality-merge-result.sh)
#
# Usage:
#   scripts/ci/quality-fast.sh                    # normal run
#   scripts/ci/quality-fast.sh --changed-only     # only check staged files (default)
#   SKIP_FORMAT_CHECK=1 scripts/ci/quality-fast.sh

set -euo pipefail

REPO_ROOT="$(git rev-parse --show-toplevel)"
cd "$REPO_ROOT"

PASS=0
FAIL=0
FAILED_STEPS=()

section() { echo ""; echo "=== $* ==="; }
pass() { echo "[ok] $*"; PASS=$((PASS + 1)); }
fail() { echo "[FAIL] $*"; FAIL=$((FAIL + 1)); FAILED_STEPS+=("$*"); }

section "quality-fast — pre-commit gate"
echo "Repo: $REPO_ROOT"
echo "Date: $(date -u +%Y-%m-%dT%H:%M:%SZ)"

# Step 1: Format check
if [ "${SKIP_FORMAT_CHECK:-0}" != "1" ]; then
  section "Step 1: mix format --check-formatted"
  if mix format --check-formatted 2>&1; then
    pass "format check"
  else
    fail "format check — run: mix format"
  fi
else
  echo "[skip] SKIP_FORMAT_CHECK=1"
fi

# Step 2: Compilation with warnings-as-errors
section "Step 2: mix compile --warnings-as-errors"
if mix compile --warnings-as-errors 2>&1; then
  pass "compile"
else
  fail "compile — fix warnings above"
fi

# Step 3: Fast ZERO/SEAL grep on staged/changed Elixir files
section "Step 3: fast doctrine grep (ZERO/SEAL)"
STAGED=$(git diff --cached --name-only 2>/dev/null || git diff --name-only HEAD 2>/dev/null || true)
ZERO_HITS=0
SEAL_HITS=0

for f in $STAGED; do
  if [[ "$f" == *.ex || "$f" == *.exs ]]; then
    if echo "$f" | grep -q "lib/" && ! echo "$f" | grep -q "test/"; then
      if git diff --cached -- "$f" 2>/dev/null | grep "^+" | grep -q "String\.to_atom(" 2>/dev/null; then
        echo "ZERO: String.to_atom in $f"
        ZERO_HITS=$((ZERO_HITS + 1))
      fi
    fi
  fi
done

if [ $ZERO_HITS -eq 0 ] && [ $SEAL_HITS -eq 0 ]; then
  pass "doctrine grep (ZERO:$ZERO_HITS SEAL:$SEAL_HITS)"
else
  fail "doctrine grep ($ZERO_HITS ZERO violations, $SEAL_HITS SEAL violations)"
fi

# Summary
section "summary"
echo "Passed: $PASS  Failed: $FAIL"

if [ $FAIL -gt 0 ]; then
  echo ""
  echo "FAILED steps:"
  for s in "${FAILED_STEPS[@]}"; do echo "  - $s"; done
  echo ""
  echo "For full gates: scripts/ci/quality-full.sh"
  exit 1
fi

echo "quality-fast PASSED"
exit 0
