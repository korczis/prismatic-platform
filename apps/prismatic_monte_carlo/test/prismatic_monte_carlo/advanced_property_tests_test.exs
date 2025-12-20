defmodule PrismaticMonteCarlo.AdvancedPropertyTestsTest do
  @moduledoc """
  Advanced Monte Carlo property tests with edge cases, statistical law verification,
  cross-domain correlations, and streaming simulation tests.

  These tests verify:
  1. Statistical laws (Law of Large Numbers, Central Limit Theorem)
  2. Edge cases and boundary conditions
  3. Cross-domain correlations (NABLA + OSINT + CER)
  4. Streaming simulation reliability
  5. Convergence guarantees under adversarial conditions

  ## Usage

      # Run all advanced tests
      mix test test/prismatic_core/monte_carlo/advanced_property_tests_test.exs --trace

      # Run only statistical law tests
      mix test test/prismatic_core/monte_carlo/advanced_property_tests_test.exs \\
        --only statistical_laws --trace

      # Run stress/heavy tests
      mix test test/prismatic_core/monte_carlo/advanced_property_tests_test.exs \\
        --include heavy --trace
  """

  use ExUnit.Case, async: true

  alias PrismaticMonteCarlo, as: MonteCarlo

  # ===========================================================================
  # Configuration
  # ===========================================================================

  @small_sample 100
  @medium_sample 1_000
  @large_sample 10_000
  @huge_sample 100_000

  # ===========================================================================
  # Statistical Law Verification
  # ===========================================================================

  describe "Statistical Laws" do
    @describetag :statistical_laws

    test "Law of Large Numbers - sample mean converges to true mean" do
      true_mean = 50.0
      true_std = 10.0

      # Test convergence at different sample sizes
      convergence_data =
        for n <- [100, 1_000, 5_000, 10_000] do
          samples = MonteCarlo.sample_n(:normal, n, mean: true_mean, std: true_std)
          sample_mean = Enum.sum(samples) / n
          error = abs(sample_mean - true_mean)
          {n, error}
        end

      # Error should decrease with sample size
      errors = Enum.map(convergence_data, &elem(&1, 1))
      pairs = Enum.zip(errors, tl(errors))

      # Most pairs should show decreasing error (allow some randomness)
      decreasing_count = Enum.count(pairs, fn {a, b} -> b < a end)
      assert decreasing_count >= 2, "Error should generally decrease with sample size"

      # Final error should be small
      {_n, final_error} = List.last(convergence_data)
      assert final_error < 0.5, "Error at 10K samples should be < 0.5"
    end

    test "Central Limit Theorem - sample means are normally distributed" do
      # Take many samples of size n, compute their means
      n = 30
      num_samples = 1_000
      _true_mean = 100.0

      sample_means =
        for _ <- 1..num_samples do
          samples = MonteCarlo.sample_n(:uniform, n, min: 0, max: 200)
          Enum.sum(samples) / n
        end

      stats = MonteCarlo.compute_statistics(sample_means)

      # Sample means should be approximately normal
      # Mean of means should be close to population mean
      assert abs(stats[:mean] - 100) < 5,
             "Mean of sample means should be close to population mean"

      # Standard error should be approximately std/sqrt(n)
      # For uniform(0,200), std ≈ 57.7, so SE ≈ 57.7/sqrt(30) ≈ 10.5
      expected_se = 57.7 / :math.sqrt(n)

      assert abs(stats[:std_dev] - expected_se) < 3,
             "Standard error should follow CLT prediction"

      # Check normality via skewness (should be close to 0)
      assert abs(stats[:skewness]) < 0.3, "Distribution should be approximately symmetric"
    end

    test "Chebyshev inequality holds empirically" do
      # P(|X - μ| ≥ kσ) ≤ 1/k²
      samples = MonteCarlo.sample_n(:normal, @large_sample, mean: 0, std: 1)
      stats = MonteCarlo.compute_statistics(samples)
      mean = stats[:mean]
      std = stats[:std_dev]

      for k <- [2, 3, 4] do
        # Count samples outside k standard deviations
        outside_count =
          Enum.count(samples, fn x ->
            abs(x - mean) >= k * std
          end)

        empirical_prob = outside_count / @large_sample
        chebyshev_bound = 1.0 / (k * k)

        assert empirical_prob <= chebyshev_bound * 1.1,
               "P(|X-μ| ≥ #{k}σ) = #{empirical_prob} should be ≤ #{chebyshev_bound}"
      end
    end

    test "independence property - correlation of independent samples near zero" do
      n = @medium_sample

      # Generate two independent sample sequences
      samples_x = MonteCarlo.sample_n(:normal, n, mean: 0, std: 1)
      samples_y = MonteCarlo.sample_n(:normal, n, mean: 0, std: 1)

      # Compute Pearson correlation
      mean_x = Enum.sum(samples_x) / n
      mean_y = Enum.sum(samples_y) / n

      cov =
        samples_x
        |> Enum.zip(samples_y)
        |> Enum.map(fn {x, y} -> (x - mean_x) * (y - mean_y) end)
        |> Enum.sum()
        |> Kernel./(n - 1)

      std_x = compute_std(samples_x, mean_x)
      std_y = compute_std(samples_y, mean_y)

      correlation = cov / (std_x * std_y)

      # Correlation should be close to zero for independent samples
      assert abs(correlation) < 0.1,
             "Independent samples should have near-zero correlation, got #{correlation}"
    end
  end

  # ===========================================================================
  # Edge Cases and Boundary Conditions
  # ===========================================================================

  describe "Edge Cases" do
    @describetag :edge_cases

    test "handles extreme parameter values for normal distribution" do
      # Very small standard deviation
      samples_small_std = MonteCarlo.sample_n(:normal, @small_sample, mean: 100, std: 0.001)
      stats_small = MonteCarlo.compute_statistics(samples_small_std)
      assert abs(stats_small[:mean] - 100) < 0.01

      # Very large mean
      samples_large_mean = MonteCarlo.sample_n(:normal, @small_sample, mean: 1_000_000, std: 1)
      stats_large = MonteCarlo.compute_statistics(samples_large_mean)
      assert abs(stats_large[:mean] - 1_000_000) < 1

      # Negative mean
      samples_neg = MonteCarlo.sample_n(:normal, @small_sample, mean: -50, std: 5)
      stats_neg = MonteCarlo.compute_statistics(samples_neg)
      assert stats_neg[:mean] < 0
    end

    test "handles extreme beta distribution parameters" do
      # Alpha >> Beta (skewed right toward 1)
      samples_right = MonteCarlo.sample_n(:beta, @small_sample, alpha: 10, beta: 1)
      stats_right = MonteCarlo.compute_statistics(samples_right)
      assert stats_right[:mean] > 0.8, "Beta(10,1) should have mean close to 1"

      # Alpha << Beta (skewed left toward 0)
      samples_left = MonteCarlo.sample_n(:beta, @small_sample, alpha: 1, beta: 10)
      stats_left = MonteCarlo.compute_statistics(samples_left)
      assert stats_left[:mean] < 0.2, "Beta(1,10) should have mean close to 0"

      # Both very large (concentrated around 0.5)
      samples_conc = MonteCarlo.sample_n(:beta, @small_sample, alpha: 100, beta: 100)
      stats_conc = MonteCarlo.compute_statistics(samples_conc)
      assert abs(stats_conc[:mean] - 0.5) < 0.05, "Beta(100,100) should have mean ~0.5"
      assert stats_conc[:std_dev] < 0.05, "Beta(100,100) should have low variance"
    end

    test "handles zero-probability events in Bernoulli" do
      # p = 0 should always return 0
      samples_zero = MonteCarlo.sample_n(:bernoulli, @small_sample, p: 0.0)
      assert Enum.all?(samples_zero, &(&1 == 0)), "Bernoulli(0) should always return 0"

      # p = 1 should always return 1
      samples_one = MonteCarlo.sample_n(:bernoulli, @small_sample, p: 1.0)
      assert Enum.all?(samples_one, &(&1 == 1)), "Bernoulli(1) should always return 1"
    end

    test "handles extreme Poisson lambda values" do
      # Very small lambda (rare events)
      samples_rare = MonteCarlo.sample_n(:poisson, @medium_sample, lambda: 0.1)
      stats_rare = MonteCarlo.compute_statistics(samples_rare)
      assert stats_rare[:mean] < 0.3, "Poisson(0.1) should have small mean"

      # Large lambda (approaches normal)
      samples_large = MonteCarlo.sample_n(:poisson, @medium_sample, lambda: 100)
      stats_large = MonteCarlo.compute_statistics(samples_large)
      assert abs(stats_large[:mean] - 100) < 2, "Poisson(100) mean should be ~100"
      # Variance should approximately equal mean for Poisson
      assert abs(stats_large[:variance] - 100) < 15, "Poisson variance should ≈ mean"
    end

    test "simulation handles empty params gracefully" do
      simulation_fn = fn _i, _params ->
        MonteCarlo.sample(:normal, mean: 0, std: 1)
      end

      {:ok, result} = MonteCarlo.simulate(simulation_fn, %{}, iterations: @small_sample)
      assert result.iterations == @small_sample
      assert is_map(result.statistics)
    end

    test "simulation handles single iteration" do
      simulation_fn = fn _i, _params -> 42.0 end

      {:ok, result} = MonteCarlo.simulate(simulation_fn, %{}, iterations: 1)
      assert result.iterations == 1
      assert length(result.samples) == 1
      assert hd(result.samples) == 42.0
    end
  end

  # ===========================================================================
  # Cross-Domain Correlation Tests
  # ===========================================================================

  describe "Cross-Domain Correlations" do
    @describetag :cross_domain

    test "NABLA confidence correlates with OSINT source quality" do
      # Simulate combined NABLA + OSINT assessment
      simulation_fn = fn _i, _params ->
        # OSINT source reliability (affects evidence quality)
        source_reliability = MonteCarlo.sample(:beta, alpha: 3, beta: 2)

        # NABLA epistemic confidence (depends on evidence quality)
        # Better sources → more confident beliefs
        base_confidence = 0.4 + source_reliability * 0.5
        noise = MonteCarlo.sample(:normal, mean: 0, std: 0.1)
        epistemic_confidence = max(0, min(1, base_confidence + noise))

        %{
          source_reliability: source_reliability,
          epistemic_confidence: epistemic_confidence
        }
      end

      {:ok, result} = MonteCarlo.simulate(simulation_fn, %{}, iterations: @medium_sample)

      # Extract values
      reliabilities = Enum.map(result.samples, & &1.source_reliability)
      confidences = Enum.map(result.samples, & &1.epistemic_confidence)

      # Compute correlation
      correlation = compute_correlation(reliabilities, confidences)

      # Should be positively correlated
      assert correlation > 0.5,
             "NABLA confidence and OSINT reliability should be positively correlated"
    end

    test "CER risk inversely correlates with data completeness" do
      # Simulate CER entity assessment
      simulation_fn = fn _i, _params ->
        # Data completeness (how much we know about entity)
        data_completeness = MonteCarlo.sample(:beta, alpha: 2, beta: 2)

        # Risk score (less data → more uncertainty → higher risk)
        base_risk = 1 - data_completeness * 0.6
        uncertainty_penalty = (1 - data_completeness) * 0.3
        noise = MonteCarlo.sample(:normal, mean: 0, std: 0.05)
        risk_score = max(0, min(1, base_risk + uncertainty_penalty + noise))

        %{
          data_completeness: data_completeness,
          risk_score: risk_score
        }
      end

      {:ok, result} = MonteCarlo.simulate(simulation_fn, %{}, iterations: @medium_sample)

      # Extract values
      completeness = Enum.map(result.samples, & &1.data_completeness)
      risks = Enum.map(result.samples, & &1.risk_score)

      # Compute correlation
      correlation = compute_correlation(completeness, risks)

      # Should be negatively correlated
      assert correlation < -0.3,
             "CER risk and data completeness should be negatively correlated"
    end

    test "multi-domain investigation confidence combines properly" do
      # Simulate full due diligence combining all domains
      simulation_fn = fn _i, _params ->
        # Domain-specific assessments
        nabla_confidence = MonteCarlo.sample(:beta, alpha: 3, beta: 2)
        osint_reliability = MonteCarlo.sample(:beta, alpha: 4, beta: 2)
        cer_data_quality = MonteCarlo.sample(:beta, alpha: 2, beta: 1)

        # CER risk (inverse of data quality)
        cer_risk = 1 - cer_data_quality * 0.7

        # Combined confidence using weighted geometric mean
        # (more robust to one bad score)
        weights = %{nabla: 0.4, osint: 0.35, cer: 0.25}

        combined =
          :math.pow(nabla_confidence, weights.nabla) *
            :math.pow(osint_reliability, weights.osint) *
            :math.pow(1 - cer_risk, weights.cer)

        %{
          nabla: nabla_confidence,
          osint: osint_reliability,
          cer_risk: cer_risk,
          combined: combined
        }
      end

      {:ok, result} = MonteCarlo.simulate(simulation_fn, %{}, iterations: @medium_sample)

      # Combined should be bounded
      combined_scores = Enum.map(result.samples, & &1.combined)

      assert Enum.all?(combined_scores, &(&1 >= 0 and &1 <= 1)),
             "Combined scores should be bounded [0, 1]"

      # Combined should be moderate (not extreme)
      stats = MonteCarlo.compute_statistics(combined_scores)

      assert stats[:mean] > 0.3 and stats[:mean] < 0.8,
             "Combined scores should be moderate on average"
    end

    test "investigation thoroughness affects all domain confidences" do
      # More thorough investigation → better scores across all domains
      for thoroughness <- [0.2, 0.5, 0.8] do
        simulation_fn = fn _i, params ->
          t = params.thoroughness

          # All domains improve with thoroughness
          nabla = MonteCarlo.sample(:beta, alpha: 2 + t * 3, beta: 3 - t * 1.5)
          osint = MonteCarlo.sample(:beta, alpha: 2 + t * 4, beta: 3 - t * 1.5)
          cer = MonteCarlo.sample(:beta, alpha: 2 + t * 2, beta: 4 - t * 2)

          %{nabla: nabla, osint: osint, cer: cer}
        end

        {:ok, result} =
          MonteCarlo.simulate(
            simulation_fn,
            %{thoroughness: thoroughness},
            iterations: 500
          )

        means = %{
          nabla: result.samples |> Enum.map(& &1.nabla) |> mean(),
          osint: result.samples |> Enum.map(& &1.osint) |> mean(),
          cer: result.samples |> Enum.map(& &1.cer) |> mean()
        }

        # Store for comparison
        Process.put({:thoroughness_means, thoroughness}, means)
      end

      # Higher thoroughness should yield better means
      low = Process.get({:thoroughness_means, 0.2})
      high = Process.get({:thoroughness_means, 0.8})

      assert high.nabla > low.nabla, "NABLA should improve with thoroughness"
      assert high.osint > low.osint, "OSINT should improve with thoroughness"
      assert high.cer > low.cer, "CER should improve with thoroughness"
    end
  end

  # ===========================================================================
  # Streaming Simulation Tests
  # ===========================================================================

  describe "Streaming Simulations" do
    @describetag :streaming

    test "streaming batches maintain statistical consistency" do
      # Simulate what streaming would produce
      batch_size = 100
      num_batches = 10

      all_samples = []
      running_stats = %{count: 0, sum: 0.0, sum_sq: 0.0}

      # Process batches sequentially
      final_state =
        Enum.reduce(1..num_batches, {all_samples, running_stats}, fn _batch,
                                                                     {samples_acc, stats_acc} ->
          # Generate batch
          batch = MonteCarlo.sample_n(:normal, batch_size, mean: 100, std: 15)

          # Update running statistics
          new_count = stats_acc.count + batch_size
          new_sum = stats_acc.sum + Enum.sum(batch)
          new_sum_sq = stats_acc.sum_sq + Enum.sum(Enum.map(batch, &(&1 * &1)))

          new_stats = %{count: new_count, sum: new_sum, sum_sq: new_sum_sq}
          {samples_acc ++ batch, new_stats}
        end)

      {final_samples, final_stats} = final_state

      # Running mean
      running_mean = final_stats.sum / final_stats.count

      # Batch mean (computed at end)
      batch_mean = Enum.sum(final_samples) / length(final_samples)

      # Should be identical
      assert abs(running_mean - batch_mean) < 0.0001,
             "Running and batch means should match"

      # Both should be close to true mean (with reasonable tolerance for 1000 samples)
      assert abs(running_mean - 100) < 2.0, "Mean should be close to 100, got #{running_mean}"
    end

    test "progressive convergence is detectable" do
      # Simulate convergence monitoring
      batch_size = 50

      # Track mean estimate over batches
      means_over_time =
        Enum.reduce(1..20, {[], []}, fn _batch_num, {samples_acc, means_acc} ->
          batch = MonteCarlo.sample_n(:normal, batch_size, mean: 50, std: 5)
          new_samples = samples_acc ++ batch
          current_mean = Enum.sum(new_samples) / length(new_samples)
          {new_samples, means_acc ++ [current_mean]}
        end)
        |> elem(1)

      # Calculate changes between consecutive means
      changes =
        means_over_time
        |> Enum.chunk_every(2, 1, :discard)
        |> Enum.map(fn [a, b] -> abs(b - a) end)

      # Later changes should be smaller (convergence)
      early_changes = Enum.take(changes, 5)
      late_changes = Enum.take(changes, -5)

      early_avg = Enum.sum(early_changes) / length(early_changes)
      late_avg = Enum.sum(late_changes) / length(late_changes)

      assert late_avg < early_avg,
             "Changes should decrease over time (convergence)"

      # Final mean should be stable
      final_mean = List.last(means_over_time)
      assert abs(final_mean - 50) < 1.0, "Final mean should be close to true value"
    end

    test "parallel batch processing produces consistent results" do
      # Simulate parallel batch processing
      num_workers = 4
      batches_per_worker = 5
      batch_size = 100

      # Each worker processes batches independently
      worker_results =
        for worker_id <- 1..num_workers do
          worker_samples =
            for _batch <- 1..batches_per_worker do
              MonteCarlo.sample_n(:normal, batch_size, mean: 0, std: 1)
            end
            |> List.flatten()

          stats = MonteCarlo.compute_statistics(worker_samples)
          {worker_id, stats}
        end

      # All workers should produce similar statistics
      worker_means = Enum.map(worker_results, fn {_id, stats} -> stats[:mean] end)
      worker_stds = Enum.map(worker_results, fn {_id, stats} -> stats[:std_dev] end)

      mean_of_means = Enum.sum(worker_means) / num_workers
      mean_of_stds = Enum.sum(worker_stds) / num_workers

      # Means should be close to 0
      assert abs(mean_of_means) < 0.1, "Combined mean should be close to 0"

      # Stds should be close to 1
      assert abs(mean_of_stds - 1.0) < 0.1, "Combined std should be close to 1"

      # Worker results should be consistent with each other
      max_mean_diff =
        worker_means
        |> Enum.map(&abs(&1 - mean_of_means))
        |> Enum.max()

      assert max_mean_diff < 0.15, "Worker means should be consistent"
    end
  end

  # ===========================================================================
  # Adversarial Conditions Tests
  # ===========================================================================

  describe "Adversarial Conditions" do
    @describetag :adversarial

    test "handles heavy-tailed distributions gracefully" do
      # Simulate heavy-tailed (Pareto-like) via transformation
      simulation_fn = fn _i, _params ->
        # Generate via inverse transform of Pareto
        u = MonteCarlo.sample(:uniform, min: 0.001, max: 1.0)
        alpha = 1.5
        x_min = 1.0
        x_min * :math.pow(u, -1 / alpha)
      end

      {:ok, result} = MonteCarlo.simulate(simulation_fn, %{}, iterations: @medium_sample)

      # Statistics should still be computable (even if mean is large)
      assert is_number(result.statistics[:mean])
      assert is_number(result.statistics[:median])

      # Median should be much smaller than mean for heavy tail
      assert result.statistics[:median] < result.statistics[:mean],
             "Heavy tail should have median < mean"
    end

    test "handles bimodal distributions" do
      # Mixture of two normals
      simulation_fn = fn _i, _params ->
        if MonteCarlo.sample(:bernoulli, p: 0.5) == 1 do
          MonteCarlo.sample(:normal, mean: -5, std: 1)
        else
          MonteCarlo.sample(:normal, mean: 5, std: 1)
        end
      end

      {:ok, result} = MonteCarlo.simulate(simulation_fn, %{}, iterations: @large_sample)

      # Mean should be close to 0 (average of modes)
      assert abs(result.statistics[:mean]) < 0.5

      # But variance should be high (spread due to bimodality)
      assert result.statistics[:variance] > 20,
             "Bimodal distribution should have high variance"
    end

    test "handles rare events with appropriate precision" do
      # Simulate rare events (1 in 1000 probability)
      p_rare = 0.001

      samples = MonteCarlo.sample_n(:bernoulli, @huge_sample, p: p_rare)
      observed_rate = Enum.sum(samples) / @huge_sample

      # Should be within reasonable bounds of true rate
      # Using 3 standard errors for 99.7% confidence
      se = :math.sqrt(p_rare * (1 - p_rare) / @huge_sample)

      assert abs(observed_rate - p_rare) < 3 * se,
             "Rare event rate should be close to true probability"
    end

    test "maintains numerical stability with extreme values" do
      # Test with very large values
      large_samples = for _ <- 1..@small_sample, do: 1.0e10 + :rand.uniform() * 1000

      stats_large = MonteCarlo.compute_statistics(large_samples)
      assert is_number(stats_large[:mean])
      assert stats_large[:mean] > 1.0e10

      # Test with very small values
      small_samples = for _ <- 1..@small_sample, do: 1.0e-10 + :rand.uniform() * 1.0e-12

      stats_small = MonteCarlo.compute_statistics(small_samples)
      assert is_number(stats_small[:mean])
      assert stats_small[:mean] < 1.0e-9
    end
  end

  # ===========================================================================
  # Performance Regression Tests
  # ===========================================================================

  describe "Performance Regression" do
    @describetag :heavy

    test "large simulation completes in reasonable time" do
      simulation_fn = fn _i, _params ->
        # Moderate complexity calculation
        x = MonteCarlo.sample(:normal, mean: 0, std: 1)
        y = MonteCarlo.sample(:beta, alpha: 2, beta: 3)
        x * y + :math.sin(x)
      end

      start_time = System.monotonic_time(:millisecond)

      {:ok, _result} =
        MonteCarlo.simulate(simulation_fn, %{}, iterations: 50_000, parallel: true)

      elapsed = System.monotonic_time(:millisecond) - start_time

      # Should complete in under 5 seconds
      assert elapsed < 5000,
             "50K parallel simulations should complete in < 5s, took #{elapsed}ms"
    end

    test "memory usage stays bounded for large samples" do
      # This test verifies we don't have memory leaks
      initial_memory = :erlang.memory(:total)

      # Run several large simulations
      for _ <- 1..5 do
        {:ok, _result} =
          MonteCarlo.simulate(
            fn _i, _p -> MonteCarlo.sample(:normal, mean: 0, std: 1) end,
            %{},
            iterations: 20_000
          )

        # Force garbage collection
        :erlang.garbage_collect()
      end

      final_memory = :erlang.memory(:total)
      memory_growth = final_memory - initial_memory

      # Memory growth should be bounded (allow some variance)
      # 50MB is a reasonable bound for test overhead
      assert memory_growth < 50_000_000,
             "Memory growth should be bounded, grew #{div(memory_growth, 1_000_000)}MB"
    end
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  defp compute_std(values, mean) do
    n = length(values)

    variance =
      values
      |> Enum.map(&:math.pow(&1 - mean, 2))
      |> Enum.sum()
      |> Kernel./(n - 1)

    :math.sqrt(variance)
  end

  defp compute_correlation(xs, ys) do
    n = length(xs)
    mean_x = Enum.sum(xs) / n
    mean_y = Enum.sum(ys) / n

    cov =
      xs
      |> Enum.zip(ys)
      |> Enum.map(fn {x, y} -> (x - mean_x) * (y - mean_y) end)
      |> Enum.sum()
      |> Kernel./(n - 1)

    std_x = compute_std(xs, mean_x)
    std_y = compute_std(ys, mean_y)

    if std_x > 0 and std_y > 0 do
      cov / (std_x * std_y)
    else
      0.0
    end
  end

  defp mean(values) when is_list(values) and length(values) > 0 do
    Enum.sum(values) / length(values)
  end
end
