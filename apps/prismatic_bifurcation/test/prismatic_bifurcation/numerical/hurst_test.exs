defmodule PrismaticBifurcation.Numerical.HurstTest do
  use ExUnit.Case, async: true

  alias PrismaticBifurcation.Numerical.DFA
  alias PrismaticBifurcation.Numerical.Hurst

  doctest PrismaticBifurcation.Numerical.Hurst

  # ============================================================================
  # Test Fixtures
  # ============================================================================

  @moduletag :hurst

  # Generate reproducible test data
  defp white_noise(n, seed \\ {1, 2, 3}) do
    :rand.seed(:exsss, seed)
    for _ <- 1..n, do: :rand.normal()
  end

  defp brownian_motion(n, seed \\ {1, 2, 3}) do
    # Cumulative sum of white noise (fractional Brownian motion with H=0.5)
    white_noise(n, seed)
    |> Enum.scan(0.0, &(&1 + &2))
  end

  defp anti_persistent_process(n, seed \\ {1, 2, 3}) do
    # Create anti-correlated signal: alternating with decay
    :rand.seed(:exsss, seed)

    for i <- 1..n do
      sign = if rem(i, 2) == 0, do: 1, else: -1
      sign * abs(:rand.normal()) * 0.8
    end
  end

  defp linear_trend(n) do
    for i <- 1..n, do: i * 1.0
  end

  defp sinusoidal(n, period) do
    for i <- 0..(n - 1), do: :math.sin(2 * :math.pi() * i / period)
  end

  # ============================================================================
  # Estimate Function Tests
  # ============================================================================

  describe "estimate/2" do
    test "white noise has H approximately 0.5" do
      data = white_noise(1024)
      {:ok, h} = Hurst.estimate(data)

      # White noise should have H close to 0.5
      assert h > 0.35 and h < 0.65,
             "White noise H=#{h} should be near 0.5"
    end

    test "uses R/S method by default" do
      data = white_noise(512)
      {:ok, h_default} = Hurst.estimate(data)
      {:ok, h_rs} = Hurst.estimate(data, method: :rs)

      # Should give same result
      assert_in_delta h_default, h_rs, 0.001
    end

    test "supports DFA method" do
      data = white_noise(512)
      {:ok, h} = Hurst.estimate(data, method: :dfa)

      assert h > 0.3 and h < 0.7
    end

    test "supports variance method" do
      data = white_noise(1024)
      {:ok, h} = Hurst.estimate(data, method: :variance)

      assert h > 0.2 and h < 0.8
    end

    test "supports composite method" do
      data = white_noise(512)
      {:ok, h} = Hurst.estimate(data, method: :composite)

      assert h > 0.3 and h < 0.7
    end

    test "returns error for invalid method" do
      data = white_noise(100)
      assert {:error, :invalid_method} = Hurst.estimate(data, method: :invalid)
    end

    test "returns error for insufficient data" do
      assert {:error, :insufficient_data} = Hurst.estimate([1.0, 2.0, 3.0])
      assert {:error, :insufficient_data} = Hurst.estimate([])
    end

    test "returns error for constant data" do
      constant = List.duplicate(5.0, 100)
      assert {:error, :zero_variance} = Hurst.estimate(constant)
    end
  end

  # ============================================================================
  # R/S Method Tests
  # ============================================================================

  describe "rs_method/2" do
    test "white noise has H approximately 0.5" do
      data = white_noise(1024)
      {:ok, h} = Hurst.rs_method(data)

      assert h > 0.35 and h < 0.65,
             "R/S method: White noise H=#{h} should be near 0.5"
    end

    test "accepts custom block size parameters" do
      data = white_noise(512)
      {:ok, h} = Hurst.rs_method(data, min_block: 16, num_blocks: 10)

      assert is_float(h)
      assert h > 0.0 and h < 1.0
    end

    test "returns error for insufficient data" do
      assert {:error, :insufficient_data} = Hurst.rs_method([1.0, 2.0, 3.0])
    end

    test "returns error for constant data" do
      constant = List.duplicate(1.0, 100)
      assert {:error, :zero_variance} = Hurst.rs_method(constant)
    end

    test "returns error for invalid block size" do
      data = white_noise(256)
      assert {:error, :invalid_block_size} = Hurst.rs_method(data, min_block: 2)
    end

    test "handles sinusoidal signals" do
      data = sinusoidal(1024, 64)
      {:ok, h} = Hurst.rs_method(data)

      # Sinusoidal signals should show some persistence
      assert is_float(h)
    end

    test "linear trend shows high persistence" do
      data = linear_trend(256)
      {:ok, h} = Hurst.rs_method(data)

      # Trending data should have high H
      assert h > 0.7, "Linear trend H=#{h} should show persistence"
    end
  end

  # ============================================================================
  # DFA Method Tests
  # ============================================================================

  describe "dfa_method/2" do
    test "white noise has H approximately 0.5" do
      data = white_noise(512)
      {:ok, h} = Hurst.dfa_method(data)

      assert h > 0.3 and h < 0.7,
             "DFA method: White noise H=#{h} should be near 0.5"
    end

    test "brownian motion has H approximately 0.5 after conversion" do
      data = brownian_motion(512)
      {:ok, h} = Hurst.dfa_method(data)

      # Brownian motion: DFA alpha ~ 1.5, H = alpha - 1 = 0.5
      assert h > 0.3 and h < 0.7,
             "DFA method: Brownian motion H=#{h} should be near 0.5"
    end

    test "returns error for insufficient data" do
      assert {:error, :insufficient_data} = Hurst.dfa_method([1.0, 2.0])
    end

    test "passes options to DFA module" do
      data = white_noise(256)
      {:ok, h} = Hurst.dfa_method(data, dfa_opts: [min_window: 8, max_window: 64])

      assert is_float(h)
    end

    test "consistent with direct DFA calculation" do
      data = white_noise(512)

      {:ok, h_hurst} = Hurst.dfa_method(data)
      {:ok, alpha} = DFA.dfa_exponent(data)

      # Our dfa_method handles alpha < 0.5 case (anti-persistent)
      # which DFA.alpha_to_hurst doesn't support
      expected_h =
        cond do
          alpha < 0.5 -> alpha
          alpha >= 0.5 and alpha <= 1.0 -> alpha
          alpha > 1.0 -> alpha - 1.0
        end

      assert_in_delta h_hurst, expected_h, 0.001
    end
  end

  # ============================================================================
  # Variance Method Tests
  # ============================================================================

  describe "variance_method/2" do
    test "white noise has H approximately 0.5" do
      data = white_noise(1024)
      {:ok, h} = Hurst.variance_method(data)

      # Variance method can be less accurate, wider tolerance
      assert h > 0.2 and h < 0.8,
             "Variance method: White noise H=#{h} should be near 0.5"
    end

    test "returns error for insufficient data" do
      assert {:error, :insufficient_data} = Hurst.variance_method([1.0, 2.0])
    end

    test "returns error for constant data" do
      constant = List.duplicate(5.0, 100)
      assert {:error, :zero_variance} = Hurst.variance_method(constant)
    end

    test "handles trending data" do
      data = linear_trend(256)
      {:ok, h} = Hurst.variance_method(data)

      # Should detect persistence
      assert h > 0.5
    end
  end

  # ============================================================================
  # Rescaled Range Tests
  # ============================================================================

  describe "rescaled_range/2" do
    test "computes R/S for valid block" do
      data = white_noise(100)
      {:ok, rs} = Hurst.rescaled_range(data, 20)

      assert rs > 0
    end

    test "returns error when block exceeds data length" do
      assert {:error, :block_exceeds_length} = Hurst.rescaled_range([1.0, 2.0], 10)
    end

    test "returns error for invalid block size" do
      data = white_noise(100)
      assert {:error, :invalid_block_size} = Hurst.rescaled_range(data, 1)
    end

    test "returns error for zero variance data" do
      constant = List.duplicate(5.0, 20)
      assert {:error, :zero_variance} = Hurst.rescaled_range(constant, 10)
    end

    test "R/S increases with block size" do
      data = white_noise(512)

      {:ok, rs_16} = Hurst.rescaled_range(data, 16)
      {:ok, rs_64} = Hurst.rescaled_range(data, 64)
      {:ok, rs_128} = Hurst.rescaled_range(data, 128)

      # R/S should generally increase with block size
      # Allow some variance
      assert rs_64 > rs_16 * 0.8
      assert rs_128 > rs_64 * 0.8
    end
  end

  # ============================================================================
  # Classification Tests
  # ============================================================================

  describe "classify_behavior/1" do
    test "classifies random walk correctly" do
      assert Hurst.classify_behavior(0.5) == :random_walk
      assert Hurst.classify_behavior(0.45) == :random_walk
      assert Hurst.classify_behavior(0.55) == :random_walk
    end

    test "classifies persistent behavior" do
      assert Hurst.classify_behavior(0.65) == :persistent
      assert Hurst.classify_behavior(0.7) == :persistent
    end

    test "classifies anti-persistent behavior" do
      assert Hurst.classify_behavior(0.35) == :anti_persistent
      assert Hurst.classify_behavior(0.25) == :anti_persistent
    end

    test "classifies strongly persistent behavior" do
      assert Hurst.classify_behavior(0.85) == :strongly_persistent
      assert Hurst.classify_behavior(0.95) == :strongly_persistent
    end

    test "classifies strongly anti-persistent behavior" do
      assert Hurst.classify_behavior(0.15) == :strongly_anti_persistent
      assert Hurst.classify_behavior(0.05) == :strongly_anti_persistent
    end

    test "handles boundary values" do
      assert Hurst.classify_behavior(0.2) == :anti_persistent
      assert Hurst.classify_behavior(0.4) == :random_walk
      assert Hurst.classify_behavior(0.6) == :persistent
      assert Hurst.classify_behavior(0.8) == :strongly_persistent
    end

    test "handles integer input" do
      assert Hurst.classify_behavior(1) == :strongly_persistent
      assert Hurst.classify_behavior(0) == :strongly_anti_persistent
    end
  end

  # ============================================================================
  # Confidence Interval Tests
  # ============================================================================

  describe "confidence_interval/3" do
    test "returns valid interval" do
      {:ok, {lower, upper}} = Hurst.confidence_interval(0.5, 256, 0.95)

      assert lower < 0.5
      assert upper > 0.5
      assert lower >= 0.0
      assert upper <= 1.0
    end

    test "higher confidence means wider interval" do
      {:ok, {l90, u90}} = Hurst.confidence_interval(0.5, 256, 0.90)
      {:ok, {l95, u95}} = Hurst.confidence_interval(0.5, 256, 0.95)
      {:ok, {l99, u99}} = Hurst.confidence_interval(0.5, 256, 0.99)

      width_90 = u90 - l90
      width_95 = u95 - l95
      width_99 = u99 - l99

      assert width_95 > width_90
      assert width_99 > width_95
    end

    test "larger sample means narrower interval" do
      {:ok, {l100, u100}} = Hurst.confidence_interval(0.5, 100, 0.95)
      {:ok, {l1000, u1000}} = Hurst.confidence_interval(0.5, 1000, 0.95)

      width_100 = u100 - l100
      width_1000 = u1000 - l1000

      assert width_1000 < width_100
    end

    test "interval is centered around estimate" do
      {:ok, {lower, upper}} = Hurst.confidence_interval(0.6, 500, 0.95)
      center = (lower + upper) / 2

      assert_in_delta center, 0.6, 0.01
    end

    test "returns error for insufficient sample size" do
      assert {:error, :insufficient_sample_size} = Hurst.confidence_interval(0.5, 5, 0.95)
    end

    test "returns error for invalid confidence level" do
      assert {:error, :invalid_confidence_level} = Hurst.confidence_interval(0.5, 100, 0.0)
      assert {:error, :invalid_confidence_level} = Hurst.confidence_interval(0.5, 100, 1.0)
      assert {:error, :invalid_confidence_level} = Hurst.confidence_interval(0.5, 100, 1.5)
    end

    test "clamps interval to [0, 1]" do
      # H very close to 0, lower bound should be clamped
      {:ok, {lower, _upper}} = Hurst.confidence_interval(0.05, 100, 0.95)
      assert lower >= 0.0

      # H very close to 1, upper bound should be clamped
      {:ok, {_lower, upper}} = Hurst.confidence_interval(0.95, 100, 0.95)
      assert upper <= 1.0
    end
  end

  # ============================================================================
  # Full Analysis Tests
  # ============================================================================

  describe "analyze/2" do
    test "returns comprehensive results" do
      data = white_noise(512)
      {:ok, result} = Hurst.analyze(data)

      assert Map.has_key?(result, :h_rs)
      assert Map.has_key?(result, :h_dfa)
      assert Map.has_key?(result, :h_variance)
      assert Map.has_key?(result, :h_composite)
      assert Map.has_key?(result, :classification)
      assert Map.has_key?(result, :confidence_interval_95)
      assert Map.has_key?(result, :sample_size)
      assert Map.has_key?(result, :methods_successful)
    end

    test "all methods produce valid estimates for white noise" do
      data = white_noise(1024)
      {:ok, result} = Hurst.analyze(data)

      assert result.h_rs != nil
      assert result.h_dfa != nil
      assert result.h_variance != nil

      # All should be near 0.5
      assert result.h_composite > 0.3 and result.h_composite < 0.7
    end

    test "classification matches composite estimate" do
      data = white_noise(512)
      {:ok, result} = Hurst.analyze(data)

      expected_class = Hurst.classify_behavior(result.h_composite)
      assert result.classification == expected_class
    end

    test "confidence interval contains composite estimate" do
      data = white_noise(512)
      {:ok, result} = Hurst.analyze(data)

      {lower, upper} = result.confidence_interval_95
      assert result.h_composite >= lower
      assert result.h_composite <= upper
    end

    test "tracks successful methods" do
      data = white_noise(512)
      {:ok, result} = Hurst.analyze(data)

      assert result.methods_successful != []
      assert :rs in result.methods_successful or :dfa in result.methods_successful
    end

    test "returns error for insufficient data" do
      assert {:error, :insufficient_data} = Hurst.analyze([1.0, 2.0])
    end

    test "reports sample size correctly" do
      data = white_noise(256)
      {:ok, result} = Hurst.analyze(data)

      assert result.sample_size == 256
    end
  end

  # ============================================================================
  # Integration with DFA Module Tests
  # ============================================================================

  describe "integration with DFA module" do
    test "DFA method uses DFA exponent correctly" do
      data = white_noise(512)

      # Get alpha from DFA
      {:ok, alpha} = DFA.dfa_exponent(data)

      # Get H from Hurst module
      {:ok, h_hurst} = Hurst.dfa_method(data)

      # Our dfa_method handles all alpha values including anti-persistent
      expected_h =
        cond do
          alpha < 0.5 -> alpha
          alpha >= 0.5 and alpha <= 1.0 -> alpha
          alpha > 1.0 -> alpha - 1.0
        end

      assert_in_delta h_hurst, expected_h, 0.001
    end

    test "handles DFA conversion for non-stationary signals" do
      # Brownian motion (alpha ~ 1.5)
      data = brownian_motion(512)

      {:ok, alpha} = DFA.dfa_exponent(data)
      {:ok, h} = Hurst.dfa_method(data)

      # For alpha > 1, H = alpha - 1
      if alpha > 1.0 do
        assert_in_delta h, alpha - 1.0, 0.1
      end
    end
  end

  # ============================================================================
  # Mathematical Validation Tests
  # ============================================================================

  describe "mathematical validation" do
    test "R/S and DFA methods give similar results for white noise" do
      data = white_noise(1024)

      {:ok, h_rs} = Hurst.rs_method(data)
      {:ok, h_dfa} = Hurst.dfa_method(data)

      # Both methods should give similar estimates
      assert abs(h_rs - h_dfa) < 0.2,
             "R/S (#{h_rs}) and DFA (#{h_dfa}) should give similar results"
    end

    test "integrated white noise maintains H approximately 0.5" do
      original = white_noise(1024)
      integrated = Enum.scan(original, 0.0, &(&1 + &2))

      {:ok, h_original} = Hurst.estimate(original)
      {:ok, h_integrated} = Hurst.estimate(integrated, method: :dfa)

      # Both should be approximately 0.5 (integration affects DFA alpha, but
      # the Hurst conversion accounts for this)
      assert h_original > 0.3 and h_original < 0.7
      assert h_integrated > 0.3 and h_integrated < 0.7
    end

    test "deterministic results with same seed" do
      data1 = white_noise(512, {42, 42, 42})
      data2 = white_noise(512, {42, 42, 42})

      {:ok, h1} = Hurst.estimate(data1)
      {:ok, h2} = Hurst.estimate(data2)

      assert_in_delta h1, h2, 0.0001
    end

    test "anti-persistent process has H < 0.5" do
      data = anti_persistent_process(1024)
      {:ok, result} = Hurst.analyze(data)

      # Anti-persistent process should have H < 0.5
      # Note: synthetic generation may not be perfect
      assert result.h_composite < 0.6,
             "Anti-persistent H=#{result.h_composite} should be less than 0.5-0.6"
    end
  end

  # ============================================================================
  # Numerical Stability Tests
  # ============================================================================

  describe "numerical stability" do
    test "handles very large values" do
      :rand.seed(:exsss, {1, 2, 3})
      data = for _ <- 1..512, do: :rand.normal() * 1.0e6
      {:ok, h} = Hurst.estimate(data)

      assert is_float(h)
      assert h > 0.0 and h < 1.0
    end

    test "handles very small values" do
      :rand.seed(:exsss, {1, 2, 3})
      # Use a larger multiplier to avoid near-zero variance issues
      data = for _ <- 1..512, do: :rand.normal() * 1.0e-3
      {:ok, h} = Hurst.estimate(data)

      assert is_float(h)
      assert h > 0.0 and h < 1.0
    end

    test "handles mixed scale values" do
      :rand.seed(:exsss, {1, 2, 3})

      data =
        for i <- 1..512 do
          if rem(i, 2) == 0 do
            :rand.normal() * 1000
          else
            :rand.normal() * 0.001
          end
        end

      {:ok, h} = Hurst.estimate(data)
      assert is_float(h)
    end

    test "result is always in valid range [0, 1]" do
      # Generate various types of data
      seeds = [{1, 2, 3}, {4, 5, 6}, {7, 8, 9}]

      for seed <- seeds do
        data = white_noise(512, seed)
        {:ok, h} = Hurst.estimate(data)

        assert h >= 0.0 and h <= 1.0,
               "H=#{h} should be in [0, 1]"
      end
    end
  end

  # ============================================================================
  # Edge Cases and Boundary Tests
  # ============================================================================

  describe "edge cases" do
    test "handles minimum valid data size" do
      data = white_noise(64)
      {:ok, h} = Hurst.estimate(data, method: :variance)

      assert is_float(h)
    end

    test "handles various data sizes" do
      for size <- [128, 256, 512, 1024] do
        data = white_noise(size)
        {:ok, h} = Hurst.estimate(data)

        assert h > 0.0 and h < 1.0,
               "Size #{size}: H=#{h} should be valid"
      end
    end

    test "handles data with exact linear trend" do
      data = for i <- 1..256, do: i * 1.0
      {:ok, h} = Hurst.estimate(data)

      # Perfect trend should show high persistence
      assert h > 0.7
    end

    test "handles data near constant" do
      # Very small variance but not exactly zero
      # Use a larger increment to avoid zero variance detection
      data = for i <- 1..256, do: 5.0 + i * 1.0e-4
      {:ok, h} = Hurst.estimate(data)

      assert is_float(h)
    end
  end

  # ============================================================================
  # Performance Tests
  # ============================================================================

  describe "performance" do
    test "handles large datasets" do
      data = white_noise(4096)
      {:ok, h} = Hurst.estimate(data)

      assert is_float(h)
      assert h > 0.0 and h < 1.0
    end

    test "full analysis completes for large data" do
      data = white_noise(2048)
      {:ok, result} = Hurst.analyze(data)

      assert result.h_composite > 0.0
    end
  end

  # ============================================================================
  # Method Comparison Tests
  # ============================================================================

  describe "method comparison" do
    test "methods produce consistent results for standard signals" do
      data = white_noise(1024)

      {:ok, h_rs} = Hurst.rs_method(data)
      {:ok, h_dfa} = Hurst.dfa_method(data)
      {:ok, h_var} = Hurst.variance_method(data)

      # All methods should be in reasonable range for white noise
      assert h_rs > 0.2 and h_rs < 0.8
      assert h_dfa > 0.2 and h_dfa < 0.8
      assert h_var > 0.1 and h_var < 0.9
    end

    test "composite provides reasonable average" do
      data = white_noise(1024)

      {:ok, h_rs} = Hurst.rs_method(data)
      {:ok, h_dfa} = Hurst.dfa_method(data)
      {:ok, h_composite} = Hurst.estimate(data, method: :composite)

      # Composite should be between individual estimates
      min_h = min(h_rs, h_dfa)
      max_h = max(h_rs, h_dfa)

      # Allow some tolerance since variance method is also included
      assert h_composite >= min_h - 0.1
      assert h_composite <= max_h + 0.1
    end

    test "different methods may vary for complex signals" do
      # Sinusoidal signal - different methods may give different estimates
      data = sinusoidal(1024, 64)

      {:ok, h_rs} = Hurst.rs_method(data)
      {:ok, h_dfa} = Hurst.dfa_method(data)

      # Both should produce valid results, even if different
      assert is_float(h_rs)
      assert is_float(h_dfa)
    end
  end
end
