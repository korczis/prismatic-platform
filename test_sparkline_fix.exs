#!/usr/bin/env elixir

# Test script to verify the Sparkline Orchestrator fix
# Run with: elixir test_sparkline_fix.exs

IO.puts("Testing Sparkline Orchestrator fixes...\n")

alias Sparkline.Core.Orchestrator

# Test request
request = %{
  text: "Breaking news: Major tech company announces revolutionary AI breakthrough! #AI #Technology #Innovation",
  context: %{
    platform: "x",
    confidence_score: 0.75,
    expected_engagement: 1500,
    follower_count: 5000,
    viral_probability: 0.15,
    target_audience: "general",
    content_goal: "engagement",
    time_of_day: :afternoon,
    current_hour: 14
  },
  options: []
}

IO.puts("Test 1: LITE mode analysis")
IO.puts("=" |> String.duplicate(50))

case Orchestrator.analyze(request, :lite) do
  {:ok, response} ->
    IO.puts("✓ LITE mode successful!")
    IO.puts("  Request ID: #{response.request_id}")
    IO.puts("  Orchestration time: #{response.orchestration_time_ms}ms")

    if response.results[:lite] do
      epistemic = response.results[:lite]
      IO.puts("  Epistemic Confidence:")
      IO.puts("    - Content confidence: #{Map.get(epistemic, :content_confidence, "N/A")}")
      IO.puts("    - Model confidence: #{Map.get(epistemic, :model_confidence, "N/A")}")
      IO.puts("    - Total confidence: #{Map.get(epistemic, :total_confidence, "N/A")}")
    end

  {:error, reason} ->
    IO.puts("✗ LITE mode failed: #{inspect(reason)}")
end

IO.puts("\nTest 2: CORE mode analysis")
IO.puts("=" |> String.duplicate(50))

case Orchestrator.analyze(request, :core) do
  {:ok, response} ->
    IO.puts("✓ CORE mode successful!")
    IO.puts("  Request ID: #{response.request_id}")
    IO.puts("  Orchestration time: #{response.orchestration_time_ms}ms")

    if response.results[:core] do
      core = response.results[:core]

      # Check each component
      components = [:distribution, :platform_gates, :counterfactual, :audience_resonance]

      Enum.each(components, fn component ->
        if Map.has_key?(core, component) do
          data = Map.get(core, component)
          time = Map.get(data, :execution_time_ms, "N/A")
          IO.puts("  ✓ #{component}: #{time}ms")

          case component do
            :distribution ->
              IO.puts("    - Viral probability: #{Map.get(data, :viral_probability, "N/A")}")

            :platform_gates ->
              if summary = Map.get(data, :summary) do
                IO.puts("    - Best platform: #{Map.get(summary, :best_platform, "N/A")}")
              end

            :counterfactual ->
              if scenarios = Map.get(data, :counterfactual_scenarios) do
                IO.puts("    - Scenarios analyzed: #{length(scenarios)}")
              end

            :audience_resonance ->
              IO.puts("    - Primary archetype: #{Map.get(data, :primary_archetype, "N/A")}")

            _ -> :ok
          end
        else
          IO.puts("  ✗ #{component}: missing")
        end
      end)
    end

    IO.puts("\n  Recommendation: #{response.recommendation}")

  {:error, reason} ->
    IO.puts("✗ CORE mode failed: #{inspect(reason)}")
end

IO.puts("\n" <> ("=" |> String.duplicate(50)))
IO.puts("Testing complete!")