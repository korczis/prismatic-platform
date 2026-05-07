defmodule Sparkline.Core.PlatformGatesIntegrationTest do
  use ExUnit.Case, async: true
  alias Sparkline.Core.{DistributionSimulator, PlatformGates}

  describe "Integration with DistributionSimulator" do
    test "complete workflow from simulation to gate evaluation" do
      # Simulate high-confidence content
      confidence = 0.85
      platform = "instagram"
      seed = 12_345
      followers = 5000

      # Run distribution simulation
      sim_result =
        DistributionSimulator.simulate(
          confidence,
          platform,
          seed,
          target_audience: "creative",
          content_goal: "engagement"
        )

      # Convergence may not always be achieved with small sample sizes
      assert is_boolean(sim_result.convergence_achieved)
      assert sim_result.processing_time_ms < 100

      # Evaluate platform gates
      gate_result =
        PlatformGates.evaluate_gates(
          sim_result,
          follower_count: followers
        )

      # Under 1ms
      assert gate_result.metadata.processing_time_us < 1000
      assert Map.has_key?(gate_result.platforms, :instagram)
      assert is_float(gate_result.platforms.instagram.gate_pass_probability)

      # Verify strategy suggestions
      strategy = PlatformGates.suggest_posting_strategy(gate_result)
      assert Map.has_key?(strategy, :platform_strategies)
      assert Map.has_key?(strategy.platform_strategies, :instagram)
      assert is_binary(strategy.platform_strategies.instagram)
    end

    test "viral content detection across platforms" do
      # Create viral-worthy simulation
      viral_sim = %{
        confidence_factors: %{base_confidence: 0.95},
        engagement_distribution: %{
          p10: 5000,
          p25: 10_000,
          p50: 25_000,
          p75: 50_000,
          p90: 100_000
        },
        early_hours_performance: %{
          hour_0_1: 20_000,
          hour_1_2: 15_000,
          hour_2_3: 10_000,
          hour_3_4: 7000,
          hour_4_5: 5000,
          hour_5_6: 3000,
          cumulative_6h: 60_000,
          percentage_of_24h: 75.0
        },
        viral_probability: 0.45
      }

      gate_result = PlatformGates.evaluate_gates(viral_sim, follower_count: 10_000)

      # Should detect viral potential
      assert gate_result.summary.viral_potential_detected == true

      # Multiple platforms should show high probability
      high_prob_platforms =
        gate_result.platforms
        |> Enum.filter(fn {_platform, result} ->
          result.gate_pass_probability > 0.7
        end)

      assert length(high_prob_platforms) >= 2

      # TikTok and Instagram should be prime candidates
      assert gate_result.platforms.tiktok.gate_pass_probability > 0.5
      assert gate_result.platforms.instagram.gate_pass_probability > 0.7
    end

    test "platform comparison for same content" do
      # Use same simulation for all platforms
      base_sim = %{
        confidence_factors: %{base_confidence: 0.75},
        engagement_distribution: %{p50: 1000},
        early_hours_performance: %{hour_0_1: 600},
        viral_probability: 0.15
      }

      followers = 5000
      gate_result = PlatformGates.evaluate_gates(base_sim, follower_count: followers)

      # Each platform should have different probabilities based on their gates
      linkedin_prob = gate_result.platforms.linkedin.gate_pass_probability
      x_prob = gate_result.platforms.x.gate_pass_probability
      instagram_prob = gate_result.platforms.instagram.gate_pass_probability
      tiktok_prob = gate_result.platforms.tiktok.gate_pass_probability

      # Verify they're different (platforms have unique algorithms)
      probs = [linkedin_prob, x_prob, instagram_prob, tiktok_prob]
      unique_probs = Enum.uniq(probs)
      # At least 3 different values
      assert length(unique_probs) > 2

      # Best platform should be identified
      assert gate_result.summary.best_platform in [:linkedin, :x, :instagram, :tiktok]
      assert is_float(gate_result.summary.best_platform_probability)
    end

    test "low engagement scenario provides helpful recommendations" do
      # Simulate poor performing content
      poor_sim = %{
        confidence_factors: %{base_confidence: 0.3},
        engagement_distribution: %{p50: 50},
        early_hours_performance: %{hour_0_1: 10},
        viral_probability: 0.01
      }

      gate_result = PlatformGates.evaluate_gates(poor_sim, follower_count: 1000)

      # All platforms should have low probability
      assert gate_result.summary.average_gate_probability < 0.5

      # Should not recommend many platforms
      assert gate_result.summary.recommended_platforms == [:none] or
               length(gate_result.summary.recommended_platforms) <= 1

      # Strategy should suggest improvements
      strategy = PlatformGates.suggest_posting_strategy(gate_result)
      general_recs = strategy.general_recommendations

      assert is_list(general_recs)
      assert general_recs != []
      # Should mention quality improvements
      assert Enum.any?(general_recs, &String.contains?(&1, "quality"))
    end

    test "performance benchmarks for full pipeline" do
      # Measure combined simulation + gate evaluation time
      times =
        for _ <- 1..10 do
          start = System.monotonic_time(:millisecond)

          sim_result =
            DistributionSimulator.simulate(
              0.75,
              "x",
              :erlang.phash2(:os.system_time()),
              iterations: 1000
            )

          PlatformGates.evaluate_gates(sim_result, follower_count: 5000)

          System.monotonic_time(:millisecond) - start
        end

      avg_time = Enum.sum(times) / length(times)
      max_time = Enum.max(times)

      # Combined should still be under 100ms
      assert avg_time < 100, "Average time #{avg_time}ms exceeds 100ms budget"
      assert max_time < 150, "Max time #{max_time}ms exceeds 150ms threshold"
    end
  end
end
