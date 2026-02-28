#!/bin/bash

# CER Platform Performance Benchmark Runner
# Executes comprehensive performance benchmarks for the CER compliance platform

set -e

BENCHMARK_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$BENCHMARK_DIR/../../../.." && pwd)"
RESULTS_DIR="$BENCHMARK_DIR/results"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Create results directory
mkdir -p "$RESULTS_DIR"

echo -e "${BLUE}=================================${NC}"
echo -e "${BLUE}CER Platform Performance Benchmarks${NC}"
echo -e "${BLUE}=================================${NC}"
echo -e "Timestamp: $TIMESTAMP"
echo -e "Results directory: $RESULTS_DIR"
echo

# Function to run a benchmark
run_benchmark() {
    local name=$1
    local script=$2
    local args="${3:-}"

    echo -e "${YELLOW}Running $name...${NC}"

    if [ -f "$BENCHMARK_DIR/$script" ]; then
        cd "$PROJECT_ROOT"

        # Run with timeout (30 minutes max per benchmark)
        if timeout 1800 mix run "$BENCHMARK_DIR/$script" $args > "$RESULTS_DIR/${name}_${TIMESTAMP}.log" 2>&1; then
            echo -e "${GREEN}✓ $name completed${NC}"
        else
            echo -e "${RED}✗ $name failed or timed out${NC}"
            echo "  Check $RESULTS_DIR/${name}_${TIMESTAMP}.log for details"
        fi
    else
        echo -e "${RED}✗ $script not found${NC}"
    fi

    echo
}

# Parse command line arguments
SUITE="${1:-all}"

case "$SUITE" in
    all)
        echo -e "${BLUE}Running all benchmark suites...${NC}\n"

        # Core benchmarks
        run_benchmark "core_operations" "cer_benchmark.exs"

        # API performance
        run_benchmark "api_performance" "api_benchmark.exs"

        # Load testing (normal profile only for 'all' suite)
        run_benchmark "load_test_normal" "load_test.exs" "normal"

        # Memory profiling
        run_benchmark "memory_profile" "memory_profile.exs"
        ;;

    core)
        run_benchmark "core_operations" "cer_benchmark.exs"
        ;;

    api)
        run_benchmark "api_performance" "api_benchmark.exs"
        ;;

    load)
        # Run all load profiles
        for profile in normal peak stress spike; do
            run_benchmark "load_test_$profile" "load_test.exs" "$profile"
        done
        ;;

    memory)
        run_benchmark "memory_profile" "memory_profile.exs"
        ;;

    quick)
        echo -e "${BLUE}Running quick benchmark suite (5 minutes)...${NC}\n"

        # Run shortened versions
        run_benchmark "core_quick" "cer_benchmark.exs"
        run_benchmark "api_quick" "api_benchmark.exs"
        ;;

    production)
        echo -e "${YELLOW}⚠️  Running production benchmarks against live system${NC}"
        echo -e "${YELLOW}This will generate real load on production!${NC}"
        echo -n "Are you sure? (yes/no): "
        read -r confirmation

        if [ "$confirmation" = "yes" ]; then
            export BENCHMARK_ENV=production
            export BENCHMARK_URL="https://prismatic-prod.fly.dev/cer"

            run_benchmark "prod_load_test" "load_test.exs" "normal"
            run_benchmark "prod_api_test" "api_benchmark.exs"
        else
            echo "Production benchmark cancelled"
            exit 0
        fi
        ;;

    *)
        echo -e "${RED}Unknown suite: $SUITE${NC}"
        echo
        echo "Available suites:"
        echo "  all        - Run all benchmarks (default)"
        echo "  core       - Core CER operations only"
        echo "  api        - API performance only"
        echo "  load       - Load testing (all profiles)"
        echo "  memory     - Memory profiling only"
        echo "  quick      - Quick 5-minute suite"
        echo "  production - Run against production (requires confirmation)"
        exit 1
        ;;
esac

# Generate summary report
echo -e "${BLUE}Generating summary report...${NC}"

cat > "$RESULTS_DIR/summary_${TIMESTAMP}.md" << EOF
# CER Platform Benchmark Results

**Date**: $(date)
**Suite**: $SUITE
**Environment**: ${BENCHMARK_ENV:-development}

## Results

EOF

# Add log file links
for log in "$RESULTS_DIR"/*_${TIMESTAMP}.log; do
    if [ -f "$log" ]; then
        basename=$(basename "$log")
        echo "- [${basename%.log}]($basename)" >> "$RESULTS_DIR/summary_${TIMESTAMP}.md"
    fi
done

# Add HTML reports if they exist
if ls "$RESULTS_DIR"/*.html 1> /dev/null 2>&1; then
    echo -e "\n## HTML Reports\n" >> "$RESULTS_DIR/summary_${TIMESTAMP}.md"
    for html in "$RESULTS_DIR"/*.html; do
        basename=$(basename "$html")
        echo "- [${basename%.html}]($basename)" >> "$RESULTS_DIR/summary_${TIMESTAMP}.md"
    done
fi

echo -e "${GREEN}=================================${NC}"
echo -e "${GREEN}Benchmarks Complete!${NC}"
echo -e "${GREEN}=================================${NC}"
echo
echo -e "Results saved to: ${BLUE}$RESULTS_DIR${NC}"
echo -e "Summary report: ${BLUE}$RESULTS_DIR/summary_${TIMESTAMP}.md${NC}"

# Check for performance regressions
if [ -f "$RESULTS_DIR/performance_report.md" ]; then
    echo
    echo -e "${YELLOW}Checking for performance regressions...${NC}"

    # Simple grep for FAIL indicators
    if grep -q "❌ FAIL" "$RESULTS_DIR/performance_report.md"; then
        echo -e "${RED}⚠️  Performance regressions detected!${NC}"
        grep "❌ FAIL" "$RESULTS_DIR/performance_report.md"
    else
        echo -e "${GREEN}✓ All performance targets met${NC}"
    fi
fi

echo
echo "To view detailed results:"
echo "  cat $RESULTS_DIR/summary_${TIMESTAMP}.md"
echo "  open $RESULTS_DIR/*.html  # For HTML reports"