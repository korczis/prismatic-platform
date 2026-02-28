#!/usr/bin/env elixir

# Smoke test for PrismaticTooling
# Run with: elixir test_smoke.exs

# Add lib directory to code path
Code.prepend_path("_build/dev/lib/prismatic_tooling/ebin")

# Load required modules
Code.require_file("lib/prismatic_tooling/quality/score.ex", __DIR__)
Code.require_file("lib/prismatic_tooling/quality/check.ex", __DIR__)
Code.require_file("lib/prismatic_tooling/quality.ex", __DIR__)
Code.require_file("lib/prismatic_tooling/mcp.ex", __DIR__)
Code.require_file("lib/prismatic_tooling/context.ex", __DIR__)
Code.require_file("lib/prismatic_tooling.ex", __DIR__)

IO.puts("✅ All modules loaded successfully\n")

# Test 1: health/0
IO.puts("Test 1: PrismaticTooling.health/0")
case PrismaticTooling.health() do
  {:ok, health} ->
    IO.puts("✅ PASS: health/0 returned {:ok, result}")
    IO.puts("  Overall status: #{health.overall_status}")
    IO.puts("  Quality score: #{health.quality_score}/100")
    IO.puts("  MCP status: #{health.mcp_status}")
    IO.puts("  Context health: #{health.context_health}")

  {:error, reason} ->
    IO.puts("❌ FAIL: health/0 returned error: #{inspect(reason)}")
    System.halt(1)
end

# Test 2: verdict/0
IO.puts("\nTest 2: PrismaticTooling.verdict/0")
verdict = PrismaticTooling.verdict()
if verdict in [:ok, :error] do
  IO.puts("✅ PASS: verdict/0 returned #{inspect(verdict)}")
else
  IO.puts("❌ FAIL: verdict/0 returned unexpected value: #{inspect(verdict)}")
  System.halt(1)
end

# Test 3: status/0
IO.puts("\nTest 3: PrismaticTooling.status/0")
status = PrismaticTooling.status()
if is_map(status) do
  IO.puts("✅ PASS: status/0 returned a map")
  IO.puts("  Keys: #{inspect(Map.keys(status))}")
else
  IO.puts("❌ FAIL: status/0 did not return a map")
  System.halt(1)
end

IO.puts("\n🎉 All smoke tests passed!")
