defmodule Mix.Tasks.Test.Sparkline.Orchestrator do
  @moduledoc """
  Test task to verify Sparkline Orchestrator fixes.

  Usage:
    mix test.sparkline.orchestrator
  """

  use Mix.Task

  alias Sparkline.Core.Orchestrator

  @shortdoc "Test the Sparkline Orchestrator fixes"

  def run(_args) do
    Mix.Task.run("app.start")

    Mix.shell().info("\n🚀 Testing Sparkline Orchestrator Fixes")
    Mix.shell().info("=" |> String.duplicate(60))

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

    Mix.shell().info("\n📋 Test 1: LITE Mode Analysis")
    Mix.shell().info("-" |> String.duplicate(30))
    test_mode(request, :lite)

    Mix.shell().info("\n📋 Test 2: CORE Mode Analysis")
    Mix.shell().info("-" |> String.duplicate(30))
    test_mode(request, :core)

    Mix.shell().info("\n✅ All tests complete!")
    Mix.shell().info("=" |> String.duplicate(60))
  end

  defp test_mode(request, mode) do
    case Orchestrator.analyze(request, mode) do
      {:ok, response} ->
        Mix.shell().info("✅ #{mode} mode successful!")
        Mix.shell().info("   Request ID: #{response.request_id}")
        Mix.shell().info("   Orchestration time: #{response.orchestration_time_ms}ms")

        case mode do
          :lite ->
            if epistemic = response.results[:lite] do
              Mix.shell().info("   Epistemic Analysis:")
              Mix.shell().info("     • Content confidence: #{format_value(epistemic[:content_confidence])}")
              Mix.shell().info("     • Model confidence: #{format_value(epistemic[:model_confidence])}")
              Mix.shell().info("     • Total confidence: #{format_value(epistemic[:total_confidence])}")
            end

          :core ->
            if core = response.results[:core] do
              Mix.shell().info("   Core Components:")

              if dist = core[:distribution] do
                Mix.shell().info("     • Distribution: #{dist[:execution_time_ms]}ms")
                Mix.shell().info("       - Viral probability: #{format_value(dist[:viral_probability])}")
              end

              if gates = core[:platform_gates] do
                Mix.shell().info("     • Platform Gates: #{gates[:execution_time_ms]}ms")
                if summary = gates[:summary] do
                  Mix.shell().info("       - Best platform: #{summary[:best_platform]}")
                  Mix.shell().info("       - Gate probability: #{format_value(summary[:best_platform_probability])}")
                end
              end

              if cf = core[:counterfactual] do
                Mix.shell().info("     • Counterfactual: #{cf[:execution_time_ms]}ms")
                if scenarios = cf[:counterfactual_scenarios] do
                  Mix.shell().info("       - Scenarios generated: #{length(scenarios)}")
                end
              end

              if ar = core[:audience_resonance] do
                Mix.shell().info("     • Audience Resonance: #{ar[:execution_time_ms]}ms")
                Mix.shell().info("       - Primary archetype: #{ar[:primary_archetype]}")
                Mix.shell().info("       - Overall resonance: #{format_value(ar[:overall_resonance_score])}")
              end
            end
        end

        if response.recommendation do
          Mix.shell().info("\n   💡 Recommendation:")
          Mix.shell().info("   #{response.recommendation}")
        end

      {:error, reason} ->
        Mix.shell().info("❌ #{mode} mode failed!")
        Mix.shell().info("   Error: #{inspect(reason)}")
    end
  end

  defp format_value(nil), do: "N/A"
  defp format_value(val) when is_float(val), do: :erlang.float_to_binary(val, decimals: 3)
  defp format_value(val), do: to_string(val)
end
