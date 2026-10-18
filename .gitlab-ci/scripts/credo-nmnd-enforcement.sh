#!/bin/bash
# =============================================================================
# Unified Credo+NMND Enforcement for CI/CD
# =============================================================================
# Purpose: Comprehensive Credo analysis with NMND-specific violation detection
# Authority: ARCHER SUPREME + NO MERCY NO DOUBTS
# Target: CI/CD pipeline integration with JSON artifacts and metrics
# =============================================================================

set -euo pipefail

# Colors and utilities
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; BLUE='\033[0;34m'; NC='\033[0m'
echo_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
echo_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
echo_warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
echo_error() { echo -e "${RED}[ERROR]${NC} $1"; }

# Configuration
MODE="${1:-full}"
OUTPUT_DIR="${2:-.aiad/credo}"
PIPELINE_ID="${CI_PIPELINE_ID:-local}"
COMMIT_SHA="${CI_COMMIT_SHORT_SHA:-local}"
TIMESTAMP=$(date -u +%Y-%m-%dT%H:%M:%SZ)

echo_info "=== UNIFIED CREDO+NMND ENFORCEMENT ==="
echo_info "Mode: $MODE | Output: $OUTPUT_DIR"
echo_info "Pipeline: $PIPELINE_ID | Commit: $COMMIT_SHA"
echo ""

START_TIME=$(date +%s)

# Create output directory
mkdir -p "$OUTPUT_DIR"

# =============================================================================
# NMND Check Definitions
# =============================================================================
NMND_CHECKS=(
    "EnumRandomInProduction"
    "RandInProduction"
    "IoPutsInProduction"
    "ModuleNaming"
)

# =============================================================================
# Credo Analysis with JSON Output
# =============================================================================
# The enforcement decision rests on the four NMND checks. The full --strict run only adds
# the total count to the metrics, so when it cannot finish in its budget the NMND checks
# run alone; when neither finishes, the gate has no verdict and says so instead of
# reporting zero violations (a timeout used to read as "no issues").
echo_info "Running comprehensive Credo analysis..."

CREDO_JSON_FILE="$OUTPUT_DIR/credo_full_results.json"
CREDO_NMND_FILE="$OUTPUT_DIR/credo_nmnd_results.json"
METRICS_FILE="$OUTPUT_DIR/credo_metrics.env"
NMND_ONLY="EnumRandomInProduction,RandInProduction,IoPutsInProduction,ModuleNaming"
FULL_TIMEOUT="${CREDO_TIMEOUT_SECONDS:-420}"
NMND_TIMEOUT="${CREDO_NMND_TIMEOUT_SECONDS:-180}"
KILL_AFTER="${CREDO_KILL_AFTER_SECONDS:-15}"

# run_credo <outfile> <timeout-seconds> <credo args...>
# Writes <outfile> only when Credo produced a JSON report with an issues list; returns 0
# then, 124 on timeout, otherwise 1. Credo exits non-zero when it finds issues, so the
# exit code alone says nothing about whether the report is usable.
run_credo() {
    local out="$1" limit="$2" raw rc=0
    shift 2
    # The report goes to a file of this call alone: a BEAM still shutting down after the
    # timeout signal ("SIGTERM received") can never write into the file that is read.
    raw="$(mktemp)"
    NO_COLOR=1 timeout --kill-after="${KILL_AFTER}s" "${limit}s" mix credo "$@" --format json \
        > "$raw" 2>/dev/null || rc=$?
    # Compilation or notices can precede the report; it starts at the first line "{".
    sed -n '/^{/,$p' "$raw" > "$raw.json"
    rm -f "$raw"
    if [ "$rc" -eq 124 ] || [ "$rc" -eq 137 ]; then
        rm -f "$raw.json"
        return 124
    fi
    if jq -e '.issues | type == "array"' "$raw.json" > /dev/null 2>&1; then
        mv "$raw.json" "$out"
        return 0
    fi
    rm -f "$raw.json"
    return 1
}

VERDICT_KNOWN=true
TOTAL_KNOWN=true
CREDO_EXIT_CODE=0
echo_info "Running Credo --strict (budget ${FULL_TIMEOUT}s)..."
run_credo "$CREDO_JSON_FILE" "$FULL_TIMEOUT" --strict || CREDO_EXIT_CODE=$?
if [ "$CREDO_EXIT_CODE" -eq 0 ]; then
    echo_success "Credo analysis completed"
else
    TOTAL_KNOWN=false
    if [ "$CREDO_EXIT_CODE" -eq 124 ]; then
        echo_warn "Credo --strict did not finish in ${FULL_TIMEOUT}s; running the NMND checks alone"
    else
        echo_warn "Credo --strict produced no usable report; running the NMND checks alone"
    fi
    NMND_EXIT=0
    run_credo "$CREDO_JSON_FILE" "$NMND_TIMEOUT" --strict --only "$NMND_ONLY" || NMND_EXIT=$?
    if [ "$NMND_EXIT" -ne 0 ]; then
        VERDICT_KNOWN=false
        CREDO_EXIT_CODE=$NMND_EXIT
        echo_error "The NMND checks produced no usable report either (exit $NMND_EXIT)"
        echo '{"issues": [], "error": "Credo produced no usable report; no verdict"}' \
            > "$CREDO_JSON_FILE"
    fi
fi

# =============================================================================
# NMND-Specific Violation Extraction
# =============================================================================
echo_info "Extracting NMND-specific violations..."

if ! command -v jq >/dev/null 2>&1; then
    echo_error "jq not available for JSON processing"
    VERDICT_KNOWN=false
    TOTAL_KNOWN=false
fi

# Unknown counts are JSON null, so the evidence file stays valid JSON.
TOTAL_VIOLATIONS=null
NMND_VIOLATIONS=null
ENUM_RANDOM_COUNT=null
RAND_COUNT=null
IO_PUTS_COUNT=null
MODULE_NAMING_COUNT=null

if [ "$VERDICT_KNOWN" = true ]; then
    NMND_FILTER='[.issues[] | select(.check | test("EnumRandomInProduction|RandInProduction|IoPutsInProduction|ModuleNaming"))]'
    NMND_VIOLATIONS=$(jq "$NMND_FILTER | length" "$CREDO_JSON_FILE")
    ENUM_RANDOM_COUNT=$(jq '[.issues[] | select(.check == "Credo.Check.Warning.EnumRandomInProduction")] | length' "$CREDO_JSON_FILE")
    RAND_COUNT=$(jq '[.issues[] | select(.check == "Credo.Check.Warning.RandInProduction")] | length' "$CREDO_JSON_FILE")
    IO_PUTS_COUNT=$(jq '[.issues[] | select(.check == "Credo.Check.Warning.IoPutsInProduction")] | length' "$CREDO_JSON_FILE")
    MODULE_NAMING_COUNT=$(jq '[.issues[] | select(.check == "Credo.Check.Design.ModuleNaming")] | length' "$CREDO_JSON_FILE")
    if [ "$TOTAL_KNOWN" = true ]; then
        TOTAL_VIOLATIONS=$(jq '.issues | length' "$CREDO_JSON_FILE")
    fi
    jq --arg timestamp "$TIMESTAMP" --arg pipeline "$PIPELINE_ID" --arg commit "$COMMIT_SHA" \
        --argjson total "$TOTAL_VIOLATIONS" "
    {
        \"timestamp\": \$timestamp,
        \"pipeline_id\": \$pipeline,
        \"commit_sha\": \$commit,
        \"nmnd_violations\": $NMND_FILTER,
        \"total_violations\": \$total,
        \"nmnd_violation_count\": ($NMND_FILTER | length),
        \"violation_breakdown\": {
            \"EnumRandomInProduction\": $ENUM_RANDOM_COUNT,
            \"RandInProduction\": $RAND_COUNT,
            \"IoPutsInProduction\": $IO_PUTS_COUNT,
            \"ModuleNaming\": $MODULE_NAMING_COUNT
        }
    }" "$CREDO_JSON_FILE" > "$CREDO_NMND_FILE"
    echo_success "NMND violations extracted successfully"
else
    printf '{"error": "no verdict: Credo produced no usable report", "timestamp": "%s"}\n' \
        "$TIMESTAMP" > "$CREDO_NMND_FILE"
fi

# =============================================================================
# Environment Variables for GitLab CI
# =============================================================================
echo_info "Generating metrics and environment variables..."

cat > "$METRICS_FILE" << EOF
CREDO_TOTAL_VIOLATIONS=$TOTAL_VIOLATIONS
CREDO_NMND_VIOLATIONS=$NMND_VIOLATIONS
CREDO_ENUM_RANDOM_COUNT=$ENUM_RANDOM_COUNT
CREDO_RAND_COUNT=$RAND_COUNT
CREDO_IO_PUTS_COUNT=$IO_PUTS_COUNT
CREDO_MODULE_NAMING_COUNT=$MODULE_NAMING_COUNT
CREDO_EXIT_CODE=$CREDO_EXIT_CODE
CREDO_TIMESTAMP=$TIMESTAMP
EOF

echo_success "Metrics generated: $METRICS_FILE"

# =============================================================================
# Analysis and Reporting
# =============================================================================
echo ""
echo_info "=== CREDO+NMND ANALYSIS RESULTS ==="

echo_info "📊 Overall Statistics:"
echo_info "  Total Credo violations: $TOTAL_VIOLATIONS"
echo_info "  NMND violations: $NMND_VIOLATIONS"
echo_info "  Credo exit code: $CREDO_EXIT_CODE"

if [ "$NMND_VIOLATIONS" != "null" ] && [ "$NMND_VIOLATIONS" -gt 0 ]; then
    echo ""
    echo_warn "🏹 NMND Violation Breakdown:"
    echo_warn "  Enum.random in production: $ENUM_RANDOM_COUNT"
    echo_warn "  :rand calls in production: $RAND_COUNT"
    echo_warn "  IO.puts in production: $IO_PUTS_COUNT"
    echo_warn "  Module naming violations: $MODULE_NAMING_COUNT"
fi

# =============================================================================
# NMND Enforcement Decision
# =============================================================================
echo ""
echo_info "=== NMND ENFORCEMENT DECISION ==="

# Decision logic based on NMND violations. No verdict is a failure of the gate, never a pass.
if [ "$VERDICT_KNOWN" != true ]; then
    echo_error "❌ NMND COMPLIANCE: NO VERDICT"
    echo_error "   Credo did not produce a usable report within its budget"
    echo_error "   (CREDO_TIMEOUT_SECONDS=${FULL_TIMEOUT}, CREDO_NMND_TIMEOUT_SECONDS=${NMND_TIMEOUT})"
    ENFORCEMENT_STATUS="NO_VERDICT"
    ENFORCEMENT_EXIT_CODE=1
elif [ "$NMND_VIOLATIONS" -gt 0 ]; then
    echo_error "❌ NMND COMPLIANCE: FAILED"
    echo_error "   $NMND_VIOLATIONS NMND violations detected"
    echo_error "   Run: mix credo --strict --only EnumRandomInProduction,RandInProduction,IoPutsInProduction,ModuleNaming"
    echo ""
    echo_error "💡 Fix violations:"
    [ "$ENUM_RANDOM_COUNT" -gt 0 ] && echo_error "   Enum.random -> use hash-based deterministic selection"
    [ "$RAND_COUNT" -gt 0 ] && echo_error "   :rand.uniform -> use seeded generator or deterministic logic"
    [ "$IO_PUTS_COUNT" -gt 0 ] && echo_error "   IO.puts -> remove debug prints from production code"
    [ "$MODULE_NAMING_COUNT" -gt 0 ] && echo_error "   ModuleNaming -> rename using domain-specific terminology"

    ENFORCEMENT_STATUS="FAILED"
    ENFORCEMENT_EXIT_CODE=1
else
    echo_success "✅ NMND COMPLIANCE: PASSED"
    echo_success "   No NMND violations detected"
    ENFORCEMENT_STATUS="PASSED"
    ENFORCEMENT_EXIT_CODE=0
fi

# =============================================================================
# Evidence Generation
# =============================================================================
echo_info "Generating enforcement evidence..."

EVIDENCE_FILE="$OUTPUT_DIR/nmnd_enforcement_evidence.json"
cat > "$EVIDENCE_FILE" << EOF
{
    "version": "1.0.0",
    "enforcement": "unified_credo_nmnd",
    "pipeline_id": "$PIPELINE_ID",
    "commit_sha": "$COMMIT_SHA",
    "timestamp": "$TIMESTAMP",
    "duration_seconds": $(($(date +%s) - START_TIME)),
    "status": "$ENFORCEMENT_STATUS",
    "credo": {
        "exit_code": $CREDO_EXIT_CODE,
        "total_violations": $TOTAL_VIOLATIONS,
        "json_output": "$CREDO_JSON_FILE"
    },
    "nmnd": {
        "total_violations": $NMND_VIOLATIONS,
        "breakdown": {
            "enum_random": $ENUM_RANDOM_COUNT,
            "rand_calls": $RAND_COUNT,
            "io_puts": $IO_PUTS_COUNT,
            "module_naming": $MODULE_NAMING_COUNT
        },
        "json_output": "$CREDO_NMND_FILE"
    },
    "artifacts": [
        "$CREDO_JSON_FILE",
        "$CREDO_NMND_FILE",
        "$METRICS_FILE",
        "$EVIDENCE_FILE"
    ]
}
EOF

echo_success "Evidence generated: $EVIDENCE_FILE"

# =============================================================================
# Final Summary
# =============================================================================
TOTAL_TIME=$(($(date +%s) - START_TIME))

echo ""
echo_success "=== UNIFIED CREDO+NMND ENFORCEMENT COMPLETE ==="
echo_success "Duration: ${TOTAL_TIME}s"
echo_success "Status: $ENFORCEMENT_STATUS"
echo_success "Artifacts: $OUTPUT_DIR/"
echo_success "Pipeline: $PIPELINE_ID"
echo ""

# Exit with appropriate code
if [ "$MODE" = "enforce" ] || [ "$MODE" = "strict" ]; then
    echo_info "ENFORCEMENT MODE: Exiting with NMND compliance status"
    exit $ENFORCEMENT_EXIT_CODE
else
    echo_info "ANALYSIS MODE: Always exit success for artifact collection"
    exit 0
fi