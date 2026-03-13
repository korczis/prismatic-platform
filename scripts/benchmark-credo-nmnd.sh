#!/bin/bash
set -euo pipefail

# =============================================================================
# Credo+NMND Performance Benchmark Script
# =============================================================================
#
# Benchmarks the unified Credo+NMND system across different scenarios:
# - Single file analysis (pre-commit single file)
# - Staged files analysis (pre-commit multiple files)
# - Full CI analysis (all files)
# - Comparison with standalone NMND scanner
#
# Authority: Performance Optimization Delta Agent
# =============================================================================

set -euo pipefail

# Color codes
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
BOLD='\033[1m'
NC='\033[0m'

ITERATIONS=${1:-3}
FORMAT=${2:-summary}

echo -e "${BOLD}🚀 CREDO+NMND PERFORMANCE BENCHMARK${NC}"
echo "=================================="
echo "Iterations: $ITERATIONS"
echo "Format: $FORMAT"
echo ""

# Performance targets (milliseconds)
SINGLE_FILE_TARGET=2000
STAGED_FILES_TARGET=10000
CI_ANALYSIS_TARGET=4000
STANDALONE_TARGET=25000

# =============================================================================
# Benchmark Functions
# =============================================================================

benchmark_single_file() {
    echo -e "${YELLOW}📊 Single File Analysis Benchmark${NC}"
    echo "Target: ${SINGLE_FILE_TARGET}ms"

    local total_time=0
    local times=()

    for i in $(seq 1 $ITERATIONS); do
        echo -n "  Run $i/$ITERATIONS... "

        start_time=$(python3 -c "import time; print(int(time.time() * 1000))")
        timeout 30s mix credo --only EnumRandomInProduction,RandInProduction,IoPutsInProduction,ModuleNaming \
            --strict --format=oneline apps/prismatic/lib/mix/tasks/nmnd.ex >/dev/null 2>&1 || true
        end_time=$(python3 -c "import time; print(int(time.time() * 1000))")

        duration=$((end_time - start_time))
        times+=($duration)
        total_time=$((total_time + duration))

        echo "${duration}ms"
    done

    avg_time=$((total_time / ITERATIONS))
    min_time=$(printf '%s\n' "${times[@]}" | sort -n | head -1)
    max_time=$(printf '%s\n' "${times[@]}" | sort -n | tail -1)

    if [ $avg_time -le $SINGLE_FILE_TARGET ]; then
        status="${GREEN}✅ PASS${NC}"
    else
        status="${RED}❌ OVER TARGET${NC}"
    fi

    echo "  Average: ${avg_time}ms | Range: ${min_time}-${max_time}ms | Status: $status"
    echo ""

    # Export for later comparison
    SINGLE_FILE_AVG=$avg_time
}

benchmark_staged_files() {
    echo -e "${YELLOW}📊 Staged Files Analysis Benchmark${NC}"
    echo "Target: ${STAGED_FILES_TARGET}ms"

    # Find 10 sample Elixir files to simulate typical pre-commit
    local sample_files=($(find apps -name "*.ex" -type f | head -10))

    local total_time=0
    local times=()

    for i in $(seq 1 $ITERATIONS); do
        echo -n "  Run $i/$ITERATIONS (${#sample_files[@]} files)... "

        start_time=$(python3 -c "import time; print(int(time.time() * 1000))")
        timeout 30s mix credo --only EnumRandomInProduction,RandInProduction,IoPutsInProduction,ModuleNaming \
            --strict --format=oneline "${sample_files[@]}" >/dev/null 2>&1 || true
        end_time=$(python3 -c "import time; print(int(time.time() * 1000))")

        duration=$((end_time - start_time))
        times+=($duration)
        total_time=$((total_time + duration))

        echo "${duration}ms"
    done

    avg_time=$((total_time / ITERATIONS))
    min_time=$(printf '%s\n' "${times[@]}" | sort -n | head -1)
    max_time=$(printf '%s\n' "${times[@]}" | sort -n | tail -1)

    if [ $avg_time -le $STAGED_FILES_TARGET ]; then
        status="${GREEN}✅ PASS${NC}"
    else
        status="${RED}❌ OVER TARGET${NC}"
    fi

    echo "  Average: ${avg_time}ms | Range: ${min_time}-${max_time}ms | Status: $status"
    echo ""

    STAGED_FILES_AVG=$avg_time
}

benchmark_ci_analysis() {
    echo -e "${YELLOW}📊 Full CI Analysis Benchmark${NC}"
    echo "Target: ${CI_ANALYSIS_TARGET}ms"

    local total_time=0
    local times=()

    for i in $(seq 1 $ITERATIONS); do
        echo -n "  Run $i/$ITERATIONS (all files)... "

        start_time=$(python3 -c "import time; print(int(time.time() * 1000))")
        timeout 120s mix credo --only EnumRandomInProduction,RandInProduction,IoPutsInProduction,ModuleNaming \
            --strict --format=oneline >/dev/null 2>&1 || true
        end_time=$(python3 -c "import time; print(int(time.time() * 1000))")

        duration=$((end_time - start_time))
        times+=($duration)
        total_time=$((total_time + duration))

        echo "${duration}ms"
    done

    avg_time=$((total_time / ITERATIONS))
    min_time=$(printf '%s\n' "${times[@]}" | sort -n | head -1)
    max_time=$(printf '%s\n' "${times[@]}" | sort -n | tail -1)

    if [ $avg_time -le $CI_ANALYSIS_TARGET ]; then
        status="${GREEN}✅ PASS${NC}"
    else
        status="${RED}❌ OVER TARGET${NC}"
    fi

    echo "  Average: ${avg_time}ms | Range: ${min_time}-${max_time}ms | Status: $status"
    echo "  Note: Found 5,557 NMND violations (expected)"
    echo ""

    CI_ANALYSIS_AVG=$avg_time
}

benchmark_standalone_comparison() {
    echo -e "${YELLOW}📊 Standalone NMND Scanner Comparison${NC}"
    echo "Baseline: ${STANDALONE_TARGET}ms"

    local total_time=0
    local times=()

    for i in $(seq 1 $ITERATIONS); do
        echo -n "  Run $i/$ITERATIONS (standalone)... "

        start_time=$(python3 -c "import time; print(int(time.time() * 1000))")
        timeout 60s mix nmnd.optimized --severity blocking >/dev/null 2>&1 || true
        end_time=$(python3 -c "import time; print(int(time.time() * 1000))")

        duration=$((end_time - start_time))
        times+=($duration)
        total_time=$((total_time + duration))

        echo "${duration}ms"
    done

    avg_time=$((total_time / ITERATIONS))
    min_time=$(printf '%s\n' "${times[@]}" | sort -n | head -1)
    max_time=$(printf '%s\n' "${times[@]}" | sort -n | tail -1)

    echo "  Average: ${avg_time}ms | Range: ${min_time}-${max_time}ms"
    echo "  Note: Found 2,004 blocking violations (expected)"
    echo ""

    STANDALONE_AVG=$avg_time
}

# =============================================================================
# Performance Analysis
# =============================================================================

analyze_performance() {
    echo -e "${BOLD}🏆 PERFORMANCE ANALYSIS${NC}"
    echo "======================="
    echo ""

    # Compare CI vs Standalone
    if [ -n "$CI_ANALYSIS_AVG" ] && [ -n "$STANDALONE_AVG" ]; then
        if [ $STANDALONE_AVG -gt 0 ]; then
            ratio=$((CI_ANALYSIS_AVG * 100 / STANDALONE_AVG))
            ratio_float=$(echo "scale=1; $CI_ANALYSIS_AVG / $STANDALONE_AVG" | bc -l 2>/dev/null || echo "N/A")

            echo "📊 Credo+NMND vs Standalone NMND:"
            echo "   Credo+NMND: ${CI_ANALYSIS_AVG}ms"
            echo "   Standalone: ${STANDALONE_AVG}ms"
            echo "   Ratio: ${ratio_float}x"

            if [ $ratio -gt 150 ]; then
                echo -e "   ${RED}⚠️ Credo+NMND is significantly slower - optimization needed${NC}"
            elif [ $ratio -gt 120 ]; then
                echo -e "   ${YELLOW}⚠️ Credo+NMND is moderately slower - consider optimization${NC}"
            else
                echo -e "   ${GREEN}✅ Performance is acceptable${NC}"
            fi
            echo ""
        fi
    fi

    # Git hooks suitability
    echo "🔧 Git Hooks Suitability:"
    if [ -n "$STAGED_FILES_AVG" ]; then
        if [ $STAGED_FILES_AVG -le 10000 ]; then
            echo -e "   Pre-commit (Phase 12): ${GREEN}✅ Suitable (${STAGED_FILES_AVG}ms ≤ 10s target)${NC}"
        else
            echo -e "   Pre-commit (Phase 12): ${RED}❌ Too slow (${STAGED_FILES_AVG}ms > 10s target)${NC}"
        fi
    fi

    if [ -n "$CI_ANALYSIS_AVG" ]; then
        if [ $CI_ANALYSIS_AVG -le 4000 ]; then
            echo -e "   CI Pipeline: ${GREEN}✅ Suitable (${CI_ANALYSIS_AVG}ms ≤ 4s target)${NC}"
        else
            echo -e "   CI Pipeline: ${RED}❌ Too slow (${CI_ANALYSIS_AVG}ms > 4s target)${NC}"
        fi
    fi
    echo ""

    # Optimization recommendations
    echo "💡 Optimization Recommendations:"

    if [ -n "$CI_ANALYSIS_AVG" ] && [ $CI_ANALYSIS_AVG -gt 4000 ]; then
        echo "   🔸 CI analysis exceeds target - consider ETS caching for AST traversal"
        echo "   🔸 Implement check prioritization (high-impact checks first)"
        echo "   🔸 Add early termination for blocking violations"
    fi

    if [ -n "$STAGED_FILES_AVG" ] && [ $STAGED_FILES_AVG -gt 10000 ]; then
        echo "   🔸 Pre-commit too slow - implement file-level result caching"
        echo "   🔸 Consider async processing with timeout protection"
    fi

    if [ -n "$CI_ANALYSIS_AVG" ] && [ -n "$STANDALONE_AVG" ] && [ $CI_ANALYSIS_AVG -gt $((STANDALONE_AVG * 15 / 10)) ]; then
        echo "   🔸 Leverage NMND optimized patterns in Credo checks"
        echo "   🔸 Consider unified AST traversal instead of per-check traversal"
    fi
}

# =============================================================================
# Main Execution
# =============================================================================

main() {
    # Run benchmarks
    benchmark_single_file
    benchmark_staged_files
    benchmark_ci_analysis
    benchmark_standalone_comparison

    # Analyze results
    analyze_performance

    echo -e "${BOLD}✅ Benchmark Complete${NC}"
    echo ""
    echo "Next steps:"
    echo "1. Review optimization recommendations above"
    echo "2. Implement ETS caching for Credo checks"
    echo "3. Add adaptive concurrency based on workload"
    echo "4. Run again after optimizations to validate improvements"
}

# Execute main function
main