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

    IO.puts("\n🚀 Testing Sparkline Orchestrator Fixes")
    IO.puts("=" |> String.duplicate(60))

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

    IO.puts("\n📋 Test 1: LITE Mode Analysis")
    IO.puts("-" |> String.duplicate(30))
    test_mode(request, :lite)

    IO.puts("\n📋 Test 2: CORE Mode Analysis")
    IO.puts("-" |> String.duplicate(30))
    test_mode(request, :core)

    IO.puts("\n✅ All tests complete!")
    IO.puts("=" |> String.duplicate(60))
  end

  defp test_mode(request, mode) do
    case Orchestrator.analyze(request, mode) do
      {:ok, response} ->
        IO.puts("✅ #{mode} mode successful!")
        IO.puts("   Request ID: #{response.request_id}")
        IO.puts("   Orchestration time: #{response.orchestration_time_ms}ms")

        case mode do
          :lite ->
            if epistemic = response.results[:lite] do
              IO.puts("   Epistemic Analysis:")
              IO.puts("     • Content confidence: #{format_value(epistemic[:content_confidence])}")
              IO.puts("     • Model confidence: #{format_value(epistemic[:model_confidence])}")
              IO.puts("     • Total confidence: #{format_value(epistemic[:total_confidence])}")
            end

          :core ->
            if core = response.results[:core] do
              IO.puts("   Core Components:")

              if dist = core[:distribution] do
                IO.puts("     • Distribution: #{dist[:execution_time_ms]}ms")
                IO.puts("       - Viral probability: #{format_value(dist[:viral_probability])}")
              end

              if gates = core[:platform_gates] do
                IO.puts("     • Platform Gates: #{gates[:execution_time_ms]}ms")
                if summary = gates[:summary] do
                  IO.puts("       - Best platform: #{summary[:best_platform]}")
                  IO.puts("       - Gate probability: #{format_value(summary[:best_platform_probability])}")
                end
              end

              if cf = core[:counterfactual] do
                IO.puts("     • Counterfactual: #{cf[:execution_time_ms]}ms")
                if scenarios = cf[:counterfactual_scenarios] do
                  IO.puts("       - Scenarios generated: #{length(scenarios)}")
                end
              end

              if ar = core[:audience_resonance] do
                IO.puts("     • Audience Resonance: #{ar[:execution_time_ms]}ms")
                IO.puts("       - Primary archetype: #{ar[:primary_archetype]}")
                IO.puts("       - Overall resonance: #{format_value(ar[:overall_resonance_score])}")
              end
            end
        end

        if response.recommendation do
          IO.puts("\n   💡 Recommendation:")
          IO.puts("   #{response.recommendation}")
        end

      {:error, reason} ->
        IO.puts("❌ #{mode} mode failed!")
        IO.puts("   Error: #{inspect(reason)}")
    end
  end

  defp format_value(nil), do: "N/A"
  defp format_value(val) when is_float(val), do: :erlang.float_to_binary(val, decimals: 3)
  defp format_value(val), do: to_string(val)
end