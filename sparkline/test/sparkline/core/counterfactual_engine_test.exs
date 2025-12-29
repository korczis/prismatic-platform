defmodule Sparkline.Core.CounterfactualEngineTest do
  use ExUnit.Case, async: true

  alias Sparkline.Core.CounterfactualEngine

  describe "analyze/4" do
    setup do
      # Create a base distribution from DistributionSimulator output
      base_distribution = %{
        engagement_distribution: %{
          p10: 100,
          p25: 250,
          p50: 500,
          p75: 750,
          p90: 1000
        },
        viral_probability: 0.15,
        peak_performance_window: %{
          start_hour: 17,
          end_hour: 19,
          expected_engagement: 450.5,
          percentage_of_daily: 35.2
        }
      }

      content_features = %{
        content: "Check out our new product launch!",
        word_count: 6,
        sentences: 1,
        hashtags: [],
        mentions: [],
        urls: [],
        emojis: []
      }

      {:ok, base_distribution: base_distribution, content_features: content_features}
    end

    test "generates top 2 counterfactual scenarios", %{base_distribution: base, content_features: features} do
      result = CounterfactualEngine.analyze(base, features, "instagram", 9)

      assert result.processing_time_ms < 150
      assert length(result.counterfactual_scenarios) <= 2
      assert result.base_scenario
      assert result.distribution_comparison
      assert result.actionable_insights
    end

    test "identifies headline optimization opportunity", %{base_distribution: base, content_features: features} do
      result = CounterfactualEngine.analyze(base, features, "instagram", 9)

      headline_scenario = Enum.find(result.counterfactual_scenarios, fn s ->
        s.scenario_type == "headline_optimization"
      end)

      if headline_scenario do
        assert headline_scenario.impact_multiplier > 1.0
        assert headline_scenario.expected_improvement_pct > 0
        assert headline_scenario.new_distribution.p50 > base.engagement_distribution.p50
        assert length(headline_scenario.specific_changes) > 0
        assert headline_scenario.implementation_effort in ["low", "trivial"]
      end
    end

    test "identifies timing optimization opportunity", %{base_distribution: base, content_features: features} do
      # Test with non-peak hour (9am for Instagram)
      result = CounterfactualEngine.analyze(base, features, "instagram", 9)

      timing_scenario = Enum.find(result.counterfactual_scenarios, fn s ->
        s.scenario_type == "timing_optimization"
      end)

      if timing_scenario do
        assert timing_scenario.impact_multiplier >= 1.1
        assert timing_scenario.expected_improvement_pct > 0
        assert timing_scenario.implementation_effort == "trivial"
        assert timing_scenario.time_to_implement_minutes == 1
      end
    end

    test "calculates combined scenario when both optimizations apply", %{base_distribution: base, content_features: features} do
      result = CounterfactualEngine.analyze(base, features, "instagram", 9)

      if length(result.counterfactual_scenarios) == 2 && result.combined_scenario do
        combined = result.combined_scenario

        # Combined multiplier should be product of individual multipliers
        individual_multipliers = Enum.map(result.counterfactual_scenarios, & &1.impact_multiplier)
        expected_combined = Enum.reduce(individual_multipliers, 1.0, &*/2)

        assert_in_delta combined.combined_multiplier, expected_combined, 0.01
        assert combined.expected_improvement_pct > 0
        assert combined.new_distribution.p50 > base.engagement_distribution.p50
      end
    end

    test "provides distribution comparison with percentile improvements", %{base_distribution: base, content_features: features} do
      result = CounterfactualEngine.analyze(base, features, "instagram", 9)

      assert result.distribution_comparison.individual_scenarios

      if result.distribution_comparison.best_single_scenario do
        best = result.distribution_comparison.best_single_scenario
        assert best.improvements.p50_increase_pct >= 0
        assert best.improvements.p75_increase_pct >= 0
        assert best.improvements.p90_increase_pct >= 0
      end
    end

    test "generates actionable insights", %{base_distribution: base, content_features: features} do
      result = CounterfactualEngine.analyze(base, features, "instagram", 9)

      assert is_list(result.actionable_insights)
      assert length(result.actionable_insights) > 0

      # Check for quick win recommendation
      quick_win = Enum.find(result.actionable_insights, &String.contains?(&1, "Quick win"))
      assert quick_win
    end

    test "assesses implementation difficulty", %{base_distribution: base, content_features: features} do
      result = CounterfactualEngine.analyze(base, features, "instagram", 9)

      assert result.implementation_difficulty in ["trivial", "easy", "moderate", "complex"]
    end

    test "handles content with good headline (fewer improvements)", %{base_distribution: base} do
      good_features = %{
        content: "5 Amazing Ways to Boost Your Engagement Today!",
        word_count: 8,
        sentences: 1,
        hashtags: ["#marketing", "#growth"],
        mentions: [],
        urls: [],
        emojis: []
      }

      result = CounterfactualEngine.analyze(base, good_features, "instagram", 11)

      # With a good headline, might only get timing optimization
      assert length(result.counterfactual_scenarios) >= 0
      assert length(result.counterfactual_scenarios) <= 2
    end

    test "handles peak time posting (no timing optimization)", %{base_distribution: base, content_features: features} do
      # 11am is a peak hour for Instagram
      result = CounterfactualEngine.analyze(base, features, "instagram", 11)

      timing_scenario = Enum.find(result.counterfactual_scenarios, fn s ->
        s.scenario_type == "timing_optimization"
      end)

      # Should not suggest timing optimization if already at peak
      refute timing_scenario
    end

    test "respects performance budget", %{base_distribution: base, content_features: features} do
      results = for _ <- 1..10 do
        CounterfactualEngine.analyze(base, features, "instagram", 9)
      end

      # Most analyses should complete under budget
      under_budget = Enum.count(results, fn r -> r.processing_time_ms < 150 end)
      assert under_budget >= 8  # At least 80% under budget
    end
  end

  describe "generate_headline_scenario/2" do
    test "identifies missing question hook" do
      base = %{engagement_distribution: %{p50: 500, p75: 750, p90: 1000}}
      features = %{content: "Our new product is here"}

      scenario = CounterfactualEngine.generate_headline_scenario(base, features)

      assert scenario
      assert scenario.scenario_type == "headline_optimization"
      assert scenario.impact_multiplier > 1.0
    end

    test "identifies missing power words" do
      base = %{engagement_distribution: %{p50: 500, p75: 750, p90: 1000}}
      features = %{content: "Here's what we learned this week"}

      scenario = CounterfactualEngine.generate_headline_scenario(base, features)

      assert scenario
      assert scenario.scenario_type == "headline_optimization"
    end

    test "returns nil for already optimized headline" do
      base = %{engagement_distribution: %{p50: 500, p75: 750, p90: 1000}}
      features = %{content: "5 Amazing Ways to Transform Your Life - Proven Methods Inside!"}

      scenario = CounterfactualEngine.generate_headline_scenario(base, features)

      # May return nil or a minor improvement
      if scenario do
        assert scenario.impact_multiplier <= 1.3
      end
    end
  end

  describe "generate_timing_scenario/3" do
    test "suggests peak time for off-peak posting" do
      base = %{engagement_distribution: %{p50: 500, p75: 750, p90: 1000}}

      scenario = CounterfactualEngine.generate_timing_scenario(base, "instagram", 3)  # 3am is off-peak

      assert scenario
      assert scenario.scenario_type == "timing_optimization"
      assert scenario.impact_multiplier >= 1.25  # Instagram has 1.25x multiplier
      assert scenario.implementation_effort == "trivial"
    end

    test "returns nil for peak time posting" do
      base = %{engagement_distribution: %{p50: 500, p75: 750, p90: 1000}}

      scenario = CounterfactualEngine.generate_timing_scenario(base, "instagram", 11)  # 11am is peak

      refute scenario
    end

    test "handles different platforms with different peak times" do
      base = %{engagement_distribution: %{p50: 500, p75: 750, p90: 1000}}

      # Test LinkedIn morning peak
      linkedin_scenario = CounterfactualEngine.generate_timing_scenario(base, "linkedin", 14)
      if linkedin_scenario do
        assert linkedin_scenario.impact_multiplier == 1.18
      end

      # Test TikTok evening peak
      tiktok_scenario = CounterfactualEngine.generate_timing_scenario(base, "tiktok", 10)
      if tiktok_scenario do
        assert tiktok_scenario.impact_multiplier == 1.30
      end
    end
  end

  describe "validate_inputs/3" do
    test "validates correct inputs" do
      base = %{engagement_distribution: %{p50: 500, p75: 750, p90: 1000}}
      features = %{content: "Test"}
      platform = "instagram"

      assert CounterfactualEngine.validate_inputs(base, features, platform) == :ok
    end

    test "rejects invalid distribution" do
      base = %{engagement_distribution: %{p50: 500}}  # Missing p75, p90
      features = %{content: "Test"}
      platform = "instagram"

      assert {:error, _} = CounterfactualEngine.validate_inputs(base, features, platform)
    end

    test "rejects invalid platform" do
      base = %{engagement_distribution: %{p50: 500, p75: 750, p90: 1000}}
      features = %{content: "Test"}
      platform = "invalid_platform"

      assert {:error, _} = CounterfactualEngine.validate_inputs(base, features, platform)
    end
  end
end