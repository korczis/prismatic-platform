#!/usr/bin/env elixir

# Distribution Simulator Demo
#
# Demonstrates the Monte Carlo Distribution Simulator integration
# with the CORE engine for early engagement prediction.
#
# Run with: mix run examples/distribution_simulator_demo.exs

alias Sparkline.Core.DistributionSimulator
alias Sparkline.Analysis.CoreContract

defmodule DistributionDemo do
  @doc """
  Demo showing different confidence levels and their impact on distribution.
  """
  def confidence_impact_demo do
    IO.puts("\n📊 CONFIDENCE IMPACT ON ENGAGEMENT DISTRIBUTION\n")
    IO.puts("=" |> String.duplicate(60))

    platform = "instagram"
    seed = 12345

    confidence_levels = [0.3, 0.5, 0.7, 0.9]

    Enum.each(confidence_levels, fn confidence ->
      result = DistributionSimulator.simulate(confidence, platform, seed, [iterations: 500])

      IO.puts("\nConfidence: #{confidence}")
      IO.puts("  P50 Engagement: #{Float.round(result.engagement_distribution.p50, 0)}")
      IO.puts("  P90 Engagement: #{Float.round(result.engagement_distribution.p90, 0)}")
      IO.puts("  Viral Probability: #{Float.round(result.viral_probability * 100, 2)}%")
      IO.puts("  Early Hours (0-6h): #{Float.round(result.early_hours_performance.cumulative_6h, 0)}")
    end)
  end

  @doc """
  Demo showing platform differences for the same content.
  """
  def platform_comparison_demo do
    IO.puts("\n📱 PLATFORM COMPARISON (SAME CONTENT)\n")
    IO.puts("=" |> String.duplicate(60))

    confidence = 0.75
    seed = 99999
    options = [iterations: 1000, target_audience: "general"]

    platforms = [
      {"TikTok", "tiktok"},
      {"Instagram", "instagram"},
      {"X/Twitter", "x"},
      {"LinkedIn", "linkedin"},
      {"Threads", "threads"}
    ]

    results = Enum.map(platforms, fn {name, platform} ->
      result = DistributionSimulator.simulate(confidence, platform, seed, options)
      {name, result}
    end)

    # Sort by viral probability
    sorted = Enum.sort_by(results, fn {_, r} -> r.viral_probability end, :desc)

    IO.puts("\nRanked by Viral Potential:\n")
    Enum.with_index(sorted, 1) |> Enum.each(fn {{name, result}, rank} ->
      IO.puts("#{rank}. #{name}")
      IO.puts("   • Viral Probability: #{Float.round(result.viral_probability * 100, 2)}%")
      IO.puts("   • P50 Engagement: #{Float.round(result.engagement_distribution.p50, 0)}")
      IO.puts("   • Peak Window: Hours #{result.peak_performance_window.start_hour}-#{result.peak_performance_window.end_hour}")
      IO.puts("   • 6h Performance: #{Float.round(result.early_hours_performance.percentage_of_24h, 1)}% of daily")
    end)
  end

  @doc """
  Demo showing content goal impact on engagement curves.
  """
  def content_goal_demo do
    IO.puts("\n🎯 CONTENT GOAL IMPACT ON ENGAGEMENT CURVE\n")
    IO.puts("=" |> String.duplicate(60))

    confidence = 0.7
    platform = "instagram"
    seed = 55555

    goals = [
      {"Engagement", "engagement", "Quick viral spread"},
      {"Education", "education", "Sustained interest"},
      {"Awareness", "awareness", "Broad reach"},
      {"Conversion", "conversion", "Targeted action"}
    ]

    Enum.each(goals, fn {name, goal, description} ->
      result = DistributionSimulator.simulate(
        confidence,
        platform,
        seed,
        [content_goal: goal, iterations: 500]
      )

      IO.puts("\n#{name} Content (#{description}):")
      IO.puts("  Early Hours (0-6h): #{Float.round(result.early_hours_performance.cumulative_6h, 0)}")
      IO.puts("  % in First 6h: #{Float.round(result.early_hours_performance.percentage_of_24h, 1)}%")
      IO.puts("  Peak Hours: #{result.peak_performance_window.start_hour}-#{result.peak_performance_window.end_hour}")
      IO.puts("  Day 7 Reach: #{Float.round(result.reach_forecast.day_7, 0)}")
    end)
  end

  @doc """
  Demo showing audience type effects.
  """
  def audience_type_demo do
    IO.puts("\n👥 AUDIENCE TYPE EFFECTS\n")
    IO.puts("=" |> String.duplicate(60))

    confidence = 0.65
    platform = "linkedin"
    seed = 77777

    audiences = [
      {"Creative", "creative", "Artists, designers, content creators"},
      {"General", "general", "Mixed audience"},
      {"Professional", "professional", "Business professionals"},
      {"Technical", "technical", "Engineers, developers"}
    ]

    Enum.each(audiences, fn {name, audience, description} ->
      result = DistributionSimulator.simulate(
        confidence,
        platform,
        seed,
        [target_audience: audience, iterations: 500]
      )

      IO.puts("\n#{name} Audience (#{description}):")
      IO.puts("  Audience Modifier: #{result.confidence_factors.audience_modifier}x")
      IO.puts("  P50 Engagement: #{Float.round(result.engagement_distribution.p50, 0)}")
      IO.puts("  P75 Engagement: #{Float.round(result.engagement_distribution.p75, 0)}")
      IO.puts("  Viral Probability: #{Float.round(result.viral_probability * 100, 2)}%")
    end)
  end

  @doc """
  Demo showing deterministic behavior with seeds.
  """
  def determinism_demo do
    IO.puts("\n🔒 DETERMINISTIC BEHAVIOR DEMONSTRATION\n")
    IO.puts("=" |> String.duplicate(60))

    confidence = 0.8
    platform = "tiktok"

    IO.puts("\nSame seed (12345) - 3 runs:")
    for run <- 1..3 do
      result = DistributionSimulator.simulate(confidence, platform, 12345, [iterations: 100])
      IO.puts("  Run #{run}: P50 = #{Float.round(result.engagement_distribution.p50, 2)}")
    end

    IO.puts("\nDifferent seeds - 3 runs:")
    for {run, seed} <- [{1, 100}, {2, 200}, {3, 300}] do
      result = DistributionSimulator.simulate(confidence, platform, seed, [iterations: 100])
      IO.puts("  Seed #{seed}: P50 = #{Float.round(result.engagement_distribution.p50, 2)}")
    end
  end

  @doc """
  Demo showing real-world scenario analysis.
  """
  def real_world_scenario do
    IO.puts("\n🌍 REAL-WORLD SCENARIO ANALYSIS\n")
    IO.puts("=" |> String.duplicate(60))

    scenarios = [
      {
        "Tech Product Launch on LinkedIn",
        0.85,  # High confidence (well-crafted announcement)
        "linkedin",
        [target_audience: "professional", content_goal: "awareness"]
      },
      {
        "Viral TikTok Challenge",
        0.7,  # Moderate confidence (trending topic)
        "tiktok",
        [target_audience: "creative", content_goal: "engagement"]
      },
      {
        "Educational Instagram Post",
        0.65,  # Medium confidence
        "instagram",
        [target_audience: "general", content_goal: "education"]
      }
    ]

    Enum.each(scenarios, fn {description, confidence, platform, options} ->
      # Use consistent seed for comparison
      result = DistributionSimulator.simulate(
        confidence,
        platform,
        42,
        Keyword.put(options, :iterations, 1000)
      )

      IO.puts("\n📌 #{description}")
      IO.puts("   Platform: #{platform}")
      IO.puts("   Confidence: #{confidence}")
      IO.puts("   Target: #{options[:target_audience]}")
      IO.puts("\n   Predictions:")
      IO.puts("   • Viral Probability: #{Float.round(result.viral_probability * 100, 1)}%")
      IO.puts("   • Expected Engagement (P50): #{Float.round(result.engagement_distribution.p50, 0)}")
      IO.puts("   • Best Case (P90): #{Float.round(result.engagement_distribution.p90, 0)}")
      IO.puts("   • First 6 Hours: #{Float.round(result.early_hours_performance.cumulative_6h, 0)} engagements")
      IO.puts("   • Peak Window: Hours #{result.peak_performance_window.start_hour}-#{result.peak_performance_window.end_hour}")
      IO.puts("   • 30-Day Reach: #{Float.round(result.reach_forecast.day_30, 0)}")

      if result.convergence_achieved do
        IO.puts("   ✅ High confidence in predictions (converged)")
      else
        IO.puts("   ⚠️  Moderate confidence (not fully converged)")
      end
    end)
  end

  @doc """
  Demo showing performance metrics.
  """
  def performance_metrics do
    IO.puts("\n⚡ PERFORMANCE METRICS\n")
    IO.puts("=" |> String.duplicate(60))

    iterations_tests = [100, 500, 1000, 2000, 5000]

    IO.puts("\nProcessing Time vs Iterations:\n")

    Enum.each(iterations_tests, fn iter ->
      {time_micros, result} = :timer.tc(fn ->
        DistributionSimulator.simulate(0.75, "instagram", 999, [iterations: iter])
      end)

      time_ms = time_micros / 1000

      status = if time_ms < 100, do: "✅", else: "⚠️"

      IO.puts("  #{String.pad_leading(Integer.to_string(iter), 4)} iterations: " <>
              "#{Float.round(time_ms, 2)}ms " <>
              "(internal: #{result.processing_time_ms}ms) #{status}")
    end)

    IO.puts("\n💡 Performance target: <100ms per analysis")
  end
end

# Run all demos
DistributionDemo.confidence_impact_demo()
DistributionDemo.platform_comparison_demo()
DistributionDemo.content_goal_demo()
DistributionDemo.audience_type_demo()
DistributionDemo.determinism_demo()
DistributionDemo.real_world_scenario()
DistributionDemo.performance_metrics()

IO.puts("\n" <> ("=" |> String.duplicate(60)))
IO.puts("🎉 Distribution Simulator Demo Complete!")
IO.puts("=" |> String.duplicate(60))