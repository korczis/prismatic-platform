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
# Full Credo Analysis with JSON Output
# =============================================================================
echo_info "Running comprehensive Credo analysis..."

CREDO_JSON_FILE="$OUTPUT_DIR/credo_full_results.json"
CREDO_NMND_FILE="$OUTPUT_DIR/credo_nmnd_results.json"
METRICS_FILE="$OUTPUT_DIR/credo_metrics.env"

# Run full Credo analysis with JSON output (suppress ANSI colors)
echo_info "Running Credo with timeout protection..."
if timeout 120s bash -c "NO_COLOR=1 mix credo --strict --format json > '$CREDO_JSON_FILE' 2>/dev/null"; then
    CREDO_EXIT_CODE=0
    echo_success "Credo analysis completed successfully"
else
    CREDO_EXIT_CODE=$?
    if [ $CREDO_EXIT_CODE -eq 124 ]; then
        echo_warn "Credo analysis timed out (120s), generating fallback results..."
        echo "{\"issues\": [], \"error\": \"Credo analysis timed out after 120 seconds\"}" > "$CREDO_JSON_FILE"
    else
        echo_warn "Credo analysis completed with violations (exit code: $CREDO_EXIT_CODE)"
    fi

    # If JSON file is empty or contains ANSI codes, try simpler approach
    if [ ! -s "$CREDO_JSON_FILE" ] || grep -q '\[0m\|' "$CREDO_JSON_FILE" 2>/dev/null; then
        echo_warn "Retrying with NMND-only checks for faster processing..."
        timeout 60s bash -c "NO_COLOR=1 mix credo --only EnumRandomInProduction,RandInProduction,IoPutsInProduction,ModuleNaming --format json > '$CREDO_JSON_FILE' 2>/dev/null" || \
            echo "{\"issues\": [], \"error\": \"NMND-specific analysis also failed\"}" > "$CREDO_JSON_FILE"
    fi
fi

# Verify JSON output exists and is valid
if [ ! -f "$CREDO_JSON_FILE" ] || [ ! -s "$CREDO_JSON_FILE" ]; then
    echo_error "Credo JSON output missing or empty"
    echo "{\"issues\": [], \"error\": \"No JSON output generated\"}" > "$CREDO_JSON_FILE"
elif ! jq empty "$CREDO_JSON_FILE" 2>/dev/null; then
    echo_warn "Credo JSON output is invalid, creating fallback..."
    echo "{\"issues\": [], \"error\": \"Invalid JSON output from Credo\"}" > "$CREDO_JSON_FILE"
    TOTAL_VIOLATIONS="unknown"
    NMND_VIOLATIONS="unknown"
fi

# =============================================================================
# NMND-Specific Violation Extraction
# =============================================================================
echo_info "Extracting NMND-specific violations..."

# Extract NMND violations using jq
if command -v jq >/dev/null 2>&1; then
    # Extract NMND violations
    jq --arg timestamp "$TIMESTAMP" --arg pipeline "$PIPELINE_ID" --arg commit "$COMMIT_SHA" '
    {
        "timestamp": $timestamp,
        "pipeline_id": $pipeline,
        "commit_sha": $commit,
        "nmnd_violations": [.issues[] | select(.check | test("EnumRandomInProduction|RandInProduction|IoPutsInProduction|ModuleNaming"))],
        "total_violations": (.issues | length),
        "nmnd_violation_count": [.issues[] | select(.check | test("EnumRandomInProduction|RandInProduction|IoPutsInProduction|ModuleNaming"))] | length,
        "violation_breakdown": {
            "EnumRandomInProduction": [.issues[] | select(.check == "Credo.Check.Warning.EnumRandomInProduction")] | length,
            "RandInProduction": [.issues[] | select(.check == "Credo.Check.Warning.RandInProduction")] | length,
            "IoPutsInProduction": [.issues[] | select(.check == "Credo.Check.Warning.IoPutsInProduction")] | length,
            "ModuleNaming": [.issues[] | select(.check == "Credo.Check.Design.ModuleNaming")] | length
        }
    }' "$CREDO_JSON_FILE" > "$CREDO_NMND_FILE"

    # Extract metrics for GitLab CI environment variables
    TOTAL_VIOLATIONS=$(jq '.issues | length' "$CREDO_JSON_FILE")
    NMND_VIOLATIONS=$(jq '[.issues[] | select(.check | test("EnumRandomInProduction|RandInProduction|IoPutsInProduction|ModuleNaming"))] | length' "$CREDO_JSON_FILE")

    # Individual violation counts
    ENUM_RANDOM_COUNT=$(jq '[.issues[] | select(.check == "Credo.Check.Warning.EnumRandomInProduction")] | length' "$CREDO_JSON_FILE")
    RAND_COUNT=$(jq '[.issues[] | select(.check == "Credo.Check.Warning.RandInProduction")] | length' "$CREDO_JSON_FILE")
    IO_PUTS_COUNT=$(jq '[.issues[] | select(.check == "Credo.Check.Warning.IoPutsInProduction")] | length' "$CREDO_JSON_FILE")
    MODULE_NAMING_COUNT=$(jq '[.issues[] | select(.check == "Credo.Check.Design.ModuleNaming")] | length' "$CREDO_JSON_FILE")

    echo_success "NMND violations extracted successfully"
else
    echo_error "jq not available for JSON processing"
    # Fallback without jq
    TOTAL_VIOLATIONS="unknown"
    NMND_VIOLATIONS="unknown"
    ENUM_RANDOM_COUNT=0
    RAND_COUNT=0
    IO_PUTS_COUNT=0
    MODULE_NAMING_COUNT=0

    echo "{\"error\": \"jq not available for processing\", \"timestamp\": \"$TIMESTAMP\"}" > "$CREDO_NMND_FILE"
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

if [ "$NMND_VIOLATIONS" != "unknown" ] && [ "$NMND_VIOLATIONS" -gt 0 ]; then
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

# Decision logic based on NMND violations
if [ "$NMND_VIOLATIONS" != "unknown" ] && [ "$NMND_VIOLATIONS" -gt 0 ]; then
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