#!/bin/bash
# AIAD Sync Tests - W9 Bidirectional Sync Testing
# Tests: Export, Validation, Change Detection, Rollback

set -e

echo "=== AIAD Sync Tests ==="
echo ""

# Colors
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Test counter
TESTS_RUN=0
TESTS_PASSED=0
TESTS_FAILED=0

# Helper functions
pass() {
  echo -e "${GREEN}✓${NC} $1"
  TESTS_PASSED=$((TESTS_PASSED + 1))
}

fail() {
  echo -e "${RED}✗${NC} $1"
  TESTS_FAILED=$((TESTS_FAILED + 1))
}

test_start() {
  echo -e "${YELLOW}TEST${NC}: $1"
  TESTS_RUN=$((TESTS_RUN + 1))
}

# Setup
echo "Setting up test environment..."
TEST_DIR="/tmp/aiad-sync-test-$$"
mkdir -p "$TEST_DIR"
cd /Users/korczis/dev/prismatic-platform

# Test 1: Export Single Agent
test_start "Export single agent to registry format"

elixir -r .aiad/lib/json.ex \
       -r .aiad/lib/bridge/exporter.ex \
       -e '
agent = %{
  "id" => "test-agent.v1",
  "version" => "1.0.0",
  "name" => "Test Agent",
  "roles" => ["testing", "validation"],
  "capabilities" => ["test-execution", "validation-checks"],
  "description" => "Test agent for validation",
  "metadata" => %{
    "classification" => "TEST",
    "authority" => "test-level"
  }
}

markdown = AIAD.Bridge.Exporter.agent_to_registry_format(agent)

if String.contains?(markdown, "TEST AGENT") and
   String.contains?(markdown, "test-agent-v1.md") and
   String.contains?(markdown, "Classification: TEST") and
   String.contains?(markdown, "<!-- version: 1.0.0 -->") do
  IO.puts("SUCCESS: Agent exported correctly")
  System.halt(0)
else
  IO.puts("FAILED: Export format incorrect")
  IO.puts(markdown)
  System.halt(1)
end
' && pass "Single agent export" || fail "Single agent export"

# Test 2: Export All Agents
test_start "Export all agents from AIAD context"

elixir -r .aiad/lib/json.ex \
       -r .aiad/lib/builder.ex \
       -r .aiad/lib/loader.ex \
       -r .aiad/lib/bridge/exporter.ex \
       -e '
{:ok, context} = AIAD.Loader.build_runtime_context(".aiad")
{:ok, content} = AIAD.Bridge.Exporter.export_to_registry(context)

if String.contains?(content, "# AGENT REGISTRY") and
   String.contains?(content, "Generated") and
   byte_size(content) > 100 do
  IO.puts("SUCCESS: Full context exported")
  System.halt(0)
else
  IO.puts("FAILED: Export incomplete")
  System.halt(1)
end
' && pass "Full context export" || fail "Full context export"

# Test 3: Sync Validation
test_start "Validate sync state"

elixir -r .aiad/lib/json.ex \
       -r .aiad/lib/builder.ex \
       -r .aiad/lib/loader.ex \
       -r .aiad/lib/bridge/parser.ex \
       -r .aiad/lib/bridge/validator.ex \
       -e '
{:ok, context} = AIAD.Loader.build_runtime_context(".aiad")

# Create temporary registry for testing
registry_path = "/tmp/test-registry-$$.md"
File.write!(registry_path, """
#### **TEST AGENT** (`test-agent.md`)
**Classification**: TEST
<!-- version: 1.0.0 -->
""")

{:ok, report} = AIAD.Bridge.Validator.validate_sync(context, registry_path)

File.rm!(registry_path)

if Map.has_key?(report, :status) and
   Map.has_key?(report, :checks) and
   Map.has_key?(report, :summary) then
  IO.puts("SUCCESS: Validation report generated")
  System.halt(0)
else
  IO.puts("FAILED: Validation incomplete")
  System.halt(1)
end
' && pass "Sync validation" || fail "Sync validation"

# Test 4: Change Detection - Added Agents
test_start "Detect added agents"

elixir -r .aiad/lib/json.ex \
       -r .aiad/lib/bridge/change_detector.ex \
       -e '
previous = %{
  "agents" => %{
    "agent1" => %{"id" => "agent1", "version" => "1.0.0"}
  }
}

current = %{
  "agents" => %{
    "agent1" => %{"id" => "agent1", "version" => "1.0.0"},
    "agent2" => %{"id" => "agent2", "version" => "1.0.0"}
  }
}

{:ok, changes} = AIAD.Bridge.ChangeDetector.detect_changes(current, previous)

if length(changes.added) == 1 and
   length(changes.removed) == 0 and
   length(changes.modified) == 0 do
  IO.puts("SUCCESS: Added agents detected")
  System.halt(0)
else
  IO.puts("FAILED: Change detection incorrect")
  IO.inspect(changes)
  System.halt(1)
end
' && pass "Detect added agents" || fail "Detect added agents"

# Test 5: Change Detection - Removed Agents
test_start "Detect removed agents"

elixir -r .aiad/lib/json.ex \
       -r .aiad/lib/bridge/change_detector.ex \
       -e '
previous = %{
  "agents" => %{
    "agent1" => %{"id" => "agent1", "version" => "1.0.0"},
    "agent2" => %{"id" => "agent2", "version" => "1.0.0"}
  }
}

current = %{
  "agents" => %{
    "agent1" => %{"id" => "agent1", "version" => "1.0.0"}
  }
}

{:ok, changes} = AIAD.Bridge.ChangeDetector.detect_changes(current, previous)

if length(changes.added) == 0 and
   length(changes.removed) == 1 and
   length(changes.modified) == 0 do
  IO.puts("SUCCESS: Removed agents detected")
  System.halt(0)
else
  IO.puts("FAILED: Change detection incorrect")
  System.halt(1)
end
' && pass "Detect removed agents" || fail "Detect removed agents"

# Test 6: Change Detection - Modified Agents
test_start "Detect modified agents"

elixir -r .aiad/lib/json.ex \
       -r .aiad/lib/bridge/change_detector.ex \
       -e '
previous = %{
  "agents" => %{
    "agent1" => %{
      "id" => "agent1",
      "version" => "1.0.0",
      "roles" => ["role1"]
    }
  }
}

current = %{
  "agents" => %{
    "agent1" => %{
      "id" => "agent1",
      "version" => "1.1.0",
      "roles" => ["role1", "role2"]
    }
  }
}

{:ok, changes} = AIAD.Bridge.ChangeDetector.detect_changes(current, previous)

if length(changes.modified) == 1 do
  modified = hd(changes.modified)
  if Map.has_key?(modified.changes, :version) and
     Map.has_key?(modified.changes, :roles) do
    IO.puts("SUCCESS: Modifications detected")
    System.halt(0)
  else
    IO.puts("FAILED: Change details incorrect")
    System.halt(1)
  end
else
  IO.puts("FAILED: Modified agents not detected")
  System.halt(1)
end
' && pass "Detect modified agents" || fail "Detect modified agents"

# Test 7: Change Summary Generation
test_start "Generate change summary"

elixir -r .aiad/lib/json.ex \
       -r .aiad/lib/bridge/change_detector.ex \
       -e '
changes = %{
  added: [%{agent_id: "new-agent", details: %{version: "1.0.0"}}],
  removed: [%{agent_id: "old-agent", last_known_version: "0.9.0"}],
  modified: [%{agent_id: "modified-agent", changes: %{version: %{old: "1.0.0", new: "1.1.0"}}}],
  unchanged: 10,
  total_changes: 3,
  timestamp: DateTime.utc_now()
}

summary = AIAD.Bridge.ChangeDetector.change_summary(changes)

if String.contains?(summary, "=== Change Summary ===") and
   String.contains?(summary, "1 agent(s) added") and
   String.contains?(summary, "1 agent(s) removed") and
   String.contains?(summary, "1 agent(s) modified") do
  IO.puts("SUCCESS: Summary generated")
  System.halt(0)
else
  IO.puts("FAILED: Summary incomplete")
  System.halt(1)
end
' && pass "Change summary generation" || fail "Change summary generation"

# Test 8: Write with Backup
test_start "Write registry with backup"

TEST_REGISTRY="$TEST_DIR/test-registry.md"
echo "# Original Content" > "$TEST_REGISTRY"

elixir -r .aiad/lib/json.ex \
       -r .aiad/lib/bridge/exporter.ex \
       -e "
content = \"# Updated Content\"
{:ok, result} = AIAD.Bridge.Exporter.write_registry(content, \"$TEST_REGISTRY\", backup: true)

if result.backup and File.exists?(result.backup) do
  IO.puts(\"SUCCESS: Backup created\")
  System.halt(0)
else
  IO.puts(\"FAILED: Backup not created\")
  System.halt(1)
end
" && pass "Write with backup" || fail "Write with backup"

# Test 9: Dry Run Export
test_start "Dry run export (no write)"

elixir -r .aiad/lib/json.ex \
       -r .aiad/lib/builder.ex \
       -r .aiad/lib/loader.ex \
       -r .aiad/lib/bridge/parser.ex \
       -r .aiad/lib/bridge/merger.ex \
       -r .aiad/lib/bridge/exporter.ex \
       -r .aiad/lib/bridge/validator.ex \
       -r .aiad/lib/bridge/change_detector.ex \
       -r .aiad/lib/bridge/sync.ex \
       -e '
result = AIAD.Bridge.Sync.sync(
  from: :aiad,
  to: "/tmp/test-dry-run.md",
  dry_run: true
)

case result do
  {:ok, res} ->
    if res.dry_run == true do
      IO.puts("SUCCESS: Dry run completed")
      System.halt(0)
    else
      IO.puts("FAILED: Dry run flag not set")
      System.halt(1)
    end
  {:error, reason} ->
    IO.puts("FAILED: #{reason}")
    System.halt(1)
end
' && pass "Dry run export" || fail "Dry run export"

# Test 10: Full Sync Workflow
test_start "Full sync workflow (AIAD → registry)"

TEST_SYNC_REGISTRY="$TEST_DIR/sync-registry.md"

elixir -r .aiad/lib/json.ex \
       -r .aiad/lib/builder.ex \
       -r .aiad/lib/loader.ex \
       -r .aiad/lib/bridge/parser.ex \
       -r .aiad/lib/bridge/merger.ex \
       -r .aiad/lib/bridge/exporter.ex \
       -r .aiad/lib/bridge/validator.ex \
       -r .aiad/lib/bridge/change_detector.ex \
       -r .aiad/lib/bridge/sync.ex \
       -e "
# Create initial registry
File.write!(\"$TEST_SYNC_REGISTRY\", \"# Initial Registry\\n\")

result = AIAD.Bridge.Sync.sync(
  from: :aiad,
  to: \"$TEST_SYNC_REGISTRY\",
  dry_run: false,
  backup: true,
  validate_first: false
)

case result do
  {:ok, res} ->
    if File.exists?(\"$TEST_SYNC_REGISTRY\") and
       Map.has_key?(res, :sync_id) and
       Map.has_key?(res, :changes) do
      IO.puts(\"SUCCESS: Sync completed\")
      System.halt(0)
    else
      IO.puts(\"FAILED: Sync incomplete\")
      System.halt(1)
    end
  {:error, reason} ->
    IO.puts(\"FAILED: #{reason}\")
    System.halt(1)
end
" && pass "Full sync workflow" || fail "Full sync workflow"

# Test 11: Sync History Tracking
test_start "Sync history tracking"

elixir -r .aiad/lib/json.ex \
       -r .aiad/lib/builder.ex \
       -r .aiad/lib/loader.ex \
       -r .aiad/lib/bridge/parser.ex \
       -r .aiad/lib/bridge/merger.ex \
       -r .aiad/lib/bridge/exporter.ex \
       -r .aiad/lib/bridge/validator.ex \
       -r .aiad/lib/bridge/change_detector.ex \
       -r .aiad/lib/bridge/sync.ex \
       -e '
result = AIAD.Bridge.Sync.list_history()

case result do
  {:ok, histories} ->
    IO.puts("SUCCESS: History loaded (#{length(histories)} entries)")
    System.halt(0)
  {:error, reason} ->
    IO.puts("FAILED: #{reason}")
    System.halt(1)
end
' && pass "Sync history tracking" || fail "Sync history tracking"

# Test 12: ID Consistency Check
test_start "Validator: ID consistency"

elixir -r .aiad/lib/json.ex \
       -r .aiad/lib/bridge/validator.ex \
       -e '
aiad_agents = [
  %{"id" => "agent1", "version" => "1.0.0", "roles" => ["test"]},
  %{"id" => "agent2", "version" => "1.0.0", "roles" => ["test"]}
]

registry_agents = [
  %{"id" => "agent1", "version" => "1.0.0"},
  %{"id" => "agent3", "version" => "1.0.0"}
]

issues = AIAD.Bridge.Validator.detect_inconsistencies(aiad_agents, registry_agents)

missing = Enum.find(issues, fn
  {:missing_in_registry, _} -> true
  _ -> false
end)

extra = Enum.find(issues, fn
  {:extra_in_registry, _} -> true
  _ -> false
end)

if missing and extra do
  IO.puts("SUCCESS: Inconsistencies detected")
  System.halt(0)
else
  IO.puts("FAILED: Detection incomplete")
  System.halt(1)
end
' && pass "ID consistency check" || fail "ID consistency check"

# Test 13: Change History Persistence
test_start "Change history persistence"

elixir -r .aiad/lib/json.ex \
       -r .aiad/lib/bridge/change_detector.ex \
       -e '
changes = %{
  added: [%{agent_id: "new", details: %{version: "1.0.0"}}],
  removed: [],
  modified: [],
  unchanged: 5,
  total_changes: 1,
  timestamp: DateTime.utc_now()
}

{:ok, filepath} = AIAD.Bridge.ChangeDetector.save_history(changes, dir: "/tmp/")

if File.exists?(filepath) do
  {:ok, loaded} = AIAD.Bridge.ChangeDetector.load_history(filepath)
  File.rm!(filepath)

  if loaded["total_changes"] == 1 do
    IO.puts("SUCCESS: History persisted and loaded")
    System.halt(0)
  else
    IO.puts("FAILED: History data mismatch")
    System.halt(1)
  end
else
  IO.puts("FAILED: History file not created")
  System.halt(1)
end
' && pass "Change history persistence" || fail "Change history persistence"

# Test 14: Export Format Validation
test_start "Export format validation"

elixir -r .aiad/lib/json.ex \
       -r .aiad/lib/bridge/exporter.ex \
       -e '
agent = %{
  "id" => "format-test.v1",
  "version" => "2.0.0",
  "roles" => ["test", "validation"],
  "capabilities" => ["format-checking", "validation-tests"],
  "metadata" => %{
    "classification" => "TEST SPECIALIST",
    "authority" => "tactical"
  }
}

markdown = AIAD.Bridge.Exporter.agent_to_registry_format(agent)

# Check required sections
checks = [
  {String.contains?(markdown, "#### **"), "Header format"},
  {String.contains?(markdown, "(`format-test-v1.md`)"), "Filename"},
  {String.contains?(markdown, "**Classification**: TEST SPECIALIST"), "Classification"},
  {String.contains?(markdown, "**Authority Level**: tactical"), "Authority"},
  {String.contains?(markdown, "**Roles**:"), "Roles section"},
  {String.contains?(markdown, "**Capabilities**:"), "Capabilities section"},
  {String.contains?(markdown, "<!-- version: 2.0.0 -->"), "Version comment"}
]

failed = Enum.filter(checks, fn {result, _name} -> not result end)

if failed == [] do
  IO.puts("SUCCESS: All format checks passed")
  System.halt(0)
else
  IO.puts("FAILED: Format checks failed:")
  Enum.each(failed, fn {_, name} -> IO.puts("  - #{name}") end)
  System.halt(1)
end
' && pass "Export format validation" || fail "Export format validation"

# Test 15: Capability Formatting
test_start "Capability formatting"

elixir -r .aiad/lib/json.ex \
       -r .aiad/lib/bridge/exporter.ex \
       -e '
# Test with string capabilities
agent1 = %{
  "id" => "test1",
  "capabilities" => ["simple-capability", "multi-word-capability"]
}
md1 = AIAD.Bridge.Exporter.agent_to_registry_format(agent1)

# Test with map capabilities
agent2 = %{
  "id" => "test2",
  "capabilities" => [
    %{"name" => "advanced-feature", "description" => "Does advanced things"}
  ]
}
md2 = AIAD.Bridge.Exporter.agent_to_registry_format(agent2)

if String.contains?(md1, "Simple Capability") and
   String.contains?(md1, "Multi Word Capability") and
   String.contains?(md2, "Advanced Feature: Does advanced things") do
  IO.puts("SUCCESS: Capabilities formatted correctly")
  System.halt(0)
else
  IO.puts("FAILED: Capability formatting incorrect")
  System.halt(1)
end
' && pass "Capability formatting" || fail "Capability formatting"

# Summary
echo ""
echo "=== Test Summary ==="
echo "Tests Run:    $TESTS_RUN"
echo -e "${GREEN}Tests Passed: $TESTS_PASSED${NC}"
if [ $TESTS_FAILED -gt 0 ]; then
  echo -e "${RED}Tests Failed: $TESTS_FAILED${NC}"
else
  echo "Tests Failed: $TESTS_FAILED"
fi

# Cleanup
rm -rf "$TEST_DIR"

# Exit code
if [ $TESTS_FAILED -eq 0 ]; then
  echo ""
  echo -e "${GREEN}✅ All tests passed!${NC}"
  exit 0
else
  echo ""
  echo -e "${RED}❌ Some tests failed${NC}"
  exit 1
fi
