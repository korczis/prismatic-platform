#!/bin/bash
set -euo pipefail

# test-standalone-isolation.sh
#
# Verifies the STANDALONE contract as it actually is.
#
# This script previously reported "All tests passed successfully!" while measuring nothing:
#
#   * Six of its seven checks ran `mix test test/<...>.exs` with a path relative to the
#     UMBRELLA ROOT. The root project sets `apps_path` and no `test_paths`, so `mix test` is
#     recursive-only there: it descends into each child, the root-relative path matches no
#     file under `apps/`, and the run exits 0 having executed ZERO tests -- a silent no-op,
#     not an error. `run_test` wrapped each in `if eval ...` and counted every one as PASSED.
#
#   * `test_standalone_value` took a `should_skip` argument and then ran the IDENTICAL
#     command in both branches, so its seven call sites could not distinguish true from false.
#
#   * The closing banner claimed "Applications properly skip startup when STANDALONE=true,
#     preventing port conflicts". That was never true after the retirement of the only two
#     applications STANDALONE ever disabled; the disabled list is now empty.
#
# What is asserted below is the contract that remains, and each assertion can fail.

GREEN='\033[0;32m'
RED='\033[0;31m'
NC='\033[0m'

TESTS_RUN=0
TESTS_FAILED=0

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

# Probe ProductGate directly. Prismatic.MCP.Application.standalone_mode?/0 delegates to it,
# so this is the same code path the application takes.
probe() {
  local snippet=$1
  elixir -e "Code.require_file(\"apps/prismatic_kernel/lib/prismatic_kernel/product_gate.ex\"); IO.puts(${snippet})" 2>/dev/null
}

assert_eq() {
  local label=$1 expected=$2 actual=$3
  TESTS_RUN=$((TESTS_RUN + 1))
  printf '  %-58s' "$label"
  if [ "$actual" = "$expected" ]; then
    echo -e "${GREEN}✓ $expected${NC}"
  else
    echo -e "${RED}✗ expected $expected, got $actual${NC}"
    TESTS_FAILED=$((TESTS_FAILED + 1))
  fi
}

echo "==========================================="
echo "STANDALONE Isolation Contract"
echo "==========================================="
echo ""
echo "1. standalone_mode? is an exact, case-sensitive match on \"true\""
echo "-------------------------------------------------------------"

# PrismaticKernel.ProductGate.standalone_mode?/0 is:
#     System.get_env("STANDALONE") == "true"
# Not trimmed, not downcased. Anything else is not standalone.
for pair in "true:true" "TRUE:false" "1:false" "yes:false" "YES:false" \
            "false:false" "0:false" "no:false" ":false" "  true  :false"; do
  value="${pair%:*}"
  expected="${pair##*:}"
  actual=$(STANDALONE="$value" probe "PrismaticKernel.ProductGate.standalone_mode?()")
  assert_eq "STANDALONE='$value'" "$expected" "$actual"
done

unset STANDALONE || true
actual=$(env -u STANDALONE elixir -e 'Code.require_file("apps/prismatic_kernel/lib/prismatic_kernel/product_gate.ex"); IO.puts(PrismaticKernel.ProductGate.standalone_mode?())' 2>/dev/null)
assert_eq "STANDALONE=<unset>" "false" "$actual"

echo ""
echo "2. STANDALONE no longer disables any application"
echo "-------------------------------------------------------------"

# The standalone-disabled list held exactly the two applications that have since been
# retired, so it is now empty and should_start?/1 is true for everything. This is asserted
# rather than assumed: if a future change starts gating an app off under STANDALONE, this
# fails and the banner below stops being true.
for app in prismatic_mcp prismatic_web prismatic; do
  actual=$(STANDALONE=true probe "PrismaticKernel.ProductGate.should_start?(:${app})")
  assert_eq "STANDALONE=true -> should_start?(:${app})" "true" "$actual"
done

echo ""
echo "3. The ExUnit regression suite for this contract"
echo "-------------------------------------------------------------"

# This one DOES run -- it lives under apps/, unlike the root-level test files the previous
# version of this script pointed at.
TESTS_RUN=$((TESTS_RUN + 1))
printf '  %-58s' "apps/prismatic_mcp standalone_isolation_test.exs"
if MIX_ENV=test mix cmd --app prismatic_mcp mix test test/standalone_isolation_test.exs \
     > /dev/null 2>&1; then
  echo -e "${GREEN}✓ PASSED${NC}"
else
  echo -e "${RED}✗ FAILED${NC}"
  TESTS_FAILED=$((TESTS_FAILED + 1))
fi

echo ""
echo "==========================================="
echo "Checks run:    $TESTS_RUN"
echo -e "Checks failed: $TESTS_FAILED"
echo "==========================================="

if [ "$TESTS_FAILED" -eq 0 ]; then
  echo ""
  echo -e "${GREEN}✓ STANDALONE contract holds.${NC}"
  echo ""
  echo "  - standalone_mode? is true for exactly \"true\" and nothing else."
  echo "  - STANDALONE disables no application: the two it once disabled are retired,"
  echo "    so it no longer prevents port conflicts. Nothing here claims otherwise."
  exit 0
fi

echo ""
echo -e "${RED}✗ STANDALONE contract violated.${NC}"
exit 1
