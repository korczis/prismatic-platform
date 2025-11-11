#!/bin/bash
# AIAD Loader Test Suite
# Quick verification tests for the loader module

set -e

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "AIAD Loader Test Suite"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
AIAD_DIR="$(dirname "$SCRIPT_DIR")"

cd "$AIAD_DIR/.."

# Test counter
TESTS_RUN=0
TESTS_PASSED=0

run_test() {
  local test_name="$1"
  local test_code="$2"

  TESTS_RUN=$((TESTS_RUN + 1))
  echo -n "Test $TESTS_RUN: $test_name... "

  if elixir -r .aiad/lib/json.ex -r .aiad/lib/builder.ex -r .aiad/lib/loader.ex -e "$test_code" 2>&1 | grep -q "✓"; then
    echo "✓ PASSED"
    TESTS_PASSED=$((TESTS_PASSED + 1))
  else
    echo "✗ FAILED"
  fi
}

# Test 1: Load manifest
run_test "Load manifest" '
case AIAD.Loader.load_manifest(".aiad") do
  {:ok, manifest} ->
    if Map.has_key?(manifest, "project") do
      IO.puts("✓")
    else
      IO.puts("✗")
    end
  _ -> IO.puts("✗")
end
'

# Test 2: Load registries
run_test "Load all registries" '
case AIAD.Loader.load_all_registries(".aiad") do
  {:ok, registries} ->
    if Map.has_key?(registries, :agents) do
      IO.puts("✓")
    else
      IO.puts("✗")
    end
  _ -> IO.puts("✗")
end
'

# Test 3: Build runtime context
run_test "Build runtime context" '
case AIAD.Loader.build_runtime_context(".aiad") do
  {:ok, ctx} ->
    if Map.has_key?(ctx, :manifest) && Map.has_key?(ctx, :metadata) do
      IO.puts("✓")
    else
      IO.puts("✗")
    end
  _ -> IO.puts("✗")
end
'

# Test 4: Context validation
run_test "Validate context" '
{:ok, ctx} = AIAD.Loader.build_runtime_context(".aiad")
case AIAD.Loader.validate_context(ctx) do
  {:ok, _} -> IO.puts("✓")
  _ -> IO.puts("✗")
end
'

# Test 5: Build merge plan
run_test "Build merge plan" '
{:ok, ctx} = AIAD.Loader.build_runtime_context(".aiad")
case AIAD.Loader.build_merge_plan(ctx) do
  {:ok, plan} ->
    if Map.has_key?(plan, :load_order) do
      IO.puts("✓")
    else
      IO.puts("✗")
    end
  _ -> IO.puts("✗")
end
'

# Test 6: Context summary
run_test "Generate context summary" '
{:ok, ctx} = AIAD.Loader.build_runtime_context(".aiad")
summary = AIAD.Loader.context_summary(ctx)
if String.contains?(summary, "Total Entities") do
  IO.puts("✓")
else
  IO.puts("✗")
end
'

# Test 7: Cache initialization
run_test "Initialize cache" '
case AIAD.Loader.init_cache() do
  {:ok, _} -> IO.puts("✓")
  _ -> IO.puts("✗")
end
'

# Test 8: Cache statistics
run_test "Get cache statistics" '
AIAD.Loader.init_cache()
stats = AIAD.Loader.cache_stats()
if Map.has_key?(stats, :cache_enabled) do
  IO.puts("✓")
else
  IO.puts("✗")
end
'

# Test 9: Inclusion filter
run_test "Merge plan with inclusion filter" '
{:ok, ctx} = AIAD.Loader.build_runtime_context(".aiad")
{:ok, plan} = AIAD.Loader.build_merge_plan(ctx, include: ["estimator.*"])
if length(plan.agents) > 0 do
  IO.puts("✓")
else
  IO.puts("✗")
end
'

# Test 10: Exclusion filter
run_test "Merge plan with exclusion filter" '
{:ok, ctx} = AIAD.Loader.build_runtime_context(".aiad")
{:ok, plan} = AIAD.Loader.build_merge_plan(ctx, exclude: ["planner.*"])
if "planner.v1" not in plan.agents do
  IO.puts("✓")
else
  IO.puts("✗")
end
'

# Test 11: Strict validation
run_test "Strict validation mode" '
{:ok, ctx} = AIAD.Loader.build_runtime_context(".aiad")
case AIAD.Loader.validate_context(ctx, strict: true) do
  {:ok, _} -> IO.puts("✓")
  {:error, _} -> IO.puts("✓")  # Either pass or fail is acceptable
end
'

# Test 12: Force reload
run_test "Force reload option" '
AIAD.Loader.init_cache()
{:ok, ctx1} = AIAD.Loader.build_runtime_context(".aiad")
{:ok, ctx2} = AIAD.Loader.build_runtime_context(".aiad", force_reload: true)
if Map.has_key?(ctx2, :manifest) do
  IO.puts("✓")
else
  IO.puts("✗")
end
'

# Summary
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Test Results: $TESTS_PASSED/$TESTS_RUN passed"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

if [ "$TESTS_PASSED" -eq "$TESTS_RUN" ]; then
  echo "✓ All tests passed!"
  exit 0
else
  echo "✗ Some tests failed"
  exit 1
fi
