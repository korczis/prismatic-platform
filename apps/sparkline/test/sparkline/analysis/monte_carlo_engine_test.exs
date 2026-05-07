defmodule Sparkline.Analysis.MonteCarloEngineTest do
  use ExUnit.Case, async: true

  alias Sparkline.Analysis.MonteCarloEngine
  alias Sparkline.Analysis.MonteCarloEngine.SimulationResult

  describe "simulate/2" do
    test "returns bounded probabilities between 0 and 1" do
      features = %{
        hashtag_count: 3,
        mention_count: 1,
        media_count: 2,
        emoji_count: 5
      }

      result = MonteCarloEngine.simulate(features)

      assert %SimulationResult{
               viral_probability: viral_prob,
               fail_probability: fail_prob
             } = result

      assert viral_prob >= 0.0 and viral_prob <= 1.0
      assert fail_prob >= 0.0 and fail_prob <= 1.0
    end

    test "deterministic with explicit seed" do
      features = %{
        hashtag_count: 3,
        mention_count: 1,
        media_count: 2,
        emoji_count: 5
      }

      # Run simulation twice with same seed
      result1 = MonteCarloEngine.simulate(features, seed: 12_345)
      result2 = MonteCarloEngine.simulate(features, seed: 12_345)

      # Results should be identical
      assert result1.viral_probability == result2.viral_probability
      assert result1.fail_probability == result2.fail_probability
      assert result1.confidence_interval == result2.confidence_interval
      assert result1.seed_used == result2.seed_used
    end

    test "different seeds produce different results" do
      features = %{
        hashtag_count: 3,
        mention_count: 1,
        media_count: 2,
        emoji_count: 5
      }

      result1 = MonteCarloEngine.simulate(features, seed: 12_345)
      result2 = MonteCarloEngine.simulate(features, seed: 67_890)

      # Results should differ (with very high probability)
      assert result1.viral_probability != result2.viral_probability or
               result1.fail_probability != result2.fail_probability
    end

    test "respects sample bounds (128-512)" do
      features = %{hashtag_count: 1}

      # Test minimum bound
      result_min = MonteCarloEngine.simulate(features, samples: 50)
      assert result_min.samples_used == 128

      # Test maximum bound
      result_max = MonteCarloEngine.simulate(features, samples: 1000)
      assert result_max.samples_used == 512

      # Test within bounds
      result_mid = MonteCarloEngine.simulate(features, samples: 256)
      assert result_mid.samples_used == 256
    end

    test "completes within latency requirements" do
      features = %{
        hashtag_count: 3,
        mention_count: 2,
        url_count: 1,
        media_count: 2,
        emoji_count: 5,
        caps_ratio: 0.1,
        question_marks: 1,
        exclamation_marks: 2,
        word_count: 50
      }

      result = MonteCarloEngine.simulate(features, samples: 512)

      # Should complete in under 100ms even with max samples
      assert result.computation_time_ms < 100,
             "Computation took #{result.computation_time_ms}ms, expected < 100ms"
    end

    test "confidence interval is properly bounded" do
      features = %{hashtag_count: 3, media_count: 1}

      result = MonteCarloEngine.simulate(features)
      {lower, upper} = result.confidence_interval

      assert lower >= 0.0 and lower <= 1.0
      assert upper >= 0.0 and upper <= 1.0
      assert lower <= upper
      assert lower <= result.viral_probability
      assert upper >= result.viral_probability
    end
  end

  describe "generate_seed/1" do
    test "generates consistent seed from same features" do
      features = %{hashtag_count: 3, mention_count: 1}

      seed1 = MonteCarloEngine.generate_seed(features)
      seed2 = MonteCarloEngine.generate_seed(features)

      assert seed1 == seed2
    end

    test "generates different seeds for different features" do
      features1 = %{hashtag_count: 3, mention_count: 1}
      features2 = %{hashtag_count: 5, mention_count: 2}

      seed1 = MonteCarloEngine.generate_seed(features1)
      seed2 = MonteCarloEngine.generate_seed(features2)

      assert seed1 != seed2
    end
  end
end
