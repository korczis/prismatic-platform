#!/usr/bin/env bash
# ==============================================================================
# AI Drift Mega Validation Harness
# ==============================================================================
# Version: 1.0.0
# Mission: Enterprise-Grade AI Drift Engine Validation (10k+ cases)
# Authority: ARCHER SUPREME - COSMIC CLEARANCE
#
# This script executes comprehensive validation of the AI Drift engine:
# - Determinism verification (same input → same output)
# - Consistency checks (p_value < alpha ⟷ drift detected)
# - Calibration metrics (FPR/FNR/TPR across profiles)
# - Performance benchmarking (latency P50/P95)
# - Robustness testing (edge cases, degenerate baselines)
# ==============================================================================

set -euo pipefail

# ==============================================================================
# CONFIGURATION
# ==============================================================================
readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly PROJECT_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
readonly AI_DRIFT_PORT=4003
readonly BASE_URL="http://localhost:${AI_DRIFT_PORT}"

# Colors
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly BLUE='\033[0;34m'
readonly CYAN='\033[0;36m'
readonly NC='\033[0m'

# Default parameters
CASES_FILE="${PROJECT_ROOT}/artifacts/ai_drift_cases.jsonl"
OUTPUT_DIR="${PROJECT_ROOT}/artifacts"
SAMPLE_DETERMINISM=0.01  # Sample 1% for determinism checks
CONCURRENCY=1
LIMIT=0  # 0 = no limit
LATENCY_ONLY=false
PROFILE="balanced"  # balanced, strict, lenient

# ==============================================================================
# LOGGING FUNCTIONS
# ==============================================================================
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1" >&2
}

log_section() {
    echo
    echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${CYAN}$1${NC}"
    echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
}

# ==============================================================================
# UTILITY FUNCTIONS
# ==============================================================================
check_server() {
    if ! curl -s --max-time 2 "${BASE_URL}/health" > /dev/null 2>&1; then
        log_error "AI Drift server not responding at ${BASE_URL}"
        log_error "Please start the server using:"
        log_error "  ${PROJECT_ROOT}/ai_drift_standalone/scripts/start_ai_drift_server.sh"
        exit 1
    fi
    log_success "AI Drift server is responding at ${BASE_URL}"
}

ensure_directories() {
    mkdir -p "${OUTPUT_DIR}"
    mkdir -p "${OUTPUT_DIR}/ai_drift_failures/json"
    mkdir -p "${OUTPUT_DIR}/ai_drift_failures/logs"
    mkdir -p "${OUTPUT_DIR}/ai_drift_validation"
}

# ==============================================================================
# VALIDATION FUNCTIONS
# ==============================================================================

# Convert case data to AI Drift API format
convert_to_api_payload() {
    local case_json="$1"
    local profile="${2:-balanced}"

    # Extract case data
    local case_id=$(echo "${case_json}" | jq -r '.case_id')
    local tenant_id=$(echo "${case_json}" | jq -r '.tenant_id')
    local system_id=$(echo "${case_json}" | jq -r '.system_id')

    # Extract baseline and test samples
    local baseline_samples=$(echo "${case_json}" | jq -c '.baseline.samples // []')
    local test_samples=$(echo "${case_json}" | jq -c '.test.samples // []')

    # Build stateless detection request
    cat <<EOF
{
  "baseline_values": ${baseline_samples},
  "current_values": ${test_samples},
  "config": {
    "profile": "${profile}",
    "significance_level": 0.05,
    "min_samples": 10
  },
  "metadata": {
    "case_id": "${case_id}",
    "tenant_id": "${tenant_id}",
    "system_id": "${system_id}"
  }
}
EOF
}

# Test determinism - same request twice should yield same result
test_determinism() {
    local case_json="$1"
    local case_id=$(echo "${case_json}" | jq -r '.case_id')

    log_info "Testing determinism for case: ${case_id}"

    local payload=$(convert_to_api_payload "${case_json}" "${PROFILE}")

    # First request
    local response1=$(curl -s --max-time 5 -X POST "${BASE_URL}/api/v1/drift/detect" \
        -H "Content-Type: application/json" \
        -d "${payload}" 2>/dev/null || echo '{"error": "timeout"}')

    # Second request (identical)
    local response2=$(curl -s --max-time 5 -X POST "${BASE_URL}/api/v1/drift/detect" \
        -H "Content-Type: application/json" \
        -d "${payload}" 2>/dev/null || echo '{"error": "timeout"}')

    # Compare responses (normalize by sorting JSON keys)
    local normalized1=$(echo "${response1}" | jq -S '.' 2>/dev/null || echo "${response1}")
    local normalized2=$(echo "${response2}" | jq -S '.' 2>/dev/null || echo "${response2}")

    if [[ "${normalized1}" == "${normalized2}" ]]; then
        echo "PASS"
        return 0
    else
        log_error "Determinism failure for ${case_id}"
        echo "${response1}" > "${OUTPUT_DIR}/ai_drift_failures/json/${case_id}_resp1.json"
        echo "${response2}" > "${OUTPUT_DIR}/ai_drift_failures/json/${case_id}_resp2.json"
        echo "FAIL"
        return 1
    fi
}

# Validate single case
validate_case() {
    local case_json="$1"
    local case_id=$(echo "${case_json}" | jq -r '.case_id')
    local case_type=$(echo "${case_json}" | jq -r '.case_type')
    local expected_drift=$(echo "${case_json}" | jq -r '.expected.drift')

    # Convert to API payload
    local payload=$(convert_to_api_payload "${case_json}" "${PROFILE}")

    # Call API with portable millisecond timing
    local start_ms=$(python3 -c 'import time; print(int(time.time() * 1000))')
    local response=$(curl -s --max-time 5 -X POST "${BASE_URL}/api/v1/drift/detect" \
        -H "Content-Type: application/json" \
        -d "${payload}" 2>/dev/null || echo '{"error": "timeout"}')
    local end_ms=$(python3 -c 'import time; print(int(time.time() * 1000))')
    local latency=$((end_ms - start_ms))

    # Parse response
    local drift_detected=$(echo "${response}" | jq -r '.detected // false')
    local confidence=$(echo "${response}" | jq -r '.confidence // 0')
    local p_value=$(echo "${response}" | jq -r '.details.metrics.ks_test.p_value // 1.0')
    local error=$(echo "${response}" | jq -r '.error // null')

    # Determine result
    local result="PASS"
    local failure_reason=""

    # Check for errors
    if [[ "${error}" != "null" ]]; then
        result="ERROR"
        failure_reason="${error}"
    # Check consistency: p_value < alpha (0.05) should mean drift detected
    elif [[ $(echo "${p_value} < 0.05" | bc -l 2>/dev/null || echo 0) -eq 1 ]]; then
        if [[ "${drift_detected}" != "true" ]]; then
            result="CONTRADICTION"
            failure_reason="p_value<alpha but drift=false"
        fi
    # Check expectation match
    elif [[ "${expected_drift}" == "true" && "${drift_detected}" != "true" ]]; then
        result="FALSE_NEGATIVE"
        failure_reason="Expected drift but not detected"
    elif [[ "${expected_drift}" == "false" && "${drift_detected}" == "true" ]]; then
        result="FALSE_POSITIVE"
        failure_reason="No drift expected but detected"
    fi

    # Save failure details
    if [[ "${result}" != "PASS" && "${result}" != "FALSE_NEGATIVE" ]]; then
        echo "${payload}" > "${OUTPUT_DIR}/ai_drift_failures/json/${case_id}_request.json"
        echo "${response}" > "${OUTPUT_DIR}/ai_drift_failures/json/${case_id}_response.json"
    fi

    # Output CSV line
    echo "${case_id},${case_type},${expected_drift},${drift_detected},${confidence},${p_value},${latency},${result},${failure_reason}"
}

# ==============================================================================
# MAIN VALIDATION RUNNER
# ==============================================================================
run_validation() {
    log_section "AI DRIFT MEGA VALIDATION HARNESS"

    # Check prerequisites
    check_server
    ensure_directories

    if [[ ! -f "${CASES_FILE}" ]]; then
        log_error "Cases file not found: ${CASES_FILE}"
        log_info "Generate cases first with:"
        log_info "  python3 scripts/ai_drift/generate_cases.py --n 10000"
        exit 1
    fi

    local total_cases=$(wc -l < "${CASES_FILE}" | tr -d ' ')
    log_info "Found ${total_cases} test cases in ${CASES_FILE}"

    # Apply limit if specified
    local cases_to_process=${total_cases}
    if [[ ${LIMIT} -gt 0 && ${LIMIT} -lt ${total_cases} ]]; then
        cases_to_process=${LIMIT}
        log_info "Processing limited to ${LIMIT} cases"
    fi

    # Initialize metrics
    local metrics_file="${OUTPUT_DIR}/ai_drift_validation_metrics.csv"
    echo "case_id,case_type,expected_drift,detected_drift,confidence,p_value,latency_ms,result,failure_reason" > "${metrics_file}"

    # Determinism testing (sample)
    if [[ "${LATENCY_ONLY}" != "true" ]]; then
        log_section "PHASE 1: DETERMINISM TESTING"

        local determinism_sample=$(echo "${cases_to_process} * ${SAMPLE_DETERMINISM}" | bc | cut -d. -f1)
        determinism_sample=$((determinism_sample < 1 ? 1 : determinism_sample))
        determinism_sample=$((determinism_sample > 100 ? 100 : determinism_sample))

        log_info "Testing determinism on ${determinism_sample} cases..."

        local determinism_pass=0
        local determinism_fail=0

        # Sample random cases for determinism testing
        shuf -n "${determinism_sample}" "${CASES_FILE}" | while IFS= read -r line; do
            if result=$(test_determinism "${line}"); then
                if [[ "${result}" == "PASS" ]]; then
                    determinism_pass=$((determinism_pass + 1))
                else
                    determinism_fail=$((determinism_fail + 1))
                fi
            fi
        done

        log_success "Determinism: PASS=${determinism_pass} FAIL=${determinism_fail}"

        if [[ ${determinism_fail} -gt 0 ]]; then
            log_error "CRITICAL: Non-deterministic behavior detected!"
            log_error "Check ${OUTPUT_DIR}/ai_drift_failures/json/ for details"
            # Don't exit - continue with validation
        fi
    fi

    # Main validation loop
    log_section "PHASE 2: VALIDATION TESTING"

    local processed=0
    local pass_count=0
    local fail_count=0
    local error_count=0
    local fp_count=0
    local fn_count=0
    local contradiction_count=0

    # Process cases (with optional concurrency)
    if [[ ${CONCURRENCY} -gt 1 ]]; then
        log_info "Processing ${cases_to_process} cases with concurrency=${CONCURRENCY}..."

        # Use xargs for parallel processing
        head -n "${cases_to_process}" "${CASES_FILE}" | \
        xargs -P "${CONCURRENCY}" -I {} bash -c "
            source ${BASH_SOURCE[0]}
            validate_case '{}'
        " >> "${metrics_file}"
    else
        log_info "Processing ${cases_to_process} cases sequentially..."

        while IFS= read -r line && [[ ${processed} -lt ${cases_to_process} ]]; do
            result_line=$(validate_case "${line}")
            echo "${result_line}" >> "${metrics_file}"

            # Parse result for counting
            result=$(echo "${result_line}" | cut -d',' -f8)
            case "${result}" in
                PASS) pass_count=$((pass_count + 1)) ;;
                FALSE_POSITIVE) fp_count=$((fp_count + 1)) ;;
                FALSE_NEGATIVE) fn_count=$((fn_count + 1)) ;;
                CONTRADICTION) contradiction_count=$((contradiction_count + 1)) ;;
                ERROR) error_count=$((error_count + 1)) ;;
                *) fail_count=$((fail_count + 1)) ;;
            esac

            processed=$((processed + 1))

            # Progress indicator
            if [[ $((processed % 100)) -eq 0 ]]; then
                log_info "Processed ${processed}/${cases_to_process} cases..."
            fi
        done < "${CASES_FILE}"
    fi

    # Calculate metrics from CSV
    log_section "PHASE 3: METRICS CALCULATION"

    # Count results
    pass_count=$(grep -c ',PASS,' "${metrics_file}" || echo 0)
    fp_count=$(grep -c ',FALSE_POSITIVE,' "${metrics_file}" || echo 0)
    fn_count=$(grep -c ',FALSE_NEGATIVE,' "${metrics_file}" || echo 0)
    contradiction_count=$(grep -c ',CONTRADICTION,' "${metrics_file}" || echo 0)
    error_count=$(grep -c ',ERROR,' "${metrics_file}" || echo 0)

    # Calculate rates by case type
    local no_drift_total=$(grep ',NO_DRIFT,' "${metrics_file}" | wc -l)
    local no_drift_fp=$(grep ',NO_DRIFT,' "${metrics_file}" | grep ',FALSE_POSITIVE,' | wc -l)
    local fpr=0
    if [[ ${no_drift_total} -gt 0 ]]; then
        fpr=$(echo "scale=4; ${no_drift_fp} / ${no_drift_total}" | bc)
    fi

    local mean_shift_total=$(grep ',MEAN_SHIFT,' "${metrics_file}" | wc -l)
    local mean_shift_tp=$(grep ',MEAN_SHIFT,' "${metrics_file}" | grep ',PASS,' | wc -l)
    local mean_shift_tpr=0
    if [[ ${mean_shift_total} -gt 0 ]]; then
        mean_shift_tpr=$(echo "scale=4; ${mean_shift_tp} / ${mean_shift_total}" | bc)
    fi

    local var_shift_total=$(grep ',VAR_SHIFT,' "${metrics_file}" | wc -l)
    local var_shift_tp=$(grep ',VAR_SHIFT,' "${metrics_file}" | grep ',PASS,' | wc -l)
    local var_shift_tpr=0
    if [[ ${var_shift_total} -gt 0 ]]; then
        var_shift_tpr=$(echo "scale=4; ${var_shift_tp} / ${var_shift_total}" | bc)
    fi

    # Calculate latency percentiles
    local latencies=$(cut -d',' -f7 "${metrics_file}" | tail -n +2 | sort -n)
    local latency_count=$(echo "${latencies}" | wc -l)
    local p50_idx=$((latency_count * 50 / 100))
    local p95_idx=$((latency_count * 95 / 100))
    local p50_latency=$(echo "${latencies}" | sed -n "${p50_idx}p")
    local p95_latency=$(echo "${latencies}" | sed -n "${p95_idx}p")

    # Generate report
    log_section "GENERATING FINAL REPORT"

    local report_file="${OUTPUT_DIR}/ai_drift_validation_report.md"

    cat > "${report_file}" << EOF
# AI Drift Engine Validation Report

**Generated**: $(date '+%Y-%m-%d %H:%M:%S %Z')
**Profile**: ${PROFILE}
**Cases Processed**: ${cases_to_process}

## Executive Summary

### Overall Results
- **PASS**: ${pass_count}
- **FALSE POSITIVE**: ${fp_count}
- **FALSE NEGATIVE**: ${fn_count}
- **CONTRADICTION**: ${contradiction_count}
- **ERROR**: ${error_count}

### Critical Metrics
- **False Positive Rate (NO_DRIFT)**: ${fpr} (${no_drift_fp}/${no_drift_total})
- **True Positive Rate (MEAN_SHIFT)**: ${mean_shift_tpr} (${mean_shift_tp}/${mean_shift_total})
- **True Positive Rate (VAR_SHIFT)**: ${var_shift_tpr} (${var_shift_tp}/${var_shift_total})

### Performance Metrics
- **P50 Latency**: ${p50_latency}ms
- **P95 Latency**: ${p95_latency}ms

## Hard Stop Conditions

| Condition | Status | Details |
|-----------|--------|---------|
| Contradictions (p<α but drift=false) | $([ ${contradiction_count} -eq 0 ] && echo "✅ PASS" || echo "❌ FAIL") | ${contradiction_count} cases |
| FPR > 1% (balanced profile) | $([ $(echo "${fpr} > 0.01" | bc -l) -eq 0 ] && echo "✅ PASS" || echo "❌ FAIL") | FPR = ${fpr} |
| Non-determinism | $([ ${determinism_fail:-0} -eq 0 ] && echo "✅ PASS" || echo "❌ FAIL") | ${determinism_fail:-0} failures |
| Crashes/Timeouts | $([ ${error_count} -eq 0 ] && echo "✅ PASS" || echo "⚠️ WARNING") | ${error_count} errors |

## Detailed Breakdown

### By Case Type

| Type | Total | Pass | FP | FN | Error | Success Rate |
|------|-------|------|----|----|-------|--------------|
| NO_DRIFT | ${no_drift_total} | $(grep ',NO_DRIFT,' "${metrics_file}" | grep ',PASS,' | wc -l) | ${no_drift_fp} | - | $(grep ',NO_DRIFT,' "${metrics_file}" | grep ',ERROR,' | wc -l) | $(echo "scale=2; 100 - ${fpr} * 100" | bc)% |
| MEAN_SHIFT | ${mean_shift_total} | ${mean_shift_tp} | $(grep ',MEAN_SHIFT,' "${metrics_file}" | grep ',FALSE_POSITIVE,' | wc -l) | $(grep ',MEAN_SHIFT,' "${metrics_file}" | grep ',FALSE_NEGATIVE,' | wc -l) | $(grep ',MEAN_SHIFT,' "${metrics_file}" | grep ',ERROR,' | wc -l) | $(echo "scale=2; ${mean_shift_tpr} * 100" | bc)% |
| VAR_SHIFT | ${var_shift_total} | ${var_shift_tp} | $(grep ',VAR_SHIFT,' "${metrics_file}" | grep ',FALSE_POSITIVE,' | wc -l) | $(grep ',VAR_SHIFT,' "${metrics_file}" | grep ',FALSE_NEGATIVE,' | wc -l) | $(grep ',VAR_SHIFT,' "${metrics_file}" | grep ',ERROR,' | wc -l) | $(echo "scale=2; ${var_shift_tpr} * 100" | bc)% |

## Files Generated

- **Metrics CSV**: ${metrics_file}
- **Failure JSONs**: ${OUTPUT_DIR}/ai_drift_failures/json/
- **This Report**: ${report_file}

## Recommendations

$(if [ ${contradiction_count} -gt 0 ]; then
    echo "1. **CRITICAL**: Fix consistency issues - p_value and drift_detected must align"
fi)
$(if [ $(echo "${fpr} > 0.01" | bc -l) -eq 1 ]; then
    echo "2. **HIGH**: Reduce false positive rate below 1% for balanced profile"
fi)
$(if [ ${error_count} -gt 0 ]; then
    echo "3. **MEDIUM**: Investigate and fix error cases"
fi)

## Conclusion

$(if [ ${contradiction_count} -eq 0 ] && [ $(echo "${fpr} <= 0.01" | bc -l) -eq 1 ] && [ ${error_count} -eq 0 ]; then
    echo "✅ **VALIDATION PASSED** - AI Drift engine meets enterprise requirements"
else
    echo "❌ **VALIDATION FAILED** - Critical issues require resolution"
fi)

---
Generated by ARCHER SUPREME Mega Validation Harness v1.0.0
EOF

    log_success "Report generated: ${report_file}"
    log_success "Metrics saved: ${metrics_file}"

    # Print summary
    log_section "VALIDATION SUMMARY"
    echo
    echo "Overall Results:"
    echo "  PASS: ${pass_count}"
    echo "  FALSE POSITIVE: ${fp_count}"
    echo "  FALSE NEGATIVE: ${fn_count}"
    echo "  CONTRADICTION: ${contradiction_count}"
    echo "  ERROR: ${error_count}"
    echo
    echo "Key Metrics:"
    echo "  FPR (NO_DRIFT): ${fpr}"
    echo "  TPR (MEAN_SHIFT): ${mean_shift_tpr}"
    echo "  TPR (VAR_SHIFT): ${var_shift_tpr}"
    echo "  P50 Latency: ${p50_latency}ms"
    echo "  P95 Latency: ${p95_latency}ms"
    echo

    # Exit code based on critical failures
    if [[ ${contradiction_count} -gt 0 ]]; then
        log_error "CRITICAL: Contradictions detected - MISSION FAIL"
        exit 1
    elif [[ $(echo "${fpr} > 0.01" | bc -l 2>/dev/null || echo 0) -eq 1 ]]; then
        log_error "CRITICAL: FPR exceeds 1% threshold - MISSION FAIL"
        exit 1
    elif [[ ${error_count} -gt 10 ]]; then
        log_warning "WARNING: High error rate detected"
        exit 2
    else
        log_success "VALIDATION COMPLETE - ARCHER SUPREME MISSION SUCCESS"
        exit 0
    fi
}

# ==============================================================================
# ARGUMENT PARSING
# ==============================================================================
usage() {
    cat << EOF
Usage: $0 [OPTIONS]

AI Drift Mega Validation Harness

Options:
    --cases FILE              Input cases file (default: artifacts/ai_drift_cases.jsonl)
    --out DIR                 Output directory (default: artifacts)
    --sample-determinism N    Fraction to sample for determinism (default: 0.01)
    --limit N                 Limit number of cases (default: all)
    --concurrency N           Parallel workers (default: 1)
    --profile PROFILE         Detection profile: strict|balanced|lenient (default: balanced)
    --latency-only            Only run latency benchmarks
    --help                    Show this help message

Examples:
    # Full validation with 10k cases
    $0 --cases artifacts/ai_drift_cases.jsonl --out artifacts

    # Quick validation with 1000 cases
    $0 --limit 1000 --sample-determinism 0.1

    # Parallel validation with 20 workers
    $0 --concurrency 20 --limit 1000 --latency-only

    # Strict profile validation
    $0 --profile strict --limit 5000
EOF
}

while [[ $# -gt 0 ]]; do
    case $1 in
        --cases)
            CASES_FILE="$2"
            shift 2
            ;;
        --out)
            OUTPUT_DIR="$2"
            shift 2
            ;;
        --sample-determinism)
            SAMPLE_DETERMINISM="$2"
            shift 2
            ;;
        --limit)
            LIMIT="$2"
            shift 2
            ;;
        --concurrency)
            CONCURRENCY="$2"
            shift 2
            ;;
        --profile)
            PROFILE="$2"
            shift 2
            ;;
        --latency-only)
            LATENCY_ONLY=true
            shift
            ;;
        --help)
            usage
            exit 0
            ;;
        *)
            log_error "Unknown option: $1"
            usage
            exit 1
            ;;
    esac
done

# Export functions for parallel execution
export -f validate_case
export -f convert_to_api_payload
export -f log_info log_success log_warning log_error

# Run validation
run_validation