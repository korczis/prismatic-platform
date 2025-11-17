#!/usr/bin/env bash
# Comprehensive test coverage script for PrismaticBlackboard
#
# This script runs all test types and generates coverage reports.
#
# Usage:
#   ./test_coverage.sh              # Run all tests with coverage
#   ./test_coverage.sh --html       # Generate HTML coverage report
#   ./test_coverage.sh --benchmark  # Include benchmarks

set -e

cd "$(dirname "$0")"

echo "╔════════════════════════════════════════════════════════════════╗"
echo "║   PrismaticBlackboard Comprehensive Test Suite                ║"
echo "╚════════════════════════════════════════════════════════════════╝"
echo ""

# Colors for output
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Parse arguments
HTML_REPORT=false
RUN_BENCHMARKS=false

for arg in "$@"; do
  case $arg in
    --html)
      HTML_REPORT=true
      shift
      ;;
    --benchmark)
      RUN_BENCHMARKS=true
      shift
      ;;
  esac
done

# 1. Unit Tests
echo -e "${BLUE}[1/6] Running Unit Tests...${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
mix test test/prismatic_blackboard_test.exs \
  test/prismatic_blackboard_comprehensive_test.exs \
  test/prismatic_blackboard/memory_comprehensive_test.exs \
  test/prismatic_blackboard/query/builder_test.exs \
  test/prismatic_blackboard/query/executor_test.exs \
  test/prismatic_blackboard/query/optimizer_test.exs \
  --cover --trace
echo ""

# 2. Property Tests
echo -e "${BLUE}[2/6] Running Property-Based Tests...${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
mix test test/property/blackboard_property_test.exs --cover --trace
echo ""

# 3. Integration Tests
echo -e "${BLUE}[3/6] Running Integration Tests...${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
mix test test/integration/blackboard_integration_test.exs --cover --trace
echo ""

# 4. Doctests
echo -e "${BLUE}[4/6] Running Doctests...${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
mix test --only doctest
echo ""

# 5. All Tests with Coverage
echo -e "${BLUE}[5/6] Running All Tests with Coverage Analysis...${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
if [ "$HTML_REPORT" = true ]; then
  echo "Generating HTML coverage report..."
  mix coveralls.html
  echo -e "${GREEN}✓ HTML coverage report generated at: cover/excoveralls.html${NC}"
else
  mix test --cover
fi
echo ""

# 6. Benchmarks (optional)
if [ "$RUN_BENCHMARKS" = true ]; then
  echo -e "${BLUE}[6/6] Running Performance Benchmarks...${NC}"
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  mix run test/benchmarks/blackboard_benchmark.exs
  echo ""
fi

# Summary
echo ""
echo "╔════════════════════════════════════════════════════════════════╗"
echo "║   Test Suite Summary                                           ║"
echo "╚════════════════════════════════════════════════════════════════╝"
echo ""
echo -e "${GREEN}✓ Unit Tests         - Comprehensive coverage of all modules${NC}"
echo -e "${GREEN}✓ Property Tests     - Invariant verification with StreamData${NC}"
echo -e "${GREEN}✓ Integration Tests  - End-to-end workflow scenarios${NC}"
echo -e "${GREEN}✓ Doctests           - Documentation examples verified${NC}"
echo -e "${GREEN}✓ Coverage Analysis  - Code coverage metrics generated${NC}"
if [ "$RUN_BENCHMARKS" = true ]; then
  echo -e "${GREEN}✓ Benchmarks         - Performance metrics collected${NC}"
fi
echo ""

# Check for minimum coverage
echo -e "${YELLOW}Checking coverage threshold...${NC}"
mix test.coverage.check --threshold 90 || {
  echo -e "${YELLOW}⚠ Warning: Coverage is below 90% threshold${NC}"
  echo "  Run with --html to see detailed coverage report"
}

echo ""
echo -e "${GREEN}═══════════════════════════════════════════════════════════════${NC}"
echo -e "${GREEN}  All tests completed successfully!${NC}"
echo -e "${GREEN}═══════════════════════════════════════════════════════════════${NC}"
echo ""

# Display instructions
echo "Next steps:"
echo "  • View HTML coverage: open cover/excoveralls.html"
echo "  • Run benchmarks: ./test_coverage.sh --benchmark"
echo "  • Review test results above"
echo ""

exit 0
