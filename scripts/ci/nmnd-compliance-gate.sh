#!/usr/bin/env bash
set -euo pipefail
# scripts/ci/nmnd-compliance-gate.sh
# NMND Doctrine Compliance Gate for CI/CD Deployment Pipeline
#
# Authority: ARCHER SUPREME | Doctrine: NO MERCY, NO DOUBTS
# Purpose: Block deployments that violate NMND quality standards
#
# Exit codes:
#   0 - All quality domains pass, deployment authorized
#   1 - Quality violations detected, deployment BLOCKED
#   2 - Infrastructure error (non-quality failure)

set -Eeuo pipefail

# ─────────────────────────────────────────────────
# Configuration
# ─────────────────────────────────────────────────
EVIDENCE_DIR="${EVIDENCE_DIR:-.aiad/evidence}"
EVIDENCE_FILE="${EVIDENCE_DIR}/nmnd_compliance_evidence.json"
QUALITY_SCORE_THRESHOLD="${QUALITY_SCORE_THRESHOLD:-95}"
TIMESTAMP=$(date -u +%Y-%m-%dT%H:%M:%SZ)

mkdir -p "$EVIDENCE_DIR"

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "NMND DOCTRINE COMPLIANCE GATE"
echo "Authority: ARCHER SUPREME | NO MERCY, NO DOUBTS"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "Timestamp: $TIMESTAMP"
echo "Commit: ${CI_COMMIT_SHORT_SHA:-$(git rev-parse --short HEAD 2>/dev/null || echo 'local')}"
echo "Pipeline: ${CI_PIPELINE_ID:-local}"
echo "Quality Score Threshold: >= $QUALITY_SCORE_THRESHOLD"
echo ""

# ─────────────────────────────────────────────────
# Phase 1: Zero-Warning Compilation
# ─────────────────────────────────────────────────
echo "--- Phase 1: Zero-Warning Compilation ---"
COMPILE_STATUS="pass"
# compile.strict, not a root `compile` with --warnings-as-errors: the root
# compile exits 0 while a child app prints a warning (#2070).
if ! MIX_ENV=prod mix compile.strict --force 2>&1; then
  echo "COMPILATION FAILED: Warnings or errors detected"
  COMPILE_STATUS="fail"
fi
echo "Compilation: $COMPILE_STATUS"
echo ""

# ─────────────────────────────────────────────────
# Phase 2: Quality Gates Analysis
# ─────────────────────────────────────────────────
echo "--- Phase 2: Quality Gates Analysis ---"
QUALITY_OUTPUT=$(mix quality.gates 2>&1) || true
echo "$QUALITY_OUTPUT"

# Parse quality score from output
QUALITY_SCORE=$(echo "$QUALITY_OUTPUT" | grep -oP 'QUALITY SCORE: \K[0-9]+' || echo "0")
echo ""
echo "Parsed Quality Score: $QUALITY_SCORE / 100"

# ─────────────────────────────────────────────────
# Phase 3: Domain Violation Analysis
# ─────────────────────────────────────────────────
echo ""
echo "--- Phase 3: Domain Violation Analysis ---"

# Parse individual domain results
TOTAL_VIOLATIONS=0
FAILED_DOMAINS=""

parse_domain() {
  local domain_name="$1"
  local search_pattern="$2"
  local count

  count=$(echo "$QUALITY_OUTPUT" | grep -i "$search_pattern" | grep -oP '[0-9]+ violations' | grep -oP '[0-9]+' | head -1 || echo "0")
  if [ -z "$count" ]; then count=0; fi

  if [ "$count" -gt 0 ]; then
    TOTAL_VIOLATIONS=$((TOTAL_VIOLATIONS + count))
    FAILED_DOMAINS="${FAILED_DOMAINS}${domain_name}:${count} "
    echo "  FAIL $domain_name: $count violations"
  else
    echo "  PASS $domain_name: 0 violations"
  fi
}

parse_domain "compilation" "Compilation"
parse_domain "credo" "Credo"
parse_domain "dialyzer" "Dialyzer"
parse_domain "memory_safety" "Memory Safety"
parse_domain "timing_patterns" "Timing Patterns"
parse_domain "guard_functions" "Guard Functions"
parse_domain "todo_management" "TODO Management"
parse_domain "regression_prevention" "Regression Prevention"
parse_domain "typespec_coverage" "Typespec Coverage"
parse_domain "datetime_precision" "DateTime Precision"
parse_domain "unsafe_map_access" "Unsafe Map Access"
parse_domain "impl_coverage" "@impl Coverage"
parse_domain "performance" "Performance Benchmarks"
parse_domain "page_load" "Page Load Performance"
parse_domain "forbidden_patterns" "Forbidden Patterns"

echo ""
echo "Total Violations: $TOTAL_VIOLATIONS"
echo "Failed Domains: ${FAILED_DOMAINS:-none}"

# ─────────────────────────────────────────────────
# Phase 4: Credo Strict Compliance
# ─────────────────────────────────────────────────
echo ""
echo "--- Phase 4: Credo Strict Compliance ---"
CREDO_STATUS="pass"
if ! mix credo --strict --format json 2>/dev/null | head -1 | grep -q '"issues_count":0'; then
  # Fallback: check exit code
  if ! mix credo --strict 2>&1 | tail -5 | grep -qi "no issues"; then
    CREDO_STATUS="warn"
    echo "Credo: warnings detected (non-blocking in gate)"
  else
    echo "Credo: strict compliance verified"
  fi
else
  echo "Credo: strict compliance verified (zero issues)"
fi

# ─────────────────────────────────────────────────
# Phase 5: Quality DNA Regression Check
# ─────────────────────────────────────────────────
echo ""
echo "--- Phase 5: Quality DNA Regression Check ---"
REGRESSION_STATUS="pass"
REGRESSION_DETAILS=""
DEPLOY_HISTORY="${QUALITY_DNA_DIR:-.claude/quality-dna}/deployment-history.json"

if [ -f "$DEPLOY_HISTORY" ]; then
  LAST_SCORE=$(python3 -c "
import json
with open('$DEPLOY_HISTORY') as f:
    data = json.load(f)
deps = data.get('deployments', [])
print(deps[0]['quality_score'] if deps else 0)
" 2>/dev/null || echo "0")

  LAST_VIOLATIONS=$(python3 -c "
import json
with open('$DEPLOY_HISTORY') as f:
    data = json.load(f)
deps = data.get('deployments', [])
print(deps[0]['total_violations'] if deps else 0)
" 2>/dev/null || echo "0")

  echo "Last deployment: score $LAST_SCORE, violations $LAST_VIOLATIONS"
  echo "Current:         score $QUALITY_SCORE, violations $TOTAL_VIOLATIONS"

  if [ "$QUALITY_SCORE" -lt "$LAST_SCORE" ]; then
    REGRESSION_STATUS="fail"
    REGRESSION_DETAILS="Quality score regressed: $LAST_SCORE -> $QUALITY_SCORE"
    echo "REGRESSION DETECTED: $REGRESSION_DETAILS"
  elif [ "$TOTAL_VIOLATIONS" -gt "$LAST_VIOLATIONS" ]; then
    REGRESSION_STATUS="fail"
    REGRESSION_DETAILS="Violations increased: $LAST_VIOLATIONS -> $TOTAL_VIOLATIONS"
    echo "REGRESSION DETECTED: $REGRESSION_DETAILS"
  else
    echo "No regression detected (score maintained or improved)"
  fi
else
  echo "No deployment history found - skipping regression check"
fi

# ─────────────────────────────────────────────────
# Generate Evidence Artifact
# ─────────────────────────────────────────────────
echo ""
echo "--- Generating Evidence Artifact ---"

GATE_RESULT="pass"
GATE_REASON=""

if [ "$COMPILE_STATUS" = "fail" ]; then
  GATE_RESULT="fail"
  GATE_REASON="Compilation warnings or errors detected"
elif [ "$TOTAL_VIOLATIONS" -gt 0 ]; then
  GATE_RESULT="fail"
  GATE_REASON="Quality domain violations detected: ${FAILED_DOMAINS}"
elif [ "$QUALITY_SCORE" -lt "$QUALITY_SCORE_THRESHOLD" ]; then
  GATE_RESULT="fail"
  GATE_REASON="Quality score $QUALITY_SCORE below threshold $QUALITY_SCORE_THRESHOLD"
elif [ "$REGRESSION_STATUS" = "fail" ]; then
  GATE_RESULT="fail"
  GATE_REASON="Quality regression detected: ${REGRESSION_DETAILS}"
fi

cat > "$EVIDENCE_FILE" << EOF
{
  "gate": "nmnd-compliance",
  "version": "1.0.0",
  "doctrine": "no-mercy-no-doubts",
  "timestamp": "$TIMESTAMP",
  "pipeline_id": "${CI_PIPELINE_ID:-local}",
  "commit_sha": "${CI_COMMIT_SHA:-$(git rev-parse HEAD 2>/dev/null || echo 'unknown')}",
  "commit_short": "${CI_COMMIT_SHORT_SHA:-$(git rev-parse --short HEAD 2>/dev/null || echo 'unknown')}",
  "result": "$GATE_RESULT",
  "reason": "$GATE_REASON",
  "quality_score": $QUALITY_SCORE,
  "quality_threshold": $QUALITY_SCORE_THRESHOLD,
  "total_violations": $TOTAL_VIOLATIONS,
  "failed_domains": "${FAILED_DOMAINS:-none}",
  "compilation_status": "$COMPILE_STATUS",
  "credo_status": "$CREDO_STATUS",
  "regression_status": "$REGRESSION_STATUS",
  "regression_details": "$REGRESSION_DETAILS",
  "enforcement": "blocking"
}
EOF

echo "Evidence written to: $EVIDENCE_FILE"

# ─────────────────────────────────────────────────
# Final Decision
# ─────────────────────────────────────────────────
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

if [ "$GATE_RESULT" = "pass" ]; then
  echo "NMND COMPLIANCE: PASSED"
  echo "Quality Score: $QUALITY_SCORE / 100 (threshold: $QUALITY_SCORE_THRESHOLD)"
  echo "Violations: 0 across all domains"
  echo "DEPLOYMENT AUTHORIZED"
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  exit 0
else
  echo "NMND COMPLIANCE: FAILED - DEPLOYMENT BLOCKED"
  echo "Quality Score: $QUALITY_SCORE / 100 (threshold: $QUALITY_SCORE_THRESHOLD)"
  echo "Violations: $TOTAL_VIOLATIONS"
  echo "Failed Domains: ${FAILED_DOMAINS:-none}"
  echo "Reason: $GATE_REASON"
  echo ""
  echo "FIX REQUIRED: Eliminate all violations before deployment"
  echo "Run locally: mix quality.gates"
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  exit 1
fi
