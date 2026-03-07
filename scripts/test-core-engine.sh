#!/bin/bash
set -euo pipefail
# CORE Engine Test Suite Runner
#
# This script runs the comprehensive test suite for the CORE engine
# ensuring determinism, backwards compatibility, and performance standards.
#
# Usage:
#   ./scripts/test-core-engine.sh              # Run all tests
#   ./scripts/test-core-engine.sh ci           # Run CI tests only (fast)
#   ./scripts/test-core-engine.sh integration  # Run integration tests
#   ./scripts/test-core-engine.sh regression   # Run regression tests
#   ./scripts/test-core-engine.sh performance  # Run performance benchmarks
#   ./scripts/test-core-engine.sh determinism  # Run property-based tests
#   ./scripts/test-core-engine.sh full         # Run everything with verbose output

set -Eeuo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Function to print colored output
print_color() {
    local color=$1
    shift
    echo -e "${color}$@${NC}"
}

# Function to run tests with timing
run_test_suite() {
    local suite_name=$1
    local test_pattern=$2
    local extra_args="${3:-}"

    print_color "$BLUE" "\n=== Running $suite_name ==="

    start_time=$(date +%s)

    if mix test $test_pattern $extra_args --color; then
        end_time=$(date +%s)
        duration=$((end_time - start_time))
        print_color "$GREEN" "✅ $suite_name passed in ${duration}s"
        return 0
    else
        end_time=$(date +%s)
        duration=$((end_time - start_time))
        print_color "$RED" "❌ $suite_name failed after ${duration}s"
        return 1
    fi
}

# Main test execution
main() {
    local mode="${1:-all}"
    local failed=0

    print_color "$YELLOW" "🧪 CORE Engine Test Suite"
    print_color "$YELLOW" "========================="

    case $mode in
        ci)
            print_color "$BLUE" "Running CI tests (fast subset)..."
            run_test_suite "CI Tests" \
                "apps/prismatic_visitor_intelligence/test/ci" \
                "--only ci" || ((failed++))
            ;;

        integration)
            print_color "$BLUE" "Running integration tests..."
            run_test_suite "Integration Tests" \
                "apps/prismatic_visitor_intelligence/test/integration" \
                "--only integration" || ((failed++))
            ;;

        regression)
            print_color "$BLUE" "Running regression tests..."
            run_test_suite "Regression Tests" \
                "apps/prismatic_visitor_intelligence/test/regression" \
                "--only regression" || ((failed++))
            ;;

        performance|benchmark)
            print_color "$BLUE" "Running performance benchmarks..."
            run_test_suite "Performance Benchmarks" \
                "apps/prismatic_visitor_intelligence/test/performance" \
                "--only benchmark" || ((failed++))
            ;;

        determinism|property)
            print_color "$BLUE" "Running property-based tests..."
            run_test_suite "Property Tests" \
                "apps/prismatic_visitor_intelligence/test/property" \
                "--only property --max-runs 50" || ((failed++))
            ;;

        full)
            print_color "$BLUE" "Running FULL test suite with verbose output..."

            # Run each suite
            run_test_suite "CI Tests" \
                "apps/prismatic_visitor_intelligence/test/ci" \
                "--only ci" || ((failed++))

            run_test_suite "Integration Tests" \
                "apps/prismatic_visitor_intelligence/test/integration" \
                "--only integration" || ((failed++))

            run_test_suite "Regression Tests" \
                "apps/prismatic_visitor_intelligence/test/regression" \
                "--only regression" || ((failed++))

            run_test_suite "Property Tests" \
                "apps/prismatic_visitor_intelligence/test/property" \
                "--only property --max-runs 100" || ((failed++))

            run_test_suite "Performance Benchmarks" \
                "apps/prismatic_visitor_intelligence/test/performance" \
                "--only benchmark" || ((failed++))
            ;;

        all|*)
            print_color "$BLUE" "Running standard test suite..."

            # Run CI tests first (fastest, most critical)
            run_test_suite "CI Tests" \
                "apps/prismatic_visitor_intelligence/test/ci" \
                "--only ci" || ((failed++))

            if [ $failed -eq 0 ]; then
                # If CI passes, run integration
                run_test_suite "Integration Tests" \
                    "apps/prismatic_visitor_intelligence/test/integration" \
                    "--only integration" || ((failed++))
            fi

            if [ $failed -eq 0 ]; then
                # If integration passes, run regression
                run_test_suite "Regression Tests" \
                    "apps/prismatic_visitor_intelligence/test/regression" \
                    "--only regression" || ((failed++))
            fi

            if [ $failed -eq 0 ]; then
                # Finally run property tests
                run_test_suite "Property Tests (quick)" \
                    "apps/prismatic_visitor_intelligence/test/property" \
                    "--only property --max-runs 20" || ((failed++))
            fi
            ;;
    esac

    # Summary
    echo ""
    if [ $failed -eq 0 ]; then
        print_color "$GREEN" "========================================="
        print_color "$GREEN" "✅ ALL TESTS PASSED"
        print_color "$GREEN" "========================================="

        # Run quick performance check if all tests pass
        if [ "$mode" != "ci" ]; then
            print_color "$YELLOW" "\nRunning quick performance check..."
            mix run -e "
                alias PrismaticVisitorIntelligence.Core.CoreOrchestrator

                visitor = %{
                    id: \"perf_check\",
                    events: [
                        %{type: \"pageview\", url: \"/\"},
                        %{type: \"click\", element: \"button\"}
                    ]
                }

                # Warm up
                for _ <- 1..10, do: CoreOrchestrator.process(visitor, mode: :core)

                # Measure
                {lite_time, _} = :timer.tc(fn ->
                    for _ <- 1..100, do: CoreOrchestrator.process(visitor, mode: :lite)
                end)

                {core_time, _} = :timer.tc(fn ->
                    for _ <- 1..100, do: CoreOrchestrator.process(visitor, mode: :core)
                end)

                IO.puts(\"LITE: #{Float.round(lite_time / 100 / 1000, 2)}ms per request\")
                IO.puts(\"CORE: #{Float.round(core_time / 100 / 1000, 2)}ms per request\")
                IO.puts(\"Overhead: #{Float.round((core_time - lite_time) / 100 / 1000, 2)}ms\")
            " 2>/dev/null || true
        fi

        exit 0
    else
        print_color "$RED" "========================================="
        print_color "$RED" "❌ $failed TEST SUITE(S) FAILED"
        print_color "$RED" "========================================="
        exit 1
    fi
}

# Check if we're in the right directory
if [ ! -f "mix.exs" ]; then
    print_color "$RED" "Error: Must run from project root"
    exit 1
fi

# Compile first to catch any compilation errors
print_color "$YELLOW" "Compiling project..."
if ! mix compile --warnings-as-errors; then
    print_color "$RED" "Compilation failed!"
    exit 1
fi

# Run main with arguments
main "$@"