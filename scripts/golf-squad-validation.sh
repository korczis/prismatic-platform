#!/usr/bin/env bash
set -euo pipefail
#
# GOLF SQUAD - Infrastructure Validation Script
# Comprehensive validation for mycelial intelligence deployment readiness
#
# Usage:
#   ./scripts/golf-squad-validation.sh
#
# Exit codes:
#   0 - All checks passed
#   1 - Critical failure detected
#

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

echo "============================================================"
echo "GOLF SQUAD - INFRASTRUCTURE VALIDATION"
echo "============================================================"
echo ""
echo "Mission: Validate deployment readiness for mycelial intelligence"
echo "Platform: Prismatic OSINT MVR Intelligence System"
echo ""

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

VALIDATION_PASSED=0
VALIDATION_FAILED=0

# Under `set -e` three things here used to kill the script before the summary
# (GitLab #2109, the sibling of #2073):
#   - `output=$(cmd)` with a failing cmd aborted at the assignment, so the
#     `exit_code=$?` check and the "Error:" line below it never ran;
#   - `((VALIDATION_PASSED++))` on a zero counter returns 1 and aborted at the
#     first PASS;
#   - `return 1` from a check called as a plain statement aborted at the first
#     FAIL.
# A check records its verdict in the counters and returns 0; the summary at the
# end turns VALIDATION_FAILED into the exit status.
check() {
  local name="$1"
  local command="$2"

  printf "%-60s" "  $name..."

  if eval "$command" > /dev/null 2>&1; then
    echo -e "${GREEN}PASS${NC}"
    VALIDATION_PASSED=$((VALIDATION_PASSED + 1))
  else
    echo -e "${RED}FAIL${NC}"
    VALIDATION_FAILED=$((VALIDATION_FAILED + 1))
  fi
  return 0
}

check_with_output() {
  local name="$1"
  local command="$2"
  local output
  local exit_code=0

  printf "%-60s" "  $name..."

  output=$(eval "$command" 2>&1) || exit_code=$?

  if [ "$exit_code" -eq 0 ]; then
    echo -e "${GREEN}PASS${NC}"
    VALIDATION_PASSED=$((VALIDATION_PASSED + 1))
  else
    echo -e "${RED}FAIL${NC}"
    echo "    Error (exit $exit_code): $output"
    VALIDATION_FAILED=$((VALIDATION_FAILED + 1))
  fi
  return 0
}

# Every check must be able to fail. `mix run -e EXPR` exits 0 whenever EXPR
# does not raise, so an expression that only evaluates to false or to an error
# tuple always passed:
#   - Code.ensure_loaded/1 returns {:error, :nofile} for a missing module;
#     Code.ensure_loaded!/1 raises;
#   - Repo.__adapter__/0 never touches the database; Repo.query!/1 does;
#   - a boolean expression needs an explicit System.halt(1) on false.
# Migrations are up to date only when none is listed as down; one "up" line
# used to be enough.
migrations_all_up() {
  local listing
  listing=$(mix ecto.migrations 2>&1) || return 1
  grep -qE '^[[:space:]]*up[[:space:]]' <<<"$listing" || return 1
  ! grep -qE '^[[:space:]]*down[[:space:]]' <<<"$listing"
}

echo "OBJECTIVE 1: DATABASE ASSESSMENT"
echo "============================================================"

cd "$PROJECT_ROOT"

check "Database reachable" "mix run -e 'Prismatic.Repo.query!(\"SELECT 1\")'"
check "Migrations up to date" "migrations_all_up"
check "MCP Blackboard tables exist" \
  "mix run -e ':ets.whereis(:mcp_blackboard) != :undefined or System.halt(1)'"

echo ""
echo "OBJECTIVE 2: FEATURE FLAG VALIDATION"
echo "============================================================"

check "FeatureFlags module compiles" "mix run -e 'Code.ensure_loaded!(Prismatic.FeatureFlags)'"
# Each `mix run` is a fresh VM, so a check that reads a flag sets it first,
# and every result is matched: a bare call passed whatever it returned.
FF="Prismatic.FeatureFlags"
check "ETS table initialization" "mix run -e ':ok = $FF.init_table()'"
check "Enable flag functionality" \
  "mix run -e ':ok = $FF.enable(:test_flag, percentage: 50)'"
check "Check flag functionality" \
  "mix run -e ':ok = $FF.enable(:test_flag, percentage: 100); true = $FF.enabled?(:test_flag)'"
check "Disable flag functionality" \
  "mix run -e ':ok = $FF.disable(:test_flag); false = $FF.enabled?(:test_flag)'"
check "Status query functionality" \
  "mix run -e ':ok = $FF.enable(:test_flag, percentage: 50); {:ok, %{percentage: 50}} = $FF.status(:test_flag)'"

echo ""
echo "OBJECTIVE 3: MONITORING INFRASTRUCTURE"
echo "============================================================"

check "Analytics MetricsStore module" "mix run -e 'Code.ensure_loaded!(Prismatic.OSINT.Analytics.MetricsStore)'"
check "Analytics TelemetryCollector module" "mix run -e 'Code.ensure_loaded!(Prismatic.OSINT.Analytics.TelemetryCollector)'"
check "Analytics dashboard route exists" "grep -q 'osint-analytics' apps/prismatic_web/lib/prismatic_web/router.ex"
check "OSINT analytics LiveView exists" "test -f apps/prismatic_web/lib/prismatic_web/live/osint_analytics_live.ex"

echo ""
echo "OBJECTIVE 4: COMPILATION VALIDATION"
echo "============================================================"

check_with_output "Clean compilation (dev)" "mix clean && mix compile --warnings-as-errors --force"
check_with_output "Test environment compilation" "MIX_ENV=test mix compile --warnings-as-errors"
check_with_output "Production environment compilation" "MIX_ENV=prod mix compile --warnings-as-errors"

echo ""
echo "OBJECTIVE 5: MYCELIAL INTELLIGENCE COMPONENTS"
echo "============================================================"

check "OSINT.Core module" "mix run -e 'Code.ensure_loaded!(Prismatic.OSINT.Core)'"
check "OSINT.SignalProcessor module" "mix run -e 'Code.ensure_loaded!(Prismatic.OSINT.SignalProcessor)'"
check "OSINT.Graph module" "mix run -e 'Code.ensure_loaded!(Prismatic.OSINT.Graph)'"
check "OSINT.Fulltext module" "mix run -e 'Code.ensure_loaded!(Prismatic.OSINT.Fulltext)'"
check "IR.Pipeline module" "mix run -e 'Code.ensure_loaded!(IR.Pipeline)'"
check "PVM.Executor module" "mix run -e 'Code.ensure_loaded!(PVM.Executor)'"

echo ""
echo "OBJECTIVE 6: MCP CLIENT CONNECTIVITY"
echo "============================================================"

check "MCP Client module" "mix run -e 'Code.ensure_loaded!(Prismatic.MCP.Client)'"
check "MCP Exec Server" "mix run -e 'Code.ensure_loaded!(Prismatic.MCP.Exec.Server)'"
check "MCP RateLimiter" "mix run -e 'Code.ensure_loaded!(Prismatic.MCP.RateLimiter)'"

echo ""
echo "============================================================"
echo "VALIDATION SUMMARY"
echo "============================================================"
echo ""
echo -e "Tests Passed: ${GREEN}$VALIDATION_PASSED${NC}"
echo -e "Tests Failed: ${RED}$VALIDATION_FAILED${NC}"
echo ""

if [ $VALIDATION_FAILED -eq 0 ]; then
  echo -e "${GREEN}✅ ALL VALIDATION CHECKS PASSED${NC}"
  echo ""
  echo "Platform is READY for mycelial intelligence deployment."
  echo ""
  echo "Next Steps:"
  echo "  1. Initialize mycelial intelligence flag (disabled by default)"
  echo "     mix run -e 'Prismatic.FeatureFlags.disable(:mycelial_intelligence)'"
  echo ""
  echo "  2. Deploy to staging"
  echo "     fly deploy --config fly.staging.toml"
  echo ""
  echo "  3. Enable gradual rollout (1% → 5% → 25% → 50% → 100%)"
  echo "     mix run -e 'Prismatic.FeatureFlags.enable(:mycelial_intelligence, percentage: 1)'"
  echo ""
  echo "GOLF SQUAD - MISSION COMPLETE ✅"
  exit 0
else
  echo -e "${RED}❌ VALIDATION FAILED${NC}"
  echo ""
  echo "Critical issues detected. Review failures above."
  echo "Infrastructure NOT ready for deployment."
  echo ""
  echo "GOLF SQUAD - MISSION INCOMPLETE ⚠️"
  exit 1
fi
