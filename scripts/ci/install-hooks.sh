#!/usr/bin/env bash
# install-hooks.sh — Enforce git hook setup for local CI quality enforcement
# Sets core.hooksPath, ensures all hooks are executable, runs parity check.
#
# Usage:
#   scripts/ci/install-hooks.sh           # install + verify
#   scripts/ci/install-hooks.sh --verify  # verify only, no changes

set -euo pipefail

REPO_ROOT="$(git rev-parse --show-toplevel)"
cd "$REPO_ROOT"

VERIFY_ONLY=0
[ "${1:-}" = "--verify" ] && VERIFY_ONLY=1

PASS=0
FAIL=0
FAILED=()

section() { echo ""; echo "=== $* ==="; }
pass()    { echo "  [ok]   $*"; PASS=$((PASS + 1)); }
fail()    { echo "  [FAIL] $*"; FAIL=$((FAIL + 1)); FAILED+=("$*"); }
fixed()   { echo "  [fix]  $*"; }

section "install-hooks"
echo "Mode:  $([ $VERIFY_ONLY -eq 1 ] && echo 'verify-only' || echo 'install')"
echo "Date:  $(date -u +%Y-%m-%dT%H:%M:%SZ)"

# Step 1: Set core.hooksPath
section "Step 1: core.hooksPath"
CURRENT=$(git config --get core.hooksPath 2>/dev/null || echo '')
if [ "$CURRENT" = ".githooks" ]; then
  pass "core.hooksPath=.githooks (already set)"
else
  if [ $VERIFY_ONLY -eq 0 ]; then
    git config core.hooksPath .githooks
    fixed "Set core.hooksPath=.githooks (was: '${CURRENT:-unset}')"
    pass "core.hooksPath=.githooks"
  else
    fail "core.hooksPath not set to .githooks (got: '${CURRENT:-unset}')"
  fi
fi

# Step 2: Make top-level hooks executable
section "Step 2: top-level hook permissions"
for hook in pre-commit pre-push commit-msg; do
  hook_file="$REPO_ROOT/.githooks/$hook"
  if [ -f "$hook_file" ]; then
    if [ -x "$hook_file" ]; then
      pass ".githooks/$hook is executable"
    else
      if [ $VERIFY_ONLY -eq 0 ]; then
        chmod +x "$hook_file"
        fixed "chmod +x .githooks/$hook"
        pass ".githooks/$hook"
      else
        fail ".githooks/$hook not executable"
      fi
    fi
  fi
done

# Step 3: Make pre-commit.d hooks executable
section "Step 3: pre-commit.d hook permissions"
HOOKS_D="$REPO_ROOT/.githooks/pre-commit.d"
if [ -d "$HOOKS_D" ]; then
  TOTAL=0
  FIXED=0
  ALREADY_OK=0

  while IFS= read -r hook; do
    TOTAL=$((TOTAL + 1))
    if [ -x "$hook" ]; then
      ALREADY_OK=$((ALREADY_OK + 1))
    else
      if [ $VERIFY_ONLY -eq 0 ]; then
        chmod +x "$hook"
        FIXED=$((FIXED + 1))
      else
        fail "not executable: $(basename "$hook")"
      fi
    fi
  done < <(find "$HOOKS_D" -maxdepth 1 -type f ! -name "README*")

  pass "$ALREADY_OK/$TOTAL hooks already executable, $FIXED fixed"
else
  fail ".githooks/pre-commit.d not found"
fi

# Step 4: Make canonical scripts executable
section "Step 4: canonical scripts"
SCRIPTS=(
  "scripts/ci/quality-fast.sh"
  "scripts/ci/quality-full.sh"
  "scripts/ci/quality-merge-result.sh"
  "scripts/ci/local-gitlab-runner.sh"
  "scripts/ci/local-gitlab-quality.sh"
  "scripts/ci/quality-parity-check.sh"
  "scripts/ci/quality-parity-self-test.sh"
  "scripts/ci/install-hooks.sh"
)

for script in "${SCRIPTS[@]}"; do
  path="$REPO_ROOT/$script"
  if [ -f "$path" ]; then
    if [ -x "$path" ]; then
      pass "$script"
    else
      if [ $VERIFY_ONLY -eq 0 ]; then
        chmod +x "$path"
        fixed "chmod +x $script"
        pass "$script"
      else
        fail "$script not executable"
      fi
    fi
  else
    fail "$script MISSING"
  fi
done

# Step 5: Run parity check
section "Step 5: parity check"
if bash "$REPO_ROOT/scripts/ci/quality-parity-check.sh" 2>&1; then
  pass "parity check passed"
else
  fail "parity check failed — see output above"
fi

# Summary
section "summary"
echo "Passed: $PASS"
echo "Failed: $FAIL"

if [ $FAIL -gt 0 ]; then
  echo ""
  echo "FAILED:"
  for f in "${FAILED[@]}"; do echo "  - $f"; done
  exit 1
fi

echo ""
echo "Hooks installed and verified."
echo ""
echo "Local CI commands:"
echo "  scripts/ci/quality-fast.sh          # pre-commit fast gate"
echo "  scripts/ci/quality-full.sh          # full quality gate"
echo "  scripts/ci/quality-merge-result.sh  # merge-result validation"
echo "  scripts/ci/local-gitlab-runner.sh list  # available CI jobs"
exit 0
