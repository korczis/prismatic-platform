#!/usr/bin/env bash
# =============================================================================
# scripts/test-gitl-create-issue.sh
# =============================================================================
# 🇨🇿 Snapshot a behaviour testy pro scripts/gitl-create-issue.sh.
#    Pokrývá:
#      T1. JSON envelope: version, autonomous_execution_grade, score range
#      T2. Section coverage: 22+ povinných sekcí (RFC-grade body)
#      T3. Quality scoring: bez staged souborů skóre stále ≥85
#      T4. Quality gate: --fail-under 200 musí ukončit s exit 30
#      T5. Backwards compat: legacy 6 sekcí (Summary/Context/Impact/
#           Technical Details/Acceptance Criteria/References) jsou přítomny
#      T6. CZE doctrine: 'GITL v1.3.0' marker je v footeru
#
#    Nepoužívá fixtures — každý test je idempotentní vůči git stavu
#    (nestaguje, jen čte) a deterministický (stejný title, stejný stem).
#
# Usage:
#   bash scripts/test-gitl-create-issue.sh                  # run all tests
#   bash scripts/test-gitl-create-issue.sh --verbose        # show full body
#
# Exit codes:
#   0   all tests pass
#   1   ≥1 test failed
#   10  missing dependency
# =============================================================================
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT="$REPO_ROOT/scripts/gitl-create-issue.sh"
VERBOSE=0
[[ "${1:-}" == "--verbose" ]] && VERBOSE=1

C_RED=$'\033[0;31m'; C_GREEN=$'\033[0;32m'; C_BLU=$'\033[0;34m'; C_RST=$'\033[0m'
PASS=0; FAIL=0
pass() { printf '%s  ✓%s %s\n' "$C_GREEN" "$C_RST" "$*"; PASS=$((PASS + 1)); }
fail() { printf '%s  ✗%s %s\n' "$C_RED" "$C_RST" "$*"; FAIL=$((FAIL + 1)); }
hdr()  { printf '\n%s== %s ==%s\n' "$C_BLU" "$*" "$C_RST"; }

# Dependencies
command -v jq >/dev/null 2>&1 || { echo "jq required for tests"; exit 10; }
[[ -x "$SCRIPT" ]] || chmod +x "$SCRIPT"

# Skip whole suite if not on a gitlab origin (preflight will reject every run)
ORIGIN="$(git -C "$REPO_ROOT" remote get-url origin 2>/dev/null || true)"
if [[ "$ORIGIN" != *gitlab* ]]; then
  echo "skipping gitl-create-issue tests: origin not on gitlab ($ORIGIN)"
  exit 0
fi
glab auth status >/dev/null 2>&1 \
  || { echo "skipping gitl-create-issue tests: glab not authenticated"; exit 0; }

# ---- Run a deterministic dry-run, capture JSON output ----
run_json() {
  local title="$1"
  bash "$SCRIPT" --json --dry-run -t "$title" 2>/dev/null
}

# =============================================================================
# T1 — JSON envelope basic shape
# =============================================================================
hdr "T1 — JSON envelope shape"
JSON="$(run_json "test(gitl): snapshot test envelope")"
if [[ -z "$JSON" ]]; then
  fail "JSON envelope empty (script may have errored — ensure clean working tree)"
else
  ver="$(echo "$JSON" | jq -r '.version // empty')"
  [[ "$ver" == "1.3.0" ]] && pass "version field == 1.3.0" || fail "version field: got '$ver'"

  score="$(echo "$JSON" | jq -r '.quality_score // empty')"
  if [[ "$score" =~ ^[0-9]+$ ]] && (( score >= 0 && score <= 100 )); then
    pass "quality_score is integer in [0,100]: $score"
  else
    fail "quality_score invalid: '$score'"
  fi

  autograde="$(echo "$JSON" | jq -r '.autonomous_execution_grade // empty')"
  [[ "$autograde" == "true" || "$autograde" == "false" ]] \
    && pass "autonomous_execution_grade is boolean: $autograde" \
    || fail "autonomous_execution_grade invalid: '$autograde'"

  for f in title labels milestone assignee branch body; do
    if echo "$JSON" | jq -e ".$f" >/dev/null 2>&1; then
      pass "field present: .$f"
    else
      fail "field missing: .$f"
    fi
  done
fi

# =============================================================================
# T2 — Section coverage (RFC-grade body has 22+ ## sections)
# =============================================================================
hdr "T2 — RFC-grade section coverage"
BODY="$(echo "$JSON" | jq -r '.body // empty')"
SECTION_COUNT="$(echo "$BODY" | grep -cE '^## ' || echo 0)"
if (( SECTION_COUNT >= 22 )); then
  pass "section count >=22 (got $SECTION_COUNT)"
else
  fail "section count <22 (got $SECTION_COUNT)"
fi

REQUIRED_SECTIONS=(
  "## Summary"
  "## Problem Statement"
  "## Context"
  "## Architectural Context"
  "## System Relationship Graph"
  "## Impact Analysis"
  "## Evidence"
  "## Root Cause Analysis"
  "## Scope"
  "## Implementation Strategy"
  "## Edge Cases"
  "## Acceptance Criteria"
  "## Test Plan"
  "## Regression Prevention"
  "## Worktree / Parallel Session Safety"
  "## Observability Impact"
  "## Deployment / Rollout"
  "## Documentation Impact"
  "## Risk Assessment"
  "## Rollback Plan"
  "## Related Context"
  "## References"
  "## Quality Score"
)
for sec in "${REQUIRED_SECTIONS[@]}"; do
  if echo "$BODY" | grep -qF "$sec"; then
    pass "section present: $sec"
  else
    fail "section missing: $sec"
  fi
done

# =============================================================================
# T3 — Quality scoring: empty-staged still ≥85
# =============================================================================
hdr "T3 — Quality scoring (empty staged still ≥85)"
score_empty="$(echo "$JSON" | jq -r '.quality_score')"
if (( score_empty >= 85 )); then
  pass "quality_score >=85 with no staged files: $score_empty"
else
  fail "quality_score <85 with no staged files: $score_empty"
fi

# =============================================================================
# T4 — Quality gate: --fail-under above-max must exit 30
# =============================================================================
hdr "T4 — Quality gate: --fail-under 200 → exit 30"
set +e
bash "$SCRIPT" --dry-run --fail-under 200 -t "test(gitl): gate exit code" >/dev/null 2>&1
RC=$?
set -e
if (( RC == 30 )); then
  pass "exit code 30 on --fail-under 200"
else
  fail "exit code expected 30, got $RC"
fi

# =============================================================================
# T5 — Backwards compat: legacy v1.2.0 sections preserved
# =============================================================================
hdr "T5 — Backwards compat: legacy v1.2.0 sections preserved"
LEGACY_SECTIONS=(
  "## Summary"
  "## Context"
  "## Impact"
  "## Technical Details"
  "## Acceptance Criteria"
  "## References"
)
for sec in "${LEGACY_SECTIONS[@]}"; do
  if echo "$BODY" | grep -qF "$sec"; then
    pass "legacy section preserved: $sec"
  else
    fail "legacy section missing (compat broken!): $sec"
  fi
done

# =============================================================================
# T6 — Footer carries v1.3.0 marker
# =============================================================================
hdr "T6 — Footer carries 'GITL v1.3.0' marker"
if echo "$BODY" | grep -qE 'GITL v1\.3\.0'; then
  pass "footer contains 'GITL v1.3.0'"
else
  fail "footer missing 'GITL v1.3.0' marker"
fi

# =============================================================================
# T7 — Strict mode passes at score≥90
# =============================================================================
hdr "T7 — --strict passes when score ≥90"
set +e
bash "$SCRIPT" --dry-run --strict -t "test(gitl): strict pass" >/dev/null 2>&1
RC=$?
set -e
if (( RC == 0 )); then
  pass "exit 0 on --strict (score>=90)"
else
  fail "exit $RC on --strict (expected 0)"
fi

# =============================================================================
# Verbose body dump on demand
# =============================================================================
if (( VERBOSE )); then
  hdr "Full rendered body"
  echo "$BODY"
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
