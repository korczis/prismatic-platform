#!/bin/bash
set -e

echo "================================"
echo "Comprehensive Test Suite"
echo "PrismaticLogicProlog"
echo "================================"
echo

# Colors for output
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

print_step() {
    echo -e "${BLUE}==>${NC} $1"
}

print_success() {
    echo -e "${GREEN}✓${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}⚠${NC} $1"
}

# Change to app directory
cd "$(dirname "$0")"

print_step "1. Unit Tests (excluding special test suites)"
mix test --exclude property --exclude benchmark --exclude edge_cases --exclude concurrent --exclude slow
print_success "Unit tests passed"
echo

print_step "2. Property-Based Tests"
mix test --only property
print_success "Property-based tests passed"
echo

print_step "3. Edge Case Tests"
mix test --only edge_cases
print_success "Edge case tests passed"
echo

print_step "4. Concurrency Tests"
mix test --only concurrent
print_success "Concurrency tests passed"
echo

print_step "5. Benchmark Tests (performance validation)"
print_warning "Running benchmarks (this may take a few minutes)..."
mix test --only benchmark
print_success "Benchmarks passed"
echo

print_step "6. Test Coverage Analysis"
mix test --cover --exclude benchmark
print_success "Coverage analysis complete"
echo

print_step "7. Compilation (all environments)"
echo "  - dev environment"
mix compile --warnings-as-errors --force
echo "  - test environment"
MIX_ENV=test mix compile --warnings-as-errors
echo "  - prod environment"
MIX_ENV=prod mix compile --warnings-as-errors
print_success "All environments compiled successfully"
echo

print_step "8. Static Analysis (Credo)"
mix credo --strict
print_success "Credo checks passed"
echo

print_step "9. Type Checking (Dialyzer)"
print_warning "Running Dialyzer (this may take several minutes on first run)..."
mix dialyzer
print_success "Dialyzer analysis passed"
echo

print_step "10. Documentation Generation"
mix docs
print_success "Documentation generated"
echo

echo "================================"
echo -e "${GREEN}✓ ALL TESTS PASSED!${NC}"
echo "================================"
echo
echo "Test Summary:"
echo "  ✓ Unit tests"
echo "  ✓ Property-based tests"
echo "  ✓ Edge case tests"
echo "  ✓ Concurrency tests"
echo "  ✓ Performance benchmarks"
echo "  ✓ Test coverage"
echo "  ✓ Compilation (dev/test/prod)"
echo "  ✓ Credo static analysis"
echo "  ✓ Dialyzer type checking"
echo "  ✓ Documentation"
echo
echo "Ready for integration with CHARLIE SQUAD!"
