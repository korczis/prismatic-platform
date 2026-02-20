#!/usr/bin/env bash
# ==============================================================================
# Tier A - Correctness Validation (1k cases)
# ==============================================================================
# Mission: Verify determinism, contracts, and core correctness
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

# Test determinism (same input -> same output)
test_determinism() {
    local case_json="$1"
    local case_id=$(echo "${case_json}" | jq -r '.case_id')

    # Convert to API payload
    local payload=$(echo "${case_json}" | jq '{
        tenant_id: .tenant_id,
        system_id: .system_id,
        baseline_values: .baseline.samples,
        current_values: .test.samples,
        profile: "balanced",
        seed: '"${SEED}"'
    }')

    # Run 3 times
    local response1=$(curl -s -X POST "${BASE_URL}/api/v1/drift/detect" \
        -H "Content-Type: application/json" \
        -d "${payload}")

    local response2=$(curl -s -X POST "${BASE_URL}/api/v1/drift/detect" \
        -H "Content-Type: application/json" \
        -d "${payload}")

    local response3=$(curl -s -X POST "${BASE_URL}/api/v1/drift/detect" \
        -H "Content-Type: application/json" \
        -d "${payload}")

    # Extract key fields
    local drift1=$(echo "${response1}" | jq -r '.drift_detected')
    local drift2=$(echo "${response2}" | jq -r '.drift_detected')
    local drift3=$(echo "${response3}" | jq -r '.drift_detected')

    local p1=$(echo "${response1}" | jq -r '.combined_p')
    local p2=$(echo "${response2}" | jq -r '.combined_p')
    local p3=$(echo "${response3}" | jq -r '.combined_p')

    if [[ "${drift1}" == "${drift2}" ]] && [[ "${drift2}" == "${drift3}" ]] && \
       [[ "${p1}" == "${p2}" ]] && [[ "${p2}" == "${p3}" ]]; then
        echo "PASS"
    else
        echo "FAIL: ${case_id} - Drift: [${drift1},${drift2},${drift3}] P-value: [${p1},${p2},${p3}]"
    fi
}

# Test contract compliance
test_contract() {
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
        -d "${payload}")

    local drift_detected=$(echo "${response}" | jq -r '.drift_detected')
    local p_value=$(echo "${response}" | jq -r '.combined_p')
    local confidence=$(echo "${response}" | jq -r '.weighted_confidence')

    # Check contracts
    local result="PASS"
    local reason=""

    # Contract 1: p_value < 0.05 ⟷ drift_detected = true
    if [[ $(echo "${p_value} < 0.05" | bc -l) -eq 1 ]]; then
        if [[ "${drift_detected}" != "true" ]]; then
            result="FAIL"
            reason="Contract violation: p<0.05 but drift_detected=false"
        fi
    else
        if [[ "${drift_detected}" == "true" ]]; then
            result="FAIL"
            reason="Contract violation: p>=0.05 but drift_detected=true"
        fi
    fi

    # Contract 2: confidence ∈ [0,1]
    if [[ $(echo "${confidence} < 0 || ${confidence} > 1" | bc -l) -eq 1 ]]; then
        result="FAIL"
        reason="${reason}; Confidence out of bounds: ${confidence}"
    fi

    echo "${case_id},${expected_drift},${drift_detected},${p_value},${confidence},${result},${reason}"
}

# ==============================================================================
# MAIN
# ==============================================================================

main() {
    log_section "TIER A - CORRECTNESS VALIDATION"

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

    # Phase 1: Determinism Testing (sample 10%)
    log_section "PHASE 1: DETERMINISM TESTING"

    local determinism_sample=$((total_cases / 10))
    determinism_sample=$((determinism_sample < 10 ? 10 : determinism_sample))
    determinism_sample=$((determinism_sample > 100 ? 100 : determinism_sample))

    log_info "Testing determinism on ${determinism_sample} cases..."

    local determinism_pass=0
    local determinism_fail=0
    local determinism_failures=""

    while IFS= read -r line; do
        result=$(test_determinism "${line}")
        if [[ "${result}" == "PASS" ]]; then
            determinism_pass=$((determinism_pass + 1))
        else
            determinism_fail=$((determinism_fail + 1))
            determinism_failures="${determinism_failures}\n${result}"
        fi

        # Progress indicator
        if [[ $(( (determinism_pass + determinism_fail) % 10 )) -eq 0 ]]; then
            echo -n "."
        fi
    done < <(shuf -n "${determinism_sample}" "${DATASET}")

    echo
    log_info "Determinism: PASS=${determinism_pass} FAIL=${determinism_fail}"

    if [[ ${determinism_fail} -gt 0 ]]; then
        log_error "CRITICAL: Non-deterministic behavior detected!"
        echo -e "${determinism_failures}"
        log_error "TIER A FAILED - P0 VIOLATION: DETERMINISM"
        exit 1
    fi

    log_success "✅ Determinism check PASSED"

    # Phase 2: Contract Compliance Testing
    log_section "PHASE 2: CONTRACT COMPLIANCE"

    local metrics_file="${OUTPUT_DIR}/tier_a_metrics.csv"
    echo "case_id,expected_drift,detected_drift,p_value,confidence,result,reason" > "${metrics_file}"

    local processed=0
    local pass_count=0
    local fail_count=0

    while IFS= read -r line; do
        result=$(test_contract "${line}")
        echo "${result}" >> "${metrics_file}"

        if [[ "${result}" == *",PASS,"* ]]; then
            pass_count=$((pass_count + 1))
        else
            fail_count=$((fail_count + 1))
        fi

        processed=$((processed + 1))

        # Progress indicator
        if [[ $((processed % 100)) -eq 0 ]]; then
            log_info "Processed ${processed}/${total_cases} cases..."
        fi
    done < "${DATASET}"

    log_info "Contract compliance: PASS=${pass_count} FAIL=${fail_count}"

    # Phase 3: Summary
    log_section "TIER A SUMMARY"

    local pass_rate=$(echo "scale=2; ${pass_count} * 100 / ${total_cases}" | bc)

    echo "----------------------------------------"
    echo "Total Cases:        ${total_cases}"
    echo "Determinism Tests:  ${determinism_sample}"
    echo "Determinism Pass:   ${determinism_pass} (100%)"
    echo "Contract Pass:      ${pass_count}"
    echo "Contract Fail:      ${fail_count}"
    echo "Pass Rate:          ${pass_rate}%"
    echo "----------------------------------------"

    if [[ ${fail_count} -eq 0 ]]; then
        log_success "🎉 TIER A PASSED - ALL CONTRACTS MET"
        echo "TIER_A_RESULT=PASS" > "${OUTPUT_DIR}/tier_a_result.txt"
        exit 0
    else
        log_error "❌ TIER A FAILED - ${fail_count} CONTRACT VIOLATIONS"
        echo "TIER_A_RESULT=FAIL" > "${OUTPUT_DIR}/tier_a_result.txt"
        exit 1
    fi
}

main "$@"