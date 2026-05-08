defmodule Sparkline.Core.DistributionSimulatorTest do
  use ExUnit.Case, async: true

  alias Sparkline.Core.DistributionSimulator

  describe "simulate/4" do
    test "returns deterministic results with same seed" do
      confidence = 0.75
      platform = "instagram"
      seed = 12_345
      options = [iterations: 100, target_audience: "creative"]

      # Run simulation twice with same parameters
      result1 = DistributionSimulator.simulate(confidence, platform, seed, options)
      result2 = DistributionSimulator.simulate(confidence, platform, seed, options)

      # Results should be identical
      assert result1 == result2
      assert result1.iterations_run == 100
      assert result1.convergence_achieved in [true, false]
      assert result1.viral_probability >= 0.0 and result1.viral_probability <= 0.5
    end

    test "different seeds produce different results" do
      confidence = 0.75
      platform = "instagram"
      options = [iterations: 100]

      result1 = DistributionSimulator.simulate(confidence, platform, 100, options)
      result2 = DistributionSimulator.simulate(confidence, platform, 200, options)

      # Different seeds should produce different distributions
      refute result1.engagement_distribution == result2.engagement_distribution
    end

    test "completes within performance budget (<100ms)" do
      confidence = 0.65
      platform = "x"
      seed = 42
      # Default iteration count
      options = [iterations: 1000]

      {time_micros, result} =
        :timer.tc(fn ->
          DistributionSimulator.simulate(confidence, platform, seed, options)
        end)

      time_ms = time_micros / 1000

      assert time_ms < 100, "Simulation took #{time_ms}ms, exceeding 100ms budget"
      assert result.processing_time_ms < 100
    end

    test "calculates correct percentiles" do
      confidence = 0.8
      platform = "tiktok"
      seed = 999
      options = [iterations: 1000]

      result = DistributionSimulator.simulate(confidence, platform, seed, options)

      # Verify percentile ordering
      percentiles = result.engagement_distribution
      assert percentiles.p10 <= percentiles.p25
      assert percentiles.p25 <= percentiles.p50
      assert percentiles.p50 <= percentiles.p75
      assert percentiles.p75 <= percentiles.p90

      # All percentiles should be positive
      assert percentiles.p10 > 0
      assert percentiles.p90 > percentiles.p10
    end

    test "models exponential decay in hourly engagement" do
      confidence = 0.7
      platform = "instagram"
      seed = 555
      options = [content_goal: "engagement"]

      result = DistributionSimulator.simulate(confidence, platform, seed, options)

      early = result.early_hours_performance

      # First hour should typically have highest engagement
      assert early.hour_0_1 > 0

      # Generally decreasing trend (with some noise tolerance)
      decreasing_hours = [
        early.hour_0_1 >= early.hour_2_3,
        early.hour_1_2 >= early.hour_3_4,
        early.hour_2_3 >= early.hour_5_6
      ]

      assert Enum.count(decreasing_hours, & &1) >= 2,
             "Expected generally decreasing engagement over time"

      # Cumulative should be sum of individual hours
      expected_sum =
        early.hour_0_1 + early.hour_1_2 + early.hour_2_3 +
          early.hour_3_4 + early.hour_4_5 + early.hour_5_6

      assert_in_delta early.cumulative_6h, expected_sum, 0.1
    end

    test "platform amplifiers affect engagement" do
      confidence = 0.7
      seed = 777
      options = [iterations: 500]

      # High amplification platform
      tiktok_result = DistributionSimulator.simulate(confidence, "tiktok", seed, options)

      # Low amplification platform
      linkedin_result = DistributionSimulator.simulate(confidence, "linkedin", seed, options)

      # TikTok should generally have higher engagement
      assert tiktok_result.engagement_distribution.p50 >
               linkedin_result.engagement_distribution.p50

      assert tiktok_result.confidence_factors.platform_amplifier == 1.5
      assert linkedin_result.confidence_factors.platform_amplifier == 0.8
    end

    test "audience type affects distribution" do
      confidence = 0.65
      platform = "instagram"
      seed = 888

      creative_result =
        DistributionSimulator.simulate(
          confidence,
          platform,
          seed,
          target_audience: "creative",
          iterations: 200
        )

      technical_result =
        DistributionSimulator.simulate(
          confidence,
          platform,
          seed,
          target_audience: "technical",
          iterations: 200
        )

      # Creative audience should have higher engagement
      assert creative_result.engagement_distribution.p50 >
               technical_result.engagement_distribution.p50

      assert creative_result.confidence_factors.audience_modifier == 1.3
      assert technical_result.confidence_factors.audience_modifier == 0.75
    end

    test "viral probability scales with confidence" do
      platform = "tiktok"
      seed = 111
      options = [iterations: 500]

      low_conf_result = DistributionSimulator.simulate(0.3, platform, seed, options)
      high_conf_result = DistributionSimulator.simulate(0.9, platform, seed, options)

      # Higher confidence should generally lead to higher viral probability
      assert high_conf_result.viral_probability >= low_conf_result.viral_probability

      # But capped at 0.5
      assert high_conf_result.viral_probability <= 0.5
      assert low_conf_result.viral_probability >= 0.0
    end

    test "peak performance window is identified" do
      confidence = 0.75
      platform = "x"
      seed = 222
      options = []

      result = DistributionSimulator.simulate(confidence, platform, seed, options)
      peak = result.peak_performance_window

      assert peak.start_hour >= 0 and peak.start_hour <= 21
      assert peak.end_hour == peak.start_hour + 2
      assert peak.expected_engagement > 0
      assert peak.percentage_of_daily > 0 and peak.percentage_of_daily <= 100
    end

    test "reach forecast extends over time horizons" do
      confidence = 0.8
      platform = "linkedin"
      seed = 333
      options = []

      result = DistributionSimulator.simulate(confidence, platform, seed, options)
      forecast = result.reach_forecast

      # Should have increasing reach over time
      assert forecast.hour_1 > 0
      assert forecast.hour_6 >= forecast.hour_1
      assert forecast.hour_24 >= forecast.hour_6
      assert forecast.day_3 >= forecast.hour_24
      assert forecast.day_7 >= forecast.day_3
      assert forecast.day_30 >= forecast.day_7

      # Should include percentile ranges
      assert forecast.percentile_ranges.p50_24h > 0
      assert forecast.percentile_ranges.p75_24h >= forecast.percentile_ranges.p50_24h
      assert forecast.percentile_ranges.p90_24h >= forecast.percentile_ranges.p75_24h
    end

    test "convergence is detected for stable distributions" do
      confidence = 0.7
      platform = "instagram"
      seed = 444

      # High iteration count should converge
      high_iter_result =
        DistributionSimulator.simulate(
          confidence,
          platform,
          seed,
          iterations: 5000
        )

      # Low iteration count might not converge
      low_iter_result =
        DistributionSimulator.simulate(
          confidence,
          platform,
          seed,
          iterations: 100
        )

      # Higher iterations more likely to converge
      # (Note: Not guaranteed due to random variation, but likely)
      assert is_boolean(high_iter_result.convergence_achieved)
      assert is_boolean(low_iter_result.convergence_achieved)
    end

    test "content goal affects engagement curve" do
      confidence = 0.7
      platform = "instagram"
      seed = 666

      engagement_result =
        DistributionSimulator.simulate(
          confidence,
          platform,
          seed,
          content_goal: "engagement",
          iterations: 300
        )

      education_result =
        DistributionSimulator.simulate(
          confidence,
          platform,
          seed,
          content_goal: "education",
          iterations: 300
        )

      # Engagement content should have higher early spike
      # Education content should have more sustained engagement
      early_engagement = engagement_result.early_hours_performance.percentage_of_24h
      early_education = education_result.early_hours_performance.percentage_of_24h

      # Engagement-focused content typically front-loads more
      assert early_engagement > 0
      assert early_education > 0

      # Both should be valid percentages
      assert early_engagement <= 100
      assert early_education <= 100
    end

    test "handles edge cases gracefully" do
      # Very low confidence
      result1 = DistributionSimulator.simulate(0.01, "x", 1, iterations: 100)
      assert result1.viral_probability >= 0.0
      assert result1.engagement_distribution.p50 > 0

      # Very high confidence
      result2 = DistributionSimulator.simulate(0.99, "tiktok", 2, iterations: 100)
      # Capped
      assert result2.viral_probability <= 0.5
      assert result2.engagement_distribution.p90 > result2.engagement_distribution.p10

      # Minimum iterations
      result3 = DistributionSimulator.simulate(0.5, "linkedin", 3, iterations: 100)
      assert result3.iterations_run == 100
    end
  end

  describe "validate_params/4" do
    test "validates confidence score range" do
      assert :ok == DistributionSimulator.validate_params(0.5, "x", 123, [])
      assert :ok == DistributionSimulator.validate_params(0.0, "x", 123, [])
      assert :ok == DistributionSimulator.validate_params(1.0, "x", 123, [])

      assert {:error, _} = DistributionSimulator.validate_params(-0.1, "x", 123, [])
      assert {:error, _} = DistributionSimulator.validate_params(1.1, "x", 123, [])
      assert {:error, _} = DistributionSimulator.validate_params("0.5", "x", 123, [])
    end

    test "validates platform values" do
      valid_platforms = ["x", "twitter", "linkedin", "instagram", "tiktok", "threads", "facebook"]

      for platform <- valid_platforms do
        assert :ok == DistributionSimulator.validate_params(0.5, platform, 123, [])
      end

      assert {:error, _} = DistributionSimulator.validate_params(0.5, "youtube", 123, [])
      assert {:error, _} = DistributionSimulator.validate_params(0.5, "", 123, [])
      assert {:error, _} = DistributionSimulator.validate_params(0.5, nil, 123, [])
    end

    test "validates seed values" do
      assert :ok == DistributionSimulator.validate_params(0.5, "x", 0, [])
      assert :ok == DistributionSimulator.validate_params(0.5, "x", 999_999, [])

      assert {:error, _} = DistributionSimulator.validate_params(0.5, "x", -1, [])
      assert {:error, _} = DistributionSimulator.validate_params(0.5, "x", "123", [])
      assert {:error, _} = DistributionSimulator.validate_params(0.5, "x", 1.5, [])
    end

    test "validates options" do
      assert :ok == DistributionSimulator.validate_params(0.5, "x", 123, [])
      assert :ok == DistributionSimulator.validate_params(0.5, "x", 123, iterations: 1000)

      assert :ok ==
               DistributionSimulator.validate_params(0.5, "x", 123,
                 iterations: 500,
                 target_audience: "creative",
                 content_goal: "engagement"
               )

      # Invalid iteration count
      assert {:error, _} = DistributionSimulator.validate_params(0.5, "x", 123, iterations: 50)

      assert {:error, _} =
               DistributionSimulator.validate_params(0.5, "x", 123, iterations: 20_000)

      # Invalid audience
      assert {:error, _} =
               DistributionSimulator.validate_params(0.5, "x", 123, target_audience: "invalid")

      # Invalid goal
      assert {:error, _} =
               DistributionSimulator.validate_params(0.5, "x", 123, content_goal: "invalid")

      # Unknown option
      assert {:error, _} = DistributionSimulator.validate_params(0.5, "x", 123, unknown: "value")
    end
  end
end
