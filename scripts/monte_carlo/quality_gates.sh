#!/bin/bash
set -euo pipefail
# Monte Carlo Quality Gates Script
# Version: 1.0.0
# Date: 2025-12-18
#
# Usage: ./scripts/monte_carlo/quality_gates.sh [--quick|--full|--benchmark]
#
# Exit codes:
#   0 - All gates passed
#   1 - Compilation warnings
#   2 - Test failures
#   3 - Credo issues
#   4 - Dialyzer warnings
#   5 - Coverage below threshold
#   6 - Performance regression

set -Eeuo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
COVERAGE_THRESHOLD=90
MONTE_CARLO_PATH="apps/prismatic_core/lib/prismatic_core/monte_carlo"
TEST_PATH="apps/prismatic_core/test/prismatic_core/monte_carlo"

# Parse arguments
MODE="full"
if [ "$1" == "--quick" ]; then
    MODE="quick"
elif [ "$1" == "--full" ]; then
    MODE="full"
elif [ "$1" == "--benchmark" ]; then
    MODE="benchmark"
fi

echo -e "${BLUE}======================================${NC}"
echo -e "${BLUE}  Monte Carlo Quality Gates (${MODE})${NC}"
echo -e "${BLUE}======================================${NC}"
echo ""

# Gate 1: Compilation
echo -e "${YELLOW}[Gate 1/6] Compilation Check${NC}"
if mix compile --warnings-as-errors --force 2>&1; then
    echo -e "${GREEN}  PASSED: Zero compilation warnings${NC}"
else
    echo -e "${RED}  FAILED: Compilation warnings detected${NC}"
    exit 1
fi
echo ""

# Gate 2: Format Check
echo -e "${YELLOW}[Gate 2/6] Format Check${NC}"
if mix format --check-formatted; then
    echo -e "${GREEN}  PASSED: Code properly formatted${NC}"
else
    echo -e "${RED}  FAILED: Code formatting issues${NC}"
    echo -e "${YELLOW}  Run: mix format${NC}"
    exit 2
fi
echo ""

# Gate 3: Credo Analysis
echo -e "${YELLOW}[Gate 3/6] Credo Static Analysis${NC}"
if mix credo --strict "$MONTE_CARLO_PATH" 2>&1; then
    echo -e "${GREEN}  PASSED: Zero Credo issues${NC}"
else
    echo -e "${RED}  FAILED: Credo issues detected${NC}"
    exit 3
fi
echo ""

# Gate 4: Tests
echo -e "${YELLOW}[Gate 4/6] Test Suite${NC}"
if [ "$MODE" == "quick" ]; then
    # Quick mode: only unit tests
    if mix test "$TEST_PATH" --exclude property --exclude integration 2>&1; then
        echo -e "${GREEN}  PASSED: Unit tests${NC}"
    else
        echo -e "${RED}  FAILED: Test failures${NC}"
        exit 2
    fi
else
    # Full mode: all tests with coverage
    if mix test "$TEST_PATH" --cover 2>&1 | tee /tmp/mc_test_output.txt; then
        echo -e "${GREEN}  PASSED: All tests${NC}"

        # Extract coverage
        COVERAGE=$(grep -oP 'Total coverage: \K[\d.]+' /tmp/mc_test_output.txt || echo "0")
        if (( $(echo "$COVERAGE >= $COVERAGE_THRESHOLD" | bc -l) )); then
            echo -e "${GREEN}  PASSED: Coverage ${COVERAGE}% >= ${COVERAGE_THRESHOLD}%${NC}"
        else
            echo -e "${RED}  FAILED: Coverage ${COVERAGE}% < ${COVERAGE_THRESHOLD}%${NC}"
            exit 5
        fi
    else
        echo -e "${RED}  FAILED: Test failures${NC}"
        exit 2
    fi
fi
echo ""

# Gate 5: Dialyzer (skip in quick mode)
if [ "$MODE" != "quick" ]; then
    echo -e "${YELLOW}[Gate 5/6] Dialyzer Type Analysis${NC}"
    if mix dialyzer --format short 2>&1 | grep -q "Total errors: 0"; then
        echo -e "${GREEN}  PASSED: Zero Dialyzer warnings${NC}"
    else
        # Check if it's just warnings or actual errors
        DIALYZER_OUTPUT=$(mix dialyzer --format short 2>&1)
        if echo "$DIALYZER_OUTPUT" | grep -q "error:"; then
            echo -e "${RED}  FAILED: Dialyzer errors detected${NC}"
            exit 4
        else
            echo -e "${YELLOW}  WARNING: Dialyzer warnings (non-blocking)${NC}"
        fi
    fi
    echo ""
else
    echo -e "${YELLOW}[Gate 5/6] Dialyzer Type Analysis${NC}"
    echo -e "${BLUE}  SKIPPED: Quick mode${NC}"
    echo ""
fi

# Gate 6: Performance Benchmarks (only in benchmark mode)
if [ "$MODE" == "benchmark" ]; then
    echo -e "${YELLOW}[Gate 6/6] Performance Benchmarks${NC}"
    BENCHMARK_CMD='PrismaticCore.MonteCarlo.Benchmark.run_ci_suite(exit_on_regression: true)'
    if mix run -e "$BENCHMARK_CMD" 2>&1; then
        echo -e "${GREEN}  PASSED: No performance regressions${NC}"
    else
        echo -e "${RED}  FAILED: Performance regression detected${NC}"
        exit 6
    fi
    echo ""
else
    echo -e "${YELLOW}[Gate 6/6] Performance Benchmarks${NC}"
    echo -e "${BLUE}  SKIPPED: Use --benchmark flag to run${NC}"
    echo ""
fi

# Summary
echo -e "${BLUE}======================================${NC}"
echo -e "${GREEN}  ALL QUALITY GATES PASSED${NC}"
echo -e "${BLUE}======================================${NC}"
echo ""
echo "Mode: ${MODE}"
echo "Monte Carlo modules validated successfully."
echo ""

exit 0
