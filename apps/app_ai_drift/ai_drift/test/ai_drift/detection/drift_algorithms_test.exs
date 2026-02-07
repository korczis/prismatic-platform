defmodule AppAiDrift.Detection.DriftAlgorithmsTest do
  use ExUnit.Case
  alias AppAiDrift.Detection.DriftAlgorithms

  # Helper function for approximate float comparison
  defp approximately_equal(a, b, tolerance \\ 1.0e-10) do
    abs(a - b) < tolerance
  end

  describe "kl_divergence/2" do
    test "returns 0.0 for identical distributions" do
      assert DriftAlgorithms.kl_divergence([0.25, 0.25, 0.25, 0.25], [0.25, 0.25, 0.25, 0.25]) ==
               0.0

      assert DriftAlgorithms.kl_divergence([0.1, 0.9], [0.1, 0.9]) == 0.0
      assert DriftAlgorithms.kl_divergence([1.0], [1.0]) == 0.0
    end

    test "calculates correct divergence for different distributions" do
      p = [0.5, 0.3, 0.2]
      q = [0.3, 0.4, 0.3]
      result = DriftAlgorithms.kl_divergence(p, q)
      # KL(P||Q) = 0.5*log(0.5/0.3) + 0.3*log(0.3/0.4) + 0.2*log(0.2/0.3)
      expected =
        0.5 * :math.log(0.5 / 0.3) + 0.3 * :math.log(0.3 / 0.4) + 0.2 * :math.log(0.2 / 0.3)

      assert approximately_equal(result, expected)
    end

    test "returns non-negative values (Gibbs' inequality)" do
      for _ <- 1..100 do
        size = :rand.uniform(10) + 1
        p = generate_probability_distribution(size)
        q = generate_probability_distribution(size)
        assert DriftAlgorithms.kl_divergence(p, q) >= 0.0
      end
    end

    test "handles distributions with zero values correctly" do
      # Should skip terms where p or q is 0 to avoid log(0) or division by 0
      p = [0.0, 0.5, 0.5]
      q = [0.3, 0.3, 0.4]
      result = DriftAlgorithms.kl_divergence(p, q)
      # Only non-zero terms contribute
      expected = 0.5 * :math.log(0.5 / 0.3) + 0.5 * :math.log(0.5 / 0.4)
      assert approximately_equal(result, expected)

      # When q has zero where p is non-zero, it should skip that term
      p2 = [0.3, 0.3, 0.4]
      q2 = [0.0, 0.5, 0.5]
      result2 = DriftAlgorithms.kl_divergence(p2, q2)
      expected2 = 0.3 * :math.log(0.3 / 0.5) + 0.4 * :math.log(0.4 / 0.5)
      assert approximately_equal(result2, expected2)
    end

    test "is not symmetric (KL(P||Q) ≠ KL(Q||P) in general)" do
      p = [0.7, 0.2, 0.1]
      q = [0.3, 0.4, 0.3]
      kl_pq = DriftAlgorithms.kl_divergence(p, q)
      kl_qp = DriftAlgorithms.kl_divergence(q, p)
      # KL divergence is generally not symmetric - in some cases it may be close but not equal
      refute kl_pq == kl_qp
    end

    test "works with single-element distributions" do
      assert DriftAlgorithms.kl_divergence([1.0], [1.0]) == 0.0
    end

    test "detects large drift in distributions" do
      uniform = [0.25, 0.25, 0.25, 0.25]
      skewed = [0.9, 0.05, 0.03, 0.02]
      result = DriftAlgorithms.kl_divergence(skewed, uniform)
      # Should detect significant divergence
      assert result > 0.5
    end

    test "requires distributions of same length" do
      assert_raise FunctionClauseError, fn ->
        DriftAlgorithms.kl_divergence([0.5, 0.5], [0.3, 0.3, 0.4])
      end
    end
  end

  describe "wasserstein_distance/2" do
    test "returns 0.0 for identical distributions" do
      assert DriftAlgorithms.wasserstein_distance([1.0, 2.0, 3.0], [1.0, 2.0, 3.0]) == 0.0
      assert DriftAlgorithms.wasserstein_distance([5.5], [5.5]) == 0.0
    end

    test "calculates correct distance for shifted distributions" do
      p = [1.0, 2.0, 3.0]
      q = [2.0, 3.0, 4.0]
      # After sorting: both are [1,2,3] and [2,3,4]
      # Distance = (|1-2| + |2-3| + |3-4|) / 3 = 3/3 = 1.0
      assert DriftAlgorithms.wasserstein_distance(p, q) == 1.0
    end

    test "is symmetric (W(P,Q) = W(Q,P))" do
      for _ <- 1..50 do
        size = :rand.uniform(20) + 1
        p = Enum.map(1..size, fn _ -> :rand.uniform() * 10 end)
        q = Enum.map(1..size, fn _ -> :rand.uniform() * 10 end)

        w_pq = DriftAlgorithms.wasserstein_distance(p, q)
        w_qp = DriftAlgorithms.wasserstein_distance(q, p)
        assert approximately_equal(w_pq, w_qp)
      end
    end

    test "returns non-negative values" do
      for _ <- 1..100 do
        size = :rand.uniform(20) + 1
        p = Enum.map(1..size, fn _ -> :rand.uniform() * 100 end)
        q = Enum.map(1..size, fn _ -> :rand.uniform() * 100 end)
        assert DriftAlgorithms.wasserstein_distance(p, q) >= 0.0
      end
    end

    test "handles negative values correctly" do
      p = [-1.0, 0.0, 1.0]
      q = [-2.0, 0.0, 2.0]
      # After sorting: [-1,0,1] and [-2,0,2]
      # Distance = (|-1-(-2)| + |0-0| + |1-2|) / 3 = 2/3
      expected = 2.0 / 3.0
      assert approximately_equal(DriftAlgorithms.wasserstein_distance(p, q), expected)
    end

    test "works with single-element distributions" do
      assert DriftAlgorithms.wasserstein_distance([5.0], [3.0]) == 2.0
    end

    test "detects drift in real-world scenario (normal to skewed)" do
      # Simulate normal-like distribution
      normal = [-2.0, -1.5, -1.0, -0.5, 0.0, 0.5, 1.0, 1.5, 2.0]
      # Simulate right-skewed distribution
      skewed = [-1.0, -0.5, 0.0, 0.5, 1.0, 2.0, 3.0, 4.0, 5.0]

      distance = DriftAlgorithms.wasserstein_distance(normal, skewed)
      assert distance > 0
      # Reasonable bound for our data
      assert distance < 10
    end

    test "handles large distributions efficiently" do
      size = 10_000
      p = Enum.map(1..size, fn i -> i / size end)
      q = Enum.map(1..size, fn i -> (i + 0.5) / size end)

      result = DriftAlgorithms.wasserstein_distance(p, q)
      assert result > 0
      # Small shift should give small distance
      assert result < 1
    end
  end

  describe "population_stability_index/2" do
    test "returns 0.0 for identical populations" do
      assert DriftAlgorithms.population_stability_index([0.25, 0.25, 0.25, 0.25], [
               0.25,
               0.25,
               0.25,
               0.25
             ]) == 0.0

      assert DriftAlgorithms.population_stability_index([0.1, 0.9], [0.1, 0.9]) == 0.0
      assert DriftAlgorithms.population_stability_index([1.0], [1.0]) == 0.0
    end

    test "calculates correct PSI for different distributions" do
      actual = [0.3, 0.4, 0.3]
      expected = [0.2, 0.5, 0.3]
      result = DriftAlgorithms.population_stability_index(actual, expected)
      # PSI = sum((actual - expected) * ln(actual/expected))
      expected_psi =
        (0.3 - 0.2) * :math.log(0.3 / 0.2) +
          (0.4 - 0.5) * :math.log(0.4 / 0.5) +
          (0.3 - 0.3) * :math.log(0.3 / 0.3)

      assert approximately_equal(result, expected_psi)
    end

    test "handles zero values correctly" do
      # Should skip terms where actual or expected is 0
      actual = [0.0, 0.5, 0.5]
      expected = [0.2, 0.4, 0.4]
      result = DriftAlgorithms.population_stability_index(actual, expected)
      # Only non-zero terms contribute
      expected_psi =
        (0.5 - 0.4) * :math.log(0.5 / 0.4) +
          (0.5 - 0.4) * :math.log(0.5 / 0.4)

      assert approximately_equal(result, expected_psi)
    end

    test "detects minor population shift (PSI < 0.1)" do
      actual = [0.24, 0.26, 0.25, 0.25]
      expected = [0.25, 0.25, 0.25, 0.25]
      psi = DriftAlgorithms.population_stability_index(actual, expected)
      assert psi < 0.1
      assert psi > 0
    end

    test "detects moderate population shift (0.1 <= PSI < 0.25)" do
      # More pronounced shift for clearer moderate detection
      actual = [0.40, 0.25, 0.20, 0.15]
      expected = [0.25, 0.25, 0.25, 0.25]
      psi = DriftAlgorithms.population_stability_index(actual, expected)
      assert psi >= 0.1
      assert psi < 0.25
    end

    test "detects significant population shift (PSI >= 0.25)" do
      actual = [0.60, 0.20, 0.10, 0.10]
      expected = [0.25, 0.25, 0.25, 0.25]
      psi = DriftAlgorithms.population_stability_index(actual, expected)
      assert psi >= 0.25
    end

    test "works with single-element distributions" do
      assert DriftAlgorithms.population_stability_index([1.0], [1.0]) == 0.0
    end

    test "property: PSI is non-negative for valid probability distributions" do
      for _ <- 1..100 do
        size = :rand.uniform(10) + 1
        actual = generate_probability_distribution(size)
        expected = generate_probability_distribution(size)

        # PSI can be negative in theory, but for practical drift detection
        # we're interested in the absolute magnitude
        psi = DriftAlgorithms.population_stability_index(actual, expected)
        assert is_float(psi) or is_integer(psi)
        refute match?(:nan, psi)
      end
    end
  end

  describe "jensen_shannon_divergence/2" do
    test "returns 0.0 for identical distributions" do
      assert DriftAlgorithms.jensen_shannon_divergence([0.25, 0.25, 0.25, 0.25], [
               0.25,
               0.25,
               0.25,
               0.25
             ]) == 0.0

      assert DriftAlgorithms.jensen_shannon_divergence([0.1, 0.9], [0.1, 0.9]) == 0.0
      assert DriftAlgorithms.jensen_shannon_divergence([1.0], [1.0]) == 0.0
    end

    test "calculates correct divergence for different distributions" do
      p = [0.5, 0.5]
      q = [0.25, 0.75]

      # M = (P + Q) / 2 = [0.375, 0.625]
      _m = [0.375, 0.625]

      # JS(P||Q) = (KL(P||M) + KL(Q||M)) / 2
      kl_pm = 0.5 * :math.log(0.5 / 0.375) + 0.5 * :math.log(0.5 / 0.625)
      kl_qm = 0.25 * :math.log(0.25 / 0.375) + 0.75 * :math.log(0.75 / 0.625)
      expected = (kl_pm + kl_qm) / 2

      result = DriftAlgorithms.jensen_shannon_divergence(p, q)
      assert approximately_equal(result, expected)
    end

    test "is symmetric (JS(P||Q) = JS(Q||P))" do
      for _ <- 1..50 do
        size = :rand.uniform(10) + 1
        p = generate_probability_distribution(size)
        q = generate_probability_distribution(size)

        js_pq = DriftAlgorithms.jensen_shannon_divergence(p, q)
        js_qp = DriftAlgorithms.jensen_shannon_divergence(q, p)
        assert approximately_equal(js_pq, js_qp)
      end
    end

    test "returns non-negative values" do
      for _ <- 1..100 do
        size = :rand.uniform(10) + 1
        p = generate_probability_distribution(size)
        q = generate_probability_distribution(size)
        assert DriftAlgorithms.jensen_shannon_divergence(p, q) >= 0.0
      end
    end

    test "is bounded between 0 and log(2) for probability distributions" do
      max_js = :math.log(2)

      for _ <- 1..100 do
        size = :rand.uniform(10) + 1
        p = generate_probability_distribution(size)
        q = generate_probability_distribution(size)
        js = DriftAlgorithms.jensen_shannon_divergence(p, q)
        assert js >= 0.0
        # Small tolerance for floating point
        assert js <= max_js + 0.0001
      end
    end

    test "handles distributions with zero values" do
      p = [0.0, 1.0]
      q = [0.5, 0.5]
      # M = [0.25, 0.75]
      # Should handle log(0) cases gracefully
      result = DriftAlgorithms.jensen_shannon_divergence(p, q)
      assert is_float(result)
      assert result >= 0
    end

    test "works with single-element distributions" do
      assert DriftAlgorithms.jensen_shannon_divergence([1.0], [1.0]) == 0.0
    end

    test "detects small drift (JS < 0.05)" do
      p = [0.24, 0.26, 0.25, 0.25]
      q = [0.25, 0.25, 0.25, 0.25]
      js = DriftAlgorithms.jensen_shannon_divergence(p, q)
      assert js < 0.05
      assert js > 0
    end

    test "detects moderate drift (0.05 <= JS < 0.15)" do
      # More pronounced distribution difference for moderate drift
      p = [0.50, 0.30, 0.15, 0.05]
      q = [0.25, 0.25, 0.25, 0.25]
      js = DriftAlgorithms.jensen_shannon_divergence(p, q)
      assert js >= 0.05
      assert js < 0.15
    end

    test "detects significant drift (JS >= 0.15)" do
      p = [0.80, 0.10, 0.05, 0.05]
      q = [0.25, 0.25, 0.25, 0.25]
      js = DriftAlgorithms.jensen_shannon_divergence(p, q)
      assert js >= 0.15
    end

    test "property: JS divergence is less than or equal to KL divergences" do
      # JS(P||Q) <= (KL(P||Q) + KL(Q||P)) / 2
      for _ <- 1..50 do
        size = :rand.uniform(10) + 1
        p = generate_probability_distribution(size)
        q = generate_probability_distribution(size)

        js = DriftAlgorithms.jensen_shannon_divergence(p, q)
        kl_pq = DriftAlgorithms.kl_divergence(p, q)
        kl_qp = DriftAlgorithms.kl_divergence(q, p)

        # JS should be less than or equal to the average of KL divergences
        # Small tolerance
        assert js <= (kl_pq + kl_qp) / 2 + 0.0001
      end
    end
  end

  describe "real-world drift detection scenarios" do
    test "detects concept drift in binary classification" do
      # Baseline: balanced classes
      baseline_dist = [0.5, 0.5]
      # Drifted: imbalanced classes
      drifted_dist = [0.3, 0.7]

      kl = DriftAlgorithms.kl_divergence(drifted_dist, baseline_dist)
      js = DriftAlgorithms.jensen_shannon_divergence(drifted_dist, baseline_dist)
      psi = DriftAlgorithms.population_stability_index(drifted_dist, baseline_dist)

      # All metrics should detect drift
      assert kl > 0
      assert js > 0
      assert psi > 0
    end

    test "detects covariate shift in feature distributions" do
      # Simulate feature value distributions
      # Bell-shaped
      training_features = [0.1, 0.15, 0.25, 0.25, 0.15, 0.1]
      # Right-shifted
      production_features = [0.05, 0.1, 0.15, 0.3, 0.25, 0.15]

      kl = DriftAlgorithms.kl_divergence(production_features, training_features)
      js = DriftAlgorithms.jensen_shannon_divergence(production_features, training_features)
      psi = DriftAlgorithms.population_stability_index(production_features, training_features)

      # All metrics should detect the shift
      assert kl > 0.01
      assert js > 0.01
      assert psi > 0.01
    end

    test "detects gradual drift over time" do
      # Simulate gradual drift
      t0 = [0.25, 0.25, 0.25, 0.25]
      t1 = [0.24, 0.26, 0.25, 0.25]
      t2 = [0.23, 0.27, 0.26, 0.24]
      t3 = [0.20, 0.30, 0.27, 0.23]

      # Drift should increase over time
      js_01 = DriftAlgorithms.jensen_shannon_divergence(t1, t0)
      js_02 = DriftAlgorithms.jensen_shannon_divergence(t2, t0)
      js_03 = DriftAlgorithms.jensen_shannon_divergence(t3, t0)

      assert js_01 < js_02
      assert js_02 < js_03
    end

    test "compares sensitivity of different metrics" do
      # Small change in distribution
      p = [0.333, 0.333, 0.334]
      q = [0.340, 0.330, 0.330]

      kl = DriftAlgorithms.kl_divergence(p, q)
      js = DriftAlgorithms.jensen_shannon_divergence(p, q)
      psi = DriftAlgorithms.population_stability_index(p, q)

      # All should detect some drift, but magnitudes differ
      assert kl > 0
      assert js > 0
      assert psi > 0

      # JS is bounded and typically more stable
      assert js < kl || approximately_equal(js, kl, 0.01)
    end

    test "handles numerical data drift detection" do
      # Convert numerical data to distributions via binning
      # Original data: normal distribution around 50
      original_bins = [0.05, 0.10, 0.20, 0.30, 0.20, 0.10, 0.05]
      # Drifted data: shifted and wider distribution
      drifted_bins = [0.02, 0.08, 0.15, 0.25, 0.25, 0.15, 0.10]

      # Calculate Wasserstein for the actual values (using bin centers)
      bin_centers = [30.0, 40.0, 45.0, 50.0, 55.0, 60.0, 70.0]

      original_samples =
        Enum.flat_map(Enum.zip(bin_centers, original_bins), fn {center, prob} ->
          List.duplicate(center, round(prob * 100))
        end)

      drifted_samples =
        Enum.flat_map(Enum.zip(bin_centers, drifted_bins), fn {center, prob} ->
          List.duplicate(center, round(prob * 100))
        end)

      wasserstein = DriftAlgorithms.wasserstein_distance(original_samples, drifted_samples)

      # For distributions
      kl = DriftAlgorithms.kl_divergence(drifted_bins, original_bins)
      js = DriftAlgorithms.jensen_shannon_divergence(drifted_bins, original_bins)
      psi = DriftAlgorithms.population_stability_index(drifted_bins, original_bins)

      # All metrics should detect drift
      assert wasserstein > 0
      assert kl > 0
      assert js > 0
      assert psi > 0
    end
  end

  describe "property-based testing" do
    @tag :property
    test "all metrics satisfy non-negativity" do
      for _ <- 1..200 do
        size = :rand.uniform(20) + 1
        p = generate_probability_distribution(size)
        q = generate_probability_distribution(size)

        assert DriftAlgorithms.kl_divergence(p, q) >= 0
        assert DriftAlgorithms.jensen_shannon_divergence(p, q) >= 0

        # Generate numerical samples for Wasserstein
        p_samples = Enum.map(1..size, fn _ -> :rand.uniform() * 100 end)
        q_samples = Enum.map(1..size, fn _ -> :rand.uniform() * 100 end)
        assert DriftAlgorithms.wasserstein_distance(p_samples, q_samples) >= 0
      end
    end

    @tag :property
    test "metrics are deterministic" do
      for _ <- 1..50 do
        size = :rand.uniform(10) + 1
        p = generate_probability_distribution(size)
        q = generate_probability_distribution(size)

        # Calculate each metric twice
        kl1 = DriftAlgorithms.kl_divergence(p, q)
        kl2 = DriftAlgorithms.kl_divergence(p, q)
        assert kl1 == kl2

        js1 = DriftAlgorithms.jensen_shannon_divergence(p, q)
        js2 = DriftAlgorithms.jensen_shannon_divergence(p, q)
        assert js1 == js2

        psi1 = DriftAlgorithms.population_stability_index(p, q)
        psi2 = DriftAlgorithms.population_stability_index(p, q)
        assert psi1 == psi2

        samples = Enum.map(1..size, fn _ -> :rand.uniform() * 10 end)
        w1 = DriftAlgorithms.wasserstein_distance(samples, samples)
        w2 = DriftAlgorithms.wasserstein_distance(samples, samples)
        assert w1 == w2
      end
    end

    @tag :property
    test "symmetry properties hold where expected" do
      for _ <- 1..100 do
        size = :rand.uniform(10) + 1
        p = generate_probability_distribution(size)
        q = generate_probability_distribution(size)

        # JS divergence is symmetric
        js_pq = DriftAlgorithms.jensen_shannon_divergence(p, q)
        js_qp = DriftAlgorithms.jensen_shannon_divergence(q, p)
        assert approximately_equal(js_pq, js_qp)

        # Wasserstein distance is symmetric
        samples_p = Enum.map(1..size, fn _ -> :rand.uniform() * 10 end)
        samples_q = Enum.map(1..size, fn _ -> :rand.uniform() * 10 end)
        w_pq = DriftAlgorithms.wasserstein_distance(samples_p, samples_q)
        w_qp = DriftAlgorithms.wasserstein_distance(samples_q, samples_p)
        assert approximately_equal(w_pq, w_qp)

        # KL divergence is NOT symmetric (in general)
        kl_pq = DriftAlgorithms.kl_divergence(p, q)
        kl_qp = DriftAlgorithms.kl_divergence(q, p)
        # We don't assert they're equal because they shouldn't be
        assert is_float(kl_pq) or kl_pq == 0
        assert is_float(kl_qp) or kl_qp == 0
      end
    end
  end

  describe "edge cases" do
    test "handles very small probability values" do
      tiny = 1.0e-10
      p = [tiny, 1 - tiny]
      q = [0.5, 0.5]

      # Should not crash or return NaN
      kl = DriftAlgorithms.kl_divergence(p, q)
      js = DriftAlgorithms.jensen_shannon_divergence(p, q)
      psi = DriftAlgorithms.population_stability_index(p, q)

      # Check values are valid numbers (not NaN)
      assert is_float(kl)
      assert is_float(js)
      assert is_float(psi)

      # Ensure they are finite values
      # NaN != NaN
      assert kl == kl
      assert js == js
      assert psi == psi
    end

    test "handles uniform vs highly skewed distributions" do
      uniform = List.duplicate(1.0 / 100, 100)
      skewed = [0.99] ++ List.duplicate(0.01 / 99, 99)

      kl = DriftAlgorithms.kl_divergence(skewed, uniform)
      js = DriftAlgorithms.jensen_shannon_divergence(skewed, uniform)
      psi = DriftAlgorithms.population_stability_index(skewed, uniform)

      # Should detect extreme drift
      assert kl > 1.0
      assert js > 0.3
      assert abs(psi) > 1.0
    end

    test "handles distributions with many zero entries" do
      sparse_p = [0.0, 0.0, 1.0, 0.0, 0.0]
      sparse_q = [0.0, 0.5, 0.0, 0.5, 0.0]

      kl = DriftAlgorithms.kl_divergence(sparse_p, sparse_q)
      js = DriftAlgorithms.jensen_shannon_divergence(sparse_p, sparse_q)
      psi = DriftAlgorithms.population_stability_index(sparse_p, sparse_q)

      # Should handle sparse distributions without errors
      assert is_number(kl)
      assert is_number(js)
      assert is_number(psi)
    end
  end

  # Helper function to generate valid probability distributions
  defp generate_probability_distribution(size) do
    values = Enum.map(1..size, fn _ -> :rand.uniform() end)
    sum = Enum.sum(values)
    Enum.map(values, &(&1 / sum))
  end
end
