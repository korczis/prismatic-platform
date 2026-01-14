#!/usr/bin/env elixir

# Direct test of PlatformGates vs CoreEngine evaluate_platform_gates
# Run with: mix run test_platform_gates_direct.exs

alias Sparkline.Core.PlatformGates
alias Sparkline.Analysis.CoreEngine

IO.puts("\n=== DIRECT PLATFORM GATES COMPARISON ===\n")

# 1. Test PlatformGates.evaluate_gates/2 (NEW - Real gates)
IO.puts("1. Testing PlatformGates.evaluate_gates/2 (REAL GATES)...")

sim_results = %{
  confidence_factors: %{base_confidence: 0.75},
  engagement_distribution: %{p50: 1000},
  early_hours_performance: %{hour_0_1: 400},
  viral_probability: 0.05
}

gates_result = PlatformGates.evaluate_gates(sim_results, follower_count: 5000)
IO.puts("✅ PlatformGates.evaluate_gates succeeded")
IO.puts("Result keys: #{inspect(Map.keys(gates_result))}")

if gates_result[:platforms] do
  IO.puts("  - :platforms key found (REAL per-platform gates)")
  sample_platform = gates_result[:platforms][:x]

  if sample_platform do
    IO.puts("    X platform keys: #{inspect(Map.keys(sample_platform))}")
  end
end

if gates_result[:summary] do
  IO.puts("  - :summary key found")
  IO.puts("    Summary keys: #{inspect(Map.keys(gates_result[:summary]))}")
end

# 2. Test CoreEngine.evaluate_platform_gates/3 (LEGACY)
IO.puts("\n2. Testing CoreEngine.evaluate_platform_gates/3 (LEGACY)...")
input = %{content: "AI is transforming healthcare", platform: "linkedin"}
features = %{length: 32, hashtags: [], platform: "linkedin"}
weak_signals = []

legacy_result = CoreEngine.evaluate_platform_gates(input, features, weak_signals)
IO.puts("✅ CoreEngine.evaluate_platform_gates succeeded")
IO.puts("Result keys: #{inspect(Map.keys(legacy_result))}")

if legacy_result[:platform_scores] do
  IO.puts("  - :platform_scores key found (LEGACY)")
end

if legacy_result[:cross_posting_strategy] do
  IO.puts("  - :cross_posting_strategy key found (LEGACY)")
end

# 3. Compare structures
IO.puts("\n3. STRUCTURAL COMPARISON:")
IO.puts("\nREAL GATES (PlatformGates.evaluate_gates):")
IO.puts("  Shape: %{platforms: %{x: %{...}}, summary: %{...}, metadata: %{...}}")
IO.puts("  Purpose: Algorithmic threshold modeling for platform decisions")

IO.puts("\nLEGACY GATES (CoreEngine.evaluate_platform_gates):")
IO.puts("  Shape: %{platform_scores: %{...}, cross_posting_strategy: %{...}}")
IO.puts("  Purpose: Simple scoring without real decision gates")

# 4. Test what CoreEngine.analyze returns
IO.puts("\n4. Testing CoreEngine.analyze/3 (FULL)...")
core_result = CoreEngine.analyze(input, features, weak_signals)
IO.puts("✅ CoreEngine.analyze succeeded")
IO.puts("Result keys: #{inspect(Map.keys(core_result))}")

if core_result[:platform_gates] do
  pg = core_result[:platform_gates]
  IO.puts("\n:platform_gates in CoreEngine.analyze result:")
  IO.puts("  Keys: #{inspect(Map.keys(pg))}")

  shape =
    cond do
      Map.has_key?(pg, :platforms) and Map.has_key?(pg, :summary) ->
        "REAL GATES (from PlatformGates module)"

      Map.has_key?(pg, :platform_scores) and Map.has_key?(pg, :cross_posting_strategy) ->
        "LEGACY GATES (from evaluate_platform_gates)"

      true ->
        "UNKNOWN SHAPE"
    end

  IO.puts("  Shape detected: #{shape}")
end

IO.puts("\n=== INVESTIGATION COMPLETE ===")
IO.puts("\nKEY FINDING: Need to check what ends up in analysis_result passed to Builder")
