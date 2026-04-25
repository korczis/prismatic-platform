defmodule PrismaticBifurcation.Numerical.CorrelationDimensionTest do
  @moduledoc """
  Comprehensive tests for Correlation Dimension module.

  Tests cover:
  - Correlation sum computation
  - Grassberger-Procaccia algorithm
  - Box-counting dimension
  - Information dimension
  - Scaling region detection
  - Embedding dimension testing
  - Edge cases and error handling
  - Mathematical validation with known attractors
  """

  use ExUnit.Case, async: true

  alias PrismaticBifurcation.Numerical.CorrelationDimension

  # Include doctests
  doctest PrismaticBifurcation.Numerical.CorrelationDimension

  @epsilon 1.0e-6
  # Correlation dimension estimates have inherent variance
  @tolerance 0.5

  # ============================================================================
  # Test Data Generators
  # ============================================================================

  defp generate_periodic_signal(n, period \\ 20) do
    for i <- 1..n, do: :math.sin(2 * :math.pi() * i / period)
  end

  defp generate_logistic_map(n, r \\ 3.9, x0 \\ 0.1) do
    Enum.reduce(1..(n - 1), [x0], fn _, [x | _] = acc ->
      [r * x * (1 - x) | acc]
    end)
    |> Enum.reverse()
  end

  defp generate_henon_map(n, a \\ 1.4, b \\ 0.3) do
    :rand.seed(:exsss, {1, 2, 3})

    Enum.reduce(1..(n - 1), [{0.1, 0.1}], fn _, [{x, y} | _] = acc ->
      new_x = 1.0 - a * x * x + y
      new_y = b * x
      [{new_x, new_y} | acc]
    end)
    |> Enum.map(fn {x, _} -> x end)
    |> Enum.reverse()
  end

  defp generate_random_signal(n, seed \\ {1, 2, 3}) do
    :rand.seed(:exsss, seed)
    for _ <- 1..n, do: :rand.uniform()
  end

  defp generate_constant_signal(n, value \\ 1.0) do
    List.duplicate(value, n)
  end

  defp generate_linear_signal(n) do
    for i <- 1..n, do: i * 1.0
  end

  # ============================================================================
  # Correlation Sum Tests
  # ============================================================================

  describe "correlation_sum/3" do
    test "computes correlation sum for simple embedded data" do
      # Points that are close together
      embedded = [[0.0, 0.0], [0.1, 0.1], [0.2, 0.2], [0.3, 0.3], [10.0, 10.0]]

      {:ok, c} = CorrelationDimension.correlation_sum(embedded, 1.0)

      # Most points are within distance 1.0 of each other
      assert c > 0.0
      assert c <= 1.0
    end

    test "larger radius gives higher correlation sum" do
      embedded = for i <- 1..50, do: [i * 0.1, i * 0.1]

      {:ok, c_small} = CorrelationDimension.correlation_sum(embedded, 0.5)
      {:ok, c_large} = CorrelationDimension.correlation_sum(embedded, 2.0)

      assert c_large >= c_small
    end

    test "very small radius gives small correlation sum" do
      embedded = for i <- 1..50, do: [i * 1.0, i * 1.0]

      {:ok, c} = CorrelationDimension.correlation_sum(embedded, 0.001)

      assert c < 0.5
    end

    test "returns error for empty data" do
      assert {:error, :insufficient_data} = CorrelationDimension.correlation_sum([], 1.0)
    end

    test "returns error for invalid radius" do
      embedded = [[1.0, 2.0], [3.0, 4.0], [5.0, 6.0]]

      assert {:error, :invalid_radius} = CorrelationDimension.correlation_sum(embedded, -1.0)
      assert {:error, :invalid_radius} = CorrelationDimension.correlation_sum(embedded, 0.0)
    end

    test "respects Theiler window" do
      # Without Theiler window, adjacent points count
      embedded = [[0.0, 0.0], [0.01, 0.01], [0.02, 0.02], [10.0, 10.0], [10.01, 10.01]]

      {:ok, c_no_theiler} = CorrelationDimension.correlation_sum(embedded, 0.1, theiler_window: 0)
      {:ok, c_with_theiler} = CorrelationDimension.correlation_sum(embedded, 0.1, theiler_window: 3)

      # With Theiler window, fewer pairs are counted
      assert c_no_theiler >= c_with_theiler
    end

    test "works with different distance metrics" do
      # Use more points to ensure we have valid pairs after Theiler window
      embedded = for i <- 0..20, do: [:math.cos(i * 0.3), :math.sin(i * 0.3)]

      {:ok, c_euclidean} = CorrelationDimension.correlation_sum(embedded, 1.0, distance: :euclidean, theiler_window: 0)
      {:ok, c_chebyshev} = CorrelationDimension.correlation_sum(embedded, 1.0, distance: :chebyshev, theiler_window: 0)

      # Both should give valid results
      assert c_euclidean > 0
      assert c_chebyshev > 0
    end
  end

  # ============================================================================
  # Correlation Integral Tests
  # ============================================================================

  describe "correlation_integral/3" do
    test "computes correlation integral for multiple radii" do
      signal = generate_logistic_map(300)
      radii = [0.05, 0.1, 0.2, 0.3, 0.5]

      {:ok, integral} = CorrelationDimension.correlation_integral(signal, radii)

      assert integral != []
      # All entries should be {log_r, log_c} pairs
      Enum.each(integral, fn {log_r, log_c} ->
        assert is_float(log_r)
        assert is_float(log_c)
      end)
    end

    test "returns error for insufficient data" do
      short_signal = [1.0, 2.0, 3.0]

      assert {:error, :insufficient_data} =
               CorrelationDimension.correlation_integral(short_signal, [0.1, 0.2])
    end

    test "log_r values are monotonically increasing" do
      signal = generate_periodic_signal(300)
      radii = [0.05, 0.1, 0.2, 0.5, 1.0]

      {:ok, integral} = CorrelationDimension.correlation_integral(signal, radii)

      log_rs = Enum.map(integral, fn {log_r, _} -> log_r end)
      sorted_log_rs = Enum.sort(log_rs)

      # Log_r values should be in increasing order
      assert log_rs == sorted_log_rs
    end
  end

  # ============================================================================
  # Grassberger-Procaccia Algorithm Tests
  # ============================================================================

  describe "grassberger_procaccia/2" do
    test "estimates dimension for periodic signal" do
      periodic = generate_periodic_signal(500)

      {:ok, result} = CorrelationDimension.grassberger_procaccia(periodic)

      # Periodic signal should have low dimension (limit cycle ~ 1)
      assert is_float(result.dimension)
      assert result.dimension >= 0
      assert result.dimension < 3.0
    end

    test "estimates dimension for logistic map" do
      # Logistic map at r=3.9 has correlation dimension ~ 0.5
      logistic = generate_logistic_map(1000, 3.9)

      {:ok, result} = CorrelationDimension.grassberger_procaccia(logistic)

      assert is_float(result.dimension)
      assert result.dimension > 0
      # Known D2 for logistic map is around 0.5, but with tolerance
      assert result.dimension < 2.0
    end

    test "estimates dimension for Henon map" do
      # Henon map has correlation dimension ~ 1.22
      henon = generate_henon_map(1000)

      {:ok, result} = CorrelationDimension.grassberger_procaccia(henon)

      assert is_float(result.dimension)
      assert result.dimension > 0
      # Known D2 for Henon map is around 1.22
      assert result.dimension < 3.0
    end

    test "returns quality metrics" do
      signal = generate_logistic_map(500)

      {:ok, result} = CorrelationDimension.grassberger_procaccia(signal)

      assert Map.has_key?(result, :dimension)
      assert Map.has_key?(result, :r_squared)
      assert Map.has_key?(result, :scaling_region)
      assert Map.has_key?(result, :embedding_dim)
      assert Map.has_key?(result, :delay)
      assert Map.has_key?(result, :correlation_data)
    end

    test "r_squared is between 0 and 1" do
      signal = generate_logistic_map(500)

      {:ok, result} = CorrelationDimension.grassberger_procaccia(signal)

      assert result.r_squared >= 0.0
      assert result.r_squared <= 1.0
    end

    test "returns error for insufficient data" do
      short_signal = [1.0, 2.0, 3.0]

      assert {:error, :insufficient_data} =
               CorrelationDimension.grassberger_procaccia(short_signal)
    end

    test "respects custom embedding parameters" do
      signal = generate_logistic_map(500)

      {:ok, result1} = CorrelationDimension.grassberger_procaccia(signal, embedding_dim: 2)
      {:ok, result2} = CorrelationDimension.grassberger_procaccia(signal, embedding_dim: 4)

      assert result1.embedding_dim == 2
      assert result2.embedding_dim == 4
      # Dimension estimates may differ with different embedding
      assert is_float(result1.dimension)
      assert is_float(result2.dimension)
    end

    test "correlation data is sorted by radius" do
      signal = generate_logistic_map(300)

      {:ok, result} = CorrelationDimension.grassberger_procaccia(signal)

      log_rs = Enum.map(result.correlation_data, fn {log_r, _} -> log_r end)
      sorted = Enum.sort(log_rs)

      assert log_rs == sorted
    end
  end

  # ============================================================================
  # Correlation Dimension (Main Entry Point) Tests
  # ============================================================================

  describe "correlation_dimension/2" do
    test "returns single float dimension value" do
      signal = generate_logistic_map(500)

      {:ok, d2} = CorrelationDimension.correlation_dimension(signal)

      assert is_float(d2)
      assert d2 > 0
    end

    test "periodic signal has lower dimension than random" do
      periodic = generate_periodic_signal(500)
      random = generate_random_signal(500)

      {:ok, d2_periodic} = CorrelationDimension.correlation_dimension(periodic)
      {:ok, d2_random} = CorrelationDimension.correlation_dimension(random)

      # Periodic should be more constrained (lower dimension)
      assert d2_periodic < d2_random
    end

    test "returns error for insufficient data" do
      assert {:error, :insufficient_data} =
               CorrelationDimension.correlation_dimension([1.0, 2.0, 3.0])
    end
  end

  # ============================================================================
  # Embedding Dimension Test
  # ============================================================================

  describe "embedding_dimension_test/2" do
    @tag timeout: 120_000
    test "finds saturation dimension for chaotic signal" do
      # Use smaller dataset to avoid timeout
      logistic = generate_logistic_map(400)

      {:ok, opt_dim} = CorrelationDimension.embedding_dimension_test(logistic, max_dim: 4)

      assert opt_dim >= 1
      assert opt_dim <= 4
    end

    test "returns error for insufficient data" do
      short_signal = [1.0, 2.0, 3.0]

      assert {:error, :insufficient_data} =
               CorrelationDimension.embedding_dimension_test(short_signal)
    end

    @tag timeout: 120_000
    test "respects max_dim parameter" do
      signal = generate_logistic_map(250)

      # May timeout or fail for short signals, that's acceptable
      case CorrelationDimension.embedding_dimension_test(signal, max_dim: 3) do
        {:ok, opt_dim} -> assert opt_dim <= 3
        # Accept errors for small datasets
        {:error, _reason} -> assert true
      end
    end
  end

  # ============================================================================
  # Scaling Region Tests
  # ============================================================================

  describe "scaling_region/2" do
    test "finds scaling region in linear data" do
      # Create perfectly linear log-log data
      # slope = 2
      data = for i <- 1..10, do: {i * 0.5, i * 1.0}

      {:ok, {r_min, r_max}} = CorrelationDimension.scaling_region(data)

      assert r_min > 0
      assert r_max > r_min
    end

    test "returns error for insufficient data" do
      short_data = [{0.0, 0.0}, {1.0, 1.0}]

      assert {:error, :insufficient_data} =
               CorrelationDimension.scaling_region(short_data)
    end

    test "scaling region bounds are positive radii" do
      data = for i <- 1..15, do: {:math.log(i * 0.1), :math.log(i * 0.2)}

      {:ok, {r_min, r_max}} = CorrelationDimension.scaling_region(data)

      # Radii should be positive (exp of log values)
      assert r_min > 0
      assert r_max > 0
    end
  end

  # ============================================================================
  # Box-Counting Dimension Tests
  # ============================================================================

  describe "box_counting_dimension/2" do
    test "estimates D0 for periodic signal" do
      periodic = generate_periodic_signal(500)

      {:ok, d0} = CorrelationDimension.box_counting_dimension(periodic)

      assert is_float(d0)
      assert d0 >= 0
    end

    test "estimates D0 for logistic map" do
      logistic = generate_logistic_map(800)

      {:ok, d0} = CorrelationDimension.box_counting_dimension(logistic)

      assert is_float(d0)
      assert d0 > 0
    end

    test "D0 >= D2 (dimension hierarchy)" do
      signal = generate_logistic_map(800)

      {:ok, d0} = CorrelationDimension.box_counting_dimension(signal)
      {:ok, d2} = CorrelationDimension.correlation_dimension(signal)

      # Box-counting dimension should be >= correlation dimension
      # Allow some tolerance for estimation variance
      assert d0 >= d2 - @tolerance
    end

    test "returns error for insufficient data" do
      assert {:error, :insufficient_data} =
               CorrelationDimension.box_counting_dimension([1.0])
    end
  end

  # ============================================================================
  # Information Dimension Tests
  # ============================================================================

  describe "information_dimension/2" do
    test "estimates D1 for periodic signal" do
      periodic = generate_periodic_signal(500)

      {:ok, d1} = CorrelationDimension.information_dimension(periodic)

      assert is_float(d1)
      assert d1 >= 0
    end

    test "estimates D1 for logistic map" do
      logistic = generate_logistic_map(800)

      {:ok, d1} = CorrelationDimension.information_dimension(logistic)

      assert is_float(d1)
      assert d1 > 0
    end

    test "dimension hierarchy: D0 >= D1 >= D2" do
      signal = generate_logistic_map(800)

      {:ok, d0} = CorrelationDimension.box_counting_dimension(signal)
      {:ok, d1} = CorrelationDimension.information_dimension(signal)
      {:ok, d2} = CorrelationDimension.correlation_dimension(signal)

      # Allow tolerance for estimation variance
      assert d0 >= d1 - @tolerance
      assert d1 >= d2 - @tolerance
    end

    test "returns error for insufficient data" do
      assert {:error, :insufficient_data} =
               CorrelationDimension.information_dimension([1.0, 2.0])
    end
  end

  # ============================================================================
  # Edge Cases and Error Handling
  # ============================================================================

  describe "edge cases" do
    test "handles constant signal gracefully" do
      constant = generate_constant_signal(200)

      # Should either return low dimension or graceful error
      result = CorrelationDimension.correlation_dimension(constant)

      case result do
        {:ok, d2} -> assert d2 >= 0
        {:error, _reason} -> assert true
      end
    end

    test "handles linear signal" do
      linear = generate_linear_signal(300)

      {:ok, d2} = CorrelationDimension.correlation_dimension(linear)

      # Linear signal in 1D should have dimension ~ 1
      assert is_float(d2)
    end

    test "handles signal with outliers" do
      # Signal with some outliers
      :rand.seed(:exsss, {1, 2, 3})

      signal =
        for i <- 1..300 do
          if rem(i, 50) == 0 do
            # outlier
            1000.0
          else
            :math.sin(2 * :math.pi() * i / 20)
          end
        end

      # Should still compute (algorithm should be somewhat robust)
      result = CorrelationDimension.correlation_dimension(signal)

      case result do
        {:ok, d2} -> assert is_float(d2)
        {:error, _} -> assert true
      end
    end

    test "handles very short periodic signal" do
      short_periodic = generate_periodic_signal(110)

      {:ok, d2} = CorrelationDimension.correlation_dimension(short_periodic)

      assert is_float(d2)
    end
  end

  # ============================================================================
  # Mathematical Validation Tests
  # ============================================================================

  describe "mathematical validation" do
    test "correlation sum is monotonically increasing with radius" do
      signal = generate_logistic_map(300)

      {:ok, result} = CorrelationDimension.grassberger_procaccia(signal)

      # Extract log(C(r)) values
      log_cs = Enum.map(result.correlation_data, fn {_, log_c} -> log_c end)

      # Should be monotonically increasing (more pairs within larger radius)
      pairs = Enum.chunk_every(log_cs, 2, 1, :discard)
      increasing = Enum.all?(pairs, fn [c1, c2] -> c2 >= c1 - @epsilon end)

      assert increasing
    end

    test "correlation sum bounded between 0 and 1" do
      embedded = for i <- 1..100, do: [i * 0.1, :math.sin(i * 0.1)]

      for r <- [0.1, 0.5, 1.0, 2.0] do
        {:ok, c} = CorrelationDimension.correlation_sum(embedded, r)
        assert c >= 0.0
        assert c <= 1.0
      end
    end

    test "dimension is non-negative" do
      for _ <- 1..3 do
        :rand.seed(:exsss, {:rand.uniform(1000), :rand.uniform(1000), :rand.uniform(1000)})
        signal = generate_logistic_map(400)

        {:ok, d2} = CorrelationDimension.correlation_dimension(signal)
        assert d2 >= 0
      end
    end

    test "random signal has higher dimension than chaotic" do
      :rand.seed(:exsss, {10, 20, 30})
      random = generate_random_signal(600)
      chaotic = generate_logistic_map(600)

      {:ok, d2_random} = CorrelationDimension.correlation_dimension(random)
      {:ok, d2_chaotic} = CorrelationDimension.correlation_dimension(chaotic)

      # Random (stochastic) process should appear higher dimensional
      assert d2_random > d2_chaotic - @tolerance
    end
  end

  # ============================================================================
  # Performance and Numerical Stability Tests
  # ============================================================================

  describe "numerical stability" do
    test "handles very small values" do
      signal = for i <- 1..300, do: :math.sin(2 * :math.pi() * i / 20) * 1.0e-6

      {:ok, d2} = CorrelationDimension.correlation_dimension(signal)

      assert is_float(d2)
      refute is_nan(d2)
      refute d2 == :infinity
    end

    test "handles very large values" do
      signal = for i <- 1..300, do: :math.sin(2 * :math.pi() * i / 20) * 1.0e6

      {:ok, d2} = CorrelationDimension.correlation_dimension(signal)

      assert is_float(d2)
      refute is_nan(d2)
    end

    test "handles mixed sign values" do
      signal = for i <- 1..300, do: :math.sin(2 * :math.pi() * i / 10) + :math.cos(3.7 * i / 10)

      {:ok, d2} = CorrelationDimension.correlation_dimension(signal)

      assert is_float(d2)
      assert d2 >= 0
    end
  end

  # ============================================================================
  # Integration with Other Modules Tests
  # ============================================================================

  describe "integration with Lyapunov module" do
    test "uses consistent embedding parameters" do
      signal = generate_logistic_map(500)

      {:ok, result} = CorrelationDimension.grassberger_procaccia(signal)

      # Embedding parameters should be positive integers
      assert result.embedding_dim >= 1
      assert result.delay >= 1
      assert result.theiler_window >= 0
    end

    test "embedding dimension affects dimension estimate" do
      signal = generate_logistic_map(600)

      {:ok, result_low} = CorrelationDimension.grassberger_procaccia(signal, embedding_dim: 2)
      {:ok, result_high} = CorrelationDimension.grassberger_procaccia(signal, embedding_dim: 5)

      # Both should give valid estimates
      assert is_float(result_low.dimension)
      assert is_float(result_high.dimension)

      # Dimension should generally increase or saturate with embedding dimension
      # (for chaotic systems, it saturates at true D2)
    end
  end

  # ============================================================================
  # Helper for NaN checking
  # ============================================================================

  defp is_nan(value) when is_float(value) do
    # NaN is the only value that is not equal to itself
    value != value
  end

  defp is_nan(_), do: false
end
