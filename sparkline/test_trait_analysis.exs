#!/usr/bin/env elixir

# Quick test of trait analysis execution in CoreEngine
# Run from sparkline directory with: elixir test_trait_analysis.exs

defmodule TraitAnalysisTest do
  def run do
    IO.puts("\n=== PHASE 4 TRAIT ANALYSIS AUDIT ===\n")

    features = %{
      content: "Test content #viral",
      word_count: 4,
      hashtags: ["#viral"],
      emojis: [],
      engagement_triggers: [:question],
      sentiment_indicators: %{positive_count: 1, negative_count: 0}
    }

    weak_signals = [
      %{type: :trend, impact: :positive, confidence: 0.8, description: "trending"}
    ]

    IO.puts("1. Testing run_trait_analysis directly...")
    start = System.monotonic_time(:microsecond)

    result =
      try do
        Sparkline.Analysis.CoreEngine.run_trait_analysis(features, weak_signals)
      rescue
        error ->
          IO.puts("❌ EXCEPTION: #{Exception.message(error)}")
          %{status: :failed, error: Exception.message(error)}
      end

    elapsed = (System.monotonic_time(:microsecond) - start) / 1000.0

    IO.puts("Elapsed: #{Float.round(elapsed, 2)}ms")
    IO.inspect(result, label: "Result", limit: 5)

    # Check result shape
    IO.puts("\n2. Verifying result shape...")
    IO.puts("Has :trait_profile? #{Map.has_key?(result, :trait_profile)}")
    IO.puts("Has :status? #{Map.has_key?(result, :status)}")
    IO.puts("Status value: #{result[:status]}")

    if result[:status] == :failed do
      IO.puts("Error: #{result[:error]}")
    end

    # Test parallel execution
    IO.puts("\n3. Testing parallel execution with trait analysis...")

    tasks = [
      Task.async(fn ->
        Process.sleep(10)
        %{name: "task1"}
      end),
      Task.async(fn ->
        Sparkline.Analysis.CoreEngine.run_trait_analysis(features, weak_signals)
      end),
      Task.async(fn ->
        Process.sleep(20)
        %{name: "task3"}
      end)
    ]

    parallel_results = Task.await_many(tasks, 8000)

    IO.puts("Parallel execution completed")
    IO.puts("Results count: #{length(parallel_results)}")

    trait_result = Enum.at(parallel_results, 1)
    IO.puts("Trait analysis in parallel: #{inspect(Map.get(trait_result, :status))}")

    # Check if it would work in full analyze
    IO.puts("\n4. Checking full CoreEngine.analyze integration...")

    input = %{
      content: "Test content",
      platform: "x",
      input_metadata: %{},
      deterministic_seed: 12345
    }

    full_result =
      try do
        Sparkline.Analysis.CoreEngine.analyze(input, features, weak_signals)
      rescue
        error ->
          IO.puts("❌ Full analyze failed: #{Exception.message(error)}")
          nil
      end

    if full_result do
      IO.puts("✅ Full analyze succeeded")
      IO.puts("Has :trait_analysis key? #{Map.has_key?(full_result, :trait_analysis)}")

      if Map.has_key?(full_result, :trait_analysis) do
        ta = full_result.trait_analysis
        IO.puts("Trait analysis status: #{ta[:status]}")
      end
    end

    IO.puts("\n=== AUDIT COMPLETE ===")
  end
end

# Run the test
TraitAnalysisTest.run()
