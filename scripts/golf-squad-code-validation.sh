#!/usr/bin/env bash
set -euo pipefail
#
# GOLF SQUAD - Code-Level Infrastructure Validation
# Validates mycelial intelligence deployment readiness without database
#
set -Eeuo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$PROJECT_ROOT"

echo "============================================================"
echo "GOLF SQUAD - CODE INFRASTRUCTURE VALIDATION"
echo "============================================================"
echo ""

GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m'

PASS=0
FAIL=0

check() {
  local name="$1"
  local command="$2"
  
  printf "%-60s" "  $name..."
  
  if eval "$command" > /dev/null 2>&1; then
    echo -e "${GREEN}PASS${NC}"
    ((PASS++))
    return 0
  else
    echo -e "${RED}FAIL${NC}"
    ((FAIL++))
    return 1
  fi
}

echo "OBJECTIVE 1: FEATURE FLAG INFRASTRUCTURE"
echo "============================================================"

check "FeatureFlags module exists" "test -f apps/prismatic/lib/prismatic/feature_flags.ex"
check "Application.ex updated" "grep -q 'FeatureFlags.init_table' apps/prismatic/lib/prismatic/application.ex"
check "FeatureFlags compiles" "mix compile apps/prismatic/lib/prismatic/feature_flags.ex"

echo ""
echo "OBJECTIVE 2: MONITORING INFRASTRUCTURE"
echo "============================================================"

check "MetricsStore module exists" "test -f apps/prismatic/lib/prismatic/osint/analytics/metrics_store.ex"
check "TelemetryCollector module exists" "test -f apps/prismatic/lib/prismatic/osint/analytics/telemetry_collector.ex"
check "Analytics dashboard route exists" "grep -q 'osint-analytics' apps/prismatic_web/lib/prismatic_web/router.ex"
check "OsintAnalyticsLive exists" "test -f apps/prismatic_web/lib/prismatic_web/live/osint_analytics_live.ex"

echo ""
echo "OBJECTIVE 3: MYCELIAL INTELLIGENCE COMPONENTS"
echo "============================================================"

check "OSINT.Core exists" "test -f apps/prismatic/lib/prismatic/osint/core.ex"
check "OSINT.SignalProcessor exists" "test -f apps/prismatic/lib/prismatic/osint/signal_processor.ex"
check "OSINT.Graph exists" "test -f apps/prismatic/lib/prismatic/osint/graph.ex"
check "OSINT.Fulltext exists" "test -f apps/prismatic/lib/prismatic/osint/fulltext.ex"
check "IR.Pipeline exists" "test -f apps/prismatic_ir_pvm/lib/ir_pipeline.ex"
check "PVM.Executor exists" "test -f apps/prismatic_ir_pvm/lib/pvm/executor.ex"

echo ""
echo "OBJECTIVE 4: MCP CLIENT INFRASTRUCTURE"
echo "============================================================"

check "MCP.Client stub exists" "test -f apps/prismatic_ir_pvm/lib/stubs/mcp_client_adapter.ex"
check "MCP.Exec.Server exists" "test -f apps/prismatic/lib/prismatic/mcp/exec/server.ex"
check "MCP.RateLimiter exists" "test -f apps/prismatic/lib/prismatic/mcp/rate_limiter.ex"

echo ""
echo "OBJECTIVE 5: COMPILATION VALIDATION"
echo "============================================================"

echo "  Clean compilation (this may take 30-60 seconds)..."
if mix clean && mix compile --warnings-as-errors --force > /tmp/golf-compile.log 2>&1; then
  echo -e "  Clean compilation...                                      ${GREEN}PASS${NC}"
  ((PASS++))
else
  echo -e "  Clean compilation...                                      ${RED}FAIL${NC}"
  echo "  Last 20 lines of compilation output:"
  tail -20 /tmp/golf-compile.log
  ((FAIL++))
fi

echo ""
echo "============================================================"
echo "VALIDATION SUMMARY"
echo "============================================================"
echo ""
echo -e "Tests Passed: ${GREEN}$PASS${NC}"
echo -e "Tests Failed: ${RED}$FAIL${NC}"
echo ""

if [ $FAIL -eq 0 ]; then
  echo -e "${GREEN}✅ ALL CODE VALIDATION CHECKS PASSED${NC}"
  echo ""
  echo "Infrastructure is READY for deployment."
  echo ""
  echo "GOLF SQUAD - MISSION COMPLETE ✅"
  exit 0
else
  echo -e "${RED}❌ CODE VALIDATION FAILED${NC}"
  echo ""
  echo "Review failures above."
  echo ""
  echo "GOLF SQUAD - MISSION INCOMPLETE ⚠️"
  exit 1
fi
