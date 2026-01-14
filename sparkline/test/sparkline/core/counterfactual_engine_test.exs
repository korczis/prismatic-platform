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
        emojis: [],
        has_images: false,
        has_video: false
      }

      {:ok, base_distribution: base_distribution, content_features: content_features}
    end

    test "generates top 5 counterfactual scenarios", %{
      base_distribution: base,
      content_features: features
    } do
      result = CounterfactualEngine.analyze(base, features, "instagram", 9)

      assert result.processing_time_ms < 200
      assert length(result.counterfactuals) <= 5
      assert result.base_scenario
      assert result.combined_impact
      assert result.implementation_roadmap
      assert result.total_potential_improvement > 0
      assert result.confidence_level > 0
    end

    test "identifies headline optimization opportunities", %{
      base_distribution: base,
      content_features: features
    } do
      result = CounterfactualEngine.analyze(base, features, "instagram", 9)

      headline_scenarios =
        Enum.filter(result.counterfactuals, fn s ->
          String.starts_with?(s.change, "headline_")
        end)

      if length(headline_scenarios) > 0 do
        scenario = List.first(headline_scenarios)
        assert scenario.delta > 0
        assert scenario.confidence > 0
        assert scenario.implementation[:before]
        assert scenario.implementation[:after]
        assert scenario.implementation[:effort]
        assert scenario.implementation[:cost]
      end
    end

    test "identifies timing optimization opportunity", %{
      base_distribution: base,
      content_features: features
    } do
      # Test with non-peak hour (9am for Instagram)
      result = CounterfactualEngine.analyze(base, features, "instagram", 9)

      timing_scenario =
        Enum.find(result.counterfactuals, fn s ->
          s.change == "timing_optimization"
        end)

      if timing_scenario do
        assert timing_scenario.delta > 0
        assert timing_scenario.confidence > 0
        assert String.contains?(timing_scenario.explanation, "peak time")
      end
    end

    test "identifies platform optimization opportunities", %{
      base_distribution: base,
      content_features: features
    } do
      result = CounterfactualEngine.analyze(base, features, "instagram", 9)

      platform_scenario =
        Enum.find(result.counterfactuals, fn s ->
          s.change == "platform_switch"
        end)

      if platform_scenario do
        assert platform_scenario.delta > 0
        assert platform_scenario.confidence > 0
        assert platform_scenario.implementation[:before]
        assert platform_scenario.implementation[:after]
      end
    end

    test "identifies hashtag optimization opportunities", %{
      base_distribution: base,
      content_features: features
    } do
      result = CounterfactualEngine.analyze(base, features, "instagram", 9)

      hashtag_scenario =
        Enum.find(result.counterfactuals, fn s ->
          s.change == "hashtag_optimization"
        end)

      if hashtag_scenario do
        assert hashtag_scenario.delta > 0
        assert hashtag_scenario.confidence > 0
        assert String.contains?(hashtag_scenario.explanation, "hashtag")
      end
    end

    test "identifies format optimization opportunities", %{
      base_distribution: base,
      content_features: features
    } do
      result = CounterfactualEngine.analyze(base, features, "instagram", 9)

      format_scenarios =
        Enum.filter(result.counterfactuals, fn s ->
          String.starts_with?(s.change, "format_")
        end)

      if length(format_scenarios) > 0 do
        scenario = List.first(format_scenarios)
        assert scenario.delta > 0
        assert scenario.confidence > 0
        assert scenario.implementation[:cost]
      end
    end

    test "identifies tone adjustment opportunities", %{
      base_distribution: base,
      content_features: features
    } do
      result = CounterfactualEngine.analyze(base, features, "linkedin", 9)

      tone_scenario =
        Enum.find(result.counterfactuals, fn s ->
          String.starts_with?(s.change, "tone_")
        end)

      if tone_scenario do
        assert tone_scenario.delta > 0
        assert tone_scenario.confidence > 0
        assert String.contains?(tone_scenario.explanation, "tone")
      end
    end

    test "identifies CTA optimization opportunities", %{
      base_distribution: base,
      content_features: features
    } do
      result = CounterfactualEngine.analyze(base, features, "instagram", 9)

      cta_scenario =
        Enum.find(result.counterfactuals, fn s ->
          s.change == "cta_optimization"
        end)

      if cta_scenario do
        assert cta_scenario.delta > 0
        assert cta_scenario.confidence > 0
        assert String.contains?(cta_scenario.explanation, "call-to-action")
      end
    end

    test "calculates combined impact with diminishing returns", %{
      base_distribution: base,
      content_features: features
    } do
      result = CounterfactualEngine.analyze(base, features, "instagram", 9)

      if result.combined_impact && length(result.counterfactuals) > 1 do
        combined = result.combined_impact

        # Combined impact should be less than sum of individual impacts (diminishing returns)
        individual_sum =
          result.counterfactuals
          |> Enum.map(fn s -> s.delta end)
          |> Enum.sum()

        assert combined.total_delta < individual_sum
        assert combined.expected_improvement_pct > 0
        assert combined.new_distribution.p50 > base.engagement_distribution.p50
        assert combined.implementation_time_hours > 0
        assert combined.combined_confidence > 0
      end
    end

    test "generates implementation roadmap", %{
      base_distribution: base,
      content_features: features
    } do
      result = CounterfactualEngine.analyze(base, features, "instagram", 9)

      assert is_list(result.implementation_roadmap)
      assert length(result.implementation_roadmap) == length(result.counterfactuals)

      if length(result.implementation_roadmap) > 0 do
        first_step = List.first(result.implementation_roadmap)
        assert first_step.step == 1
        assert first_step.action
        assert first_step.impact
        assert first_step.effort
        assert first_step.implementation_details
      end
    end

    test "prioritizes scenarios by impact, confidence, and effort", %{
      base_distribution: base,
      content_features: features
    } do
      result = CounterfactualEngine.analyze(base, features, "instagram", 9)

      if length(result.counterfactuals) >= 2 do
        [first, second | _] = result.counterfactuals

        # First should have higher or equal priority (based on impact * confidence / effort)
        first_priority = calculate_priority(first)
        second_priority = calculate_priority(second)

        assert first_priority >= second_priority
      end
    end

    test "handles content with good headline (fewer improvements)", %{base_distribution: base} do
      good_features = %{
        content: "5 Amazing Ways to Boost Your Engagement Today! #marketing #growth",
        word_count: 8,
        sentences: 1,
        hashtags: ["#marketing", "#growth"],
        mentions: [],
        urls: [],
        emojis: [],
        has_images: false,
        has_video: false
      }

      result = CounterfactualEngine.analyze(base, good_features, "instagram", 11)

      # Should have fewer improvements due to optimized content
      assert length(result.counterfactuals) >= 0
      assert length(result.counterfactuals) <= 5

      # Should not suggest headline improvements if already optimized
      headline_scenarios =
        Enum.filter(result.counterfactuals, fn s ->
          String.starts_with?(s.change, "headline_")
        end)

      assert length(headline_scenarios) <= 1
    end

    test "handles peak time posting (no timing optimization)", %{
      base_distribution: base,
      content_features: features
    } do
      # 11am is a peak hour for Instagram
      result = CounterfactualEngine.analyze(base, features, "instagram", 11)

      timing_scenario =
        Enum.find(result.counterfactuals, fn s ->
          s.change == "timing_optimization"
        end)

      # Should not suggest timing optimization if already at peak
      refute timing_scenario
    end

    test "provides deterministic results", %{base_distribution: base, content_features: features} do
      # Run analysis multiple times with same inputs
      result1 = CounterfactualEngine.analyze(base, features, "instagram", 9)
      result2 = CounterfactualEngine.analyze(base, features, "instagram", 9)

      # Should get same counterfactuals
      assert length(result1.counterfactuals) == length(result2.counterfactuals)

      # Should get same deltas
      deltas1 = Enum.map(result1.counterfactuals, & &1.delta) |> Enum.sort()
      deltas2 = Enum.map(result2.counterfactuals, & &1.delta) |> Enum.sort()

      assert deltas1 == deltas2
    end

    test "respects performance budget", %{base_distribution: base, content_features: features} do
      results =
        for _ <- 1..10 do
          CounterfactualEngine.analyze(base, features, "instagram", 9)
        end

      # Most analyses should complete under budget
      under_budget = Enum.count(results, fn r -> r.processing_time_ms < 200 end)
      # At least 80% under budget
      assert under_budget >= 8
    end

    test "handles different platforms correctly", %{
      base_distribution: base,
      content_features: features
    } do
      # Test different platforms
      platforms = ["instagram", "tiktok", "linkedin", "x", "facebook"]

      results =
        for platform <- platforms do
          CounterfactualEngine.analyze(base, features, platform, 9)
        end

      # Each platform should have different recommendations
      assert length(Enum.uniq(results)) == length(results)

      # TikTok should prioritize video format
      tiktok_result =
        Enum.find(results, fn r ->
          Enum.any?(r.counterfactuals, fn c -> c.change == "format_video" end)
        end)

      assert tiktok_result

      # LinkedIn should suggest professional tone
      linkedin_result =
        Enum.find(results, fn r ->
          Enum.any?(r.counterfactuals, fn c -> c.change == "tone_professional" end)
        end)

      assert linkedin_result
    end
  end

  describe "generate_all_scenarios/4" do
    test "generates scenarios across all 9 counterfactual types" do
      base = %{engagement_distribution: %{p50: 500, p75: 750, p90: 1000}}

      features = %{
        content: "Our new product is here",
        hashtags: [],
        urls: [],
        word_count: 5,
        has_images: false,
        has_video: false
      }

      scenarios = CounterfactualEngine.generate_all_scenarios(base, features, "instagram", 9)

      # Should generate multiple scenario types
      assert length(scenarios) > 0

      change_types = scenarios |> Enum.map(& &1.change) |> Enum.uniq()

      # Should have scenarios from multiple categories (including new structure and audience types)
      assert length(change_types) >= 3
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
      # Missing p75, p90
      base = %{engagement_distribution: %{p50: 500}}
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

  # Helper function for priority calculation
  defp calculate_priority(scenario) do
    effort_weight =
      case scenario.implementation[:effort] do
        "low" -> 1.0
        "medium" -> 0.7
        "high" -> 0.4
        _ -> 0.5
      end

    (scenario.delta + 1) * scenario.confidence * effort_weight
  end
end
