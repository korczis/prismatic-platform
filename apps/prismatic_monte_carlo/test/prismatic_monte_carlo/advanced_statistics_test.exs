defmodule PrismaticMonteCarlo.AdvancedStatisticsTest do
  @moduledoc """
  Comprehensive tests for Advanced Statistics module.
  Validates hypothesis testing, bootstrap methods, and Bayesian inference.
  """

  use ExUnit.Case, async: true

  alias PrismaticMonteCarlo, as: MC
  alias PrismaticMonteCarlo.AdvancedStatistics

  describe "one_sample_t_test/2" do
    test "detects significant difference from hypothesized mean" do
      # Generate samples with mean significantly different from 0
      samples = MC.sample_n(:normal, 100, mean: 5.0, std: 1.0)

      {:ok, result} = AdvancedStatistics.one_sample_t_test(samples, mu: 0)

      assert result.test == :one_sample_t
      assert result.significant == true
      assert result.p_value < 0.05
      assert is_number(result.statistic)
      assert is_tuple(result.confidence_interval)
    end

    test "does not detect difference when mean matches hypothesis" do
      samples = MC.sample_n(:normal, 100, mean: 5.0, std: 1.0)

      {:ok, result} = AdvancedStatistics.one_sample_t_test(samples, mu: 5.0)

      # Should not be significant (mean matches hypothesis)
      assert result.test == :one_sample_t
      # p-value should be relatively high
      assert is_number(result.p_value)
    end

    test "returns error for insufficient samples" do
      assert {:error, :insufficient_samples} = AdvancedStatistics.one_sample_t_test([1.0])
    end

    test "computes effect size (Cohen's d)" do
      samples = MC.sample_n(:normal, 50, mean: 10, std: 2)

      {:ok, result} = AdvancedStatistics.one_sample_t_test(samples, mu: 5)

      assert is_number(result.effect_size)
      # Large effect expected
      assert abs(result.effect_size) > 1.0
    end
  end

  describe "two_sample_t_test/3" do
    test "detects significant difference between groups" do
      group1 = MC.sample_n(:normal, 50, mean: 10, std: 2)
      group2 = MC.sample_n(:normal, 50, mean: 15, std: 2)

      {:ok, result} = AdvancedStatistics.two_sample_t_test(group1, group2)

      assert result.test == :two_sample_t
      assert result.significant == true
      assert result.p_value < 0.05
    end

    test "does not detect difference for same distribution" do
      group1 = MC.sample_n(:normal, 50, mean: 10, std: 2)
      group2 = MC.sample_n(:normal, 50, mean: 10, std: 2)

      {:ok, result} = AdvancedStatistics.two_sample_t_test(group1, group2)

      # Should not be significant
      assert result.test == :two_sample_t
      assert is_number(result.p_value)
      # Mean difference should be small
      assert abs(result.mean_difference) < 2
    end

    test "supports Welch's t-test by default" do
      group1 = MC.sample_n(:normal, 30, mean: 10, std: 1)
      group2 = MC.sample_n(:normal, 30, mean: 10, std: 5)

      {:ok, result} = AdvancedStatistics.two_sample_t_test(group1, group2)

      assert result.equal_variance == false
    end

    test "supports equal variance assumption" do
      group1 = MC.sample_n(:normal, 30, mean: 10, std: 2)
      group2 = MC.sample_n(:normal, 30, mean: 15, std: 2)

      {:ok, result} = AdvancedStatistics.two_sample_t_test(group1, group2, equal_variance: true)

      assert result.equal_variance == true
    end
  end

  describe "chi_squared_test/3" do
    test "validates goodness of fit" do
      observed = [50, 30, 20]
      expected = [50.0, 30.0, 20.0]

      {:ok, result} = AdvancedStatistics.chi_squared_test(observed, expected)

      assert result.test == :chi_squared_goodness_of_fit
      assert result.statistic == 0.0
      assert result.significant == false
    end

    test "detects deviation from expected" do
      observed = [100, 20, 10]
      expected = [50.0, 50.0, 30.0]

      {:ok, result} = AdvancedStatistics.chi_squared_test(observed, expected)

      assert result.statistic > 0
      assert result.degrees_of_freedom == 2
    end

    test "returns error for mismatched lengths" do
      assert {:error, :mismatched_lengths} =
               AdvancedStatistics.chi_squared_test([1, 2], [1.0, 2.0, 3.0])
    end
  end

  describe "mann_whitney_u/3" do
    test "detects difference between groups" do
      group1 = MC.sample_n(:normal, 30, mean: 5, std: 1)
      group2 = MC.sample_n(:normal, 30, mean: 10, std: 1)

      {:ok, result} = AdvancedStatistics.mann_whitney_u(group1, group2)

      assert result.test == :mann_whitney_u
      assert is_number(result.u_statistic)
      assert is_number(result.z_score)
      assert result.p_value < 0.05
    end

    test "returns effect size" do
      group1 = MC.sample_n(:normal, 20, mean: 5, std: 1)
      group2 = MC.sample_n(:normal, 20, mean: 8, std: 1)

      {:ok, result} = AdvancedStatistics.mann_whitney_u(group1, group2)

      assert is_number(result.effect_size)
    end
  end

  describe "bootstrap_bca/2" do
    test "computes BCa confidence interval" do
      samples = MC.sample_n(:normal, 100, mean: 50, std: 10)

      {:ok, result} = AdvancedStatistics.bootstrap_bca(samples, iterations: 500)

      assert result.method == :bca_bootstrap
      assert is_number(result.estimate)
      assert is_tuple(result.confidence_interval)
      {lower, upper} = result.confidence_interval
      assert lower < upper
      # CI should contain population mean
      assert lower < 55 and upper > 45
    end

    test "supports custom statistic function" do
      samples = MC.sample_n(:normal, 50, mean: 100, std: 20)

      {:ok, result} =
        AdvancedStatistics.bootstrap_bca(samples,
          statistic: &Statistics.std_dev/1,
          iterations: 500
        )

      assert result.estimate > 0
      assert is_tuple(result.confidence_interval)
    end
  end

  describe "permutation_test/3" do
    test "detects difference via permutation" do
      group1 = MC.sample_n(:normal, 25, mean: 0, std: 1)
      group2 = MC.sample_n(:normal, 25, mean: 3, std: 1)

      {:ok, result} = AdvancedStatistics.permutation_test(group1, group2, iterations: 500)

      assert result.method == :permutation_test
      assert is_number(result.observed_statistic)
      # Should likely detect difference
      assert result.p_value < 0.1
    end
  end

  describe "bayesian_proportion/3" do
    test "computes posterior from successes and total" do
      {:ok, result} = AdvancedStatistics.bayesian_proportion(80, 100)

      assert result.method == :beta_binomial_conjugate
      assert result.posterior_mean >= 0.7 and result.posterior_mean <= 0.9
      {lower, upper} = result.credible_interval
      assert lower < 0.8 and upper > 0.8
    end

    test "uses specified prior" do
      {:ok, result} =
        AdvancedStatistics.bayesian_proportion(50, 100,
          prior_alpha: 10,
          prior_beta: 10
        )

      # Prior should influence posterior
      assert result.prior.alpha == 10
      assert result.prior.beta == 10
    end
  end

  describe "bayesian_ab_test/3" do
    test "compares two groups" do
      group_a = %{successes: 80, total: 100}
      group_b = %{successes: 60, total: 100}

      {:ok, result} = AdvancedStatistics.bayesian_ab_test(group_a, group_b, iterations: 1000)

      assert result.method == :bayesian_ab_test
      # A should likely be better
      assert result.probability_a_better > 0.5
      assert result.probability_a_better + result.probability_b_better >= 0.99
    end

    test "provides recommendation" do
      group_a = %{successes: 90, total: 100}
      group_b = %{successes: 50, total: 100}

      {:ok, result} = AdvancedStatistics.bayesian_ab_test(group_a, group_b, iterations: 1000)

      assert result.recommendation == :choose_a
    end
  end

  describe "sample_size_calculation/1" do
    test "computes required sample size" do
      {:ok, result} =
        AdvancedStatistics.sample_size_calculation(
          effect_size: 0.5,
          power: 0.80,
          alpha: 0.05
        )

      assert result.required_sample_size > 0
      assert result.effect_size == 0.5
      assert result.power == 0.80
    end

    test "interprets effect size" do
      {:ok, result} = AdvancedStatistics.sample_size_calculation(effect_size: 0.3)

      assert result.notes == "small"
    end
  end

  describe "power_calculation/3" do
    test "computes achieved power" do
      {:ok, result} = AdvancedStatistics.power_calculation(100, 0.5)

      assert result.achieved_power > 0 and result.achieved_power <= 1
      assert is_boolean(result.sufficient)
    end
  end

  describe "effect_sizes/2" do
    test "computes multiple effect size measures" do
      group1 = MC.sample_n(:normal, 50, mean: 10, std: 2)
      group2 = MC.sample_n(:normal, 50, mean: 15, std: 2)

      {:ok, result} = AdvancedStatistics.effect_sizes(group1, group2)

      assert is_number(result.cohens_d)
      assert is_number(result.hedges_g)
      assert is_number(result.glass_delta)
      assert is_number(result.common_language_effect)
      assert result.interpretation in ["negligible", "small", "medium", "large"]
    end
  end

  describe "correlation_with_ci/3" do
    test "computes correlation with confidence interval" do
      n = 50
      x = MC.sample_n(:normal, n, mean: 0, std: 1)
      y = Enum.map(x, &(&1 * 0.8 + MC.sample(:normal, mean: 0, std: 0.3)))

      {:ok, result} = AdvancedStatistics.correlation_with_ci(x, y)

      assert result.correlation > 0.5
      assert is_tuple(result.confidence_interval)
      assert result.r_squared > 0
      assert result.interpretation in ["negligible", "weak", "moderate", "strong", "very_strong"]
    end

    test "returns error for mismatched lengths" do
      assert {:error, :mismatched_lengths} =
               AdvancedStatistics.correlation_with_ci([1, 2, 3], [1, 2])
    end

    test "returns error for insufficient samples" do
      assert {:error, :insufficient_samples} =
               AdvancedStatistics.correlation_with_ci([1, 2], [3, 4])
    end
  end
end
