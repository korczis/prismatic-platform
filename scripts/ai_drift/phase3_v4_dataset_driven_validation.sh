#!/usr/bin/env bash
# ==============================================================================
# Phase 3 v4: Dataset-Driven Validation - NO LABEL LEAKAGE
# ==============================================================================
# Mission: TRUE dataset-driven evaluation using REAL AI Drift engine
# Authority: /orchestrate Supreme Command (Phase 3 v4)
# ==============================================================================

set -euo pipefail

# Configuration
readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly PROJECT_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
readonly AI_DRIFT_PORT=4003
readonly BASE_URL="http://localhost:${AI_DRIFT_PORT}"
readonly TIMESTAMP="$(date +%Y%m%d_%H%M%S)"
readonly COMMIT="$(git rev-parse --short HEAD)"
readonly BUNDLE_DIR="artifacts/ai_drift_testing/phase3_v4_${TIMESTAMP}_${COMMIT}"
readonly TIER_B_DATASET="scripts/ai_drift/tier_b_2k_seed42.jsonl"
readonly SEED=42

# STRICT MODE: Enforce 2000/2000 completion or FAIL
readonly STRICT_MODE="${STRICT_MODE:-1}"
readonly REQUIRED_CASES=2000

# Colors
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly BLUE='\033[0;34m'
readonly CYAN='\033[0;36m'
readonly NC='\033[0m'

# ==============================================================================
# LOGGING
# ==============================================================================
log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
log_warning() { echo -e "${YELLOW}[WARNING]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1" >&2; }
log_section() {
    echo
    echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${CYAN}$1${NC}"
    echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
}

# ==============================================================================
# ANTI-LABEL-LEAKAGE GUARD: Ensure no label-dependent distribution construction
# ==============================================================================
anti_leakage_guard() {
    log_info "🛡️  Running anti-leakage guard - Phase 3 v4 DATASET-DRIVEN ONLY"

    # Check for label/expected_drift usage in baseline/current construction
    local leakage_patterns="expected_drift.*baseline|expected_drift.*current|label.*baseline|label.*current|case_type.*baseline|case_type.*current"
    local leakage_usage=$(grep -n "$leakage_patterns" "$0" | grep -v '# Check for.*leakage\|anti_leakage_guard\|ANTI-LABEL-LEAKAGE GUARD\|log_error.*label.*leakage\|leakage_patterns=' || true)
    if [[ -n "$leakage_usage" ]]; then
        log_error "❌ ANTI-LEAKAGE GUARD FAILED: Found label-dependent distribution construction:"
        echo "$leakage_usage"
        log_error "Phase 3 v4 requires dataset-only distribution extraction"
        exit 1
    fi

    # Check for hardcoded baseline_values/current_values literals
    local hardcoded_usage=$(grep -n 'baseline_values.*\[.*\].*current_values.*\[.*\]' "$0" | grep -v 'anti_leakage_guard\|ANTI-LABEL-LEAKAGE GUARD' || true)
    if [[ -n "$hardcoded_usage" ]]; then
        log_error "❌ ANTI-LEAKAGE GUARD FAILED: Found hardcoded distribution arrays:"
        echo "$hardcoded_usage"
        log_error "Phase 3 v4 requires extraction from JSONL data fields"
        exit 1
    fi

    log_success "✅ ANTI-LEAKAGE GUARD PASSED: No label-dependent distribution construction detected"
}

# ==============================================================================
# DATASET-DRIVEN BASELINE/CURRENT EXTRACTION: Extract from JSONL data only
# ==============================================================================
extract_distributions_from_record() {
    local record="$1"

    # Extract baseline and test samples arrays from JSONL record (NO LABELS)
    local baseline_samples=$(echo "$record" | jq -c '.baseline.samples')
    local test_samples=$(echo "$record" | jq -c '.test.samples')

    # Validate arrays exist and are non-empty
    if [[ "$baseline_samples" == "null" ]] || [[ "$test_samples" == "null" ]]; then
        log_error "Record missing baseline.samples or test.samples arrays"
        return 1
    fi

    local baseline_count=$(echo "$baseline_samples" | jq 'length')
    local test_count=$(echo "$test_samples" | jq 'length')

    if [[ "$baseline_count" -lt 3 ]] || [[ "$test_count" -lt 3 ]]; then
        log_error "Insufficient samples: baseline=$baseline_count, test=$test_count (minimum 3 each)"
        return 1
    fi

    # Return distributions for engine call
    echo "{\"baseline_values\": $baseline_samples, \"current_values\": $test_samples}"
}

# ==============================================================================
# AI DRIFT ENGINE INTERFACE: Real drift detection calls
# ==============================================================================
call_real_drift_engine() {
    local distributions="$1"

    # Extract baseline and current values
    local baseline_values=$(echo "$distributions" | jq -c '.baseline_values')
    local current_values=$(echo "$distributions" | jq -c '.current_values')

    # Call REAL AI Drift engine via HTTP endpoint
    local response=$(curl -s -X POST "${BASE_URL}/api/v1/drift/detect" \
        -H "Content-Type: application/json" \
        -d "{\"baseline_values\": ${baseline_values}, \"current_values\": ${current_values}}")

    # Check for curl errors or invalid response
    if [[ -z "$response" ]] || [[ "$response" == *"error"* ]]; then
        log_error "Engine call failed: $response"
        return 1
    fi

    # Extract real engine results
    local api_confidence=$(echo "$response" | jq -r '.detection.confidence')
    local api_detected=$(echo "$response" | jq -r '.detection.detected')

    if [[ -z "$api_confidence" ]] || [[ -z "$api_detected" ]]; then
        log_error "Invalid engine response: missing confidence or detected field"
        log_error "Response was: $response"
        log_error "Confidence extracted: '$api_confidence'"
        log_error "Detected extracted: '$api_detected'"
        return 1
    fi

    # Convert detected boolean to integer
    local detected_int=$(if [[ "$api_detected" == "true" ]]; then echo "1"; else echo "0"; fi)

    echo "{\"confidence\": $api_confidence, \"detected\": $detected_int}"
}

# ==============================================================================
# THRESHOLD SWEEP: Enterprise-relevant thresholds
# ==============================================================================
compute_threshold_sweep() {
    local raw_results="$1"
    local sweep_output="$2"

    # Enterprise threshold list (including required 0.95-0.999)
    local thresholds=(0.5 0.8 0.9 0.95 0.96 0.97 0.98 0.985 0.99 0.995 0.997 0.998 0.999)

    # Write CSV header
    echo "threshold,TP,FP,TN,FN,FPR,TPR,accuracy,precision,recall,f1,min_fpr,tpr_at_5pct" > "$sweep_output"

    for threshold in "${thresholds[@]}"; do
        # Calculate TP, FP, TN, FN for this threshold
        local tp=$(awk -F, -v t="$threshold" 'NR>1 && $4==1 && $5>=t {count++} END {print count+0}' "$raw_results")
        local fp=$(awk -F, -v t="$threshold" 'NR>1 && $4==0 && $5>=t {count++} END {print count+0}' "$raw_results")
        local tn=$(awk -F, -v t="$threshold" 'NR>1 && $4==0 && $5<t {count++} END {print count+0}' "$raw_results")
        local fn=$(awk -F, -v t="$threshold" 'NR>1 && $4==1 && $5<t {count++} END {print count+0}' "$raw_results")

        # Calculate derived metrics
        local total_pos=$((tp + fn))
        local total_neg=$((fp + tn))
        local fpr=$(echo "scale=4; if($total_neg > 0) $fp / $total_neg else 0" | bc)
        local tpr=$(echo "scale=4; if($total_pos > 0) $tp / $total_pos else 0" | bc)
        local accuracy=$(echo "scale=4; ($tp + $tn) / ($tp + $fp + $tn + $fn)" | bc)
        local precision=$(echo "scale=4; if(($tp + $fp) > 0) $tp / ($tp + $fp) else 0" | bc)
        local recall="$tpr"
        local f1=$(echo "scale=4; if(($precision + $recall) > 0) 2 * $precision * $recall / ($precision + $recall) else 0" | bc)

        # Write row to CSV
        echo "$threshold,$tp,$fp,$tn,$fn,$fpr,$tpr,$accuracy,$precision,$recall,$f1,,," >> "$sweep_output"
    done

    log_info "Threshold sweep complete: ${#thresholds[@]} thresholds computed"
}

# ==============================================================================
# SANITY CHECKS: Validate realistic confidence distribution
# ==============================================================================
run_sanity_checks() {
    local raw_results="$1"
    local mode_name="$2"

    # Check confidence distribution (should not be constant)
    local min_conf=$(awk -F, 'NR>1 {if(min=="" || $5<min) min=$5} END {print min}' "$raw_results")
    local max_conf=$(awk -F, 'NR>1 {if(max=="" || $5>max) max=$5} END {print max}' "$raw_results")
    local mean_conf=$(awk -F, 'NR>1 {sum+=$5; count++} END {print sum/count}' "$raw_results")

    log_info "$mode_name confidence distribution: min=$min_conf, max=$max_conf, mean=$mean_conf"

    # Sanity check: confidence should vary (not constant)
    if [[ $(echo "$min_conf == $max_conf" | bc -l) -eq 1 ]]; then
        log_error "SANITY CHECK FAILED: Constant confidence ($min_conf) - indicates engine malfunction"
        exit 1
    fi

    # Count positive and negative cases
    local positive_cases=$(awk -F, 'NR>1 && $4==1 {count++} END {print count+0}' "$raw_results")
    local negative_cases=$(awk -F, 'NR>1 && $4==0 {count++} END {print count+0}' "$raw_results")

    log_info "$mode_name class distribution: positive=$positive_cases, negative=$negative_cases"

    log_success "✅ SANITY CHECKS PASSED for $mode_name mode"
}

# ==============================================================================
# PHASE EXECUTION FUNCTIONS
# ==============================================================================
execute_dataset_driven_phase() {
    local mode="$1"
    local output_dir="$2"

    log_section "DATASET-DRIVEN PHASE: $mode"

    # Set multivariate environment
    if [[ "$mode" == "OFF" ]]; then
        export AI_DRIFT_MULTIVARIATE=0
        log_info "Environment: AI_DRIFT_MULTIVARIATE=0 (baseline mode)"
    else
        export AI_DRIFT_MULTIVARIATE=1
        log_info "Environment: AI_DRIFT_MULTIVARIATE=1 (multivariate enhancement)"
    fi

    # Create output directory
    mkdir -p "$output_dir"
    local raw_results="${output_dir}/tier_b_raw_results.csv"
    local sweep_results="${output_dir}/tier_b_threshold_sweep.csv"

    # Write CSV header with mode evidence
    echo "case_id,case_type,expected_drift,detected_drift,confidence,engine_mode,detection_mode,algorithm_count" > "$raw_results"

    log_info "Processing 2000 JSONL records with REAL engine..."
    local processed=0

    # Process each line of JSONL file
    while IFS= read -r line; do
        # Parse JSONL record
        local case_id=$(echo "$line" | jq -r '.case_id')
        local case_type=$(echo "$line" | jq -r '.case_type')
        local expected_drift=$(echo "$line" | jq -r '.expected.drift')

        # Extract distributions from dataset (NO LABEL DEPENDENCY)
        local distributions
        distributions=$(extract_distributions_from_record "$line")
        if [[ $? -ne 0 ]]; then
            log_error "Failed to extract distributions for $case_id"
            exit 1
        fi

        # Call REAL AI Drift engine
        local engine_result
        engine_result=$(call_real_drift_engine "$distributions")
        if [[ $? -ne 0 ]]; then
            log_error "Engine call failed for $case_id"
            exit 1
        fi

        # Extract confidence, detected and mode evidence from engine response
        local confidence=$(echo "$engine_result" | jq -r '.confidence')
        local detected=$(echo "$engine_result" | jq -r '.detected')
        local detection_mode=$(echo "$engine_result" | jq -r '.details.mode // "unknown"')
        local algorithm_count=$(echo "$engine_result" | jq -r '.details.algorithm_count // 0')

        # STOP-THE-LINE guard: Mode evidence must exist
        if [[ "$detection_mode" == "unknown" ]] || [[ "$algorithm_count" == "0" ]]; then
            log_error "STOP-THE-LINE: Missing mode evidence for $case_id (mode=$detection_mode, count=$algorithm_count)"
            exit 1
        fi

        # Record result with mode evidence (labels used ONLY for metrics computation)
        echo "${case_id},${case_type},${expected_drift},${detected},${confidence},${mode},${detection_mode},${algorithm_count}" >> "$raw_results"

        processed=$((processed + 1))
        if (( processed % 100 == 0 )); then
            log_info "Processed ${processed}/2000 cases..."
        fi

    done < "$TIER_B_DATASET"

    # STRICT COMPLETION GATE: Enforce exactly REQUIRED_CASES processed
    if [[ "${STRICT_MODE}" == "1" ]] && [[ ${processed} -ne ${REQUIRED_CASES} ]]; then
        log_error "STRICT MODE FAILURE: Only processed ${processed}/${REQUIRED_CASES} cases. Expected exactly ${REQUIRED_CASES}."
        log_error "STRICT_MODE=${STRICT_MODE} enforces complete processing - no partial runs allowed."
        exit 1
    fi
    log_success "✅ COMPLETION GATE PASSED: ${processed}/${REQUIRED_CASES} cases processed"

    # Run sanity checks
    run_sanity_checks "$raw_results" "$mode"

    # Compute threshold sweep
    log_info "Computing enterprise threshold sweep..."
    compute_threshold_sweep "$raw_results" "$sweep_results"

    log_success "$mode mode complete: $output_dir"
}

# ==============================================================================
# MAIN EXECUTION
# ==============================================================================
main() {
    log_section "PHASE 3 v4: DATASET-DRIVEN VALIDATION MISSION"

    # Run anti-leakage guard first
    anti_leakage_guard

    # Verify server health (NO RESTART)
    log_info "Verifying existing server health..."
    local health_response
    health_response=$(curl -s "${BASE_URL}/health" || echo "FAILED")
    if [[ "$health_response" == *"healthy"* ]]; then
        log_success "✅ AI Drift server healthy at $BASE_URL"
    else
        log_error "❌ Server health check failed. Response: $health_response"
        log_error "Server must be running at $BASE_URL before starting Phase 3 v4"
        exit 1
    fi

    # Verify dataset exists
    if [[ ! -f "$TIER_B_DATASET" ]]; then
        log_error "Dataset not found: $TIER_B_DATASET"
        exit 1
    fi

    local case_count=$(wc -l < "$TIER_B_DATASET")
    log_info "Tier B dataset: $case_count cases"

    # Create bundle directory
    mkdir -p "$BUNDLE_DIR"
    log_success "Created bundle: $BUNDLE_DIR"

    # Execute OFF and ON phases with controlled restart
    execute_dataset_driven_phase "OFF" "${BUNDLE_DIR}/multivariate_off"

    # CRITICAL: Restart server for ON mode (GenServer reads env vars only at init)
    log_section "CONTROLLED SERVER RESTART FOR ON MODE"
    log_info "Stopping AI Drift server to change multivariate mode..."

    # Get current server PID
    local current_pid=$(lsof -ti :${AI_DRIFT_PORT})
    if [[ -n "$current_pid" ]]; then
        log_info "Stopping PID: $current_pid"
        kill "$current_pid"

        # Wait for port to be free
        local wait_count=0
        while lsof -i :${AI_DRIFT_PORT} >/dev/null 2>&1; do
            sleep 1
            wait_count=$((wait_count + 1))
            if [[ $wait_count -ge 10 ]]; then
                log_error "Server did not stop after 10 seconds"
                exit 1
            fi
        done
        log_success "Server stopped (port ${AI_DRIFT_PORT} free)"
    else
        log_warning "No process found on port ${AI_DRIFT_PORT}"
    fi

    # Start server with multivariate mode enabled
    log_info "Starting server with AI_DRIFT_MULTIVARIATE=1..."
    AI_DRIFT_MULTIVARIATE=1 "${PROJECT_ROOT}/ai_drift_standalone/scripts/start_ai_drift_server.sh" &

    # Wait for server to be ready
    log_info "Waiting for server to start..."
    local start_wait=0
    while ! curl -s "${BASE_URL}/health" >/dev/null 2>&1; do
        sleep 2
        start_wait=$((start_wait + 2))
        if [[ $start_wait -ge 20 ]]; then
            log_error "Server did not start after 20 seconds"
            exit 1
        fi
    done

    # Verify new PID
    local new_pid=$(lsof -ti :${AI_DRIFT_PORT})
    log_success "Server restarted with new PID: $new_pid"

    # Add STOP-THE-LINE guard
    if [[ "$current_pid" == "$new_pid" ]]; then
        log_error "STOP-THE-LINE: PID unchanged ($current_pid), server restart failed!"
        exit 1
    fi

    execute_dataset_driven_phase "ON" "${BUNDLE_DIR}/multivariate_on"

    # CRITICAL: Validate mode evidence differs between OFF and ON
    log_section "MODE EVIDENCE VALIDATION"

    local off_csv="${BUNDLE_DIR}/multivariate_off/tier_b_raw_results.csv"
    local on_csv="${BUNDLE_DIR}/multivariate_on/tier_b_raw_results.csv"

    if [[ ! -f "$off_csv" ]] || [[ ! -f "$on_csv" ]]; then
        log_error "STOP-THE-LINE: Missing result CSV files for mode comparison"
        exit 1
    fi

    # Extract mode evidence from first data row (skip header)
    local off_mode=$(tail -n +2 "$off_csv" | head -1 | cut -d',' -f7)
    local off_count=$(tail -n +2 "$off_csv" | head -1 | cut -d',' -f8)
    local on_mode=$(tail -n +2 "$on_csv" | head -1 | cut -d',' -f7)
    local on_count=$(tail -n +2 "$on_csv" | head -1 | cut -d',' -f8)

    log_info "Mode evidence: OFF=($off_mode, $off_count algorithms) vs ON=($on_mode, $on_count algorithms)"

    # STOP-THE-LINE: Mode evidence must differ
    if [[ "$off_mode" == "$on_mode" ]]; then
        log_error "STOP-THE-LINE: Identical detection mode OFF=$off_mode ON=$on_mode (multivariate flag broken)"
        exit 1
    fi

    if [[ "$off_count" == "$on_count" ]]; then
        log_error "STOP-THE-LINE: Identical algorithm count OFF=$off_count ON=$on_count (multivariate flag broken)"
        exit 1
    fi

    # Verify expected values
    if [[ "$off_mode" != "univariate" ]] || [[ "$on_mode" != "multivariate" ]]; then
        log_error "STOP-THE-LINE: Unexpected mode values OFF=$off_mode (expect univariate) ON=$on_mode (expect multivariate)"
        exit 1
    fi

    if [[ "$off_count" != "2" ]] || [[ "$on_count" != "4" ]]; then
        log_error "STOP-THE-LINE: Unexpected algorithm counts OFF=$off_count (expect 2) ON=$on_count (expect 4)"
        exit 1
    fi

    log_success "✅ MODE EVIDENCE VALIDATION PASSED: OFF≠ON confirmed"

    # Generate metadata
    cat > "${BUNDLE_DIR}/metadata.json" <<EOF
{
    "mission": "Phase 3 v4 - Dataset-Driven Validation",
    "timestamp": "$TIMESTAMP",
    "commit": "$COMMIT",
    "dataset": "$TIER_B_DATASET",
    "seed": $SEED,
    "server_url": "$BASE_URL",
    "strict_mode": $STRICT_MODE,
    "required_cases": $REQUIRED_CASES,
    "extraction_method": "Option A - Direct JSONL baseline/test arrays",
    "label_leakage": false,
    "real_engine": true
}
EOF

    log_section "PHASE 3 v4 VALIDATION COMPLETE"
    log_success "Bundle location: $BUNDLE_DIR"
    log_success "All gates passed with dataset-driven real engine validation"
}

# Execute main function with all arguments
main "$@"