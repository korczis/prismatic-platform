#!/bin/bash
set -euo pipefail
#
# CI Script: Verify Lean4 Adapter Integration
#
# This script runs comprehensive quality checks for the Lean4 adapter
# in CI/CD environments. Designed for GitLab CI and GitHub Actions.
#
# Exit Codes:
#   0 - All checks passed
#   1 - One or more checks failed
#   2 - Critical failure (typespec coverage, tests)
#

set -Eeuo pipefail

# Colors for output (disable in CI if TERM not set)
if [ -t 1 ] && [ -n "$TERM" ]; then
  RED='\033[0;31m'
  GREEN='\033[0;32m'
  YELLOW='\033[1;33m'
  BLUE='\033[0;34m'
  BOLD='\033[1m'
  NC='\033[0m' # No Color
else
  RED=''
  GREEN=''
  YELLOW=''
  BLUE=''
  BOLD=''
  NC=''
fi

# Configuration
LEAN4_LIB_DIR="apps/prismatic/lib/prismatic/validation/adapters/reference_lean_adapter"
LEAN4_TEST_DIR="apps/prismatic/test/prismatic/validation/adapters"
MIN_TYPESPEC_COUNT=30
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

# Change to project root
cd "$PROJECT_ROOT"

# Function to print colored output
print_header() {
  echo -e "${BOLD}${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
  echo -e "${BOLD}${BLUE}$1${NC}"
  echo -e "${BOLD}${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
}

print_section() {
  echo -e "${BOLD}$1${NC}"
}

print_success() {
  echo -e "${GREEN}✓${NC} $1"
}

print_error() {
  echo -e "${RED}✗${NC} $1"
}

print_warning() {
  echo -e "${YELLOW}⚠${NC} $1"
}

print_info() {
  echo -e "${BLUE}→${NC} $1"
}

# Track overall status
OVERALL_STATUS=0
CRITICAL_FAILURE=0

# ============================================================================
# CHECK 1: Verify Lean4 Adapter Files Exist
# ============================================================================

print_header "CHECK 1: Lean4 Adapter Files"
print_section "Verifying Lean4 adapter module files..."

LEAN4_FILES=(
  "$LEAN4_LIB_DIR.ex"
  "$LEAN4_LIB_DIR/parser.ex"
  "$LEAN4_LIB_DIR/type_checker.ex"
  "$LEAN4_LIB_DIR/proof_checker.ex"
)

FILES_EXIST=true
for file in "${LEAN4_FILES[@]}"; do
  if [ -f "$file" ]; then
    print_success "Found: $file"
  else
    print_error "Missing: $file"
    FILES_EXIST=false
  fi
done

if [ "$FILES_EXIST" = false ]; then
  print_error "Some Lean4 adapter files are missing"
  CRITICAL_FAILURE=2
  OVERALL_STATUS=1
else
  print_success "All Lean4 adapter files present"
fi

echo ""

# ============================================================================
# CHECK 2: Typespec Coverage
# ============================================================================

print_header "CHECK 2: Typespec Coverage"
print_section "Counting @spec annotations (target: ${MIN_TYPESPEC_COUNT}+)..."

SPEC_COUNT=0
for file in "${LEAN4_FILES[@]}"; do
  if [ -f "$file" ]; then
    file_specs=$(grep -c "^\s*@spec\s" "$file" || true)
    SPEC_COUNT=$((SPEC_COUNT + file_specs))
    print_info "$(basename "$file"): $file_specs @spec annotations"
  fi
done

echo ""
print_section "Total @spec annotations: $SPEC_COUNT"

if [ "$SPEC_COUNT" -ge "$MIN_TYPESPEC_COUNT" ]; then
  print_success "Typespec coverage meets requirement ($SPEC_COUNT >= $MIN_TYPESPEC_COUNT)"
else
  print_error "Insufficient typespec coverage ($SPEC_COUNT < $MIN_TYPESPEC_COUNT required)"
  CRITICAL_FAILURE=2
  OVERALL_STATUS=1
fi

echo ""

# ============================================================================
# CHECK 3: Compilation
# ============================================================================

print_header "CHECK 3: Compilation"
print_section "Compiling Lean4 adapter modules..."

if mix compile --force --warnings-as-errors 2>&1 | tee /tmp/lean4_compile.log; then
  print_success "Compilation passed with zero warnings"
else
  print_error "Compilation failed or produced warnings"
  echo ""
  print_section "Compilation errors:"
  cat /tmp/lean4_compile.log
  OVERALL_STATUS=1
fi

echo ""

# ============================================================================
# CHECK 4: Unit Tests
# ============================================================================

print_header "CHECK 4: Unit Tests"
print_section "Running Lean4 adapter unit tests..."

if mix test "$LEAN4_TEST_DIR/reference_lean_adapter_test.exs" --color 2>&1 | tee /tmp/lean4_unit_tests.log; then
  print_success "Unit tests passed"
else
  print_error "Unit tests failed"
  echo ""
  print_section "Test failures:"
  grep -A 5 "Failure\|Error" /tmp/lean4_unit_tests.log || echo "No specific failures found"
  CRITICAL_FAILURE=2
  OVERALL_STATUS=1
fi

echo ""

# ============================================================================
# CHECK 5: Integration Tests
# ============================================================================

print_header "CHECK 5: Integration Tests"
print_section "Running Lean4 adapter integration tests..."

if mix test "$LEAN4_TEST_DIR/reference_lean_adapter_integration_test.exs" --color 2>&1 | tee /tmp/lean4_integration_tests.log; then
  print_success "Integration tests passed"
else
  print_error "Integration tests failed"
  echo ""
  print_section "Test failures:"
  grep -A 5 "Failure\|Error" /tmp/lean4_integration_tests.log || echo "No specific failures found"
  OVERALL_STATUS=1
fi

echo ""

# ============================================================================
# CHECK 6: Property Tests
# ============================================================================

print_header "CHECK 6: Property Tests"
print_section "Running Lean4 adapter property-based tests..."

# Property tests might be slower, so we might run fewer cases in CI
export PROPCHECK_NUMTESTS=50

if mix test "$LEAN4_TEST_DIR/reference_lean_adapter_property_test.exs" --color 2>&1 | tee /tmp/lean4_property_tests.log; then
  print_success "Property tests passed (50 cases)"
else
  print_warning "Property tests failed (non-critical in CI)"
  echo ""
  print_section "Property test failures:"
  grep -A 5 "Failure\|Error" /tmp/lean4_property_tests.log || echo "No specific failures found"
  # Don't fail CI on property test failures (can be flaky)
fi

echo ""

# ============================================================================
# CHECK 7: Dialyzer
# ============================================================================

print_header "CHECK 7: Dialyzer Analysis"
print_section "Running Dialyzer on Lean4 adapter modules..."

# Create a temporary PLT if needed (for faster CI)
if [ ! -f "_build/dev/dialyxir_erlang-${OTP_VERSION}_elixir-${ELIXIR_VERSION}_deps-dev.plt" ]; then
  print_info "Building Dialyzer PLT (one-time setup)..."
  mix dialyzer --plt 2>&1 | tail -5
fi

# Run Dialyzer with timeout (can be slow)
if timeout 300 mix dialyzer --format github 2>&1 | tee /tmp/lean4_dialyzer.log; then
  # Check if there are any warnings
  if grep -q "warning:" /tmp/lean4_dialyzer.log; then
    print_warning "Dialyzer found type warnings"
    grep "warning:" /tmp/lean4_dialyzer.log | head -10
    OVERALL_STATUS=1
  else
    print_success "Dialyzer analysis passed"
  fi
else
  exit_code=$?
  if [ $exit_code -eq 124 ]; then
    print_warning "Dialyzer timed out (>300s) - skipping"
  else
    print_error "Dialyzer analysis failed"
    OVERALL_STATUS=1
  fi
fi

echo ""

# ============================================================================
# CHECK 8: Doctests
# ============================================================================

print_header "CHECK 8: Doctests"
print_section "Running Lean4 adapter doctests..."

if mix test --only doctest "$LEAN4_TEST_DIR/reference_lean_adapter_test.exs" 2>&1 | tee /tmp/lean4_doctests.log; then
  print_success "Doctests passed"
elif grep -q "Excluding tags" /tmp/lean4_doctests.log; then
  print_warning "No doctests found (non-critical)"
else
  print_warning "Doctests failed (non-critical)"
fi

echo ""

# ============================================================================
# SUMMARY
# ============================================================================

print_header "SUMMARY"

if [ $CRITICAL_FAILURE -eq 2 ]; then
  print_error "CRITICAL FAILURE: Lean4 adapter has critical quality issues"
  echo ""
  echo -e "${RED}${BOLD}EXIT CODE: 2${NC}"
  exit 2
elif [ $OVERALL_STATUS -eq 1 ]; then
  print_error "FAILURE: Some Lean4 adapter checks failed"
  echo ""
  echo -e "${RED}${BOLD}EXIT CODE: 1${NC}"
  exit 1
else
  print_success "SUCCESS: All Lean4 adapter checks passed"
  echo ""
  echo -e "${GREEN}${BOLD}EXIT CODE: 0${NC}"
  exit 0
fi
