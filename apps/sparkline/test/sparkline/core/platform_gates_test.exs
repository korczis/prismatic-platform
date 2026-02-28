defmodule Sparkline.Core.PlatformGatesTest do
  use ExUnit.Case, async: true
  alias Sparkline.Core.PlatformGates

  describe "evaluate_gates/2" do
    setup do
      # Create a sample simulation result structure
      base_simulation_results = %{
        confidence_factors: %{
          base_confidence: 0.75,
          platform_amplifier: 1.2,
          audience_modifier: 1.0
        },
        engagement_distribution: %{
          p10: 50,
          p25: 150,
          p50: 500,
          p75: 1200,
          p90: 2500
        },
        early_hours_performance: %{
          hour_0_1: 300,
          hour_1_2: 200,
          hour_2_3: 150,
          hour_3_4: 100,
          hour_4_5: 75,
          hour_5_6: 50,
          cumulative_6h: 875,
          percentage_of_24h: 65.0
        },
        viral_probability: 0.15
      }

      {:ok, simulation_results: base_simulation_results}
    end

    test "evaluates all platform gates", %{simulation_results: sim_results} do
      results = PlatformGates.evaluate_gates(sim_results, follower_count: 5000)

      assert Map.has_key?(results, :platforms)
      assert Map.has_key?(results.platforms, :linkedin)
      assert Map.has_key?(results.platforms, :x)
      assert Map.has_key?(results.platforms, :instagram)
      assert Map.has_key?(results.platforms, :tiktok)
    end

    test "returns summary statistics", %{simulation_results: sim_results} do
      results = PlatformGates.evaluate_gates(sim_results)

      assert Map.has_key?(results, :summary)
      assert is_float(results.summary.average_gate_probability)
      assert results.summary.average_gate_probability >= 0.0
      assert results.summary.average_gate_probability <= 1.0
      assert is_atom(results.summary.best_platform)
      assert is_list(results.summary.recommended_platforms)
    end

    test "includes metadata with processing time", %{simulation_results: sim_results} do
      results = PlatformGates.evaluate_gates(sim_results)

      assert Map.has_key?(results, :metadata)
      assert is_integer(results.metadata.processing_time_us)
      assert results.metadata.processing_time_us > 0
      assert results.metadata.gate_models_version == "1.0.0"
      assert results.metadata.assumptions_documented == true
    end

    test "LinkedIn gate evaluation", %{simulation_results: sim_results} do
      results = PlatformGates.evaluate_gates(sim_results, follower_count: 10_000)
      linkedin = results.platforms.linkedin

      assert linkedin.gate_type == :engagement_ratio
      assert linkedin.threshold == 0.02
      assert is_float(linkedin.measured_value)
      assert is_boolean(linkedin.passes_gate)
      assert is_float(linkedin.gate_pass_probability)
      assert linkedin.gate_pass_probability >= 0.0
      assert linkedin.gate_pass_probability <= 1.0
      assert is_boolean(linkedin.boost_eligible)
      assert is_float(linkedin.expected_reach_multiplier)
      assert is_binary(linkedin.notes)
    end

    test "X/Twitter gate evaluation", %{simulation_results: sim_results} do
      results = PlatformGates.evaluate_gates(sim_results, follower_count: 5000)
      twitter = results.platforms.x

      assert twitter.gate_type == :retweet_velocity
      assert twitter.threshold == 0.01
      assert is_float(twitter.measured_value)
      assert is_boolean(twitter.passes_gate)
      assert is_float(twitter.gate_pass_probability)
      assert is_boolean(twitter.viral_amplification_likely)
      assert is_float(twitter.expected_reach_multiplier)
    end

    test "Instagram gate evaluation", %{simulation_results: sim_results} do
      results = PlatformGates.evaluate_gates(sim_results, follower_count: 3000)
      instagram = results.platforms.instagram

      assert instagram.gate_type == :early_engagement_window
      assert instagram.threshold == 0.05
      assert instagram.explore_threshold == 0.10
      assert is_float(instagram.measured_value)
      assert is_boolean(instagram.passes_gate)
      assert is_boolean(instagram.explore_eligible)
      assert is_float(instagram.gate_pass_probability)
      assert is_float(instagram.expected_reach_multiplier)
    end

    test "TikTok gate evaluation", %{simulation_results: sim_results} do
      results = PlatformGates.evaluate_gates(sim_results, follower_count: 1000)
      tiktok = results.platforms.tiktok

      assert tiktok.gate_type == :performance_score
      assert tiktok.view_threshold == 1000
      assert is_integer(tiktok.measured_views)
      assert is_float(tiktok.performance_score)
      assert is_boolean(tiktok.passes_view_gate)
      assert is_boolean(tiktok.fyp_eligible)
      assert is_float(tiktok.gate_pass_probability)
      assert is_boolean(tiktok.delayed_viral_potential)
      assert is_float(tiktok.expected_reach_multiplier)
    end

    test "handles high viral probability", %{simulation_results: sim_results} do
      viral_sim = put_in(sim_results, [:viral_probability], 0.35)
      results = PlatformGates.evaluate_gates(viral_sim, follower_count: 5000)

      assert results.summary.viral_potential_detected == true
      assert results.platforms.x.viral_amplification_likely == true
      assert results.platforms.tiktok.delayed_viral_potential == true
    end

    test "handles low engagement scenario", %{simulation_results: sim_results} do
      low_engagement_sim =
        sim_results
        |> put_in([:engagement_distribution, :p50], 50)
        |> put_in([:early_hours_performance, :hour_0_1], 10)
        |> put_in([:confidence_factors, :base_confidence], 0.3)

      results = PlatformGates.evaluate_gates(low_engagement_sim, follower_count: 1000)

      # All platforms should show low probabilities
      assert results.platforms.linkedin.gate_pass_probability < 0.5
      assert results.platforms.x.gate_pass_probability < 0.5
      assert results.platforms.instagram.gate_pass_probability < 0.5
      assert results.platforms.tiktok.gate_pass_probability < 0.5
    end

    test "handles high engagement scenario", %{simulation_results: sim_results} do
      high_engagement_sim =
        sim_results
        |> put_in([:engagement_distribution, :p50], 5000)
        |> put_in([:early_hours_performance, :hour_0_1], 3000)
        |> put_in([:confidence_factors, :base_confidence], 0.95)

      results = PlatformGates.evaluate_gates(high_engagement_sim, follower_count: 1000)

      # Most platforms should show high probabilities
      assert results.platforms.linkedin.gate_pass_probability > 0.7
      assert results.platforms.instagram.gate_pass_probability > 0.7
      # At least some platforms should pass their gates
      passing_platforms = [
        results.platforms.linkedin.passes_gate,
        results.platforms.x.passes_gate,
        results.platforms.instagram.passes_gate,
        results.platforms.tiktok.passes_view_gate
      ]

      assert Enum.count(passing_platforms, & &1) >= 2
    end

    test "recommends appropriate platforms", %{simulation_results: sim_results} do
      results = PlatformGates.evaluate_gates(sim_results, follower_count: 5000)

      assert is_list(results.summary.recommended_platforms)
      # Should recommend at least one platform or :none
      assert length(results.summary.recommended_platforms) > 0
    end

    test "calculates reach multipliers correctly" do
      # Test with specific scenarios to verify multipliers
      sim_results = %{
        confidence_factors: %{base_confidence: 0.9},
        engagement_distribution: %{p50: 10000},
        early_hours_performance: %{hour_0_1: 8000},
        viral_probability: 0.4
      }

      results = PlatformGates.evaluate_gates(sim_results, follower_count: 1000)

      # With high viral probability, Twitter should have high multiplier
      assert results.platforms.x.expected_reach_multiplier >= 5.0

      # TikTok with high viral potential should have very high multiplier
      assert results.platforms.tiktok.expected_reach_multiplier >= 10.0
    end

    test "handles zero follower edge case" do
      sim_results = %{
        confidence_factors: %{base_confidence: 0.75},
        engagement_distribution: %{p50: 100},
        early_hours_performance: %{hour_0_1: 50},
        viral_probability: 0.1
      }

      # Should not crash with zero followers
      results = PlatformGates.evaluate_gates(sim_results, follower_count: 0)

      assert Map.has_key?(results, :platforms)
      assert Map.has_key?(results, :summary)
    end
  end

  describe "get_gate_documentation/1" do
    test "returns documentation for LinkedIn" do
      doc = PlatformGates.get_gate_documentation(:linkedin)
      assert is_map(doc)
      assert doc.primary_gate == :engagement_ratio
      assert doc.threshold == 0.02
      assert is_binary(doc.documentation)
    end

    test "returns documentation for X/Twitter" do
      doc_x = PlatformGates.get_gate_documentation(:x)
      doc_twitter = PlatformGates.get_gate_documentation(:twitter)

      assert doc_x == doc_twitter
      assert doc_x.primary_gate == :retweet_velocity
      assert doc_x.threshold == 0.01
    end

    test "returns documentation for Instagram" do
      doc = PlatformGates.get_gate_documentation(:instagram)
      assert doc.primary_gate == :early_engagement
      assert doc.threshold == 0.05
      assert doc.explore_threshold == 0.10
    end

    test "returns documentation for TikTok" do
      doc = PlatformGates.get_gate_documentation(:tiktok)
      assert doc.primary_gate == :performance_score
      assert doc.view_threshold == 1000
      assert is_map(doc.key_metrics)
    end

    test "returns nil for unknown platform" do
      assert PlatformGates.get_gate_documentation(:unknown) == nil
    end
  end

  describe "suggest_posting_strategy/1" do
    test "provides platform-specific strategies" do
      gate_results = %{
        platforms: %{
          linkedin: %{gate_pass_probability: 0.8, passes_gate: true},
          x: %{gate_pass_probability: 0.6, passes_gate: false},
          instagram: %{gate_pass_probability: 0.9, explore_eligible: true},
          tiktok: %{gate_pass_probability: 0.7, fyp_eligible: true}
        },
        summary: %{
          recommended_platforms: [:instagram, :linkedin, :tiktok],
          average_gate_probability: 0.75
        }
      }

      strategies = PlatformGates.suggest_posting_strategy(gate_results)

      assert Map.has_key?(strategies, :platform_strategies)
      assert Map.has_key?(strategies.platform_strategies, :linkedin)
      assert Map.has_key?(strategies.platform_strategies, :x)
      assert Map.has_key?(strategies.platform_strategies, :instagram)
      assert Map.has_key?(strategies.platform_strategies, :tiktok)

      assert is_binary(strategies.platform_strategies.linkedin)
      assert String.contains?(strategies.platform_strategies.instagram, "Explore")
      assert String.contains?(strategies.platform_strategies.tiktok, "FYP")
    end

    test "provides general recommendations based on average probability" do
      high_prob_results = %{
        platforms: %{},
        summary: %{
          average_gate_probability: 0.85,
          recommended_platforms: [:instagram, :tiktok]
        }
      }

      strategies = PlatformGates.suggest_posting_strategy(high_prob_results)
      assert is_list(strategies.general_recommendations)
      assert length(strategies.general_recommendations) > 0

      assert strategies.general_recommendations
             |> Enum.at(0)
             |> String.contains?("viral potential")

      low_prob_results = %{
        platforms: %{},
        summary: %{
          average_gate_probability: 0.3,
          recommended_platforms: []
        }
      }

      low_strategies = PlatformGates.suggest_posting_strategy(low_prob_results)

      assert low_strategies.general_recommendations
             |> Enum.at(0)
             |> String.contains?("quality improvements")
    end
  end

  describe "performance requirements" do
    test "completes evaluation under 1ms" do
      # Setup simulation results
      sim_results = %{
        confidence_factors: %{base_confidence: 0.75},
        engagement_distribution: %{p50: 500},
        early_hours_performance: %{hour_0_1: 300},
        viral_probability: 0.15
      }

      # Warm up
      PlatformGates.evaluate_gates(sim_results)

      # Measure
      times =
        for _ <- 1..100 do
          start = System.monotonic_time(:microsecond)
          PlatformGates.evaluate_gates(sim_results, follower_count: 5000)
          System.monotonic_time(:microsecond) - start
        end

      avg_time = Enum.sum(times) / length(times)

      # Should complete under 1000 microseconds (1ms)
      assert avg_time < 1000, "Average time #{avg_time}μs exceeds 1ms target"
    end
  end

  describe "integration with DistributionSimulator" do
    test "handles real simulator output format" do
      # This mimics actual output from DistributionSimulator
      real_sim_output = %{
        iterations_run: 1000,
        processing_time_ms: 45,
        convergence_achieved: true,
        viral_probability: 0.123,
        engagement_distribution: %{
          p10: 89.5,
          p25: 245.3,
          p50: 567.8,
          p75: 1234.5,
          p90: 2890.1
        },
        early_hours_performance: %{
          hour_0_1: 340.2,
          hour_1_2: 223.4,
          hour_2_3: 167.8,
          hour_3_4: 112.3,
          hour_4_5: 89.4,
          hour_5_6: 67.8,
          cumulative_6h: 1000.9,
          percentage_of_24h: 68.5
        },
        peak_performance_window: %{
          start_hour: 0,
          end_hour: 2,
          expected_engagement: 731.4,
          percentage_of_daily: 45.2
        },
        reach_forecast: %{
          hour_1: 340.2,
          hour_6: 1000.9,
          hour_24: 1462.3,
          day_3: 1828.9,
          day_7: 2047.2,
          day_30: 2339.7,
          percentile_ranges: %{
            p50_24h: 567.8,
            p75_24h: 1234.5,
            p90_24h: 2890.1
          }
        },
        confidence_factors: %{
          base_confidence: 0.823,
          platform_amplifier: 1.3,
          audience_modifier: 1.0
        }
      }

      # Should handle real simulator output without errors
      results = PlatformGates.evaluate_gates(real_sim_output, follower_count: 2500)

      assert is_map(results)
      assert Map.has_key?(results, :platforms)
      assert Map.has_key?(results, :summary)
      assert Map.has_key?(results, :metadata)

      # Should produce reasonable probabilities
      assert results.summary.average_gate_probability >= 0.0
      assert results.summary.average_gate_probability <= 1.0
    end
  end
end
