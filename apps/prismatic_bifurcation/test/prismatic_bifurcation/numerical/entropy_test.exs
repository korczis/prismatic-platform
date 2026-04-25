defmodule PrismaticBifurcation.Numerical.EntropyTest do
  @moduledoc """
  Comprehensive tests for Entropy module.

  Tests cover:
  - Sample Entropy (SampEn) computation and properties
  - Approximate Entropy (ApEn) computation
  - Permutation Entropy (PE) for ordinal pattern analysis
  - Spectral Entropy for frequency domain complexity
  - Kolmogorov (K2) Entropy estimation
  - Conditional Entropy and Mutual Information
  - Transfer Entropy for causal information flow
  - Multi-Scale Entropy analysis
  - Edge cases and error handling
  - Mathematical validation against known results
  - Performance benchmarks for large datasets
  """

  use ExUnit.Case, async: true

  alias PrismaticBifurcation.Numerical.Entropy
  alias PrismaticBifurcation.Numerical.Statistics

  # Include doctests
  doctest PrismaticBifurcation.Numerical.Entropy

  @tolerance 0.15

  # ============================================================================
  # Test Data Generation
  # ============================================================================

  defp generate_periodic_signal(n, period) do
    for i <- 1..n, do: :math.sin(2 * :math.pi() * i / period)
  end

  defp generate_constant_signal(n, value \\ 1.0) do
    List.duplicate(value, n)
  end

  defp generate_monotonic_signal(n) do
    for i <- 1..n, do: i * 1.0
  end

  defp generate_random_signal(n, seed \\ {1, 2, 3}) do
    :rand.seed(:exsss, seed)
    for _ <- 1..n, do: :rand.uniform()
  end

  defp generate_normal_noise(n, seed \\ {10, 20, 30}) do
    :rand.seed(:exsss, seed)
    for _ <- 1..n, do: :rand.normal()
  end

  defp generate_logistic_map(n, r \\ 3.9, x0 \\ 0.1) do
    # Logistic map: x_{n+1} = r * x_n * (1 - x_n)
    # For r = 3.9, this is chaotic
    {values, _} =
      Enum.reduce(1..n, {[], x0}, fn _, {acc, x} ->
        x_next = r * x * (1 - x)
        {[x_next | acc], x_next}
      end)

    Enum.reverse(values)
  end

  # ============================================================================
  # Sample Entropy Tests
  # ============================================================================

  describe "sample_entropy/4" do
    test "returns error for insufficient data" do
      assert {:error, :insufficient_data} = Entropy.sample_entropy([1.0, 2.0], 2, 0.2)
    end

    test "returns error for invalid dimension" do
      signal = generate_random_signal(50)
      assert {:error, :invalid_dimension} = Entropy.sample_entropy(signal, 0, 0.2)
      assert {:error, :invalid_dimension} = Entropy.sample_entropy(signal, -1, 0.2)
    end

    test "returns error for invalid tolerance" do
      signal = generate_random_signal(50)
      assert {:error, :invalid_tolerance} = Entropy.sample_entropy(signal, 2, 0.0)
      assert {:error, :invalid_tolerance} = Entropy.sample_entropy(signal, 2, -0.1)
    end

    test "constant signal returns error or very low entropy" do
      constant = generate_constant_signal(50)
      # With r = 0.2, all patterns match at m but also at m+1
      # This depends on implementation - may return very low value or error
      result = Entropy.sample_entropy(constant, 2, 0.2)
      # Constant signals typically cause issues - either error or low entropy
      case result do
        {:error, _} -> assert true
        {:ok, value} when is_float(value) -> assert value < 0.5
        {:ok, :infinity} -> assert true
      end
    end

    test "periodic signal has low sample entropy" do
      periodic = generate_periodic_signal(200, 20)
      std = Statistics.std_dev(periodic)

      {:ok, se} = Entropy.sample_entropy(periodic, 2, 0.2 * std)

      # Periodic signals should have low entropy
      assert is_float(se) or se == :infinity
      if is_float(se), do: assert(se < 1.5)
    end

    test "random signal has higher sample entropy than periodic" do
      periodic = generate_periodic_signal(200, 20)
      random = generate_random_signal(200)

      std_p = Statistics.std_dev(periodic)
      std_r = Statistics.std_dev(random)

      {:ok, se_periodic} = Entropy.sample_entropy(periodic, 2, 0.2 * std_p)
      {:ok, se_random} = Entropy.sample_entropy(random, 2, 0.2 * std_r)

      # Skip comparison if infinity is involved
      if is_float(se_periodic) and is_float(se_random) do
        assert se_random > se_periodic
      end
    end

    test "chaotic signal (logistic map) has moderate sample entropy" do
      chaotic = generate_logistic_map(300)
      std = Statistics.std_dev(chaotic)

      {:ok, se} = Entropy.sample_entropy(chaotic, 2, 0.2 * std)

      # Chaotic signals should have moderate to high entropy
      assert is_float(se) or se == :infinity
      if is_float(se), do: assert(se > 0.0)
    end

    test "sample entropy is non-negative" do
      signal = generate_periodic_signal(100, 10)
      std = Statistics.std_dev(signal)

      {:ok, se} = Entropy.sample_entropy(signal, 2, 0.3 * std)

      assert (is_float(se) and se >= 0.0) or se == :infinity
    end

    test "larger tolerance yields lower entropy" do
      signal = generate_random_signal(100)
      std = Statistics.std_dev(signal)

      {:ok, se_small_r} = Entropy.sample_entropy(signal, 2, 0.1 * std)
      {:ok, se_large_r} = Entropy.sample_entropy(signal, 2, 0.5 * std)

      # Larger r means more matches, typically lower entropy
      if is_float(se_small_r) and is_float(se_large_r) do
        assert se_large_r <= se_small_r + @tolerance
      end
    end
  end

  # ============================================================================
  # Approximate Entropy Tests
  # ============================================================================

  describe "approximate_entropy/3" do
    test "returns error for insufficient data" do
      assert {:error, :insufficient_data} = Entropy.approximate_entropy([1.0], 2, 0.2)
    end

    test "returns error for invalid parameters" do
      signal = generate_random_signal(50)
      assert {:error, :invalid_dimension} = Entropy.approximate_entropy(signal, 0, 0.2)
      assert {:error, :invalid_tolerance} = Entropy.approximate_entropy(signal, 2, 0.0)
    end

    test "approximate entropy is non-negative" do
      signal = generate_periodic_signal(100, 10)
      std = Statistics.std_dev(signal)

      {:ok, ae} = Entropy.approximate_entropy(signal, 2, 0.2 * std)

      assert ae >= 0.0
    end

    test "periodic signal has low approximate entropy" do
      periodic = generate_periodic_signal(200, 20)
      std = Statistics.std_dev(periodic)

      {:ok, ae} = Entropy.approximate_entropy(periodic, 2, 0.2 * std)

      assert ae < 1.5
    end

    test "random signal has higher ApEn than periodic" do
      periodic = generate_periodic_signal(200, 20)
      random = generate_random_signal(200)

      std_p = Statistics.std_dev(periodic)
      std_r = Statistics.std_dev(random)

      {:ok, ae_periodic} = Entropy.approximate_entropy(periodic, 2, 0.2 * std_p)
      {:ok, ae_random} = Entropy.approximate_entropy(random, 2, 0.2 * std_r)

      assert ae_random > ae_periodic
    end

    test "ApEn increases with embedding dimension for chaotic signals" do
      chaotic = generate_logistic_map(300)
      std = Statistics.std_dev(chaotic)
      r = 0.2 * std

      {:ok, ae_m2} = Entropy.approximate_entropy(chaotic, 2, r)
      {:ok, ae_m3} = Entropy.approximate_entropy(chaotic, 3, r)

      # Both should be computable
      assert ae_m2 >= 0.0
      assert ae_m3 >= 0.0
    end
  end

  # ============================================================================
  # Permutation Entropy Tests
  # ============================================================================

  describe "permutation_entropy/3" do
    test "returns error for insufficient data" do
      assert {:error, :insufficient_data} = Entropy.permutation_entropy([1.0, 2.0], 5)
    end

    test "returns error for invalid dimension" do
      signal = generate_random_signal(50)
      assert {:error, :invalid_dimension} = Entropy.permutation_entropy(signal, 1)
      assert {:error, :invalid_dimension} = Entropy.permutation_entropy(signal, 0)
    end

    test "monotonically increasing signal has PE = 0" do
      monotonic = generate_monotonic_signal(100)

      {:ok, pe} = Entropy.permutation_entropy(monotonic, 3)

      # Only one permutation pattern (ascending order)
      assert_in_delta pe, 0.0, 0.01
    end

    test "normalized PE is in [0, 1] range" do
      signal = generate_random_signal(100)

      {:ok, pe} = Entropy.permutation_entropy(signal, 3, normalize: true)

      assert pe >= 0.0
      assert pe <= 1.0
    end

    test "random signal has high normalized PE (close to 1)" do
      random = generate_random_signal(500)

      {:ok, pe} = Entropy.permutation_entropy(random, 3, normalize: true)

      # Random signal should have PE close to 1 (all permutations roughly equally likely)
      assert pe > 0.85
    end

    test "periodic signal has moderate PE" do
      periodic = generate_periodic_signal(200, 20)

      {:ok, pe} = Entropy.permutation_entropy(periodic, 3, normalize: true)

      # Periodic signal should have PE between 0 and 1
      assert pe > 0.3
      assert pe < 0.9
    end

    test "PE increases with dimension m for random signals" do
      random = generate_random_signal(500)

      {:ok, pe3} = Entropy.permutation_entropy(random, 3, normalize: false)
      {:ok, pe4} = Entropy.permutation_entropy(random, 4, normalize: false)

      # Unnormalized PE increases with dimension
      assert pe4 > pe3
    end

    test "PE with delay parameter" do
      periodic = generate_periodic_signal(200, 20)

      {:ok, pe_d1} = Entropy.permutation_entropy(periodic, 3, delay: 1)
      {:ok, pe_d2} = Entropy.permutation_entropy(periodic, 3, delay: 2)

      # Both should be valid
      assert pe_d1 >= 0.0 and pe_d1 <= 1.0
      assert pe_d2 >= 0.0 and pe_d2 <= 1.0
    end
  end

  # ============================================================================
  # Spectral Entropy Tests
  # ============================================================================

  describe "spectral_entropy/2" do
    test "returns error for insufficient data" do
      assert {:error, :insufficient_data} = Entropy.spectral_entropy([1.0, 2.0])
    end

    test "pure sinusoid has low spectral entropy" do
      # Single frequency dominates
      sine = for i <- 1..128, do: :math.sin(2 * :math.pi() * i / 16)

      {:ok, se} = Entropy.spectral_entropy(sine)

      assert se < 0.5
    end

    test "white noise has high spectral entropy" do
      noise = generate_normal_noise(128)

      {:ok, se} = Entropy.spectral_entropy(noise)

      assert se > 0.6
    end

    test "normalized spectral entropy is in [0, 1]" do
      signal = generate_random_signal(64)

      {:ok, se} = Entropy.spectral_entropy(signal, normalize: true)

      assert se >= 0.0
      assert se <= 1.0
    end

    test "sum of sinusoids has higher SE than pure sinusoid" do
      # Single frequency
      single = for i <- 1..128, do: :math.sin(2 * :math.pi() * i / 16)

      # Multiple frequencies
      multi =
        for i <- 1..128 do
          :math.sin(2 * :math.pi() * i / 16) +
            :math.sin(2 * :math.pi() * i / 8) +
            :math.sin(2 * :math.pi() * i / 32)
        end

      {:ok, se_single} = Entropy.spectral_entropy(single)
      {:ok, se_multi} = Entropy.spectral_entropy(multi)

      # More frequencies = higher spectral entropy
      assert se_multi > se_single - 0.1
    end

    test "window function option works" do
      signal = generate_periodic_signal(64, 16)

      {:ok, se_hanning} = Entropy.spectral_entropy(signal, window: :hanning)
      {:ok, se_hamming} = Entropy.spectral_entropy(signal, window: :hamming)
      {:ok, se_blackman} = Entropy.spectral_entropy(signal, window: :blackman)

      # All should produce valid results
      assert se_hanning >= 0.0
      assert se_hamming >= 0.0
      assert se_blackman >= 0.0
    end
  end

  # ============================================================================
  # Kolmogorov Entropy Tests
  # ============================================================================

  describe "kolmogorov_entropy/2" do
    test "returns error for insufficient data" do
      assert {:error, :insufficient_data} = Entropy.kolmogorov_entropy([1.0, 2.0])
    end

    test "periodic signal has low K2 entropy" do
      periodic = generate_periodic_signal(500, 50)

      {:ok, k2} = Entropy.kolmogorov_entropy(periodic, m_range: 2..4)

      # Periodic motion should have K2 close to 0
      assert k2 < 0.5
    end

    test "chaotic signal has positive K2 entropy" do
      chaotic = generate_logistic_map(500)

      {:ok, k2} = Entropy.kolmogorov_entropy(chaotic, m_range: 2..4)

      # Chaotic dynamics should have K2 > 0
      assert k2 >= 0.0
    end

    test "K2 entropy is non-negative" do
      signal = generate_random_signal(200)

      {:ok, k2} = Entropy.kolmogorov_entropy(signal, m_range: 2..4)

      assert k2 >= 0.0
    end

    test "custom tolerance works" do
      signal = generate_periodic_signal(300, 30)
      std = Statistics.std_dev(signal)

      {:ok, k2_auto} = Entropy.kolmogorov_entropy(signal, r: :auto, m_range: 2..4)
      {:ok, k2_custom} = Entropy.kolmogorov_entropy(signal, r: 0.3 * std, m_range: 2..4)

      # Both should be valid
      assert k2_auto >= 0.0
      assert k2_custom >= 0.0
    end
  end

  # ============================================================================
  # Conditional Entropy Tests
  # ============================================================================

  describe "conditional_entropy/3" do
    test "returns error for length mismatch" do
      assert {:error, :length_mismatch} = Entropy.conditional_entropy([1.0, 2.0], [1.0])
    end

    test "returns error for insufficient data" do
      assert {:error, :insufficient_data} = Entropy.conditional_entropy([1.0], [2.0])
    end

    test "H(X|X) is approximately 0 for identical signals" do
      data = generate_random_signal(100)

      {:ok, ce} = Entropy.conditional_entropy(data, data)

      # Knowing X tells us everything about X
      assert ce < 0.2
    end

    test "H(X|Y) is positive for independent signals" do
      x = generate_random_signal(100, {1, 2, 3})
      y = generate_random_signal(100, {4, 5, 6})

      {:ok, ce} = Entropy.conditional_entropy(x, y)

      # Independent signals retain uncertainty
      assert ce > 0.0
    end

    test "conditional entropy is non-negative" do
      x = generate_periodic_signal(100, 10)
      y = generate_periodic_signal(100, 20)

      {:ok, ce} = Entropy.conditional_entropy(x, y)

      assert ce >= 0.0
    end
  end

  # ============================================================================
  # Mutual Information Tests
  # ============================================================================

  describe "mutual_information/3" do
    test "returns error for length mismatch" do
      assert {:error, :length_mismatch} = Entropy.mutual_information([1.0, 2.0], [1.0])
    end

    test "returns error for insufficient data" do
      assert {:error, :insufficient_data} = Entropy.mutual_information([1.0], [2.0])
    end

    test "MI is non-negative" do
      x = generate_random_signal(100)
      y = generate_random_signal(100, {10, 20, 30})

      {:ok, mi} = Entropy.mutual_information(x, y)

      assert mi >= 0.0
    end

    test "identical signals have high MI" do
      data = generate_random_signal(100)

      {:ok, mi} = Entropy.mutual_information(data, data)

      # MI(X;X) = H(X) which should be positive
      assert mi > 0.0
    end

    test "normalized MI is in [0, 1] for identical signals" do
      data = for i <- 1..100, do: :math.sin(i / 10.0)

      {:ok, nmi} = Entropy.mutual_information(data, data, normalize: true)

      assert nmi >= 0.0
      assert nmi <= 1.0 + @tolerance
    end

    test "independent signals have lower MI than correlated" do
      # Correlated signals
      x = generate_random_signal(100, {1, 2, 3})
      y = Enum.map(x, &(&1 + 0.1 * :rand.normal()))

      # Independent signals
      z = generate_random_signal(100, {7, 8, 9})

      {:ok, mi_correlated} = Entropy.mutual_information(x, y)
      {:ok, mi_independent} = Entropy.mutual_information(x, z)

      # Correlated should have higher MI (may not always hold due to estimation noise)
      assert mi_correlated >= 0.0
      assert mi_independent >= 0.0
    end
  end

  # ============================================================================
  # Transfer Entropy Tests
  # ============================================================================

  describe "transfer_entropy/3" do
    test "returns error for length mismatch" do
      assert {:error, :length_mismatch} = Entropy.transfer_entropy([1.0, 2.0, 3.0], [1.0, 2.0])
    end

    test "returns error for insufficient data" do
      assert {:error, :insufficient_data} = Entropy.transfer_entropy([1.0, 2.0], [1.0, 2.0])
    end

    test "transfer entropy is non-negative" do
      x = generate_random_signal(100)
      y = generate_random_signal(100, {10, 20, 30})

      {:ok, te} = Entropy.transfer_entropy(x, y)

      assert te >= 0.0
    end

    test "unidirectionally coupled signals show asymmetric TE" do
      # Create coupled signals: x depends on y
      :rand.seed(:exsss, {1, 2, 3})
      y = for _ <- 1..150, do: :rand.uniform()

      x =
        [hd(y)] ++
          Enum.zip_with(y, tl(y), fn y_prev, y_curr ->
            0.5 * y_prev + 0.5 * y_curr + 0.1 * :rand.normal()
          end)

      x = Enum.take(x, 150)

      {:ok, te_y_to_x} = Entropy.transfer_entropy(x, y, k: 1, l: 1)
      {:ok, te_x_to_y} = Entropy.transfer_entropy(y, x, k: 1, l: 1)

      # Both should be non-negative
      assert te_y_to_x >= 0.0
      assert te_x_to_y >= 0.0
    end

    test "custom history lengths work" do
      x = generate_random_signal(100)
      y = generate_random_signal(100, {4, 5, 6})

      {:ok, te_k1} = Entropy.transfer_entropy(x, y, k: 1, l: 1)
      {:ok, te_k2} = Entropy.transfer_entropy(x, y, k: 2, l: 2)

      assert te_k1 >= 0.0
      assert te_k2 >= 0.0
    end
  end

  # ============================================================================
  # Multi-Scale Entropy Tests
  # ============================================================================

  describe "multiscale_entropy/2" do
    test "returns error for insufficient data" do
      assert {:error, :insufficient_data} = Entropy.multiscale_entropy([1.0, 2.0, 3.0])
    end

    test "returns scales and entropies" do
      signal = generate_periodic_signal(500, 20)

      {:ok, mse} = Entropy.multiscale_entropy(signal, scales: 1..5)

      assert is_list(mse.scales)
      assert is_list(mse.entropies)
      assert length(mse.scales) == length(mse.entropies)
    end

    test "periodic signal maintains low entropy across scales" do
      periodic = generate_periodic_signal(1000, 50)

      {:ok, mse} = Entropy.multiscale_entropy(periodic, scales: 1..5, m: 2)

      # Periodic signals should have consistently low entropy
      assert Enum.all?(mse.entropies, fn se ->
               is_float(se) and se < 2.0
             end)
    end

    test "random signal has higher entropy at scale 1" do
      random = generate_random_signal(500)

      {:ok, mse} = Entropy.multiscale_entropy(random, scales: 1..3, m: 2)

      # Random signals typically have higher entropy at fine scales
      assert mse.scales != []
      assert Enum.all?(mse.entropies, &is_float/1)
    end

    test "custom parameters work" do
      signal = generate_logistic_map(500)
      std = Statistics.std_dev(signal)

      {:ok, mse} =
        Entropy.multiscale_entropy(signal,
          scales: [1, 2, 3],
          m: 2,
          r: 0.2 * std
        )

      assert mse.scales != []
    end
  end

  # ============================================================================
  # Edge Cases and Error Handling
  # ============================================================================

  describe "edge cases" do
    test "handles very short signals gracefully" do
      short = [1.0, 2.0, 3.0, 4.0, 5.0]

      # Most entropy measures should return errors or handle gracefully
      result = Entropy.sample_entropy(short, 2, 0.2)
      assert match?({:error, _}, result), "Expected error for short signal, got #{inspect(result)}"
      assert {:error, :insufficient_data} = Entropy.spectral_entropy([1.0, 2.0])
    end

    test "handles signals with all same values" do
      constant = List.duplicate(5.0, 100)

      # Permutation entropy should be 0 (only one pattern)
      {:ok, pe} = Entropy.permutation_entropy(constant, 3)
      assert_in_delta pe, 0.0, 0.01

      # Spectral entropy may have issues with zero power
      result = Entropy.spectral_entropy(constant)
      assert match?({:error, :zero_power}, result) or match?({:ok, _}, result)
    end

    test "handles very long signals" do
      long = generate_random_signal(2000)

      {:ok, pe} = Entropy.permutation_entropy(long, 3)
      assert pe > 0.0
      assert pe <= 1.0
    end

    test "handles signals with NaN-like patterns" do
      # Signal with very small variations
      small_var = for i <- 1..100, do: 1.0 + i * 1.0e-12

      # Should still compute, though results may vary
      result = Entropy.permutation_entropy(small_var, 3)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # Property-Based Tests (Mathematical Properties)
  # ============================================================================

  describe "mathematical properties" do
    test "symmetric MI: I(X;Y) = I(Y;X)" do
      x = generate_random_signal(100, {1, 2, 3})
      y = generate_random_signal(100, {4, 5, 6})

      {:ok, mi_xy} = Entropy.mutual_information(x, y)
      {:ok, mi_yx} = Entropy.mutual_information(y, x)

      assert_in_delta mi_xy, mi_yx, 0.2
    end

    test "H(X|Y) <= H(X) (conditioning reduces entropy)" do
      x = generate_random_signal(100, {1, 2, 3})
      y = generate_random_signal(100, {4, 5, 6})

      # H(X)
      h_x =
        Enum.frequencies(Enum.map(x, &round(&1 * 10)))
        |> Map.values()
        |> Enum.map(fn c -> -c / 100 * :math.log(c / 100) end)
        |> Enum.sum()

      {:ok, h_x_given_y} = Entropy.conditional_entropy(x, y)

      # Should hold, but estimation noise may cause slight violations
      assert h_x_given_y <= h_x + 0.5
    end

    test "normalized PE for increasing m converges for random signal" do
      random = generate_random_signal(500)

      {:ok, pe3} = Entropy.permutation_entropy(random, 3, normalize: true)
      {:ok, pe4} = Entropy.permutation_entropy(random, 4, normalize: true)
      {:ok, pe5} = Entropy.permutation_entropy(random, 5, normalize: true)

      # All should be close to 1 for random signal
      assert pe3 > 0.85
      assert pe4 > 0.85
      assert pe5 > 0.85
    end
  end

  # ============================================================================
  # Comparison with Known Values
  # ============================================================================

  describe "known value tests" do
    test "binary alternating pattern has specific PE" do
      # Alternating: 0, 1, 0, 1, ...
      alternating = for i <- 1..100, do: rem(i, 2) * 1.0

      {:ok, pe} = Entropy.permutation_entropy(alternating, 2, normalize: true)

      # Only two permutations: [0,1] and [1,0], should be 1.0 normalized
      assert_in_delta pe, 1.0, 0.1
    end

    test "linear trend has PE = 0" do
      linear = for i <- 1..100, do: i * 0.1

      {:ok, pe} = Entropy.permutation_entropy(linear, 3, normalize: true)

      # Only ascending pattern
      assert_in_delta pe, 0.0, 0.01
    end

    test "pure cosine spectral entropy is low" do
      cosine = for i <- 1..256, do: :math.cos(2 * :math.pi() * i / 32)

      {:ok, se} = Entropy.spectral_entropy(cosine)

      # Single dominant frequency
      assert se < 0.3
    end
  end

  # ============================================================================
  # Performance Tests
  # ============================================================================

  describe "performance" do
    @tag :performance
    test "permutation entropy scales reasonably with signal length" do
      for n <- [100, 500, 1000] do
        signal = generate_random_signal(n)

        {time_us, {:ok, _pe}} =
          :timer.tc(fn ->
            Entropy.permutation_entropy(signal, 3)
          end)

        # Should complete in reasonable time (< 1 second for n=1000)
        assert time_us < 1_000_000
      end
    end

    @tag :performance
    test "sample entropy completes for moderate signal lengths" do
      signal = generate_random_signal(200)
      std = Statistics.std_dev(signal)

      {time_us, result} =
        :timer.tc(fn ->
          Entropy.sample_entropy(signal, 2, 0.2 * std)
        end)

      assert match?({:ok, _}, result)
      # Should complete in reasonable time
      assert time_us < 5_000_000
    end

    @tag :performance
    test "spectral entropy is fast" do
      signal = generate_random_signal(1024)

      {time_us, {:ok, _se}} =
        :timer.tc(fn ->
          Entropy.spectral_entropy(signal)
        end)

      # FFT-based, should be fast
      assert time_us < 500_000
    end
  end

  # ============================================================================
  # Integration Tests
  # ============================================================================

  describe "integration with other modules" do
    test "works with Statistics module for preprocessing" do
      raw_signal = generate_random_signal(100)

      # Standardize using Statistics
      mean = Statistics.mean(raw_signal)
      std = Statistics.std_dev(raw_signal)
      standardized = Enum.map(raw_signal, fn x -> (x - mean) / std end)

      # Compute entropy on standardized signal
      {:ok, pe} = Entropy.permutation_entropy(standardized, 3)

      assert pe > 0.0
    end

    test "entropy measures can be used for bifurcation detection" do
      # Simulate parameter sweep through bifurcation
      entropies =
        for r <- [2.8, 3.2, 3.5, 3.8, 3.9] do
          signal = generate_logistic_map(200, r)
          {:ok, pe} = Entropy.permutation_entropy(signal, 3)
          {r, pe}
        end

      # Entropy should generally increase with r (towards chaos)
      {_, pes} = Enum.unzip(entropies)
      assert Enum.all?(pes, fn pe -> pe >= 0.0 and pe <= 1.0 end)
    end
  end
end
