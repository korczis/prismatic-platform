#!/usr/bin/env bash
# quality-parity-check.sh — Prevent drift between local gates and remote CI
# Fails if required quality jobs have no local equivalent, or if enforcement
# is masked, missing, or weakened.
#
# Run:
#   scripts/ci/quality-parity-check.sh
#   scripts/ci/quality-parity-check.sh --strict   # fail on warnings too

set -euo pipefail

# Allow REPO_ROOT override for testing (self-test fixtures pass an external path)
REPO_ROOT="${REPO_ROOT:-$(git rev-parse --show-toplevel)}"
cd "$REPO_ROOT"

STRICT="${STRICT:-0}"
[ "${1:-}" = "--strict" ] && STRICT=1

ERRORS=0
WARNINGS=0
CHECKS=0

section() { echo ""; echo "=== $* ==="; }
pass()    { echo "  [ok]   $*"; CHECKS=$((CHECKS + 1)); }
warn()    { echo "  [warn] $*"; WARNINGS=$((WARNINGS + 1)); CHECKS=$((CHECKS + 1)); }
error()   { echo "  [FAIL] $*"; ERRORS=$((ERRORS + 1)); CHECKS=$((CHECKS + 1)); }

section "quality-parity-check"
echo "Strict: $STRICT"
echo "Date:   $(date -u +%Y-%m-%dT%H:%M:%SZ)"

# 1. Canonical scripts exist and are executable
section "1. Canonical scripts"
for script in \
  "scripts/ci/quality-fast.sh" \
  "scripts/ci/quality-full.sh" \
  "scripts/ci/quality-merge-result.sh" \
  "scripts/ci/local-gitlab-runner.sh" \
  "scripts/ci/local-gitlab-quality.sh" \
  "scripts/ci/quality-parity-check.sh" \
  "scripts/ci/quality-parity-self-test.sh" \
  "scripts/ci/install-hooks.sh"
do
  if [ -f "$REPO_ROOT/$script" ] && [ -x "$REPO_ROOT/$script" ]; then
    pass "$script exists and is executable"
  elif [ -f "$REPO_ROOT/$script" ]; then
    error "$script exists but is NOT executable — run: chmod +x $script"
  else
    error "$script MISSING"
  fi
done

# 2. Hooks are configured and executable
section "2. Git hooks"
HOOKS_PATH="$(git config --get core.hooksPath 2>/dev/null || echo '')"
if [ "$HOOKS_PATH" = ".githooks" ]; then
  pass "core.hooksPath=.githooks"
else
  error "core.hooksPath not set to .githooks (got: '${HOOKS_PATH:-unset}')"
  error "Fix: git config core.hooksPath .githooks"
fi

for hook in pre-commit pre-push; do
  hook_file="$REPO_ROOT/.githooks/$hook"
  if [ -f "$hook_file" ] && [ -x "$hook_file" ]; then
    pass ".githooks/$hook is executable"
  elif [ -f "$hook_file" ]; then
    error ".githooks/$hook exists but NOT executable — chmod +x .githooks/$hook"
  else
    error ".githooks/$hook MISSING"
  fi
done

# 3. pre-commit is dynamic dispatcher (not selective)
section "3. pre-commit dispatcher pattern"
PRECOMMIT="$REPO_ROOT/.githooks/pre-commit"
if [ -f "$PRECOMMIT" ]; then
  # Check for dynamic dispatch pattern: find + loop iterating pre-commit.d
  DYNAMIC_PATTERN=0
  grep -q 'find.*pre-commit.d' "$PRECOMMIT" 2>/dev/null && DYNAMIC_PATTERN=$((DYNAMIC_PATTERN + 1)) || true
  grep -q 'xargs.*pre-commit.d\|pre-commit.d.*xargs\|while.*read.*hook\|for hook in' "$PRECOMMIT" 2>/dev/null && DYNAMIC_PATTERN=$((DYNAMIC_PATTERN + 1)) || true

  if [ $DYNAMIC_PATTERN -ge 1 ]; then
    pass "pre-commit uses dynamic dispatcher (all hooks iterated)"
  else
    SELECTIVE_COUNT=$(grep -c 'if \[ -x.*pre-commit.d' "$PRECOMMIT" 2>/dev/null || echo "0")
    SELECTIVE_COUNT="$(echo "$SELECTIVE_COUNT" | tr -d '[:space:]')"
    if [ "${SELECTIVE_COUNT:-0}" -gt 0 ] 2>/dev/null; then
      error "pre-commit selectively invokes only $SELECTIVE_COUNT hook(s) — must use dynamic dispatcher"
    else
      warn "pre-commit dispatcher pattern unclear — verify it dynamically iterates pre-commit.d/"
    fi
  fi
fi

# 4. pre-commit.d hooks all executable
section "4. pre-commit.d hooks"
HOOKS_D="$REPO_ROOT/.githooks/pre-commit.d"
if [ -d "$HOOKS_D" ]; then
  TOTAL=$(find "$HOOKS_D" -maxdepth 1 -type f ! -name "README*" | wc -l | tr -d ' ')
  EXEC=$(find "$HOOKS_D" -maxdepth 1 -type f ! -name "README*" -perm +111 | wc -l | tr -d ' ' 2>/dev/null || find "$HOOKS_D" -maxdepth 1 -type f ! -name "README*" | xargs -I{} sh -c '[ -x "{}" ] && echo {}' 2>/dev/null | wc -l | tr -d ' ')
  NONEXEC=$((TOTAL - EXEC))
  if [ "$NONEXEC" -eq 0 ]; then
    pass "All $TOTAL pre-commit.d hooks are executable"
  else
    error "$NONEXEC of $TOTAL hooks NOT executable — run: chmod +x .githooks/pre-commit.d/*"
  fi
else
  warn ".githooks/pre-commit.d not found"
fi

# 5. pre-push calls merge-result validation
section "5. pre-push includes merge-result validation"
PREPUSH="$REPO_ROOT/.githooks/pre-push"
if [ -f "$PREPUSH" ]; then
  if grep -q "quality-merge-result" "$PREPUSH" 2>/dev/null; then
    pass "pre-push calls quality-merge-result.sh"
  else
    error "pre-push does NOT call quality-merge-result.sh — push will not validate merge result"
    error "Fix: update .githooks/pre-push to call scripts/ci/quality-merge-result.sh"
  fi
fi

# 6. No required gates masked with || true (check only quality command lines, not cleanup)
section "6. No required gate masking"
for script in \
  "scripts/ci/quality-fast.sh" \
  "scripts/ci/quality-full.sh" \
  "scripts/ci/quality-merge-result.sh"
do
  if [ -f "$REPO_ROOT/$script" ]; then
    # Only flag '|| true' on lines that contain quality commands (mix, git, bash scripts)
    # Legitimate cleanup usage (pkill, rm, kill) is allowed
    MASKED=$(grep '|| true' "$REPO_ROOT/$script" 2>/dev/null | grep -vE '(pkill|kill|rm -|wait |cleanup|2>/dev/null)' | grep -cE '(mix |bash scripts|git )' || true)
    MASKED="${MASKED:-0}"
    if [ "$MASKED" -eq 0 ]; then
      pass "$script: no required-gate masking with '|| true'"
    else
      error "$script: $MASKED required-gate line(s) masked with '|| true'"
    fi
  fi
done

# 7. quality-full.sh includes required doctrine check
section "7. quality-full.sh includes doctrine"
QFULL="$REPO_ROOT/scripts/ci/quality-full.sh"
if [ -f "$QFULL" ]; then
  if grep -q "check.doctrines" "$QFULL" 2>/dev/null; then
    pass "quality-full.sh calls mix check.doctrines"
  else
    error "quality-full.sh does NOT call mix check.doctrines — doctrine enforcement missing"
  fi
fi

# 8. GitLab CI main pipeline exists
section "8. GitLab CI pipeline"
if [ -f "$REPO_ROOT/.gitlab-ci.yml" ]; then
  pass ".gitlab-ci.yml exists"
  # Check no required quality jobs use allow_failure: true
  ALLOW_FAILURES=$(grep -c "allow_failure: true" "$REPO_ROOT/.gitlab-ci.yml" 2>/dev/null || echo 0)
  if [ "$ALLOW_FAILURES" -gt 0 ]; then
    warn ".gitlab-ci.yml has $ALLOW_FAILURES 'allow_failure: true' entries — verify none are required quality jobs"
  else
    pass ".gitlab-ci.yml: no 'allow_failure: true' in main file"
  fi
else
  error ".gitlab-ci.yml not found"
fi

# 9. MR template has local validation section
section "9. MR template"
MR_TEMPLATE="$REPO_ROOT/.gitlab/merge_request_templates/Default.md"
if [ -f "$MR_TEMPLATE" ]; then
  if grep -q "quality-merge-result" "$MR_TEMPLATE" 2>/dev/null; then
    pass "MR template references quality-merge-result.sh"
  else
    warn "MR template does not reference quality-merge-result.sh"
  fi
else
  warn "No Default.md MR template found at $MR_TEMPLATE"
fi

# Summary
section "summary"
echo "Checks:   $CHECKS"
echo "Errors:   $ERRORS"
echo "Warnings: $WARNINGS"

if [ $ERRORS -gt 0 ]; then
  echo ""
  echo "PARITY CHECK FAILED: $ERRORS error(s) detected."
  echo "Local and remote CI/CD can drift. Fix errors above."
  exit 1
fi

if [ $STRICT -eq 1 ] && [ $WARNINGS -gt 0 ]; then
  echo ""
  echo "STRICT MODE: $WARNINGS warning(s) treated as errors."
  exit 1
fi

echo ""
echo "Parity check PASSED ($ERRORS errors, $WARNINGS warnings)"
exit 0
