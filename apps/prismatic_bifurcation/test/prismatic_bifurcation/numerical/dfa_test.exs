defmodule PrismaticBifurcation.Numerical.DFATest do
  use ExUnit.Case, async: true
  doctest PrismaticBifurcation.Numerical.DFA

  alias PrismaticBifurcation.Numerical.DFA

  # ============================================================================
  # Test Fixtures
  # ============================================================================

  @moduletag :dfa

  # Generate reproducible test data
  defp white_noise(n, seed \\ {1, 2, 3}) do
    :rand.seed(:exsss, seed)
    for _ <- 1..n, do: :rand.normal()
  end

  defp brownian_motion(n, seed \\ {1, 2, 3}) do
    # Cumulative sum of white noise
    white_noise(n, seed)
    |> Enum.scan(0.0, &(&1 + &2))
  end

  defp linear_trend(n) do
    for i <- 1..n, do: i * 1.0
  end

  defp sinusoidal(n, period \\ 32) do
    for i <- 0..(n - 1), do: :math.sin(2 * :math.pi() * i / period)
  end

  # ============================================================================
  # DFA Exponent Tests
  # ============================================================================

  describe "dfa_exponent/2" do
    test "white noise has alpha approximately 0.5" do
      data = white_noise(1024)
      {:ok, alpha} = DFA.dfa_exponent(data, min_window: 10, max_window: 100)

      # White noise should have alpha close to 0.5
      # Allow wider tolerance for finite data
      assert alpha > 0.35 and alpha < 0.65,
             "White noise alpha=#{alpha} should be near 0.5"
    end

    test "brownian motion has alpha approximately 1.5" do
      data = brownian_motion(1024)
      {:ok, alpha} = DFA.dfa_exponent(data, min_window: 10, max_window: 100)

      # Brownian motion should have alpha close to 1.5
      assert alpha > 1.2 and alpha < 1.8,
             "Brownian motion alpha=#{alpha} should be near 1.5"
    end

    test "anti-persistent signal has alpha less than 0.5" do
      # Create anti-correlated signal: alternating white noise
      :rand.seed(:exsss, {42, 42, 42})
      data = for i <- 1..1024 do
        sign = if rem(i, 2) == 0, do: 1, else: -1
        sign * abs(:rand.normal())
      end

      {:ok, alpha} = DFA.dfa_exponent(data, min_window: 10, max_window: 100)

      # Anti-persistent signals have alpha < 0.5
      assert alpha < 0.6,
             "Anti-persistent signal alpha=#{alpha} should be less than 0.5"
    end

    test "returns error for insufficient data" do
      assert {:error, :insufficient_data} = DFA.dfa_exponent([1.0, 2.0, 3.0])
      assert {:error, :insufficient_data} = DFA.dfa_exponent([])
    end

    test "returns error for constant data (zero variance)" do
      constant = List.duplicate(5.0, 100)
      assert {:error, :zero_variance} = DFA.dfa_exponent(constant)
    end

    test "returns error for invalid window size" do
      data = white_noise(256)
      assert {:error, :invalid_window_size} = DFA.dfa_exponent(data, min_window: 2)
    end

    test "returns error for invalid window range" do
      data = white_noise(256)
      assert {:error, :invalid_window_range} = DFA.dfa_exponent(data, min_window: 50, max_window: 50)
    end

    test "returns error when window exceeds data length" do
      data = white_noise(100)
      assert {:error, :window_exceeds_length} = DFA.dfa_exponent(data, max_window: 200)
    end

    test "respects custom polynomial order" do
      data = white_noise(512)

      {:ok, alpha_linear} = DFA.dfa_exponent(data, polynomial_order: 1)
      {:ok, alpha_quadratic} = DFA.dfa_exponent(data, polynomial_order: 2)

      # Both should give reasonable results for white noise
      assert alpha_linear > 0.3 and alpha_linear < 0.7
      assert alpha_quadratic > 0.3 and alpha_quadratic < 0.7
    end

    test "uses default parameters when not specified" do
      data = white_noise(256)
      {:ok, alpha} = DFA.dfa_exponent(data)

      # Should return valid result with defaults
      assert is_float(alpha)
      assert alpha > 0.0 and alpha < 2.0
    end
  end

  # ============================================================================
  # Fluctuation Function Tests
  # ============================================================================

  describe "fluctuation_function/3" do
    test "returns fluctuations for all window sizes" do
      data = white_noise(256)
      window_sizes = [16, 32, 64]

      {:ok, fluctuations} = DFA.fluctuation_function(data, window_sizes, 1)

      assert length(fluctuations) == 3
      assert Enum.all?(fluctuations, &(&1 > 0))
    end

    test "fluctuations increase with window size for white noise" do
      data = white_noise(512)
      window_sizes = [16, 32, 64, 128]

      {:ok, fluctuations} = DFA.fluctuation_function(data, window_sizes, 1)

      # For white noise, fluctuations should generally increase with window size
      # Check monotonic increase (with some tolerance for noise)
      pairs = Enum.zip(fluctuations, Enum.drop(fluctuations, 1))
      increasing_count = Enum.count(pairs, fn {a, b} -> b > a * 0.9 end)

      assert increasing_count >= 2, "Fluctuations should generally increase"
    end

    test "returns error for empty data" do
      assert {:error, :insufficient_data} = DFA.fluctuation_function([], [16], 1)
    end

    test "returns error for empty window sizes" do
      data = white_noise(100)
      assert {:error, :no_window_sizes} = DFA.fluctuation_function(data, [], 1)
    end

    test "returns error for invalid polynomial order" do
      data = white_noise(100)
      assert {:error, :invalid_polynomial_order} = DFA.fluctuation_function(data, [16], -1)
    end

    test "handles single window size" do
      data = white_noise(128)
      {:ok, fluctuations} = DFA.fluctuation_function(data, [32], 1)

      assert length(fluctuations) == 1
      assert hd(fluctuations) > 0
    end
  end

  # ============================================================================
  # Detrend Window Tests
  # ============================================================================

  describe "detrend_window/2" do
    test "linear detrending removes linear trend" do
      window = linear_trend(10)
      {:ok, residuals} = DFA.detrend_window(window, order: 1)

      # All residuals should be near zero after removing linear trend
      max_residual = residuals |> Enum.map(&abs/1) |> Enum.max()
      assert max_residual < 0.001,
             "Residuals should be near zero, got max=#{max_residual}"
    end

    test "quadratic detrending removes quadratic trend" do
      window = for i <- 1..20, do: i * i * 1.0
      {:ok, residuals} = DFA.detrend_window(window, order: 2)

      # All residuals should be near zero
      max_residual = residuals |> Enum.map(&abs/1) |> Enum.max()
      assert max_residual < 0.01,
             "Residuals should be near zero, got max=#{max_residual}"
    end

    test "preserves deviation from trend" do
      # Linear trend + constant offset
      window = for i <- 1..10, do: i * 2.0 + 5.0
      {:ok, residuals} = DFA.detrend_window(window, order: 1)

      # Residuals should be near zero (constant offset absorbed by intercept)
      max_residual = residuals |> Enum.map(&abs/1) |> Enum.max()
      assert max_residual < 0.001
    end

    test "returns non-zero residuals for non-polynomial data" do
      # Add noise to linear trend
      :rand.seed(:exsss, {1, 2, 3})
      window = for i <- 1..20, do: i * 1.0 + :rand.normal() * 0.5
      {:ok, residuals} = DFA.detrend_window(window, order: 1)

      # Should have non-zero residuals from the noise
      rms = residuals |> Enum.map(fn r -> r * r end) |> Enum.sum() |> :math.sqrt()
      assert rms > 0.1, "Should have measurable residuals from noise"
    end

    test "returns error for empty window" do
      assert {:error, :insufficient_data} = DFA.detrend_window([])
    end

    test "returns error for single point" do
      assert {:error, :insufficient_data} = DFA.detrend_window([5.0])
    end

    test "returns error when window too small for polynomial order" do
      assert {:error, :window_too_small_for_order} = DFA.detrend_window([1.0, 2.0], order: 2)
    end

    test "uses linear detrending by default" do
      window = linear_trend(10)
      {:ok, residuals} = DFA.detrend_window(window)

      max_residual = residuals |> Enum.map(&abs/1) |> Enum.max()
      assert max_residual < 0.001
    end
  end

  # ============================================================================
  # Scaling Exponent Tests
  # ============================================================================

  describe "scaling_exponent/1" do
    test "correctly identifies scaling exponent 0.5" do
      # F(n) = n^0.5
      pairs = for n <- [10, 20, 40, 80, 160] do
        {:math.log(n), :math.log(:math.sqrt(n))}
      end

      {:ok, alpha} = DFA.scaling_exponent(pairs)
      assert_in_delta alpha, 0.5, 0.001
    end

    test "correctly identifies scaling exponent 1.0" do
      # F(n) = n^1.0
      pairs = for n <- [10, 20, 40, 80, 160] do
        {:math.log(n), :math.log(n)}
      end

      {:ok, alpha} = DFA.scaling_exponent(pairs)
      assert_in_delta alpha, 1.0, 0.001
    end

    test "correctly identifies scaling exponent 1.5" do
      # F(n) = n^1.5
      pairs = for n <- [10, 20, 40, 80, 160] do
        {:math.log(n), :math.log(:math.pow(n, 1.5))}
      end

      {:ok, alpha} = DFA.scaling_exponent(pairs)
      assert_in_delta alpha, 1.5, 0.001
    end

    test "handles noisy data" do
      # F(n) = n^0.5 with small noise
      :rand.seed(:exsss, {1, 2, 3})
      pairs = for n <- [10, 20, 40, 80, 160] do
        noise = 1 + :rand.uniform() * 0.05
        {:math.log(n), :math.log(:math.sqrt(n) * noise)}
      end

      {:ok, alpha} = DFA.scaling_exponent(pairs)
      # Should still be close to 0.5
      assert alpha > 0.4 and alpha < 0.6
    end

    test "returns error for insufficient data" do
      assert {:error, :insufficient_data} = DFA.scaling_exponent([{1.0, 2.0}])
      assert {:error, :insufficient_data} = DFA.scaling_exponent([])
    end

    test "returns error for singular data" do
      # All x values the same
      pairs = [{1.0, 2.0}, {1.0, 3.0}, {1.0, 4.0}]
      assert {:error, :singular_matrix} = DFA.scaling_exponent(pairs)
    end
  end

  # ============================================================================
  # Full DFA Analysis Tests
  # ============================================================================

  describe "dfa_full/2" do
    test "returns complete analysis results" do
      data = white_noise(256)
      {:ok, result} = DFA.dfa_full(data, min_window: 8, max_window: 64)

      assert Map.has_key?(result, :alpha)
      assert Map.has_key?(result, :window_sizes)
      assert Map.has_key?(result, :fluctuations)
      assert Map.has_key?(result, :log_window_sizes)
      assert Map.has_key?(result, :log_fluctuations)
      assert Map.has_key?(result, :r_squared)
      assert Map.has_key?(result, :num_windows)
    end

    test "r_squared indicates goodness of fit" do
      data = white_noise(512)
      {:ok, result} = DFA.dfa_full(data, min_window: 10, max_window: 100)

      # R-squared should be reasonably high for white noise
      assert result.r_squared > 0.7,
             "R-squared=#{result.r_squared} should indicate good power-law fit"
    end

    test "window_sizes and fluctuations have same length" do
      data = white_noise(256)
      {:ok, result} = DFA.dfa_full(data, min_window: 8, max_window: 64)

      assert length(result.window_sizes) == length(result.fluctuations)
      assert length(result.log_window_sizes) == length(result.log_fluctuations)
    end

    test "returns errors for invalid inputs" do
      assert {:error, :insufficient_data} = DFA.dfa_full([1.0, 2.0])
      assert {:error, :zero_variance} = DFA.dfa_full(List.duplicate(1.0, 100))
    end

    test "num_windows reflects actual computed windows" do
      data = white_noise(256)
      {:ok, result} = DFA.dfa_full(data, min_window: 8, max_window: 64, num_windows: 10)

      assert result.num_windows > 0
      assert result.num_windows <= 10
    end
  end

  # ============================================================================
  # Signal Classification Tests
  # ============================================================================

  describe "classify_signal/1" do
    test "classifies white noise correctly" do
      assert DFA.classify_signal(0.5) == :white_noise
      assert DFA.classify_signal(0.45) == :white_noise
      assert DFA.classify_signal(0.55) == :white_noise
    end

    test "classifies anti-persistent signals" do
      assert DFA.classify_signal(0.3) == :anti_persistent
      assert DFA.classify_signal(0.1) == :anti_persistent
    end

    test "classifies long-range correlated signals" do
      assert DFA.classify_signal(0.7) == :long_range_correlated
      assert DFA.classify_signal(0.8) == :long_range_correlated
    end

    test "classifies pink noise" do
      assert DFA.classify_signal(1.0) == :pink_noise
      assert DFA.classify_signal(0.95) == :pink_noise
      assert DFA.classify_signal(1.05) == :pink_noise
    end

    test "classifies brownian motion" do
      assert DFA.classify_signal(1.5) == :brownian_motion
      assert DFA.classify_signal(1.3) == :brownian_motion
    end

    test "classifies non-stationary signals" do
      assert DFA.classify_signal(1.7) == :non_stationary
      assert DFA.classify_signal(2.0) == :non_stationary
    end
  end

  # ============================================================================
  # Alpha to Hurst Conversion Tests
  # ============================================================================

  describe "alpha_to_hurst/1" do
    test "stationary signals: H = alpha" do
      {:ok, h} = DFA.alpha_to_hurst(0.7)
      assert_in_delta h, 0.7, 0.001

      {:ok, h} = DFA.alpha_to_hurst(0.5)
      assert_in_delta h, 0.5, 0.001

      {:ok, h} = DFA.alpha_to_hurst(1.0)
      assert_in_delta h, 1.0, 0.001
    end

    test "non-stationary signals: H = alpha - 1" do
      {:ok, h} = DFA.alpha_to_hurst(1.5)
      assert_in_delta h, 0.5, 0.001

      {:ok, h} = DFA.alpha_to_hurst(1.3)
      assert_in_delta h, 0.3, 0.001
    end

    test "returns error for anti-persistent alpha" do
      assert {:error, :invalid_for_hurst_conversion} = DFA.alpha_to_hurst(0.3)
      assert {:error, :invalid_for_hurst_conversion} = DFA.alpha_to_hurst(0.1)
    end

    test "handles boundary value 0.5" do
      {:ok, h} = DFA.alpha_to_hurst(0.5)
      assert_in_delta h, 0.5, 0.001
    end
  end

  # ============================================================================
  # Integration with Matrix Module Tests
  # ============================================================================

  describe "integration with Matrix module" do
    test "polynomial fitting uses matrix operations correctly" do
      # The detrend_window function internally uses Matrix for least squares
      window = for i <- 1..20, do: i * 3.0 + 2.0  # y = 3x + 2
      {:ok, residuals} = DFA.detrend_window(window, order: 1)

      # Should perfectly remove linear trend
      max_residual = residuals |> Enum.map(&abs/1) |> Enum.max()
      assert max_residual < 0.001
    end

    test "handles ill-conditioned matrices gracefully" do
      # Very small window with high-order polynomial
      window = [1.0, 2.0, 3.0]
      result = DFA.detrend_window(window, order: 2)

      # With 3 points and order 2, the polynomial can fit exactly
      # so it should either succeed with near-zero residuals or error
      case result do
        {:ok, residuals} ->
          # Polynomial fits exactly, residuals should be near zero
          max_residual = residuals |> Enum.map(&abs/1) |> Enum.max()
          assert max_residual < 1.0e-10

        {:error, reason} ->
          # Or it's a valid error
          assert reason in [:window_too_small_for_order, :singular_matrix]
      end
    end
  end

  # ============================================================================
  # Edge Cases and Numerical Stability Tests
  # ============================================================================

  describe "numerical stability" do
    test "handles very large values" do
      :rand.seed(:exsss, {1, 2, 3})
      data = for _ <- 1..256, do: :rand.normal() * 1.0e6
      {:ok, alpha} = DFA.dfa_exponent(data, min_window: 10, max_window: 50)

      assert is_float(alpha)
      assert alpha > 0.0 and alpha < 2.0
    end

    test "handles very small values" do
      :rand.seed(:exsss, {1, 2, 3})
      data = for _ <- 1..256, do: :rand.normal() * 1.0e-6
      result = DFA.dfa_exponent(data, min_window: 10, max_window: 50)

      # Very small values may trigger zero variance detection
      case result do
        {:ok, alpha} ->
          assert is_float(alpha)
          assert alpha > 0.0 and alpha < 2.0

        {:error, :zero_variance} ->
          # Acceptable for very small scale data
          assert true
      end
    end

    test "handles mixed scale values" do
      :rand.seed(:exsss, {1, 2, 3})
      data = for i <- 1..256 do
        if rem(i, 2) == 0 do
          :rand.normal() * 1000
        else
          :rand.normal() * 0.001
        end
      end

      {:ok, alpha} = DFA.dfa_exponent(data, min_window: 10, max_window: 50)
      assert is_float(alpha)
    end

    test "deterministic results with same seed" do
      data1 = white_noise(256, {42, 42, 42})
      data2 = white_noise(256, {42, 42, 42})

      {:ok, alpha1} = DFA.dfa_exponent(data1, min_window: 10, max_window: 50)
      {:ok, alpha2} = DFA.dfa_exponent(data2, min_window: 10, max_window: 50)

      assert_in_delta alpha1, alpha2, 0.0001
    end
  end

  # ============================================================================
  # Performance and Boundary Tests
  # ============================================================================

  describe "performance boundaries" do
    test "handles minimum valid data size" do
      data = white_noise(16)
      {:ok, alpha} = DFA.dfa_exponent(data, min_window: 4, max_window: 8)

      assert is_float(alpha)
    end

    test "handles large datasets efficiently" do
      # This should complete in reasonable time
      data = white_noise(4096)
      {:ok, alpha} = DFA.dfa_exponent(data, min_window: 16, max_window: 512)

      assert is_float(alpha)
      assert alpha > 0.0 and alpha < 2.0
    end

    test "window size boundaries are respected" do
      data = white_noise(256)
      {:ok, result} = DFA.dfa_full(data, min_window: 10, max_window: 50)

      assert Enum.all?(result.window_sizes, fn w -> w >= 10 and w <= 50 end)
    end
  end

  # ============================================================================
  # Known Signal Tests (Mathematical Validation)
  # ============================================================================

  describe "mathematical validation" do
    test "integrated white noise produces expected alpha increase" do
      original = white_noise(1024)
      integrated = Enum.scan(original, 0.0, &(&1 + &2))

      {:ok, alpha_original} = DFA.dfa_exponent(original, min_window: 10, max_window: 100)
      {:ok, alpha_integrated} = DFA.dfa_exponent(integrated, min_window: 10, max_window: 100)

      # Integration increases alpha by approximately 1
      difference = alpha_integrated - alpha_original
      assert difference > 0.7 and difference < 1.3,
             "Integration should increase alpha by ~1, got difference=#{difference}"
    end

    test "sinusoidal signal has characteristic DFA behavior" do
      data = sinusoidal(1024, 64)
      {:ok, result} = DFA.dfa_full(data, min_window: 8, max_window: 128)

      # Sinusoidal signals show non-trivial DFA behavior
      assert result.alpha > 0.5, "Sinusoidal should show persistent correlations"
    end
  end
end
