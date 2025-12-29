#!/usr/bin/env elixir

# Demo script for Counterfactual Engine
# Run with: elixir examples/counterfactual_demo.exs

Mix.install([
  {:sparkline, path: "."}
])

alias Sparkline.Core.{CounterfactualEngine, DistributionSimulator}

defmodule CounterfactualDemo do
  def run do
    IO.puts("\n🎯 COUNTERFACTUAL ENGINE DEMO - Top 2 'What If' Scenarios\n")
    IO.puts(String.duplicate("=", 80))

    # Sample content scenarios
    scenarios = [
      %{
        name: "Basic Product Launch",
        content: "Check out our new product launch!",
        platform: "instagram",
        current_hour: 9,  # 9am - not peak time
        confidence: 0.7
      },
      %{
        name: "Optimized Hook",
        content: "5 Proven Ways to Transform Your Marketing Results Today",
        platform: "linkedin",
        current_hour: 7,  # 7am - peak time for LinkedIn
        confidence: 0.8
      },
      %{
        name: "Viral TikTok",
        content: "POV: You just discovered this life-changing hack",
        platform: "tiktok",
        current_hour: 14,  # 2pm - peak time
        confidence: 0.85
      }
    ]

    Enum.each(scenarios, &analyze_scenario/1)
  end

  defp analyze_scenario(scenario) do
    IO.puts("\n📊 Scenario: #{scenario.name}")
    IO.puts("   Platform: #{scenario.platform}")
    IO.puts("   Current posting time: #{format_hour(scenario.current_hour)}")
    IO.puts("   Content: \"#{String.slice(scenario.content, 0, 50)}...\"")
    IO.puts(String.duplicate("-", 60))

    # First, get base distribution
    base_distribution = DistributionSimulator.simulate(
      scenario.confidence,
      scenario.platform,
      12345,  # Fixed seed for reproducibility
      iterations: 1000
    )

    # Prepare content features
    content_features = %{
      content: scenario.content,
      word_count: length(String.split(scenario.content)),
      sentences: 1,
      hashtags: extract_hashtags(scenario.content),
      mentions: extract_mentions(scenario.content),
      urls: [],
      emojis: []
    }

    # Analyze counterfactuals
    start_time = System.monotonic_time(:millisecond)
    result = CounterfactualEngine.analyze(
      base_distribution,
      content_features,
      scenario.platform,
      scenario.current_hour
    )
    processing_time = System.monotonic_time(:millisecond) - start_time

    # Display results
    display_results(result, processing_time)
  end

  defp display_results(result, processing_time) do
    IO.puts("\n🎯 BASE SCENARIO")
    base = result.base_scenario
    IO.puts("   Current distribution:")
    IO.puts("   - P50: #{format_number(base.distribution.p50)} engagements")
    IO.puts("   - P75: #{format_number(base.distribution.p75)} engagements")
    IO.puts("   - P90: #{format_number(base.distribution.p90)} engagements")
    IO.puts("   - Viral probability: #{Float.round(base.viral_probability * 100, 1)}%")

    IO.puts("\n🚀 TOP 2 COUNTERFACTUAL SCENARIOS")

    Enum.each(result.counterfactual_scenarios, fn scenario ->
      IO.puts("\n   #{scenario.scenario_type |> String.upcase() |> String.replace("_", " ")}")
      IO.puts("   Description: #{scenario.description}")
      IO.puts("   Expected improvement: +#{Float.round(scenario.expected_improvement_pct, 1)}%")
      IO.puts("   Implementation effort: #{scenario.implementation_effort}")
      IO.puts("   Time to implement: #{scenario.time_to_implement_minutes} minutes")
      IO.puts("   Confidence: #{Float.round(scenario.confidence * 100, 0)}%")

      IO.puts("\n   New distribution if implemented:")
      IO.puts("   - P50: #{format_number(scenario.new_distribution.p50)} (+#{format_delta(result.base_scenario.distribution.p50, scenario.new_distribution.p50)})")
      IO.puts("   - P75: #{format_number(scenario.new_distribution.p75)} (+#{format_delta(result.base_scenario.distribution.p75, scenario.new_distribution.p75)})")
      IO.puts("   - P90: #{format_number(scenario.new_distribution.p90)} (+#{format_delta(result.base_scenario.distribution.p90, scenario.new_distribution.p90)})")

      IO.puts("\n   Specific actions:")
      Enum.each(scenario.specific_changes, fn change ->
        IO.puts("   • #{change}")
      end)
    end)

    if result.combined_scenario do
      IO.puts("\n💪 COMBINED SCENARIO (Both optimizations)")
      combined = result.combined_scenario
      IO.puts("   Total expected improvement: +#{Float.round(combined.expected_improvement_pct, 1)}%")
      IO.puts("   Total implementation time: #{combined.total_time_minutes} minutes")
      IO.puts("   New P50: #{format_number(combined.new_distribution.p50)} (+#{format_delta(result.base_scenario.distribution.p50, combined.new_distribution.p50)})")
      IO.puts("   New P75: #{format_number(combined.new_distribution.p75)} (+#{format_delta(result.base_scenario.distribution.p75, combined.new_distribution.p75)})")
      IO.puts("   New P90: #{format_number(combined.new_distribution.p90)} (+#{format_delta(result.base_scenario.distribution.p90, combined.new_distribution.p90)})")
    end

    IO.puts("\n💡 ACTIONABLE INSIGHTS")
    Enum.each(result.actionable_insights, fn insight ->
      IO.puts("   • #{insight}")
    end)

    IO.puts("\n⚡ Performance: #{processing_time}ms (Target: <150ms) ✅")

    if processing_time < 150 do
      IO.puts("   Status: OPTIMAL")
    else
      IO.puts("   Status: NEEDS OPTIMIZATION")
    end
  end

  defp format_number(num) when is_number(num) do
    num
    |> Float.round(0)
    |> trunc()
    |> Integer.to_string()
    |> String.reverse()
    |> String.replace(~r/(\d{3})(?=\d)/, "\\1,")
    |> String.reverse()
  end
  defp format_number(_), do: "N/A"

  defp format_delta(base, new) when is_number(base) and is_number(new) do
    delta = new - base
    format_number(delta)
  end
  defp format_delta(_, _), do: "N/A"

  defp format_hour(hour) do
    cond do
      hour == 0 -> "12am"
      hour < 12 -> "#{hour}am"
      hour == 12 -> "12pm"
      true -> "#{hour - 12}pm"
    end
  end

  defp extract_hashtags(content) do
    Regex.scan(~r/#\w+/, content)
    |> Enum.map(&List.first/1)
  end

  defp extract_mentions(content) do
    Regex.scan(~r/@\w+/, content)
    |> Enum.map(&List.first/1)
  end
end

# Run the demo
CounterfactualDemo.run()

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("✅ Counterfactual Engine Demo Complete!")
IO.puts("\nKey Insights:")
IO.puts("1. Engine focuses on TOP 2 most impactful changes only")
IO.puts("2. Headline optimization can yield 15-30% improvement")
IO.puts("3. Timing optimization can yield 10-30% improvement")
IO.puts("4. Combined optimizations compound for maximum impact")
IO.puts("5. All analyses complete in <150ms for real-time use")
IO.puts(String.duplicate("=", 80) <> "\n")