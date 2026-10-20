#!/usr/bin/env bash
set -euo pipefail
# scripts/ci/test-quality-gates.sh
# Local testing script for quality gates (simulates CI environment)
# Usage: ./scripts/ci/test-quality-gates.sh

set -Eeuo pipefail

echo "🔍 Testing Quality Gates Locally (CI Simulation)..."
echo ""

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Track results
PASSED=0
FAILED=0
WARNINGS=0

# Function to run a check
run_check() {
  local name=$1
  local command=$2
  local allow_failure=${3:-false}

  echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
  echo -e "${BLUE}Running: $name${NC}"
  echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
  echo ""

  if eval "$command"; then
    echo ""
    echo -e "${GREEN}✅ $name: PASSED${NC}"
    PASSED=$((PASSED + 1))
    echo ""
    return 0
  else
    echo ""
    if [ "$allow_failure" = "true" ]; then
      echo -e "${YELLOW}⚠️  $name: FAILED (non-blocking)${NC}"
      WARNINGS=$((WARNINGS + 1))
      echo ""
      return 0
    else
      echo -e "${RED}❌ $name: FAILED${NC}"
      FAILED=$((FAILED + 1))
      echo ""
      return 1
    fi
  fi
}

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Starting Quality Gates Test Suite"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

# 1. Dependency Setup
run_check "Dependencies" "mix deps.get && mix deps.compile" false

# 2. Compilation Checks. compile.strict, because a root
# `mix compile --warnings-as-errors` exits 0 while a child app warns (#2070).
run_check "Compile (dev)" "MIX_ENV=dev mix compile.strict --force" false
run_check "Compile (test)" "MIX_ENV=test mix compile.strict --force" false
run_check "Compile (prod)" "MIX_ENV=prod mix compile.strict --force" false

# 3. Code Quality Checks
run_check "Credo (strict)" "mix credo --strict" true
run_check "Format Check" "mix format --check-formatted" true

# 4. Quality Gates (individual)
run_check "Memory Safety" "echo 'Running memory safety check...' && find apps -path '*/lib/*.ex' -type f -exec grep -l 'String\.to_atom(' {} + 2>/dev/null | wc -l" true
run_check "Timing Patterns" "echo 'Running timing pattern check...' && find apps -path '*/lib/*.ex' -type f -exec grep -l 'Process\.sleep' {} + 2>/dev/null | wc -l" true
run_check "TODO Triage" "echo 'Running TODO triage...' && find apps -path '*/lib/*.ex' -type f -exec grep -l '# TODO[^(]' {} + 2>/dev/null | wc -l" true

# 5. Comprehensive Quality Gates with JSON Report
run_check "Quality Gates CI (JSON)" "mix quality.gates_ci --output /tmp/quality-gates-test.json --format gitlab-ci" true

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Test Summary"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo -e "${GREEN}✅ Passed: $PASSED${NC}"
echo -e "${YELLOW}⚠️  Warnings: $WARNINGS${NC}"
echo -e "${RED}❌ Failed: $FAILED${NC}"
echo ""

if [ -f "/tmp/quality-gates-test.json" ]; then
  echo "📊 Quality Report Generated:"
  echo "   /tmp/quality-gates-test.json"
  echo ""
  echo "Preview:"
  cat /tmp/quality-gates-test.json | head -20
  echo ""
fi

if [ $FAILED -eq 0 ]; then
  echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
  echo -e "${GREEN}🎉 All critical checks passed!${NC}"
  echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
  exit 0
else
  echo -e "${RED}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
  echo -e "${RED}❌ $FAILED critical check(s) failed${NC}"
  echo -e "${RED}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
  exit 1
fi
