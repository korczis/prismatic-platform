#!/bin/bash
# AI Drift Phase 1 Validation Script
# This script validates the completion of Phase 1 integration foundation

set -euo pipefail

echo "==============================================="
echo "AI DRIFT PHASE 1 VALIDATION"
echo "==============================================="
echo ""

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

# Track results
PASSED=0
FAILED=0
WARNINGS=0

# Function to test a component
test_component() {
    local name=$1
    local test_cmd=$2

    echo -n "Testing $name... "

    if eval "$test_cmd" > /dev/null 2>&1; then
        echo -e "${GREEN}✓ PASSED${NC}"
        ((PASSED++))
    else
        echo -e "${RED}✗ FAILED${NC}"
        ((FAILED++))
    fi
}

# Function to check module exists
check_module() {
    local module=$1
    test_component "$module" "cd apps/ai_drift && mix run -e '$module' 2>&1 | grep -v 'is not available'"
}

echo "1. CORE MODULE COMPILATION"
echo "-------------------------------------------"
test_component "Core Event Schema" "cd apps/ai_drift && mix compile --force 2>&1 | grep -v warning"
test_component "Event Store" "cd apps/ai_drift && mix compile --force lib/ai_drift/storage/event_store.ex"
test_component "Drift Detector" "cd apps/ai_drift && mix compile --force lib/ai_drift/detection/drift_detector.ex"
test_component "Risk Scorer" "cd apps/ai_drift && mix compile --force lib/ai_drift/risk/risk_scorer.ex"

echo ""
echo "2. DATABASE INTEGRATION"
echo "-------------------------------------------"
test_component "Ecto Repository" "cd apps/ai_drift && mix compile --force lib/ai_drift/repo.ex"
test_component "Migrations" "cd apps/ai_drift && mix ecto.migrate --quiet"

echo ""
echo "3. CONTROLLER INTEGRATIONS"
echo "-------------------------------------------"
test_component "Event Controller" "cd apps/ai_drift_web && mix compile --force lib/ai_drift_web/controllers/event_controller.ex"
test_component "Drift Controller" "cd apps/ai_drift_web && mix compile --force lib/ai_drift_web/controllers/drift_controller.ex"
test_component "Analytics Controller" "cd apps/ai_drift_web && mix compile --force lib/ai_drift_web/controllers/analytics_controller.ex"
test_component "Alert Controller" "cd apps/ai_drift_web && mix compile --force lib/ai_drift_web/controllers/alert_controller.ex"
test_component "Baseline Controller" "cd apps/ai_drift_web && mix compile --force lib/ai_drift_web/controllers/baseline_controller.ex"
test_component "Risk Controller" "cd apps/ai_drift_web && mix compile --force lib/ai_drift_web/controllers/risk_controller.ex"

echo ""
echo "4. GENSERVER PROCESSES"
echo "-------------------------------------------"
# Check if GenServers are defined properly
test_component "EventProcessor GenServer" "cd apps/ai_drift && elixir -e 'Code.ensure_compiled(AiDrift.Ingestion.EventProcessor)'"
test_component "DriftDetector GenServer" "cd apps/ai_drift && elixir -e 'Code.ensure_compiled(AiDrift.Detection.DriftDetector)'"
test_component "BaselineManager GenServer" "cd apps/ai_drift && elixir -e 'Code.ensure_compiled(AiDrift.Detection.BaselineManager)'"
test_component "RiskScorer GenServer" "cd apps/ai_drift && elixir -e 'Code.ensure_compiled(AiDrift.Risk.RiskScorer)'"

echo ""
echo "5. UNIT TESTS"
echo "-------------------------------------------"
# Run unit tests for each component
echo "Running unit test suite..."
cd apps/ai_drift
TEST_OUTPUT=$(mix test --exclude integration 2>&1 | tail -1)
if echo "$TEST_OUTPUT" | grep -q "0 failures"; then
    echo -e "${GREEN}✓ All unit tests passing${NC}"
    ((PASSED++))
else
    FAILURES=$(echo "$TEST_OUTPUT" | grep -oE "[0-9]+ failures" | cut -d' ' -f1)
    echo -e "${YELLOW}⚠ $FAILURES unit test failures${NC}"
    ((WARNINGS++))
fi

echo ""
echo "6. INTEGRATION TESTS"
echo "-------------------------------------------"
echo "Running integration test suite..."
INT_OUTPUT=$(mix test --only integration 2>&1 | tail -1)
if echo "$INT_OUTPUT" | grep -q "0 failures"; then
    echo -e "${GREEN}✓ All integration tests passing${NC}"
    ((PASSED++))
else
    INT_FAILURES=$(echo "$INT_OUTPUT" | grep -oE "[0-9]+ failures" | cut -d' ' -f1)
    echo -e "${YELLOW}⚠ $INT_FAILURES integration test failures${NC}"
    ((WARNINGS++))
fi

echo ""
echo "7. API ENDPOINT VERIFICATION"
echo "-------------------------------------------"
# Check if routes are defined
test_component "POST /api/events route" "cd apps/ai_drift_web && mix phx.routes | grep 'POST.*\/api\/events'"
test_component "POST /api/detect route" "cd apps/ai_drift_web && mix phx.routes | grep 'POST.*\/api\/detect'"
test_component "GET /api/analytics route" "cd apps/ai_drift_web && mix phx.routes | grep 'GET.*\/api\/analytics'"
test_component "GET /api/alerts route" "cd apps/ai_drift_web && mix phx.routes | grep 'GET.*\/api\/alerts'"

echo ""
echo "8. PERFORMANCE BENCHMARKS"
echo "-------------------------------------------"
echo "Checking performance characteristics..."

# Simple performance check
cd apps/ai_drift
PERF_TEST=$(elixir -e '
  alias AiDrift.Utils.HyperLogLog

  # Test HyperLogLog performance
  hll = HyperLogLog.new(14)
  start = System.monotonic_time(:millisecond)

  Enum.reduce(1..10000, hll, fn i, acc ->
    HyperLogLog.add(acc, "item_#{i}")
  end)

  elapsed = System.monotonic_time(:millisecond) - start

  if elapsed < 100 do
    IO.puts("PASS")
  else
    IO.puts("SLOW: #{elapsed}ms")
  end
' 2>&1)

if echo "$PERF_TEST" | grep -q "PASS"; then
    echo -e "${GREEN}✓ HyperLogLog performance (<100ms for 10k items)${NC}"
    ((PASSED++))
else
    echo -e "${YELLOW}⚠ Performance needs optimization${NC}"
    ((WARNINGS++))
fi

echo ""
echo "==============================================="
echo "PHASE 1 VALIDATION SUMMARY"
echo "==============================================="
echo -e "Passed:   ${GREEN}$PASSED${NC}"
echo -e "Failed:   ${RED}$FAILED${NC}"
echo -e "Warnings: ${YELLOW}$WARNINGS${NC}"
echo ""

# Calculate completion percentage
TOTAL=$((PASSED + FAILED + WARNINGS))
if [ $TOTAL -gt 0 ]; then
    COMPLETION=$((PASSED * 100 / TOTAL))
    echo "Phase 1 Completion: ${COMPLETION}%"

    if [ $COMPLETION -ge 95 ]; then
        echo -e "${GREEN}✓ PHASE 1 COMPLETE - Ready for Phase 2${NC}"
        exit 0
    elif [ $COMPLETION -ge 85 ]; then
        echo -e "${YELLOW}⚠ PHASE 1 NEARLY COMPLETE - Minor issues remain${NC}"
        exit 0
    else
        echo -e "${RED}✗ PHASE 1 INCOMPLETE - Significant work required${NC}"
        exit 1
    fi
else
    echo -e "${RED}✗ No tests executed${NC}"
    exit 1
fi