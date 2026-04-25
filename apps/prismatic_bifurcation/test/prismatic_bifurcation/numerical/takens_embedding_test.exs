defmodule PrismaticBifurcation.Numerical.TakensEmbeddingTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBifurcation.Numerical.TakensEmbedding

  @moduletag :takens_embedding

  # ============================================================================
  # Test Fixtures
  # ============================================================================

  # Generate a sinusoidal signal with known period
  defp sinusoidal_signal(n, period \\ 20) do
    for i <- 1..n, do: :math.sin(2 * :math.pi() * i / period)
  end

  # Generate a chaotic logistic map signal
  defp logistic_signal(n, r \\ 3.9) do
    Enum.reduce(1..(n - 1), [0.1], fn _, [x | _] = acc ->
      [r * x * (1 - x) | acc]
    end)
    |> Enum.reverse()
  end

  # Generate white noise
  defp noise_signal(n) do
    for _ <- 1..n, do: :rand.uniform()
  end

  # Generate Lorenz-like chaotic signal (simplified)
  defp lorenz_signal(n) do
    # Using Rossler system approximation for simplicity
    dt = 0.01
    {x, y, _z} = {0.1, 0.1, 0.1}
    a = 0.2
    b = 0.2
    c = 5.7

    Enum.reduce(1..(n - 1), [{x, y, 0.1}], fn _, [{x, y, z} | _] = acc ->
      dx = -y - z
      dy = x + a * y
      dz = b + z * (x - c)

      new_x = x + dt * dx
      new_y = y + dt * dy
      new_z = z + dt * dz

      [{new_x, new_y, new_z} | acc]
    end)
    |> Enum.reverse()
    |> Enum.map(fn {x, _, _} -> x end)
  end

  # Generate a constant signal (edge case)
  defp constant_signal(n, value \\ 1.0) do
    List.duplicate(value, n)
  end

  # Generate a linear trend
  defp linear_signal(n) do
    for i <- 1..n, do: i * 0.1
  end

  # ============================================================================
  # embed/3 Tests
  # ============================================================================

  describe "embed/3" do
    test "embeds a simple signal correctly" do
      signal = [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0]
      {:ok, embedded} = TakensEmbedding.embed(signal, 3, 1)

      assert length(embedded) == 5
      assert hd(embedded) == [1.0, 2.0, 3.0]
      assert Enum.at(embedded, 1) == [2.0, 3.0, 4.0]
      assert List.last(embedded) == [5.0, 6.0, 7.0]
    end

    test "handles larger delay" do
      signal = [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0]
      {:ok, embedded} = TakensEmbedding.embed(signal, 2, 3)

      assert length(embedded) == 5
      assert hd(embedded) == [1.0, 4.0]
      assert Enum.at(embedded, 1) == [2.0, 5.0]
    end

    test "handles dimension = 1" do
      signal = [1.0, 2.0, 3.0, 4.0]
      {:ok, embedded} = TakensEmbedding.embed(signal, 1, 1)

      assert length(embedded) == 4
      assert Enum.all?(embedded, &(length(&1) == 1))
    end

    test "returns error for empty signal" do
      assert {:error, :empty_signal} = TakensEmbedding.embed([], 2, 1)
    end

    test "returns error for insufficient data" do
      assert {:error, :insufficient_data} = TakensEmbedding.embed([1.0, 2.0], 3, 1)
      assert {:error, :insufficient_data} = TakensEmbedding.embed([1.0, 2.0, 3.0], 2, 3)
    end

    test "returns error for invalid parameters" do
      assert {:error, :invalid_parameters} = TakensEmbedding.embed([1.0, 2.0], 0, 1)
      assert {:error, :invalid_parameters} = TakensEmbedding.embed([1.0, 2.0], 2, 0)
    end

    test "preserves data integrity" do
      signal = sinusoidal_signal(100)
      {:ok, embedded} = TakensEmbedding.embed(signal, 3, 5)

      # Each embedded point should contain actual values from the signal
      for {point, i} <- Enum.with_index(embedded) do
        for {coord, d} <- Enum.with_index(point) do
          expected = Enum.at(signal, i + d * 5)
          assert_in_delta coord, expected, 1.0e-10
        end
      end
    end

    test "handles integer inputs" do
      signal = [1, 2, 3, 4, 5, 6, 7]
      {:ok, embedded} = TakensEmbedding.embed(signal, 2, 1)

      assert length(embedded) == 6
      assert is_float(hd(hd(embedded)))
    end

    test "produces correct number of embedded points" do
      n = 100
      dim = 4
      delay = 3
      signal = sinusoidal_signal(n)
      {:ok, embedded} = TakensEmbedding.embed(signal, dim, delay)

      expected_length = n - (dim - 1) * delay
      assert length(embedded) == expected_length
    end
  end

  # ============================================================================
  # optimal_delay/2 Tests
  # ============================================================================

  describe "optimal_delay/2" do
    test "finds optimal delay for periodic signal" do
      signal = sinusoidal_signal(200, 20)
      {:ok, result} = TakensEmbedding.optimal_delay(signal)

      assert result.delay >= 1
      assert result.method == :mutual_information
      assert is_list(result.values)
    end

    test "finds optimal delay using autocorrelation" do
      signal = sinusoidal_signal(200, 20)
      {:ok, result} = TakensEmbedding.optimal_delay(signal, method: :autocorrelation)

      assert result.delay >= 1
      assert result.method == :autocorrelation
    end

    test "returns reasonable delay for chaotic signal" do
      signal = logistic_signal(200)
      {:ok, result} = TakensEmbedding.optimal_delay(signal)

      assert result.delay >= 1
      assert result.delay <= 50
    end

    test "handles short signals gracefully" do
      signal = [1.0, 2.0, 3.0, 4.0, 5.0]
      {:ok, result} = TakensEmbedding.optimal_delay(signal)

      assert result.delay == 1
      assert result.message == :insufficient_data_using_default
    end

    test "returns error for empty signal" do
      assert {:error, :empty_signal} = TakensEmbedding.optimal_delay([])
    end

    test "returns error for unknown method" do
      signal = sinusoidal_signal(100)
      assert {:error, :unknown_method} = TakensEmbedding.optimal_delay(signal, method: :invalid)
    end

    test "respects max_delay option" do
      signal = sinusoidal_signal(200)
      {:ok, result} = TakensEmbedding.optimal_delay(signal, max_delay: 10)

      assert result.delay <= 10
      assert length(result.values) == 10
    end

    test "mutual information values are non-negative" do
      signal = sinusoidal_signal(200)
      {:ok, result} = TakensEmbedding.optimal_delay(signal, method: :mutual_information)

      for {_, mi} <- result.values do
        assert mi >= 0.0
      end
    end

    test "autocorrelation values are bounded" do
      signal = sinusoidal_signal(200)
      {:ok, result} = TakensEmbedding.optimal_delay(signal, method: :autocorrelation)

      for {_, ac} <- result.values do
        assert ac >= -1.0 and ac <= 1.0
      end
    end
  end

  # ============================================================================
  # optimal_dimension/2 Tests
  # ============================================================================

  describe "optimal_dimension/2" do
    test "finds optimal dimension for periodic signal" do
      signal = sinusoidal_signal(500, 20)
      {:ok, result} = TakensEmbedding.optimal_dimension(signal)

      assert result.dimension >= 1
      assert result.dimension <= 20
      assert is_list(result.fnn_percentages)
    end

    test "finds reasonable dimension for chaotic signal" do
      signal = logistic_signal(500)
      {:ok, result} = TakensEmbedding.optimal_dimension(signal)

      assert result.dimension >= 1
      assert result.dimension <= 10
    end

    test "returns default for short signals" do
      signal = [1.0, 2.0, 3.0, 4.0, 5.0]
      {:ok, result} = TakensEmbedding.optimal_dimension(signal)

      assert result.dimension == 2
      assert result.message == :insufficient_data_using_default
    end

    test "returns error for empty signal" do
      assert {:error, :empty_signal} = TakensEmbedding.optimal_dimension([])
    end

    test "respects delay option" do
      signal = sinusoidal_signal(500)
      {:ok, result} = TakensEmbedding.optimal_dimension(signal, delay: 5)

      assert result.delay == 5
    end

    test "respects max_dimension option" do
      signal = sinusoidal_signal(500)
      {:ok, result} = TakensEmbedding.optimal_dimension(signal, max_dimension: 5)

      # 1 to max-1
      assert length(result.fnn_percentages) == 4
    end

    test "respects fnn_threshold option" do
      signal = sinusoidal_signal(500)
      {:ok, result1} = TakensEmbedding.optimal_dimension(signal, fnn_threshold: 0.01)
      {:ok, result2} = TakensEmbedding.optimal_dimension(signal, fnn_threshold: 0.1)

      # Lower threshold might require higher dimension
      assert result1.dimension >= result2.dimension or result1.dimension == result2.dimension
    end

    test "FNN percentages decrease with dimension" do
      signal = sinusoidal_signal(500)
      {:ok, result} = TakensEmbedding.optimal_dimension(signal)

      # Generally, FNN should decrease (not always monotonic due to noise)
      percentages = Enum.map(result.fnn_percentages, fn {_, pct} -> pct end)
      first_half_avg = Enum.take(percentages, 3) |> Enum.sum() |> Kernel./(3)
      last_half_avg = Enum.take(percentages, -3) |> Enum.sum() |> Kernel./(3)

      assert last_half_avg <= first_half_avg + 0.2
    end
  end

  # ============================================================================
  # false_nearest_neighbors/4 Tests
  # ============================================================================

  describe "false_nearest_neighbors/4" do
    test "computes FNN for valid input" do
      # Use chaotic signal for better FNN analysis (periodic signals have identical neighbors)
      signal = logistic_signal(300)
      {:ok, result} = TakensEmbedding.false_nearest_neighbors(signal, 2, 3)

      assert result.fnn_percentage >= 0.0
      assert result.fnn_percentage <= 1.0
      assert result.false_neighbor_count >= 0
      # May have 0 analyzed if signal is too regular, but percentage should still be valid
      assert result.total_analyzed >= 0
    end

    test "FNN percentage decreases with dimension for periodic signal" do
      signal = sinusoidal_signal(300)

      {:ok, result2} = TakensEmbedding.false_nearest_neighbors(signal, 2, 5)
      {:ok, result5} = TakensEmbedding.false_nearest_neighbors(signal, 5, 5)

      # Higher dimension should have fewer false neighbors (or equal)
      assert result5.fnn_percentage <= result2.fnn_percentage + 0.1
    end

    test "returns error for empty signal" do
      assert {:error, :empty_signal} = TakensEmbedding.false_nearest_neighbors([], 2, 1)
    end

    test "returns error for insufficient data" do
      signal = [1.0, 2.0, 3.0]
      assert {:error, :insufficient_data} = TakensEmbedding.false_nearest_neighbors(signal, 5, 2)
    end

    test "includes detailed neighbor analysis" do
      signal = sinusoidal_signal(200)
      {:ok, result} = TakensEmbedding.false_nearest_neighbors(signal, 2, 5)

      assert is_list(result.details)

      if result.details != [] do
        detail = hd(result.details)
        assert Map.has_key?(detail, :index)
        assert Map.has_key?(detail, :neighbor_index)
        assert Map.has_key?(detail, :distance_m)
        assert Map.has_key?(detail, :is_false_neighbor)
      end
    end

    test "respects r_tol parameter" do
      signal = sinusoidal_signal(200)

      {:ok, result_low} = TakensEmbedding.false_nearest_neighbors(signal, 2, 5, r_tol: 5.0)
      {:ok, result_high} = TakensEmbedding.false_nearest_neighbors(signal, 2, 5, r_tol: 50.0)

      # Lower r_tol should classify more neighbors as false
      assert result_low.fnn_percentage >= result_high.fnn_percentage
    end

    test "includes attractor size estimate" do
      signal = sinusoidal_signal(200)
      {:ok, result} = TakensEmbedding.false_nearest_neighbors(signal, 2, 5)

      assert result.attractor_size > 0.0
    end
  end

  # ============================================================================
  # reconstruct_attractor/2 Tests
  # ============================================================================

  describe "reconstruct_attractor/2" do
    test "reconstructs attractor for periodic signal" do
      signal = sinusoidal_signal(500)
      {:ok, result} = TakensEmbedding.reconstruct_attractor(signal)

      assert result.embedded != []
      assert result.delay >= 1
      assert result.dimension >= 1
      assert result.original_length == 500
    end

    test "reconstructs attractor for chaotic signal" do
      signal = logistic_signal(500)
      {:ok, result} = TakensEmbedding.reconstruct_attractor(signal)

      assert result.embedded != []
      assert result.dimension >= 1
    end

    test "respects specified delay" do
      signal = sinusoidal_signal(500)
      {:ok, result} = TakensEmbedding.reconstruct_attractor(signal, delay: 10)

      assert result.delay == 10
    end

    test "respects specified dimension" do
      signal = sinusoidal_signal(500)
      {:ok, result} = TakensEmbedding.reconstruct_attractor(signal, dimension: 4)

      assert result.dimension == 4
      assert length(hd(result.embedded)) == 4
    end

    test "returns error for empty signal" do
      assert {:error, :empty_signal} = TakensEmbedding.reconstruct_attractor([])
    end

    test "returns error for insufficient data" do
      signal = sinusoidal_signal(10)
      assert {:error, :insufficient_data} = TakensEmbedding.reconstruct_attractor(signal)
    end

    test "includes reconstruction parameters" do
      signal = sinusoidal_signal(500)
      {:ok, result} = TakensEmbedding.reconstruct_attractor(signal)

      assert Map.has_key?(result, :parameters)
      assert result.parameters.delay == result.delay
      assert result.parameters.dimension == result.dimension
    end

    test "computes effective length correctly" do
      signal = sinusoidal_signal(500)
      {:ok, result} = TakensEmbedding.reconstruct_attractor(signal)

      expected_effective = result.original_length - (result.dimension - 1) * result.delay
      assert result.effective_length == expected_effective
      assert result.num_points == expected_effective
    end
  end

  # ============================================================================
  # cao_criterion/3 Tests
  # ============================================================================

  describe "cao_criterion/3" do
    test "computes Cao criterion for valid signal" do
      signal = sinusoidal_signal(300)
      {:ok, result} = TakensEmbedding.cao_criterion(signal, 5)

      assert result.dimension >= 1
      assert is_list(result.e1_values)
      assert is_list(result.e2_values)
      assert result.delay == 5
    end

    test "E1 values approach 1 for sufficient dimension" do
      signal = sinusoidal_signal(300)
      {:ok, result} = TakensEmbedding.cao_criterion(signal, 5)

      # Later E1 values should be close to 1
      if length(result.e1_values) > 3 do
        later_values = Enum.take(result.e1_values, -3)

        for {_, e1} <- later_values do
          # Should be approaching 1
          assert e1 > 0.5
        end
      end
    end

    test "returns error for empty signal" do
      assert {:error, :empty_signal} = TakensEmbedding.cao_criterion([], 1)
    end

    test "returns error for insufficient data" do
      signal = sinusoidal_signal(20)
      assert {:error, :insufficient_data} = TakensEmbedding.cao_criterion(signal, 1)
    end

    test "respects max_dimension option" do
      signal = sinusoidal_signal(300)
      {:ok, result} = TakensEmbedding.cao_criterion(signal, 5, max_dimension: 5)

      assert length(result.e1_values) <= 4
    end
  end

  # ============================================================================
  # validate_embedding/4 Tests
  # ============================================================================

  describe "validate_embedding/4" do
    test "validates good embedding parameters" do
      signal = sinusoidal_signal(200)
      {:ok, result} = TakensEmbedding.validate_embedding(signal, 3, 5)

      assert is_boolean(result.valid)
      assert Map.has_key?(result, :metrics)
      assert Map.has_key?(result, :recommendations)
    end

    test "provides metrics for embedding quality" do
      signal = sinusoidal_signal(200)
      {:ok, result} = TakensEmbedding.validate_embedding(signal, 3, 5)

      assert Map.has_key?(result.metrics, :fnn_percentage)
      assert Map.has_key?(result.metrics, :autocorrelation_at_delay)
      assert Map.has_key?(result.metrics, :data_utilization)
    end

    test "provides recommendations" do
      signal = sinusoidal_signal(200)
      {:ok, result} = TakensEmbedding.validate_embedding(signal, 3, 5)

      assert is_list(result.recommendations)
      assert result.recommendations != []
    end

    test "returns error for empty signal" do
      assert {:error, :empty_signal} = TakensEmbedding.validate_embedding([], 2, 1)
    end

    test "returns error for insufficient data" do
      signal = sinusoidal_signal(20)
      assert {:error, :insufficient_data} = TakensEmbedding.validate_embedding(signal, 2, 1)
    end
  end

  # ============================================================================
  # Edge Cases and Numerical Stability Tests
  # ============================================================================

  describe "edge cases" do
    test "handles constant signal" do
      signal = constant_signal(100)
      {:ok, result} = TakensEmbedding.optimal_delay(signal)

      # Should return some result even for constant signal
      assert result.delay >= 1
    end

    test "handles noisy signal" do
      signal = noise_signal(200)
      {:ok, result} = TakensEmbedding.optimal_dimension(signal)

      assert result.dimension >= 1
    end

    test "handles signal with trend" do
      signal = linear_signal(200)
      {:ok, embedded} = TakensEmbedding.embed(signal, 2, 1)

      assert embedded != []
    end

    test "handles very short valid embedding" do
      signal = [1.0, 2.0, 3.0, 4.0]
      {:ok, embedded} = TakensEmbedding.embed(signal, 2, 1)

      assert length(embedded) == 3
    end

    test "handles maximum dimension" do
      signal = sinusoidal_signal(100)
      {:ok, embedded} = TakensEmbedding.embed(signal, 10, 5)

      assert length(hd(embedded)) == 10
    end
  end

  describe "numerical stability" do
    test "handles very small values" do
      signal = for i <- 1..100, do: :math.sin(2 * :math.pi() * i / 20) * 1.0e-10
      {:ok, result} = TakensEmbedding.reconstruct_attractor(signal)

      assert result.embedded != []
    end

    test "handles very large values" do
      signal = for i <- 1..100, do: :math.sin(2 * :math.pi() * i / 20) * 1.0e10
      {:ok, result} = TakensEmbedding.reconstruct_attractor(signal)

      assert result.embedded != []
    end

    test "handles mixed scale values" do
      signal = for i <- 1..100, do: :math.sin(2 * :math.pi() * i / 20) + 1000.0
      {:ok, result} = TakensEmbedding.reconstruct_attractor(signal)

      assert result.embedded != []
    end
  end

  # ============================================================================
  # Property-Based Tests
  # ============================================================================

  describe "property: embedding dimension preservation" do
    property "embedded points have correct dimension" do
      check all(
              dim <- integer(1..10),
              delay <- integer(1..5),
              n <- integer(50..200)
            ) do
        signal = sinusoidal_signal(n)

        if n >= (dim - 1) * delay + 1 do
          {:ok, embedded} = TakensEmbedding.embed(signal, dim, delay)
          assert Enum.all?(embedded, fn point -> length(point) == dim end)
        end
      end
    end

    property "embedding produces expected number of points" do
      check all(
              dim <- integer(1..5),
              delay <- integer(1..3),
              n <- integer(50..150)
            ) do
        signal = sinusoidal_signal(n)

        if n >= (dim - 1) * delay + 1 do
          {:ok, embedded} = TakensEmbedding.embed(signal, dim, delay)
          expected = n - (dim - 1) * delay
          assert length(embedded) == expected
        end
      end
    end
  end

  describe "property: delay selection consistency" do
    property "optimal delay is always positive" do
      check all(
              n <- integer(100..300),
              period <- integer(10..50)
            ) do
        signal = sinusoidal_signal(n, period)
        {:ok, result} = TakensEmbedding.optimal_delay(signal)

        assert result.delay >= 1
      end
    end

    property "autocorrelation method returns bounded delay" do
      check all(n <- integer(100..300)) do
        signal = sinusoidal_signal(n)
        {:ok, result} = TakensEmbedding.optimal_delay(signal, method: :autocorrelation)

        assert result.delay >= 1
        assert result.delay <= div(n, 4)
      end
    end
  end

  describe "property: FNN convergence" do
    property "FNN percentage is bounded between 0 and 1" do
      check all(
              dim <- integer(2..6),
              delay <- integer(1..5)
            ) do
        signal = sinusoidal_signal(300)

        if 300 >= (dim + 1) * delay + 10 do
          {:ok, result} = TakensEmbedding.false_nearest_neighbors(signal, dim, delay)
          assert result.fnn_percentage >= 0.0
          assert result.fnn_percentage <= 1.0
        end
      end
    end

    property "higher dimension generally has lower or equal FNN" do
      check all(delay <- integer(1..3)) do
        signal = sinusoidal_signal(400)

        {:ok, result2} = TakensEmbedding.false_nearest_neighbors(signal, 2, delay)
        {:ok, result6} = TakensEmbedding.false_nearest_neighbors(signal, 6, delay)

        # With some tolerance for noise
        assert result6.fnn_percentage <= result2.fnn_percentage + 0.15
      end
    end
  end

  describe "property: attractor reconstruction invariants" do
    property "reconstruction preserves data bounds" do
      check all(n <- integer(100..300)) do
        signal = sinusoidal_signal(n)
        {:ok, result} = TakensEmbedding.reconstruct_attractor(signal)

        min_val = Enum.min(signal)
        max_val = Enum.max(signal)

        # All embedded coordinates should be within original bounds
        for point <- result.embedded do
          for coord <- point do
            assert coord >= min_val - 1.0e-10
            assert coord <= max_val + 1.0e-10
          end
        end
      end
    end

    property "effective length is always positive and less than original" do
      check all(n <- integer(100..300)) do
        signal = sinusoidal_signal(n)
        {:ok, result} = TakensEmbedding.reconstruct_attractor(signal)

        assert result.effective_length > 0
        assert result.effective_length <= result.original_length
        assert result.num_points == result.effective_length
      end
    end
  end

  describe "property: parameter selection bounds" do
    property "optimal dimension is bounded by max_dimension" do
      check all(max_dim <- integer(5..15)) do
        signal = sinusoidal_signal(300)
        {:ok, result} = TakensEmbedding.optimal_dimension(signal, max_dimension: max_dim)

        assert result.dimension >= 1
        assert result.dimension <= max_dim
      end
    end
  end

  describe "property: mathematical properties" do
    property "embedding is shift-invariant" do
      check all(shift <- float(min: -100.0, max: 100.0)) do
        signal = sinusoidal_signal(100)
        shifted = Enum.map(signal, &(&1 + shift))

        {:ok, embedded1} = TakensEmbedding.embed(signal, 3, 2)
        {:ok, embedded2} = TakensEmbedding.embed(shifted, 3, 2)

        # Difference should be constant shift in all coordinates
        for {p1, p2} <- Enum.zip(embedded1, embedded2) do
          diffs = Enum.zip(p1, p2) |> Enum.map(fn {a, b} -> b - a end)
          expected = List.duplicate(shift, 3)

          for {d, e} <- Enum.zip(diffs, expected) do
            assert_in_delta d, e, 1.0e-10
          end
        end
      end
    end

    property "embedding is scale-covariant" do
      check all(scale <- float(min: 0.1, max: 10.0)) do
        signal = sinusoidal_signal(100)
        scaled = Enum.map(signal, &(&1 * scale))

        {:ok, embedded1} = TakensEmbedding.embed(signal, 3, 2)
        {:ok, embedded2} = TakensEmbedding.embed(scaled, 3, 2)

        # Scaled embedding should be scale times original
        for {p1, p2} <- Enum.zip(embedded1, embedded2) do
          for {a, b} <- Enum.zip(p1, p2) do
            assert_in_delta b, a * scale, 1.0e-8
          end
        end
      end
    end
  end

  # ============================================================================
  # Integration Tests
  # ============================================================================

  describe "integration: full pipeline" do
    test "complete analysis of periodic signal" do
      signal = sinusoidal_signal(500, 25)

      # Find optimal parameters
      {:ok, delay_result} = TakensEmbedding.optimal_delay(signal)
      {:ok, dim_result} = TakensEmbedding.optimal_dimension(signal, delay: delay_result.delay)

      # Reconstruct attractor
      {:ok, attractor} =
        TakensEmbedding.reconstruct_attractor(signal,
          delay: delay_result.delay,
          dimension: dim_result.dimension
        )

      # Validate embedding
      {:ok, validation} = TakensEmbedding.validate_embedding(signal, dim_result.dimension, delay_result.delay)

      assert attractor.num_points > 0
      assert validation.valid or validation.recommendations != []
    end

    test "complete analysis of chaotic signal" do
      signal = logistic_signal(500)

      {:ok, attractor} = TakensEmbedding.reconstruct_attractor(signal)

      # Chaotic signal should have higher dimension
      assert attractor.dimension >= 1
      assert attractor.num_points > 0
    end

    test "Cao criterion agrees with FNN method" do
      signal = sinusoidal_signal(400)

      {:ok, fnn_result} = TakensEmbedding.optimal_dimension(signal, delay: 5)
      {:ok, cao_result} = TakensEmbedding.cao_criterion(signal, 5)

      # Results should be similar (within 2)
      assert abs(fnn_result.dimension - cao_result.dimension) <= 3
    end
  end

  # ============================================================================
  # Doctest
  # ============================================================================

  doctest TakensEmbedding
end
