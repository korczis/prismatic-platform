#!/usr/bin/env elixir

# Platform Gates Demo - Integration with Distribution Simulator
# Run with: mix run examples/platform_gates_demo.exs

alias Sparkline.Core.{DistributionSimulator, PlatformGates}

defmodule PlatformGatesDemo do
  def run do
    IO.puts "\n=== SPARKLINE PLATFORM GATES DEMO ===\n"

    # Run multiple scenarios to show different gate outcomes
    scenarios = [
      %{
        name: "High Quality Professional Content",
        confidence: 0.85,
        platform: "linkedin",
        followers: 10_000,
        audience: "professional",
        goal: "education"
      },
      %{
        name: "Viral Potential Tweet",
        confidence: 0.75,
        platform: "x",
        followers: 5_000,
        audience: "general",
        goal: "engagement"
      },
      %{
        name: "Instagram Visual Content",
        confidence: 0.80,
        platform: "instagram",
        followers: 3_000,
        audience: "creative",
        goal: "awareness"
      },
      %{
        name: "TikTok Entertainment",
        confidence: 0.70,
        platform: "tiktok",
        followers: 1_000,
        audience: "creative",
        goal: "engagement"
      }
    ]

    Enum.each(scenarios, &analyze_scenario/1)

    IO.puts "\n=== CROSS-PLATFORM COMPARISON ===\n"
    compare_platforms()
  end

  defp analyze_scenario(scenario) do
    IO.puts "\n━━━ #{scenario.name} ━━━"
    IO.puts "Platform: #{scenario.platform} | Followers: #{format_number(scenario.followers)}"
    IO.puts "Confidence: #{format_percent(scenario.confidence)} | Audience: #{scenario.audience}"

    # Run distribution simulation
    sim_result = DistributionSimulator.simulate(
      scenario.confidence,
      scenario.platform,
      :erlang.phash2({scenario.name, :os.system_time()}),
      target_audience: scenario.audience,
      content_goal: scenario.goal
    )

    # Evaluate platform gates
    gate_result = PlatformGates.evaluate_gates(
      sim_result,
      follower_count: scenario.followers
    )

    # Display results
    platform_key = String.to_existing_atom(scenario.platform)
    platform_result = gate_result.platforms[platform_key]

    IO.puts "\n📊 Distribution Forecast:"
    IO.puts "  • P50 Engagement: #{format_number(sim_result.engagement_distribution.p50)}"
    IO.puts "  • P90 Engagement: #{format_number(sim_result.engagement_distribution.p90)}"
    IO.puts "  • First Hour: #{format_number(sim_result.early_hours_performance.hour_0_1)}"
    IO.puts "  • Viral Probability: #{format_percent(sim_result.viral_probability)}"

    IO.puts "\n🚦 Gate Analysis:"
    IO.puts "  • Gate Type: #{platform_result.gate_type}"
    IO.puts "  • Threshold: #{format_value(platform_result.threshold)}"
    IO.puts "  • Measured: #{format_value(platform_result.measured_value)}"
    IO.puts "  • Pass Probability: #{format_percent(platform_result.gate_pass_probability)}"

    if platform_result[:passes_gate] do
      IO.puts "  ✅ PASSES GATE - Expected #{platform_result.expected_reach_multiplier}x reach"
    else
      IO.puts "  ❌ Below threshold - Standard organic reach only"
    end

    # Get posting strategy
    strategy = PlatformGates.suggest_posting_strategy(gate_result)
    IO.puts "\n💡 Strategy: #{strategy.platform_strategies[platform_key]}"
  end

  defp compare_platforms do
    # Compare same content across all platforms
    confidence = 0.75
    followers = 5000
    seed = :erlang.phash2(:comparison)

    # Run simulation with neutral platform
    sim_result = DistributionSimulator.simulate(
      confidence,
      "x",  # Use Twitter as baseline
      seed,
      target_audience: "general",
      content_goal: "engagement"
    )

    # Evaluate gates for all platforms
    gate_result = PlatformGates.evaluate_gates(
      sim_result,
      follower_count: followers
    )

    IO.puts "Content Quality: #{format_percent(confidence)} | Followers: #{format_number(followers)}"
    IO.puts "\nPlatform Gate Pass Probabilities:"
    IO.puts "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

    # Sort platforms by probability
    platforms_sorted =
      gate_result.platforms
      |> Enum.map(fn {platform, result} ->
        {platform, result.gate_pass_probability, result.expected_reach_multiplier}
      end)
      |> Enum.sort_by(fn {_p, prob, _r} -> prob end, :desc)

    Enum.each(platforms_sorted, fn {platform, prob, reach} ->
      bar = generate_probability_bar(prob)
      platform_name = platform |> to_string() |> String.pad_trailing(10)
      IO.puts "#{platform_name} #{bar} #{format_percent(prob)} (#{reach}x reach)"
    end)

    IO.puts "\n🎯 Best Platform: #{gate_result.summary.best_platform}"
    IO.puts "📈 Recommended: #{inspect(gate_result.summary.recommended_platforms)}"

    if gate_result.summary.viral_potential_detected do
      IO.puts "🔥 VIRAL POTENTIAL DETECTED!"
    end
  end

  # Helper functions for formatting
  defp format_number(n) when n >= 1_000_000, do: "#{Float.round(n / 1_000_000, 1)}M"
  defp format_number(n) when n >= 1_000, do: "#{Float.round(n / 1_000, 1)}K"
  defp format_number(n) when is_float(n), do: "#{Float.round(n, 1)}"
  defp format_number(n), do: "#{n}"

  defp format_percent(n) when is_float(n), do: "#{Float.round(n * 100, 1)}%"
  defp format_percent(n), do: "#{n}%"

  defp format_value(n) when is_float(n) and n < 1, do: format_percent(n)
  defp format_value(n) when is_float(n), do: Float.round(n, 4) |> to_string()
  defp format_value(n), do: to_string(n)

  defp generate_probability_bar(prob) do
    filled = round(prob * 20)
    empty = 20 - filled
    String.duplicate("█", filled) <> String.duplicate("░", empty)
  end
end

# Run the demo
PlatformGatesDemo.run()