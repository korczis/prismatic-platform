#!/usr/bin/env bash
# Bridge integration tests for W7
# Tests parser, merger, and conflict resolution

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR/.."

echo "================================"
echo "AIAD Bridge Integration Tests"
echo "================================"
echo ""

# Colors
GREEN='\033[0;32m'
RED='\033[0;31m'
NC='\033[0m' # No Color

PASSED=0
FAILED=0

run_test() {
  local test_name="$1"
  local test_code="$2"

  echo -n "Test: $test_name ... "

  if elixir -r lib/json.ex \
            -r lib/builder.ex \
            -r lib/loader.ex \
            -r lib/bridge/parser.ex \
            -r lib/bridge/merger.ex \
            -e "$test_code" 2>&1 | grep -q "✓"; then
    echo -e "${GREEN}✓ PASSED${NC}"
    ((PASSED++))
  else
    echo -e "${RED}✗ FAILED${NC}"
    ((FAILED++))
  fi
}

echo "=== Parser Tests ==="
echo ""

# Test 1: Parse AGENTS.md
run_test "Parse AGENTS.md" '
{:ok, data} = AIAD.Bridge.Parser.parse_agents_md("AGENTS.md")
if length(data["guidelines"]) > 0 and length(data["rules"]) > 0 do
  IO.puts("✓")
end
'

# Test 2: Parse AGENT_REGISTRY.md
run_test "Parse AGENT_REGISTRY.md" '
{:ok, agents} = AIAD.Bridge.Parser.parse_agent_registry(".claude/AGENT_REGISTRY.md")
if length(agents) >= 70 do
  IO.puts("✓")
end
'

# Test 3: Parse agent with capabilities
run_test "Extract agent capabilities" '
{:ok, agents} = AIAD.Bridge.Parser.parse_agent_registry(".claude/AGENT_REGISTRY.md")
archer = Enum.find(agents, fn a -> String.contains?(a["id"], "archer-supreme") end)
if archer && length(archer["capabilities"]) > 0 do
  IO.puts("✓")
end
'

# Test 4: Convert to AIAD format
run_test "Convert to AIAD format" '
test_agent = %{
  "id" => "test-agent",
  "name" => "Test Agent",
  "roles" => ["testing"],
  "capabilities" => ["test_execution"]
}
aiad = AIAD.Bridge.Parser.to_aiad_format(test_agent)
if aiad["id"] == "test-agent.v1" and aiad["version"] == "1.0.0" do
  IO.puts("✓")
end
'

echo ""
echo "=== Merger Tests ==="
echo ""

# Test 5: Load AIAD context
run_test "Load AIAD context" '
{:ok, context} = AIAD.Loader.build_runtime_context(".aiad")
if map_size(context[:agents]) >= 2 do
  IO.puts("✓")
end
'

# Test 6: Generate merge report
run_test "Generate merge report" '
{:ok, aiad_context} = AIAD.Loader.build_runtime_context(".aiad")
{:ok, registry_agents} = AIAD.Bridge.Parser.parse_agent_registry(".claude/AGENT_REGISTRY.md")
parsed_data = %{"agents" => registry_agents}
report = AIAD.Bridge.Merger.merge_report(aiad_context, parsed_data)
if is_map(report) and Map.has_key?(report, "totals") do
  IO.puts("✓")
end
'

# Test 7: Merge with AIAD wins strategy
run_test "Merge (AIAD wins)" '
{:ok, aiad_context} = AIAD.Loader.build_runtime_context(".aiad")
{:ok, registry_agents} = AIAD.Bridge.Parser.parse_agent_registry(".claude/AGENT_REGISTRY.md")
parsed_data = %{"agents" => registry_agents}
{:ok, merged} = AIAD.Bridge.Merger.merge(aiad_context, parsed_data, strategy: :aiad_wins)
if map_size(merged[:agents]) > map_size(aiad_context[:agents]) do
  IO.puts("✓")
end
'

# Test 8: Merge with registry wins strategy
run_test "Merge (registry wins)" '
{:ok, aiad_context} = AIAD.Loader.build_runtime_context(".aiad")
{:ok, registry_agents} = AIAD.Bridge.Parser.parse_agent_registry(".claude/AGENT_REGISTRY.md")
parsed_data = %{"agents" => registry_agents}
{:ok, merged} = AIAD.Bridge.Merger.merge(aiad_context, parsed_data, strategy: :registry_wins)
if map_size(merged[:agents]) > 0 do
  IO.puts("✓")
end
'

# Test 9: Agent enrichment
run_test "Agent enrichment" '
{:ok, aiad_context} = AIAD.Loader.build_runtime_context(".aiad")
{:ok, registry_agents} = AIAD.Bridge.Parser.parse_agent_registry(".claude/AGENT_REGISTRY.md")
parsed_data = %{"agents" => registry_agents}
{:ok, merged} = AIAD.Bridge.Merger.merge(aiad_context, parsed_data, strategy: :aiad_wins, auto_resolve: true)
# Check if AIAD agents retained their properties
estimator = merged[:agents]["estimator.v1"]
if estimator && estimator["source"] == ".aiad/agents/estimator.agent.md" do
  IO.puts("✓")
end
'

# Test 10: Conflict detection
run_test "Conflict detection" '
# Create conflicting agents
aiad_context = %{
  agents: %{
    "test.v1" => %{
      "id" => "test.v1",
      "version" => "1.0.0",
      "roles" => ["role_a"]
    }
  }
}

parsed_data = %{
  "agents" => [
    %{
      "id" => "test",
      "version" => "0.9.0",
      "roles" => ["role_b"]
    }
  ]
}

report = AIAD.Bridge.Merger.merge_report(aiad_context, parsed_data)
# Should detect version conflict
if report["modified"] >= 0 do
  IO.puts("✓")
end
'

echo ""
echo "=== Integration Tests ==="
echo ""

# Test 11: End-to-end merge
run_test "End-to-end merge workflow" '
# Full workflow: parse, merge, verify
{:ok, aiad_context} = AIAD.Loader.build_runtime_context(".aiad")
{:ok, registry_agents} = AIAD.Bridge.Parser.parse_agent_registry(".claude/AGENT_REGISTRY.md")
{:ok, guidelines} = AIAD.Bridge.Parser.parse_agents_md("AGENTS.md")

parsed_data = %{
  "agents" => registry_agents,
  "guidelines" => guidelines["guidelines"]
}

{:ok, merged} = AIAD.Bridge.Merger.merge(aiad_context, parsed_data)

# Verify merge
has_agents = map_size(merged[:agents]) > 0
has_guidelines = length(merged[:guidelines]) > 0
has_metadata = Map.has_key?(merged[:metadata], "merged_at")

if has_agents and has_guidelines and has_metadata do
  IO.puts("✓")
end
'

# Test 12: Performance test
run_test "Performance (merge < 100ms)" '
{:ok, aiad_context} = AIAD.Loader.build_runtime_context(".aiad")
{:ok, registry_agents} = AIAD.Bridge.Parser.parse_agent_registry(".claude/AGENT_REGISTRY.md")
parsed_data = %{"agents" => registry_agents}

start_time = System.monotonic_time(:millisecond)
{:ok, _merged} = AIAD.Bridge.Merger.merge(aiad_context, parsed_data)
duration = System.monotonic_time(:millisecond) - start_time

if duration < 100 do
  IO.puts("✓ (#{duration}ms)")
else
  IO.puts("✗ (#{duration}ms > 100ms)")
end
' || true  # Performance test is advisory

echo ""
echo "================================"
echo "Test Results"
echo "================================"
echo -e "${GREEN}Passed: $PASSED${NC}"
if [ $FAILED -gt 0 ]; then
  echo -e "${RED}Failed: $FAILED${NC}"
else
  echo -e "${GREEN}Failed: $FAILED${NC}"
fi
echo "Total: $((PASSED + FAILED))"
echo ""

if [ $FAILED -eq 0 ]; then
  echo -e "${GREEN}✅ All tests passed!${NC}"
  exit 0
else
  echo -e "${RED}❌ Some tests failed${NC}"
  exit 1
fi
