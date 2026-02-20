#!/usr/bin/env bash
# ==============================================================================
# Tier B - Calibration Validation (2k cases with threshold sweep)
# ==============================================================================
# Mission: Find optimal threshold for FPR ≤ 2% AND TPR ≥ 85%
# Authority: ARCHER SUPREME
# ==============================================================================

set -euo pipefail

# Configuration
readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly PROJECT_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
readonly AI_DRIFT_PORT=4005
readonly BASE_URL="http://localhost:${AI_DRIFT_PORT}"

# Colors
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly BLUE='\033[0;34m'
readonly CYAN='\033[0;36m'
readonly NC='\033[0m'

# Default parameters
DATASET="${1:-}"
SEED="${2:-12345}"
OUTPUT_DIR="${3:-artifacts/ai_drift_testing}"

# Thresholds to test (0.70 to 0.999)
THRESHOLDS=(0.70 0.75 0.80 0.85 0.90 0.92 0.94 0.95 0.96 0.97 0.98 0.985 0.99 0.995 0.997 0.998 0.999)

# ==============================================================================
# FUNCTIONS
# ==============================================================================

log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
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

check_server() {
    if ! curl -s --max-time 2 "${BASE_URL}/health" > /dev/null 2>&1; then
        log_error "AI Drift server not responding at ${BASE_URL}"
        exit 1
    fi
    log_success "AI Drift server is healthy"
}

# Process single case and return results
process_case() {
    local case_json="$1"
    local case_id=$(echo "${case_json}" | jq -r '.case_id')
    local expected_drift=$(echo "${case_json}" | jq -r '.expected.drift')

    # Convert to API payload
    local payload=$(echo "${case_json}" | jq '{
        tenant_id: .tenant_id,
        system_id: .system_id,
        baseline_values: .baseline.samples,
        current_values: .test.samples,
        profile: "balanced",
        seed: '"${SEED}"'
    }')

    # Call API
    local response=$(curl -s -X POST "${BASE_URL}/api/v1/drift/detect" \
        -H "Content-Type: application/json" \
        -d "${payload}" 2>/dev/null)

    if [[ -z "${response}" ]]; then
        echo "${case_id},${expected_drift},ERROR,ERROR,ERROR"
        return
    fi

    local drift_detected=$(echo "${response}" | jq -r '.drift_detected')
    local p_value=$(echo "${response}" | jq -r '.combined_p')
    local confidence=$(echo "${response}" | jq -r '.weighted_confidence')

    echo "${case_id},${expected_drift},${drift_detected},${p_value},${confidence}"
}

# Calculate metrics for a threshold
calculate_metrics() {
    local raw_file="$1"
    local threshold="$2"

    local tp=0  # True Positives (expected drift, confidence >= threshold)
    local fp=0  # False Positives (no drift expected, confidence >= threshold)
    local tn=0  # True Negatives (no drift expected, confidence < threshold)
    local fn=0  # False Negatives (expected drift, confidence < threshold)

    while IFS=',' read -r case_id expected_drift drift_detected p_value confidence; do
        # Skip header and error rows
        if [[ "${case_id}" == "case_id" ]] || [[ "${confidence}" == "ERROR" ]]; then
            continue
        fi

        # Apply threshold to confidence
        local predicted_drift="false"
        if (( $(echo "${confidence} >= ${threshold}" | bc -l) )); then
            predicted_drift="true"
        fi

        # Calculate confusion matrix
        if [[ "${expected_drift}" == "true" ]]; then
            if [[ "${predicted_drift}" == "true" ]]; then
                tp=$((tp + 1))
            else
                fn=$((fn + 1))
            fi
        else
            if [[ "${predicted_drift}" == "true" ]]; then
                fp=$((fp + 1))
            else
                tn=$((tn + 1))
            fi
        fi
    done < "${raw_file}"

    # Calculate rates
    local total=$((tp + fp + tn + fn))
    local fpr=0
    local tpr=0
    local accuracy=0

    if [[ $((fp + tn)) -gt 0 ]]; then
        fpr=$(echo "scale=4; ${fp} / (${fp} + ${tn})" | bc)
    fi

    if [[ $((tp + fn)) -gt 0 ]]; then
        tpr=$(echo "scale=4; ${tp} / (${tp} + ${fn})" | bc)
    fi

    if [[ ${total} -gt 0 ]]; then
        accuracy=$(echo "scale=4; (${tp} + ${tn}) / ${total}" | bc)
    fi

    echo "${threshold},${tp},${fp},${tn},${fn},${fpr},${tpr},${accuracy}"
}

# ==============================================================================
# MAIN
# ==============================================================================

main() {
    log_section "TIER B - CALIBRATION VALIDATION"

    # Validate inputs
    if [[ -z "${DATASET}" ]]; then
        log_error "Usage: $0 <dataset.jsonl> [seed] [output_dir]"
        exit 1
    fi

    if [[ ! -f "${DATASET}" ]]; then
        log_error "Dataset not found: ${DATASET}"
        exit 1
    fi

    # Setup
    check_server
    mkdir -p "${OUTPUT_DIR}"

    local total_cases=$(wc -l < "${DATASET}" | tr -d ' ')
    log_info "Processing ${total_cases} cases from ${DATASET}"
    log_info "Using seed: ${SEED}"

    # Phase 1: Run all cases and collect raw results
    log_section "PHASE 1: COLLECTING RAW RESULTS"

    local raw_results="${OUTPUT_DIR}/tier_b_raw_results.csv"
    echo "case_id,expected_drift,drift_detected,p_value,confidence" > "${raw_results}"

    local processed=0
    local errors=0

    while IFS= read -r line; do
        result=$(process_case "${line}")
        echo "${result}" >> "${raw_results}"

        if [[ "${result}" == *"ERROR"* ]]; then
            errors=$((errors + 1))
        fi

        processed=$((processed + 1))

        # Progress indicator
        if [[ $((processed % 100)) -eq 0 ]]; then
            log_info "Processed ${processed}/${total_cases} cases..."
        fi
    done < "${DATASET}"

    log_info "Collection complete: ${processed} cases, ${errors} errors"

    # Phase 2: Threshold sweep
    log_section "PHASE 2: THRESHOLD SWEEP"

    local sweep_results="${OUTPUT_DIR}/tier_b_threshold_sweep.csv"
    echo "threshold,TP,FP,TN,FN,FPR,TPR,accuracy" > "${sweep_results}"

    log_info "Testing ${#THRESHOLDS[@]} thresholds..."

    local best_threshold=""
    local best_fpr=1.0
    local best_tpr=0.0
    local target_met="false"

    for threshold in "${THRESHOLDS[@]}"; do
        metrics=$(calculate_metrics "${raw_results}" "${threshold}")
        echo "${metrics}" >> "${sweep_results}"

        # Parse metrics
        IFS=',' read -r t tp fp tn fn fpr tpr acc <<< "${metrics}"

        # Check if this meets our target (FPR ≤ 2% AND TPR ≥ 85%)
        if (( $(echo "${fpr} <= 0.02" | bc -l) )) && (( $(echo "${tpr} >= 0.85" | bc -l) )); then
            target_met="true"
            best_threshold="${threshold}"
            best_fpr="${fpr}"
            best_tpr="${tpr}"
            log_success "✅ Target met at threshold=${threshold}: FPR=${fpr}, TPR=${tpr}"
        fi

        printf "Threshold=%s: TP=%s, FP=%s, TN=%s, FN=%s, FPR=%.4f, TPR=%.4f\n" \
            "${threshold}" "${tp}" "${fp}" "${tn}" "${fn}" "${fpr}" "${tpr}"
    done

    # Phase 3: Summary and visualization
    log_section "TIER B SUMMARY"

    # Generate threshold table
    echo
    echo "Threshold Sweep Results:"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    printf "%-10s | %-6s | %-6s | %-6s | %-6s | %-8s | %-8s\n" \
        "Threshold" "TP" "FP" "TN" "FN" "FPR" "TPR"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

    while IFS=',' read -r threshold tp fp tn fn fpr tpr acc; do
        if [[ "${threshold}" == "threshold" ]]; then
            continue
        fi

        # Highlight rows that meet target
        local highlight=""
        if (( $(echo "${fpr} <= 0.02" | bc -l) )) && (( $(echo "${tpr} >= 0.85" | bc -l) )); then
            highlight="${GREEN}"
        elif (( $(echo "${fpr} <= 0.02" | bc -l) )); then
            highlight="${YELLOW}"
        fi

        printf "${highlight}%-10s | %-6s | %-6s | %-6s | %-6s | %-8s | %-8s${NC}\n" \
            "${threshold}" "${tp}" "${fp}" "${tn}" "${fn}" "${fpr}" "${tpr}"
    done < "${sweep_results}"

    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

    # Final verdict
    echo
    echo "----------------------------------------"
    echo "Total Cases:        ${total_cases}"
    echo "Target:             FPR ≤ 2% AND TPR ≥ 85%"
    echo "Target Achievable:  ${target_met}"
    if [[ "${target_met}" == "true" ]]; then
        echo "Optimal Threshold:  ${best_threshold}"
        echo "Achieved FPR:       ${best_fpr}"
        echo "Achieved TPR:       ${best_tpr}"
    fi
    echo "----------------------------------------"

    # Save result
    if [[ "${target_met}" == "true" ]]; then
        log_success "🎉 TIER B PASSED - TARGET ACHIEVABLE"
        echo "TIER_B_RESULT=PASS" > "${OUTPUT_DIR}/tier_b_result.txt"
        echo "OPTIMAL_THRESHOLD=${best_threshold}" >> "${OUTPUT_DIR}/tier_b_result.txt"
        exit 0
    else
        log_error "❌ TIER B FAILED - TARGET NOT ACHIEVABLE"
        echo "TIER_B_RESULT=FAIL" > "${OUTPUT_DIR}/tier_b_result.txt"
        exit 1
    fi
}

main "$@"