#!/usr/bin/env elixir

# Test script to investigate Platform Gates data flow
# Run with: mix run test_platform_gates_investigation.exs

alias Sparkline.Core.Orchestrator
alias Sparkline.Analysis.CoreEngine
alias Sparkline.Core.PlatformGates

IO.puts("\n=== PLATFORM GATES DATA FLOW INVESTIGATION ===\n")

# Test content
test_request = %{
  text: "AI is transforming healthcare with new diagnostic tools",
  mode: :core,
  context: %{
    platform: "linkedin",
    follower_count: 5000,
    confidence_score: 0.75
  }
}

IO.puts("Testing with request: #{inspect(test_request, pretty: true)}\n")

# Test Orchestrator directly
IO.puts("1. Testing Orchestrator.analyze/1...")

case Sparkline.Core.Orchestrator.analyze(test_request) do
  {:ok, result} ->
    IO.puts("✅ Orchestrator succeeded")
    IO.puts("Result keys: #{inspect(Map.keys(result))}")

    if result.core_results do
      IO.puts("\nCore results keys: #{inspect(Map.keys(result.core_results))}")

      # Check for :platform key (from execute_platform_gates)
      if Map.has_key?(result.core_results, :platform) do
        IO.puts("\n✅ Found :platform key in core_results")
        platform_data = result.core_results[:platform]
        IO.puts("Platform data keys: #{inspect(Map.keys(platform_data))}")

        # Check for the new PlatformGates.evaluate_gates structure
        if Map.has_key?(platform_data, :platforms) do
          IO.puts("✅ Found :platforms (real gates data)")
        end

        if Map.has_key?(platform_data, :summary) do
          IO.puts("✅ Found :summary (real gates summary)")
        end

        # Check for legacy structure
        if Map.has_key?(platform_data, :platform_scores) do
          IO.puts("⚠️ Found :platform_scores (LEGACY structure from CoreEngine)")
        end
      end
    end

  {:error, error} ->
    IO.puts("❌ Orchestrator failed: #{inspect(error)}")
end

IO.puts("\n2. Testing PlatformGates.evaluate_gates/2 directly...")
# Create minimal simulation results
sim_results = %{
  confidence_factors: %{base_confidence: 0.75},
  engagement_distribution: %{p50: 1000},
  early_hours_performance: %{hour_0_1: 400},
  viral_probability: 0.05
}

gates_result = PlatformGates.evaluate_gates(sim_results, follower_count: 5000)
IO.puts("✅ PlatformGates.evaluate_gates succeeded")
IO.puts("Result keys: #{inspect(Map.keys(gates_result))}")

if Map.has_key?(gates_result, :platforms) do
  IO.puts("✅ Has :platforms key")
  platforms_sample = gates_result[:platforms] |> Map.keys() |> Enum.take(2)
  IO.puts("Sample platforms: #{inspect(platforms_sample)}")
end

if Map.has_key?(gates_result, :summary) do
  IO.puts("✅ Has :summary key")
  summary_keys = Map.keys(gates_result[:summary])
  IO.puts("Summary keys: #{inspect(summary_keys)}")
end

IO.puts("\n3. Testing CoreEngine.analyze/3 directly...")

input = %{
  content: "AI is transforming healthcare",
  platform: "linkedin"
}

features = %{
  length: 32,
  hashtags: [],
  platform: "linkedin"
}

weak_signals = []

core_result = CoreEngine.analyze(input, features, weak_signals)
IO.puts("✅ CoreEngine.analyze succeeded")
IO.puts("Result keys: #{inspect(Map.keys(core_result))}")

if Map.has_key?(core_result, :platform_gates) do
  IO.puts("\n:platform_gates key found in CoreEngine result")
  pg = core_result[:platform_gates]
  IO.puts("platform_gates keys: #{inspect(Map.keys(pg))}")

  if Map.has_key?(pg, :platform_scores) do
    IO.puts("⚠️ Has :platform_scores (LEGACY from evaluate_platform_gates)")
  end

  if Map.has_key?(pg, :cross_posting_strategy) do
    IO.puts("⚠️ Has :cross_posting_strategy (LEGACY from evaluate_platform_gates)")
  end
end

IO.puts("\n=== INVESTIGATION COMPLETE ===\n")
IO.puts("Summary:")
IO.puts("- Orchestrator calls PlatformGates.evaluate_gates/2 which returns REAL gates")
IO.puts("- CoreEngine.evaluate_platform_gates returns LEGACY structure")
IO.puts("- Need to check which one ends up in analysis_result passed to Builder")
