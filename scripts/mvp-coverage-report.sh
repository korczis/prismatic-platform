#!/usr/bin/env bash
set -euo pipefail
# MVP Readiness - Detailed Test Coverage Analysis
# Focuses on critical paths: Mycelium, Billing, Cache, PVM

set -Eeuo pipefail

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

PROJECT_ROOT="/Users/korczis/dev/prismatic-platform"
cd "$PROJECT_ROOT"

echo "==========================================================="
echo "🎯 MVP READINESS - COMPREHENSIVE COVERAGE ANALYSIS"
echo "==========================================================="
echo ""
echo "Target: 90%+ coverage on critical paths"
echo "Date: $(date '+%Y-%m-%d %H:%M:%S')"
echo ""

# 1. Count test files by critical path
echo "-----------------------------------------------------------"
echo "📁 Test File Inventory:"
echo "-----------------------------------------------------------"
echo ""

echo "1. Mycelial Routing (prismatic_web):"
MYCELIUM_TESTS=$(find apps/prismatic_web/test -name "*_test.exs" -type f | wc -l | tr -d ' ')
echo -e "   ${BLUE}${MYCELIUM_TESTS}${NC} test files"
echo "   Key files:"
find apps/prismatic_web/test/integration -name "*mycelium*" -o -name "*route*" 2>/dev/null | sed 's|.*/|     - |' || echo "     (none found)"

echo ""
echo "2. Billing & Stripe Integration (prismatic_web):"
BILLING_TESTS=$(find apps/prismatic_web/test -name "*billing*" -o -name "*stripe*" | wc -l | tr -d ' ')
echo -e "   ${BLUE}${BILLING_TESTS}${NC} test files"
echo "   Key files:"
find apps/prismatic_web/test -name "*billing*" -o -name "*stripe*" 2>/dev/null | sed 's|.*/|     - |' | head -10

echo ""
echo "3. Cache & Redis (prismatic_storage_redis, prismatic_web):"
CACHE_TESTS=$(find apps/prismatic_storage_redis/test apps/prismatic_web/test/prismatic_web/cache -name "*_test.exs" 2>/dev/null | wc -l | tr -d ' ')
echo -e "   ${BLUE}${CACHE_TESTS}${NC} test files"
echo "   Key files:"
find apps/prismatic_storage_redis/test apps/prismatic_web/test/prismatic_web/cache -name "*_test.exs" 2>/dev/null | sed 's|.*/|     - |' || echo "     (none found)"

echo ""
echo "4. PVM Kernel (prismatic_kernel):"
KERNEL_TESTS=$(find apps/prismatic_kernel/test -name "*_test.exs" -type f 2>/dev/null | wc -l | tr -d ' ')
echo -e "   ${BLUE}${KERNEL_TESTS}${NC} test files"

echo ""
echo "-----------------------------------------------------------"
echo "📊 Test Execution Analysis:"
echo "-----------------------------------------------------------"
echo ""

# Function to count test cases in files
count_tests() {
  local pattern=$1
  find apps -name "*_test.exs" -exec grep -h "$pattern" {} \; 2>/dev/null | wc -l | tr -d ' '
}

TOTAL_TEST_CASES=$(count_tests 'test "')
TOTAL_PROPERTY_TESTS=$(count_tests 'property "')
TOTAL_DOCTESTS=$(count_tests 'doctest ')

echo "Test Distribution:"
echo -e "  - Unit Tests: ${BLUE}${TOTAL_TEST_CASES}${NC}"
echo -e "  - Property Tests: ${BLUE}${TOTAL_PROPERTY_TESTS}${NC}"
echo -e "  - Doctests: ${BLUE}${TOTAL_DOCTESTS}${NC}"
echo ""

# 2. Check for critical path implementations
echo "-----------------------------------------------------------"
echo "🔍 Critical Path Implementation Coverage:"
echo "-----------------------------------------------------------"
echo ""

check_implementation() {
  local name=$1
  local path=$2
  local test_path=$3

  local impl_files=$(find "$path" -name "*.ex" -type f 2>/dev/null | wc -l | tr -d ' ')
  local test_files=$(find "$test_path" -name "*_test.exs" -type f 2>/dev/null | wc -l | tr -d ' ')

  if [ "$impl_files" -gt 0 ]; then
    local ratio=$(echo "scale=2; ($test_files / $impl_files) * 100" | bc)
    echo -e "$name:"
    echo -e "  Implementation files: ${BLUE}${impl_files}${NC}"
    echo -e "  Test files: ${BLUE}${test_files}${NC}"
    echo -e "  Test/Impl ratio: ${BLUE}${ratio}%${NC}"

    if (( $(echo "$test_files >= $impl_files" | bc -l) )); then
      echo -e "  Status: ${GREEN}✓ Well covered${NC}"
    else
      echo -e "  Status: ${YELLOW}⚠ Needs more tests${NC}"
    fi
  else
    echo -e "$name: ${RED}No implementation files found${NC}"
  fi
  echo ""
}

check_implementation "Mycelial Routing" \
  "apps/prismatic_web/lib/prismatic_web/live" \
  "apps/prismatic_web/test/integration"

check_implementation "Billing & Stripe" \
  "apps/prismatic_web/lib/prismatic_web" \
  "apps/prismatic_web/test/prismatic_web/billing"

check_implementation "Cache & Redis" \
  "apps/prismatic_storage_redis/lib" \
  "apps/prismatic_storage_redis/test"

check_implementation "PVM Kernel" \
  "apps/prismatic_kernel/lib/prismatic_kernel/core" \
  "apps/prismatic_kernel/test/prismatic_kernel/core"

# 3. Analyze test quality metrics
echo "-----------------------------------------------------------"
echo "📈 Test Quality Metrics:"
echo "-----------------------------------------------------------"
echo ""

# Count assertions
TOTAL_ASSERTIONS=$(find apps -name "*_test.exs" -exec grep -h 'assert\|refute' {} \; 2>/dev/null | wc -l | tr -d ' ')
echo -e "Total Assertions: ${BLUE}${TOTAL_ASSERTIONS}${NC}"

# Count mocks/stubs
TOTAL_MOCKS=$(find apps -name "*_test.exs" -exec grep -h 'Mock\|stub\|expect' {} \; 2>/dev/null | wc -l | tr -d ' ')
echo -e "Mock/Stub Usage: ${BLUE}${TOTAL_MOCKS}${NC}"

# Integration tests
INTEGRATION_TESTS=$(find apps -path "*/test/integration/*_test.exs" 2>/dev/null | wc -l | tr -d ' ')
echo -e "Integration Tests: ${BLUE}${INTEGRATION_TESTS}${NC}"

echo ""

# 4. Check for critical gaps
echo "-----------------------------------------------------------"
echo "⚠️  Critical Coverage Gaps:"
echo "-----------------------------------------------------------"
echo ""

# Check for files without tests
check_untested() {
  local name=$1
  local lib_path=$2
  local test_path=$3

  echo "Checking $name..."

  local untested=0
  for impl in $(find "$lib_path" -name "*.ex" -type f 2>/dev/null); do
    local basename=$(basename "$impl" .ex)
    local test_file=$(find "$test_path" -name "${basename}_test.exs" 2>/dev/null)

    if [ -z "$test_file" ]; then
      if [ $untested -eq 0 ]; then
        echo "  Untested modules:"
      fi
      echo "    - $(echo "$impl" | sed "s|$PROJECT_ROOT/||")"
      ((untested++))
    fi
  done

  if [ $untested -eq 0 ]; then
    echo -e "  ${GREEN}✓ All modules have tests${NC}"
  else
    echo -e "  ${YELLOW}⚠ $untested modules without tests${NC}"
  fi
  echo ""
}

check_untested "Billing" \
  "apps/prismatic_web/lib/prismatic_web/billing" \
  "apps/prismatic_web/test/prismatic_web/billing"

check_untested "Cache" \
  "apps/prismatic_web/lib/prismatic_web/cache" \
  "apps/prismatic_web/test/prismatic_web/cache"

# 5. Summary and recommendations
echo "-----------------------------------------------------------"
echo "📋 Summary & Recommendations:"
echo "-----------------------------------------------------------"
echo ""

TOTAL_TEST_FILES=$(find apps -name "*_test.exs" | wc -l | tr -d ' ')
echo -e "Total Test Files: ${BLUE}${TOTAL_TEST_FILES}${NC}"
echo -e "Test Cases (approx): ${BLUE}${TOTAL_TEST_CASES}${NC}"
echo -e "Assertions (approx): ${BLUE}${TOTAL_ASSERTIONS}${NC}"
echo ""

echo "Recommendations for 90%+ Coverage:"
echo ""
echo "1. ${YELLOW}Add missing tests${NC} for modules identified above"
echo "2. ${YELLOW}Run full coverage${NC} with: mix test --cover"
echo "3. ${YELLOW}Focus on critical paths${NC}:"
echo "   - Stripe webhook handling"
echo "   - Redis failover logic"
echo "   - PVM mode switching"
echo "   - Mycelial route resolution"
echo ""

echo "Next Steps:"
echo "  Run detailed coverage: mix test --cover --trace"
echo "  Generate HTML report: mix test --cover"
echo "  Review coverage/index.html for detailed metrics"
echo ""

echo "==========================================================="
echo "✅ Analysis Complete"
echo "==========================================================="
