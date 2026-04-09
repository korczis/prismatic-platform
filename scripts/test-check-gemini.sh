#!/usr/bin/env bash
# =============================================================================
# scripts/test-check-gemini.sh
# =============================================================================
# Self-test for scripts/check-gemini.sh and the load_keychain_secret helper
# in .envrc. Plain bash, no Bats / shunit dependency — matches the existing
# scripts/ convention of "exit 0 = pass, non-zero = fail".
#
# Validates:
#   T1. load_keychain_secret returns empty string for a missing item
#       (doesn't crash, doesn't leak)
#   T2. check-gemini.sh exits 0 with a friendly skip when the key is unset
#   T3. check-gemini.sh exits 1 with a clear error when --strict + key unset
#   T4. check-gemini.sh exits 0 and round-trips when the key IS set
#       (skipped if no key in the current env — keeps CI green)
#
# Usage:
#   scripts/test-check-gemini.sh
# =============================================================================

set -euo pipefail

PASS=0
FAIL=0
SKIP=0

repo_root=$(cd "$(dirname "$0")/.." && pwd)
cd "$repo_root"

step() { echo ""; echo "== $1 =="; }
ok()   { echo "  ✅ $1"; PASS=$((PASS + 1)); }
bad()  { echo "  ❌ $1"; FAIL=$((FAIL + 1)); }
skip() { echo "  ⏭️  $1"; SKIP=$((SKIP + 1)); }

# -----------------------------------------------------------------------------
# T1: load_keychain_secret missing item -> empty string, exit 0
# -----------------------------------------------------------------------------
step "T1: load_keychain_secret returns empty for missing item"

# Source only the helper function from .envrc, not the whole file (avoids
# triggering direnv-specific PATH_add and the bypass-detection logic).
helper=$(sed -n '/^load_keychain_secret() {/,/^}/p' .envrc)
if [[ -z "$helper" ]]; then
  bad "could not extract load_keychain_secret from .envrc"
else
  result=$(eval "$helper"; load_keychain_secret prismatic "nonexistent-item-$$" || true)
  if [[ -z "$result" ]]; then
    ok "missing item -> empty string"
  else
    bad "expected empty, got: $result"
  fi
fi

# -----------------------------------------------------------------------------
# T2: check-gemini.sh skips cleanly with unset key
# -----------------------------------------------------------------------------
step "T2: check-gemini.sh skips (exit 0) with unset key"

if env -i HOME="$HOME" PATH="$PATH" bash scripts/check-gemini.sh >/tmp/check-gemini-t2.out 2>&1; then
  if grep -q "skipping" /tmp/check-gemini-t2.out; then
    ok "exit 0 + 'skipping' message"
  else
    bad "exit 0 but no skip message"
    cat /tmp/check-gemini-t2.out
  fi
else
  bad "expected exit 0, got non-zero"
  cat /tmp/check-gemini-t2.out
fi
rm -f /tmp/check-gemini-t2.out

# -----------------------------------------------------------------------------
# T3: check-gemini.sh --strict fails with unset key
# -----------------------------------------------------------------------------
step "T3: check-gemini.sh --strict fails (exit 1) with unset key"

set +e
env -i HOME="$HOME" PATH="$PATH" bash scripts/check-gemini.sh --strict >/tmp/check-gemini-t3.out 2>&1
strict_exit=$?
set -e

if [[ "$strict_exit" -eq 1 ]]; then
  if grep -q "is not set" /tmp/check-gemini-t3.out; then
    ok "exit 1 + 'is not set' message"
  else
    bad "exit 1 but no 'is not set' message"
    cat /tmp/check-gemini-t3.out
  fi
else
  bad "expected exit 1, got $strict_exit"
  cat /tmp/check-gemini-t3.out
fi
rm -f /tmp/check-gemini-t3.out

# -----------------------------------------------------------------------------
# T4: check-gemini.sh round-trips when key IS set
# -----------------------------------------------------------------------------
step "T4: check-gemini.sh round-trips with key set"

if [[ -z "${GEMINI_API_KEY:-}" ]]; then
  skip "GEMINI_API_KEY not in env (run via direnv)"
else
  if scripts/check-gemini.sh >/tmp/check-gemini-t4.out 2>&1; then
    if grep -q "responded with content" /tmp/check-gemini-t4.out; then
      ok "round-trip succeeded"
    else
      bad "exit 0 but no content"
      cat /tmp/check-gemini-t4.out
    fi
  else
    # Could be transient (503/429 across all models). Treat as skip, not fail.
    if grep -q "All Gemini models failed or quota-exhausted" /tmp/check-gemini-t4.out; then
      skip "all models transient-failed (503/429) — not a regression"
    else
      bad "round-trip failed"
      cat /tmp/check-gemini-t4.out
    fi
  fi
  rm -f /tmp/check-gemini-t4.out
fi

# -----------------------------------------------------------------------------
# Summary
# -----------------------------------------------------------------------------
echo ""
echo "================================================================"
echo "  pass: $PASS   fail: $FAIL   skip: $SKIP"
echo "================================================================"

if [[ "$FAIL" -gt 0 ]]; then
  exit 1
fi
exit 0
