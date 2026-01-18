#!/bin/bash

# LLM INTERPRETATION BATCH BENCHMARK
# Usage: ./scripts/benchmark_llm.sh [test_cases.json] [parallel_count]
# Output: JSON array to stdout, summary to stderr

set -e

# Configuration
SMOKE_SCRIPT="./scripts/smoke_with_interpret.sh"
BENCHMARK_DIR="./scripts/_benchmark_runs"
TIMESTAMP=$(date +"%Y%m%d_%H%M%S")

# Colors for stderr output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Parse arguments
INPUT_FILE="${1:-benchmark_cases.json}"
PARALLEL="${2:-1}"  # Sequential by default

# Check if input file exists
if [ ! -f "$INPUT_FILE" ]; then
    echo -e "${RED}Error: Input file not found: $INPUT_FILE${NC}" >&2
    echo "Usage: $0 [test_cases.json] [parallel_count]" >&2
    exit 1
fi

# Check if smoke script exists
if [ ! -f "$SMOKE_SCRIPT" ]; then
    echo -e "${RED}Error: Smoke script not found: $SMOKE_SCRIPT${NC}" >&2
    exit 1
fi

# Create benchmark directory
mkdir -p "$BENCHMARK_DIR"

# Output files
RESULTS_FILE="${BENCHMARK_DIR}/results_${TIMESTAMP}.json"
SUMMARY_FILE="${BENCHMARK_DIR}/summary_${TIMESTAMP}.txt"

# Function to run a single test case
run_test_case() {
    local test_case="$1"
    local index="$2"

    # Extract test case fields
    local id=$(echo "$test_case" | jq -r '.id // "unknown"')
    local content=$(echo "$test_case" | jq -r '.content')
    local image_url=$(echo "$test_case" | jq -r '.image_url // empty')
    local platform=$(echo "$test_case" | jq -r '.platform // "linkedin"')
    local title=$(echo "$test_case" | jq -r '.title // "Analysis"')
    local campaign=$(echo "$test_case" | jq -r '.campaign // "benchmark"')

    # Build command
    local cmd="$SMOKE_SCRIPT \"$content\""
    [ -n "$image_url" ] && cmd="$cmd --image-url \"$image_url\""
    cmd="$cmd --platform \"$platform\""
    cmd="$cmd --title \"$title\""
    cmd="$cmd --campaign \"$campaign\""
    cmd="$cmd --interpret"  # Always enable interpretation for benchmarking

    # Execute and capture response (macOS compatible timing)
    local start_time=$(date +%s)
    local response=$(eval "$cmd" 2>/dev/null || echo '{"error": "execution_failed"}')
    local end_time=$(date +%s)
    local duration=$((end_time - start_time))
    # Convert to approximate milliseconds
    duration=$((duration * 1000))

    # Extract interpretation status
    local interpretation_status=$(echo "$response" | \
        jq -r '.meta.warnings[]? | select(.code | startswith("interpretation")) | .code' 2>/dev/null | head -n 1)

    # Determine success/failure
    local llm_success=false
    if [ "$interpretation_status" = "interpretation_llm_used" ]; then
        llm_success=true
    fi

    # Build result object
    local result=$(jq -n \
        --arg id "$id" \
        --argjson test_case "$test_case" \
        --argjson response "$response" \
        --arg interpretation_status "${interpretation_status:-none}" \
        --argjson llm_success "$llm_success" \
        --argjson duration "$duration" \
        '{
            test_id: $id,
            test_case: $test_case,
            response: $response,
            metrics: {
                interpretation_status: $interpretation_status,
                llm_success: $llm_success,
                duration_ms: $duration
            }
        }')

    echo "$result"
}

# Main benchmark execution
echo -e "${CYAN}╔══════════════════════════════════════════════════════╗${NC}" >&2
echo -e "${CYAN}║         LLM INTERPRETATION BENCHMARK SUITE           ║${NC}" >&2
echo -e "${CYAN}╚══════════════════════════════════════════════════════╝${NC}" >&2
echo "" >&2
echo -e "${YELLOW}Configuration:${NC}" >&2
echo -e "  Input file: ${BLUE}$INPUT_FILE${NC}" >&2
echo -e "  Parallelism: ${BLUE}$PARALLEL${NC}" >&2
echo -e "  Timestamp: ${BLUE}$TIMESTAMP${NC}" >&2
echo "" >&2

# Count test cases
TOTAL_CASES=$(jq 'length' "$INPUT_FILE")
echo -e "${YELLOW}Loading ${BLUE}$TOTAL_CASES${YELLOW} test cases...${NC}" >&2
echo "" >&2

# Initialize counters
llm_success_count=0
llm_failure_count=0
total_duration=0
results=()

# Progress bar setup
echo -e "${YELLOW}Progress:${NC}" >&2

# Process test cases
index=0
while IFS= read -r test_case; do
    ((index++))

    # Run test case
    result=$(run_test_case "$test_case" "$index")
    results+=("$result")

    # Extract metrics
    llm_success=$(echo "$result" | jq -r '.metrics.llm_success')
    duration=$(echo "$result" | jq -r '.metrics.duration_ms')

    # Update counters
    if [ "$llm_success" = "true" ]; then
        ((llm_success_count++))
    else
        ((llm_failure_count++))
    fi
    total_duration=$((total_duration + duration))

    # Update progress bar
    percentage=$((index * 100 / TOTAL_CASES))
    bar_length=$((percentage / 2))
    bar=$(printf '█%.0s' $(seq 1 $bar_length))
    spaces=$(printf ' %.0s' $(seq 1 $((50 - bar_length))))

    # Color based on success rate
    if [ $llm_success_count -gt 0 ]; then
        success_rate=$((llm_success_count * 100 / index))
        if [ $success_rate -ge 80 ]; then
            color=$GREEN
        elif [ $success_rate -ge 60 ]; then
            color=$YELLOW
        else
            color=$RED
        fi
    else
        color=$RED
    fi

    printf "\r[${bar}${spaces}] ${percentage}%% (${index}/${TOTAL_CASES}) - ${color}✓ ${llm_success_count}${NC} / ${RED}✗ ${llm_failure_count}${NC}" >&2

done < <(jq -c '.[]' "$INPUT_FILE")

echo "" >&2
echo "" >&2

# Output results as JSON array to stdout
printf '%s\n' "${results[@]}" | jq -s '.' > "$RESULTS_FILE"
cat "$RESULTS_FILE"

# Calculate statistics
average_duration=$((total_duration / TOTAL_CASES))
success_rate=$(awk "BEGIN {printf \"%.1f\", $llm_success_count * 100.0 / $TOTAL_CASES}")

# Generate summary
echo -e "${CYAN}╔══════════════════════════════════════════════════════╗${NC}" >&2
echo -e "${CYAN}║                  BENCHMARK RESULTS                   ║${NC}" >&2
echo -e "${CYAN}╚══════════════════════════════════════════════════════╝${NC}" >&2
echo "" >&2

# Success rate color coding
if (( $(echo "$success_rate >= 80" | bc -l) )); then
    rate_color=$GREEN
elif (( $(echo "$success_rate >= 60" | bc -l) )); then
    rate_color=$YELLOW
else
    rate_color=$RED
fi

echo -e "${YELLOW}Overall Statistics:${NC}" >&2
echo -e "  Total tests: ${BLUE}$TOTAL_CASES${NC}" >&2
echo -e "  LLM success: ${GREEN}$llm_success_count${NC} (${rate_color}${success_rate}%${NC})" >&2
echo -e "  Fallbacks: ${RED}$llm_failure_count${NC} ($(awk "BEGIN {printf \"%.1f\", $llm_failure_count * 100.0 / $TOTAL_CASES}")%)" >&2
echo -e "  Avg duration: ${BLUE}${average_duration}ms${NC}" >&2
echo "" >&2

# Platform breakdown if available
echo -e "${YELLOW}Platform Breakdown:${NC}" >&2
jq -r '[.[] | {platform: .test_case.platform, success: .metrics.llm_success}] |
    group_by(.platform) |
    map({
        platform: .[0].platform,
        total: length,
        success: [.[] | select(.success == true)] | length,
        rate: (([.[] | select(.success == true)] | length) * 100.0 / length)
    }) |
    .[] | "  \(.platform): \(.success)/\(.total) (\(.rate | floor)%)"' "$RESULTS_FILE" >&2

echo "" >&2

# Write summary to file
{
    echo "LLM INTERPRETATION BENCHMARK SUMMARY"
    echo "===================================="
    echo "Timestamp: $TIMESTAMP"
    echo "Total Tests: $TOTAL_CASES"
    echo "LLM Success: $llm_success_count ($success_rate%)"
    echo "Fallbacks: $llm_failure_count"
    echo "Average Duration: ${average_duration}ms"
    echo ""
    echo "Results saved to: $RESULTS_FILE"
} > "$SUMMARY_FILE"

echo -e "${GREEN}✅ Benchmark complete!${NC}" >&2
echo -e "${YELLOW}Results saved to:${NC}" >&2
echo -e "  JSON: ${BLUE}$RESULTS_FILE${NC}" >&2
echo -e "  Summary: ${BLUE}$SUMMARY_FILE${NC}" >&2
echo "" >&2

# Show warning if success rate is low
if (( $(echo "$success_rate < 70" | bc -l) )); then
    echo -e "${RED}⚠️  Warning: LLM success rate is below 70%${NC}" >&2
    echo -e "${YELLOW}Common causes:${NC}" >&2
    echo -e "  - Missing ANTHROPIC_API_KEY environment variable" >&2
    echo -e "  - API rate limiting" >&2
    echo -e "  - Network timeout issues" >&2
    echo -e "  - Invalid API credentials" >&2
fi