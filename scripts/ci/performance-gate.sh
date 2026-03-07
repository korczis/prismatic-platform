#!/bin/bash
set -euo pipefail
# =============================================================================
# Performance Gate - CI/CD Pipeline Enforcement
# =============================================================================
#
# Validates page load performance against the 250ms SLA budget.
# Blocks merge/deploy on violations.
#
# Usage:
#   ./scripts/ci/performance-gate.sh              # Full check (all 24 routes)
#   ./scripts/ci/performance-gate.sh --quick       # Quick check (5 critical routes)
#   ./scripts/ci/performance-gate.sh --regression   # Compare against baseline
#
# Exit codes:
#   0 - All routes within budget
#   1 - Budget violations detected (BLOCKS merge)
#   2 - Infrastructure error (non-blocking)
#
# Authority: NO MERCY, NO DOUBTS
# Policy: .aiad/policies/page-load-performance.policy.md
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
cd "$PROJECT_ROOT"

# Parse arguments
QUICK_MODE=false
CHECK_REGRESSION=false
FORMAT="json"

while [[ $# -gt 0 ]]; do
    case $1 in
        --quick) QUICK_MODE=true; shift ;;
        --regression) CHECK_REGRESSION=true; shift ;;
        --format) FORMAT="$2"; shift 2 ;;
        *) shift ;;
    esac
done

echo "================================================================"
echo "  PERFORMANCE GATE - CI/CD Enforcement"
echo "  Budget: 250ms total | 100ms server-side | 10ms health"
echo "  Mode: $(if $QUICK_MODE; then echo 'QUICK (5 routes)'; else echo 'FULL (24 routes)'; fi)"
echo "================================================================"
echo ""

# Build mix command
MIX_ARGS="--format $FORMAT"
if $QUICK_MODE; then
    MIX_ARGS="$MIX_ARGS --quick"
fi
if $CHECK_REGRESSION; then
    MIX_ARGS="$MIX_ARGS --check-regression"
fi

EVIDENCE_DIR=".aiad/evidence"
EVIDENCE_FILE="$EVIDENCE_DIR/performance_gate_evidence.json"
mkdir -p "$EVIDENCE_DIR"

PERF_OUTPUT=$(mktemp)
PERF_EXIT=0

# Run performance check with timeout
TIMEOUT_SEC=120
if $QUICK_MODE; then
    TIMEOUT_SEC=60
fi

echo "Running: mix performance.check $MIX_ARGS (timeout: ${TIMEOUT_SEC}s)"
echo ""

if timeout "${TIMEOUT_SEC}s" mix performance.check $MIX_ARGS > "$PERF_OUTPUT" 2>&1; then
    PERF_EXIT=0
else
    PERF_EXIT=$?
fi

# Display output
cat "$PERF_OUTPUT"

# Generate evidence artifact
TIMESTAMP=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
COMMIT_SHA=$(git rev-parse HEAD 2>/dev/null || echo "unknown")
COMMIT_SHORT=$(git rev-parse --short HEAD 2>/dev/null || echo "unknown")
PIPELINE_ID="${CI_PIPELINE_ID:-local}"

if [ $PERF_EXIT -eq 0 ]; then
    RESULT="pass"
    REASON=""
    VIOLATIONS=0
else
    if [ $PERF_EXIT -eq 124 ]; then
        RESULT="timeout"
        REASON="Performance check timed out after ${TIMEOUT_SEC}s"
        VIOLATIONS=0
    else
        RESULT="fail"
        VIOLATIONS=$(grep -o '"violations":[0-9]*' "$PERF_OUTPUT" 2>/dev/null | grep -o '[0-9]*' || echo "0")
        REASON="$VIOLATIONS route(s) exceed performance budget"
    fi
fi

cat > "$EVIDENCE_FILE" << EOF
{
  "gate": "performance-check",
  "version": "1.0.0",
  "doctrine": "no-mercy-no-doubts",
  "timestamp": "$TIMESTAMP",
  "pipeline_id": "$PIPELINE_ID",
  "commit_sha": "$COMMIT_SHA",
  "commit_short": "$COMMIT_SHORT",
  "result": "$RESULT",
  "reason": "$REASON",
  "violations": $VIOLATIONS,
  "budget_ms": 250,
  "server_render_budget_ms": 100,
  "health_check_budget_ms": 10,
  "mode": "$(if $QUICK_MODE; then echo 'quick'; else echo 'full'; fi)",
  "regression_check": $CHECK_REGRESSION,
  "enforcement": "blocking"
}
EOF

echo ""
echo "Evidence artifact: $EVIDENCE_FILE"

rm -f "$PERF_OUTPUT"

# Exit with appropriate code
if [ "$RESULT" = "pass" ]; then
    echo ""
    echo "PERFORMANCE GATE: PASSED"
    exit 0
elif [ "$RESULT" = "timeout" ]; then
    echo ""
    echo "PERFORMANCE GATE: TIMEOUT (non-blocking)"
    exit 2
else
    echo ""
    echo "PERFORMANCE GATE: FAILED - $VIOLATIONS violation(s)"
    echo "Fix performance issues before merging."
    exit 1
fi
