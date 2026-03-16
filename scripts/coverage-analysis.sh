#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
# Comprehensive Test Coverage Analysis for MVP Readiness
# Target: 90%+ coverage on critical paths (mycelium, billing, cache)

set -Eeuo pipefail

echo "=================================================="
echo "🎯 MVP Readiness - Test Coverage Analysis"
echo "=================================================="
echo ""

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

# Initialize tracking variables
CRITICAL_APPS=(
  "prismatic_web"           # Mycelial routing
  "prismatic"               # Billing integration
  "prismatic_storage_redis" # Cache layer
  "prismatic_kernel"        # PVM core
  "prismatic_agents"        # Agent runtime
)

COVERAGE_THRESHOLD=90
TOTAL_PASS=0
TOTAL_FAIL=0

echo "Critical Apps for MVP:"
for app in "${CRITICAL_APPS[@]}"; do
  echo "  - $app"
done
echo ""

# Function to extract coverage percentage from mix test output
extract_coverage() {
  local app_path=$1
  local app_name=$(basename "$app_path")

  echo -n "Analyzing $app_name... "

  cd "$app_path"

  # Run tests with coverage
  local output=$(mix test --cover 2>&1 || true)

  # Extract coverage percentage
  local coverage=$(echo "$output" | grep -E "^\s+Coverage:" | grep -oE "[0-9]+\.[0-9]+" | head -1)

  if [ -z "$coverage" ]; then
    coverage="0.0"
  fi

  # Check if meets threshold
  if (( $(echo "$coverage >= $COVERAGE_THRESHOLD" | bc -l) )); then
    echo -e "${GREEN}✓ ${coverage}%${NC}"
    ((TOTAL_PASS++))
    return 0
  else
    echo -e "${RED}✗ ${coverage}% (below ${COVERAGE_THRESHOLD}%)${NC}"
    ((TOTAL_FAIL++))
    return 1
  fi
}

# Analyze each critical app
echo "=================================================="
echo "Coverage Analysis by Critical Path:"
echo "=================================================="
echo ""

cd ""

# 1. Mycelial Routing (prismatic_web)
echo "1. Mycelial Routing Layer:"
if [ -d "apps/prismatic_web" ]; then
  extract_coverage "apps/prismatic_web"
else
  echo -e "${RED}   App not found${NC}"
  ((TOTAL_FAIL++))
fi

# 2. Billing/Stripe Integration (prismatic)
echo ""
echo "2. Billing & Stripe Integration:"
if [ -d "apps/prismatic" ]; then
  extract_coverage "apps/prismatic"
else
  echo -e "${RED}   App not found${NC}"
  ((TOTAL_FAIL++))
fi

# 3. Cache/Redis Layer (prismatic_storage_redis)
echo ""
echo "3. Cache & Redis Layer:"
if [ -d "apps/prismatic_storage_redis" ]; then
  extract_coverage "apps/prismatic_storage_redis"
else
  echo -e "${RED}   App not found${NC}"
  ((TOTAL_FAIL++))
fi

# 4. PVM Kernel (prismatic_kernel)
echo ""
echo "4. PVM Kernel (REPL Integration):"
if [ -d "apps/prismatic_kernel" ]; then
  extract_coverage "apps/prismatic_kernel"
else
  echo -e "${RED}   App not found${NC}"
  ((TOTAL_FAIL++))
fi

# 5. Agent Runtime (prismatic_agents)
echo ""
echo "5. Agent Runtime:"
if [ -d "apps/prismatic_agents" ]; then
  extract_coverage "apps/prismatic_agents"
else
  echo -e "${RED}   App not found${NC}"
  ((TOTAL_FAIL++))
fi

# Summary
echo ""
echo "=================================================="
echo "📊 Coverage Summary:"
echo "=================================================="
echo ""
echo "Critical Apps Passing (≥${COVERAGE_THRESHOLD}%): ${TOTAL_PASS}/${#CRITICAL_APPS[@]}"
echo "Critical Apps Failing (<${COVERAGE_THRESHOLD}%): ${TOTAL_FAIL}/${#CRITICAL_APPS[@]}"
echo ""

if [ $TOTAL_FAIL -eq 0 ]; then
  echo -e "${GREEN}✅ MVP READINESS: PASS${NC}"
  echo "All critical paths have ≥${COVERAGE_THRESHOLD}% test coverage."
  exit 0
else
  echo -e "${RED}❌ MVP READINESS: FAIL${NC}"
  echo "Some critical paths are below ${COVERAGE_THRESHOLD}% coverage threshold."
  echo ""
  echo "Action Required:"
  echo "1. Review gaps in apps listed above"
  echo "2. Add tests for critical paths"
  echo "3. Re-run coverage analysis"
  exit 1
fi
