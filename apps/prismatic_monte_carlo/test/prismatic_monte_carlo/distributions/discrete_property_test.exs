defmodule PrismaticMonteCarlo.Distributions.DiscretePropertyTest do
  @moduledoc """
  Comprehensive property-based tests for discrete probability distributions.

  Tests mathematical invariants and statistical properties using StreamData:
  1. Samples are non-negative integers
  2. Samples are within support
  3. PMF values are valid probabilities (0 to 1)
  4. PMF sums to approximately 1 over support
  5. CDF is monotonically non-decreasing
  6. Mean from samples converges to theoretical mean
  7. Variance from samples converges to theoretical variance
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticMonteCarlo.Distributions.{
    Bernoulli,
    Binomial,
    Geometric,
    NegativeBinomial,
    Poisson
  }

  # Sample size for statistical convergence tests
  @large_sample_size 5_000
  @medium_sample_size 1_000

  # Tolerance for statistical convergence (relative error)
  @mean_tolerance 0.15
  @variance_tolerance 0.25

  # Numerical tolerance for floating point comparisons
  @numerical_tolerance 1.0e-6

  # =============================================================================
  # Bernoulli Distribution Properties
  # =============================================================================

  describe "Bernoulli distribution properties" do
    property "samples are 0 or 1" do
      check all(p <- float(min: 0.0, max: 1.0)) do
        dist = Bernoulli.new(p)
        samples = Bernoulli.sample_n(dist, 100)
        assert Enum.all?(samples, &(&1 in [0, 1]))
      end
    end

    property "samples are non-negative integers" do
      check all(p <- float(min: 0.0, max: 1.0)) do
        dist = Bernoulli.new(p)
        samples = Bernoulli.sample_n(dist, 100)
        assert Enum.all?(samples, &(is_integer(&1) and &1 >= 0))
      end
    end

    property "PMF values are valid probabilities (0 to 1)" do
      check all(p <- float(min: 0.0, max: 1.0)) do
        dist = Bernoulli.new(p)

        for k <- -1..2 do
          pmf_val = Bernoulli.pmf(dist, k)
          assert pmf_val >= 0.0 and pmf_val <= 1.0
        end
      end
    end

    property "PMF sums to 1 over support" do
      check all(p <- float(min: 0.0, max: 1.0)) do
        dist = Bernoulli.new(p)
        sum = Bernoulli.pmf(dist, 0) + Bernoulli.pmf(dist, 1)
        assert_in_delta sum, 1.0, 1.0e-10
      end
    end

    property "CDF is monotonically non-decreasing" do
      check all(p <- float(min: 0.0, max: 1.0)) do
        dist = Bernoulli.new(p)
        cdf_values = for k <- -1..2, do: Bernoulli.cdf(dist, k)
        assert cdf_values == Enum.sort(cdf_values)
      end
    end

    property "CDF at infinity equals 1" do
      check all(p <- float(min: 0.0, max: 1.0)) do
        dist = Bernoulli.new(p)
        assert Bernoulli.cdf(dist, 1) == 1.0
      end
    end

    property "CDF at negative infinity equals 0" do
      check all(p <- float(min: 0.0, max: 1.0)) do
        dist = Bernoulli.new(p)
        assert Bernoulli.cdf(dist, -1) == 0.0
      end
    end

    property "sample mean converges to theoretical mean" do
      check all(p <- float(min: 0.1, max: 0.9)) do
        dist = Bernoulli.new(p)
        samples = Bernoulli.sample_n(dist, @large_sample_size)
        empirical_mean = Enum.sum(samples) / length(samples)
        theoretical_mean = Bernoulli.mean(dist)

        assert_in_delta empirical_mean, theoretical_mean, @mean_tolerance
      end
    end

    property "sample variance converges to theoretical variance" do
      check all(p <- float(min: 0.1, max: 0.9)) do
        dist = Bernoulli.new(p)
        samples = Bernoulli.sample_n(dist, @large_sample_size)
        mean = Enum.sum(samples) / length(samples)

        empirical_variance =
          Enum.sum(Enum.map(samples, &:math.pow(&1 - mean, 2))) / (length(samples) - 1)

        theoretical_variance = Bernoulli.variance(dist)

        # Skip if variance is too small for meaningful comparison
        if theoretical_variance > 0.05 do
          assert_in_delta empirical_variance,
                          theoretical_variance,
                          theoretical_variance * @variance_tolerance
        end
      end
    end

    property "PMF equals CDF difference" do
      check all(p <- float(min: 0.0, max: 1.0)) do
        dist = Bernoulli.new(p)

        for k <- [0, 1] do
          cdf_diff = Bernoulli.cdf(dist, k) - Bernoulli.cdf(dist, k - 1)
          assert_in_delta Bernoulli.pmf(dist, k), cdf_diff, 1.0e-10
        end
      end
    end
  end

  # =============================================================================
  # Binomial Distribution Properties
  # =============================================================================

  describe "Binomial distribution properties" do
    property "samples are within support [0, n]" do
      check all(
              n <- integer(1..50),
              p <- float(min: 0.0, max: 1.0)
            ) do
        dist = Binomial.new(n, p)
        samples = Binomial.sample_n(dist, 100)
        assert Enum.all?(samples, &(&1 >= 0 and &1 <= n))
      end
    end

    property "samples are non-negative integers (#2)" do
      check all(
              n <- integer(1..50),
              p <- float(min: 0.0, max: 1.0)
            ) do
        dist = Binomial.new(n, p)
        samples = Binomial.sample_n(dist, 100)
        assert Enum.all?(samples, &(is_integer(&1) and &1 >= 0))
      end
    end

    property "PMF values are valid probabilities (0 to 1) (#2)" do
      # Avoid extreme edge cases where p=0 or p=1 can cause numerical issues
      check all(
              n <- integer(1..20),
              p <- float(min: 0.01, max: 0.99)
            ) do
        dist = Binomial.new(n, p)

        for k <- -1..(n + 1) do
          pmf_val = Binomial.pmf(dist, k)
          # Handle NaN as invalid
          assert is_number(pmf_val) and not is_nan(pmf_val) and pmf_val >= 0.0 and
                   pmf_val <= 1.0 + @numerical_tolerance
        end
      end
    end

    property "PMF sums to approximately 1 over support" do
      # Avoid extreme edge cases
      check all(
              n <- integer(1..20),
              p <- float(min: 0.05, max: 0.95)
            ) do
        dist = Binomial.new(n, p)
        sum = Enum.sum(for k <- 0..n, do: Binomial.pmf(dist, k))
        assert_in_delta sum, 1.0, @numerical_tolerance
      end
    end

    property "CDF is monotonically non-decreasing (#2)" do
      # Avoid numerical precision issues at extreme p values
      check all(
              n <- integer(1..20),
              p <- float(min: 0.05, max: 0.95)
            ) do
        dist = Binomial.new(n, p)
        cdf_values = for k <- -1..(n + 1), do: Binomial.cdf(dist, k)
        # Check monotonicity with tolerance for floating point errors
        pairs = Enum.zip(cdf_values, Enum.drop(cdf_values, 1))
        assert Enum.all?(pairs, fn {a, b} -> b >= a - @numerical_tolerance end)
      end
    end

    property "CDF at n equals 1" do
      check all(
              n <- integer(1..50),
              p <- float(min: 0.0, max: 1.0)
            ) do
        dist = Binomial.new(n, p)
        assert Binomial.cdf(dist, n) == 1.0
      end
    end

    property "CDF below 0 equals 0" do
      check all(
              n <- integer(1..50),
              p <- float(min: 0.0, max: 1.0)
            ) do
        dist = Binomial.new(n, p)
        assert Binomial.cdf(dist, -1) == 0.0
      end
    end

    property "sample mean converges to theoretical mean (#2)" do
      check all(
              n <- integer(5..30),
              p <- float(min: 0.2, max: 0.8)
            ) do
        dist = Binomial.new(n, p)
        samples = Binomial.sample_n(dist, @large_sample_size)
        empirical_mean = Enum.sum(samples) / length(samples)
        theoretical_mean = Binomial.mean(dist)

        assert_in_delta empirical_mean, theoretical_mean, theoretical_mean * @mean_tolerance + 0.5
      end
    end

    property "sample variance converges to theoretical variance (#2)" do
      check all(
              n <- integer(10..30),
              p <- float(min: 0.2, max: 0.8)
            ) do
        dist = Binomial.new(n, p)
        samples = Binomial.sample_n(dist, @large_sample_size)
        mean = Enum.sum(samples) / length(samples)

        empirical_variance =
          Enum.sum(Enum.map(samples, &:math.pow(&1 - mean, 2))) / (length(samples) - 1)

        theoretical_variance = Binomial.variance(dist)

        if theoretical_variance > 0.5 do
          assert_in_delta empirical_variance,
                          theoretical_variance,
                          theoretical_variance * @variance_tolerance
        end
      end
    end

    property "PMF equals CDF difference (#2)" do
      # Use moderate parameters to avoid numerical precision issues
      check all(
              n <- integer(1..10),
              p <- float(min: 0.2, max: 0.8)
            ) do
        dist = Binomial.new(n, p)

        for k <- 0..n do
          cdf_diff = Binomial.cdf(dist, k) - Binomial.cdf(dist, k - 1)
          pmf_val = Binomial.pmf(dist, k)
          # Use relative tolerance for larger values
          tolerance = max(@numerical_tolerance, abs(pmf_val) * 0.01)
          assert_in_delta pmf_val, cdf_diff, tolerance
        end
      end
    end

    property "Binomial(n=1, p) equals Bernoulli(p)" do
      check all(p <- float(min: 0.0, max: 1.0)) do
        binom = Binomial.new(1, p)
        bern = Bernoulli.new(p)

        assert_in_delta Binomial.mean(binom), Bernoulli.mean(bern), 1.0e-10
        assert_in_delta Binomial.variance(binom), Bernoulli.variance(bern), 1.0e-10
        assert_in_delta Binomial.pmf(binom, 0), Bernoulli.pmf(bern, 0), 1.0e-10
        assert_in_delta Binomial.pmf(binom, 1), Bernoulli.pmf(bern, 1), 1.0e-10
      end
    end
  end

  # =============================================================================
  # Poisson Distribution Properties
  # =============================================================================

  describe "Poisson distribution properties" do
    property "samples are non-negative integers (#3)" do
      check all(lambda <- float(min: 0.1, max: 50.0)) do
        dist = Poisson.new(lambda)
        samples = Poisson.sample_n(dist, 100)
        assert Enum.all?(samples, &(is_integer(&1) and &1 >= 0))
      end
    end

    property "PMF values are valid probabilities (0 to 1) (#3)" do
      check all(lambda <- float(min: 0.1, max: 20.0)) do
        dist = Poisson.new(lambda)
        max_k = round(lambda + 5 * :math.sqrt(lambda))

        for k <- -1..max_k do
          pmf_val = Poisson.pmf(dist, k)
          assert pmf_val >= 0.0 and pmf_val <= 1.0
        end
      end
    end

    property "PMF sums to approximately 1 over practical support" do
      check all(lambda <- float(min: 0.1, max: 20.0)) do
        dist = Poisson.new(lambda)
        # Sum over practical support (mean +/- 5 standard deviations)
        max_k = round(lambda + 6 * :math.sqrt(lambda) + 10)
        sum = Enum.sum(for k <- 0..max_k, do: Poisson.pmf(dist, k))
        assert_in_delta sum, 1.0, 1.0e-6
      end
    end

    property "CDF is monotonically non-decreasing (#3)" do
      check all(lambda <- float(min: 0.1, max: 20.0)) do
        dist = Poisson.new(lambda)
        max_k = round(lambda + 4 * :math.sqrt(lambda))
        cdf_values = for k <- -1..max_k, do: Poisson.cdf(dist, k)
        assert cdf_values == Enum.sort(cdf_values)
      end
    end

    property "CDF below 0 equals 0 (#2)" do
      check all(lambda <- float(min: 0.1, max: 50.0)) do
        dist = Poisson.new(lambda)
        assert Poisson.cdf(dist, -1) == 0.0
      end
    end

    property "mean equals variance (Poisson property)" do
      check all(lambda <- float(min: 0.1, max: 100.0)) do
        dist = Poisson.new(lambda)
        assert Poisson.mean(dist) == Poisson.variance(dist)
      end
    end

    property "sample mean converges to theoretical mean (lambda)" do
      check all(lambda <- float(min: 1.0, max: 30.0)) do
        dist = Poisson.new(lambda)
        samples = Poisson.sample_n(dist, @large_sample_size)
        empirical_mean = Enum.sum(samples) / length(samples)
        theoretical_mean = Poisson.mean(dist)

        assert_in_delta empirical_mean, theoretical_mean, theoretical_mean * @mean_tolerance + 0.5
      end
    end

    property "sample variance converges to theoretical variance (#3)" do
      check all(lambda <- float(min: 2.0, max: 30.0)) do
        dist = Poisson.new(lambda)
        samples = Poisson.sample_n(dist, @large_sample_size)
        mean = Enum.sum(samples) / length(samples)

        empirical_variance =
          Enum.sum(Enum.map(samples, &:math.pow(&1 - mean, 2))) / (length(samples) - 1)

        theoretical_variance = Poisson.variance(dist)

        assert_in_delta empirical_variance,
                        theoretical_variance,
                        theoretical_variance * @variance_tolerance
      end
    end

    property "PMF(k) = lambda^k * e^(-lambda) / k! (using log-gamma)" do
      check all(
              lambda <- float(min: 0.5, max: 10.0),
              k <- integer(0..15)
            ) do
        dist = Poisson.new(lambda)
        pmf_val = Poisson.pmf(dist, k)

        # Calculate directly using log for stability
        # Use Elixir's :math.log_gamma when available or fall back
        log_k_factorial = log_factorial(k)
        log_expected = k * :math.log(lambda) - lambda - log_k_factorial
        expected = :math.exp(log_expected)

        # Use relative tolerance
        tolerance = max(@numerical_tolerance, abs(expected) * 0.001)
        assert_in_delta pmf_val, expected, tolerance
      end
    end

    property "CDF approaches 1 for large k" do
      check all(lambda <- float(min: 0.5, max: 20.0)) do
        dist = Poisson.new(lambda)
        large_k = round(lambda + 10 * :math.sqrt(lambda) + 20)
        assert Poisson.cdf(dist, large_k) > 0.9999
      end
    end
  end

  # =============================================================================
  # Geometric Distribution Properties
  # =============================================================================

  describe "Geometric distribution properties" do
    property "samples are non-negative integers (#4)" do
      check all(p <- float(min: 0.01, max: 1.0)) do
        dist = Geometric.new(p)
        samples = Geometric.sample_n(dist, 100)
        assert Enum.all?(samples, &(is_integer(&1) and &1 >= 0))
      end
    end

    property "PMF values are valid probabilities (0 to 1) (#4)" do
      check all(p <- float(min: 0.1, max: 1.0)) do
        dist = Geometric.new(p)

        for k <- -1..20 do
          pmf_val = Geometric.pmf(dist, k)
          assert pmf_val >= 0.0 and pmf_val <= 1.0
        end
      end
    end

    property "PMF sums to approximately 1 over practical support (#2)" do
      check all(p <- float(min: 0.1, max: 1.0)) do
        dist = Geometric.new(p)
        # For geometric, 99.9% of mass is within mean + 7*std
        mean = Geometric.mean(dist)
        std = :math.sqrt(Geometric.variance(dist))
        max_k = max(50, round(mean + 7 * std))
        sum = Enum.sum(for k <- 0..max_k, do: Geometric.pmf(dist, k))
        assert_in_delta sum, 1.0, 0.01
      end
    end

    property "CDF is monotonically non-decreasing (#4)" do
      check all(p <- float(min: 0.1, max: 1.0)) do
        dist = Geometric.new(p)
        cdf_values = for k <- -1..30, do: Geometric.cdf(dist, k)
        assert cdf_values == Enum.sort(cdf_values)
      end
    end

    property "CDF below 0 equals 0 (#3)" do
      check all(p <- float(min: 0.01, max: 1.0)) do
        dist = Geometric.new(p)
        assert Geometric.cdf(dist, -1) == 0.0
      end
    end

    property "CDF approaches 1 for large k (#2)" do
      check all(p <- float(min: 0.1, max: 1.0)) do
        dist = Geometric.new(p)
        large_k = round(50 / p)
        assert Geometric.cdf(dist, large_k) > 0.9999
      end
    end

    property "PMF(k) = p * (1-p)^k" do
      check all(
              p <- float(min: 0.1, max: 0.9),
              k <- integer(0..20)
            ) do
        dist = Geometric.new(p)
        pmf_val = Geometric.pmf(dist, k)
        expected = p * :math.pow(1 - p, k)
        assert_in_delta pmf_val, expected, 1.0e-10
      end
    end

    property "CDF(k) = 1 - (1-p)^(k+1)" do
      check all(
              p <- float(min: 0.1, max: 0.9),
              k <- integer(0..20)
            ) do
        dist = Geometric.new(p)
        cdf_val = Geometric.cdf(dist, k)
        expected = 1 - :math.pow(1 - p, k + 1)
        assert_in_delta cdf_val, expected, 1.0e-10
      end
    end

    property "sample mean converges to theoretical mean (#3)" do
      check all(p <- float(min: 0.1, max: 0.9)) do
        dist = Geometric.new(p)
        samples = Geometric.sample_n(dist, @large_sample_size)
        empirical_mean = Enum.sum(samples) / length(samples)
        theoretical_mean = Geometric.mean(dist)

        tolerance = theoretical_mean * @mean_tolerance + 0.5
        assert_in_delta empirical_mean, theoretical_mean, tolerance
      end
    end

    property "sample variance converges to theoretical variance (#4)" do
      check all(p <- float(min: 0.2, max: 0.8)) do
        dist = Geometric.new(p)
        samples = Geometric.sample_n(dist, @large_sample_size)
        mean = Enum.sum(samples) / length(samples)

        empirical_variance =
          Enum.sum(Enum.map(samples, &:math.pow(&1 - mean, 2))) / (length(samples) - 1)

        theoretical_variance = Geometric.variance(dist)

        if theoretical_variance > 0.5 do
          assert_in_delta empirical_variance,
                          theoretical_variance,
                          theoretical_variance * @variance_tolerance
        end
      end
    end

    property "mode is always 0" do
      check all(p <- float(min: 0.01, max: 1.0)) do
        dist = Geometric.new(p)
        assert Geometric.mode(dist) == 0
      end
    end

    property "memoryless property: P(X >= s+t | X >= s) = P(X >= t)" do
      # The memoryless property states that given we've already observed s failures,
      # the probability of t more failures is the same as starting fresh
      check all(
              p <- float(min: 0.1, max: 0.9),
              s <- integer(1..10),
              t <- integer(1..10)
            ) do
        dist = Geometric.new(p)

        # For geometric with "failures before success" convention:
        # P(X >= k) = (1-p)^k (probability of at least k failures)
        q = 1 - p

        # P(X >= s+t) = (1-p)^(s+t)
        p_geq_s_plus_t = :math.pow(q, s + t)
        # P(X >= s) = (1-p)^s
        p_geq_s = :math.pow(q, s)
        # P(X >= t) = (1-p)^t
        p_geq_t = :math.pow(q, t)

        # P(X >= s+t | X >= s) = P(X >= s+t) / P(X >= s) = (1-p)^t = P(X >= t)
        if p_geq_s > 1.0e-10 do
          conditional = p_geq_s_plus_t / p_geq_s
          assert_in_delta conditional, p_geq_t, @numerical_tolerance
        end
      end
    end
  end

  # =============================================================================
  # Negative Binomial Distribution Properties
  # =============================================================================

  describe "Negative Binomial distribution properties" do
    property "samples are non-negative integers (#5)" do
      check all(
              r <- integer(1..10),
              p <- float(min: 0.1, max: 1.0)
            ) do
        dist = NegativeBinomial.new(r, p)
        samples = NegativeBinomial.sample_n(dist, 100)
        assert Enum.all?(samples, &(is_integer(&1) and &1 >= 0))
      end
    end

    property "PMF values are valid probabilities (0 to 1) (#5)" do
      # Avoid p=1.0 which can cause numerical edge cases
      check all(
              r <- integer(1..5),
              p <- float(min: 0.2, max: 0.99)
            ) do
        dist = NegativeBinomial.new(r, p)
        mean = NegativeBinomial.mean(dist)
        max_k = max(20, round(mean + 5 * :math.sqrt(NegativeBinomial.variance(dist))))

        for k <- -1..max_k do
          pmf_val = NegativeBinomial.pmf(dist, k)
          # Handle NaN as invalid
          assert is_number(pmf_val) and not is_nan(pmf_val) and pmf_val >= 0.0 and
                   pmf_val <= 1.0 + @numerical_tolerance
        end
      end
    end

    property "PMF sums to approximately 1 over practical support (#3)" do
      check all(
              r <- integer(1..5),
              p <- float(min: 0.2, max: 1.0)
            ) do
        dist = NegativeBinomial.new(r, p)
        mean = NegativeBinomial.mean(dist)
        std = :math.sqrt(NegativeBinomial.variance(dist))
        max_k = max(30, round(mean + 6 * std))
        sum = Enum.sum(for k <- 0..max_k, do: NegativeBinomial.pmf(dist, k))
        assert_in_delta sum, 1.0, 0.01
      end
    end

    property "CDF is monotonically non-decreasing (#5)" do
      check all(
              r <- integer(1..5),
              p <- float(min: 0.2, max: 1.0)
            ) do
        dist = NegativeBinomial.new(r, p)
        mean = NegativeBinomial.mean(dist)
        max_k = max(20, round(mean + 3 * :math.sqrt(NegativeBinomial.variance(dist))))
        cdf_values = for k <- -1..max_k, do: NegativeBinomial.cdf(dist, k)
        assert cdf_values == Enum.sort(cdf_values)
      end
    end

    property "CDF below 0 equals 0 (#4)" do
      check all(
              r <- integer(1..10),
              p <- float(min: 0.1, max: 1.0)
            ) do
        dist = NegativeBinomial.new(r, p)
        assert NegativeBinomial.cdf(dist, -1) == 0.0
      end
    end

    property "sample mean converges to theoretical mean (#4)" do
      check all(
              r <- integer(2..8),
              p <- float(min: 0.3, max: 0.8)
            ) do
        dist = NegativeBinomial.new(r, p)
        samples = NegativeBinomial.sample_n(dist, @large_sample_size)
        empirical_mean = Enum.sum(samples) / length(samples)
        theoretical_mean = NegativeBinomial.mean(dist)

        tolerance = theoretical_mean * @mean_tolerance + 1.0
        assert_in_delta empirical_mean, theoretical_mean, tolerance
      end
    end

    property "sample variance converges to theoretical variance (#5)" do
      check all(
              r <- integer(3..8),
              p <- float(min: 0.3, max: 0.7)
            ) do
        dist = NegativeBinomial.new(r, p)
        samples = NegativeBinomial.sample_n(dist, @large_sample_size)
        mean = Enum.sum(samples) / length(samples)

        empirical_variance =
          Enum.sum(Enum.map(samples, &:math.pow(&1 - mean, 2))) / (length(samples) - 1)

        theoretical_variance = NegativeBinomial.variance(dist)

        if theoretical_variance > 1.0 do
          assert_in_delta empirical_variance,
                          theoretical_variance,
                          theoretical_variance * @variance_tolerance
        end
      end
    end

    property "reduces to Geometric when r=1" do
      check all(p <- float(min: 0.1, max: 1.0)) do
        neg_bin = NegativeBinomial.new(1, p)
        geo = Geometric.new(p)

        assert_in_delta NegativeBinomial.mean(neg_bin), Geometric.mean(geo), 1.0e-10
        assert_in_delta NegativeBinomial.variance(neg_bin), Geometric.variance(geo), 1.0e-10

        for k <- 0..10 do
          assert_in_delta NegativeBinomial.pmf(neg_bin, k), Geometric.pmf(geo, k), 1.0e-10
        end
      end
    end

    property "overdispersion: variance > mean (when p < 1)" do
      check all(
              r <- integer(1..10),
              p <- float(min: 0.1, max: 0.9)
            ) do
        dist = NegativeBinomial.new(r, p)
        mean = NegativeBinomial.mean(dist)
        variance = NegativeBinomial.variance(dist)

        # Variance = mean / p > mean when p < 1
        assert variance > mean - 1.0e-10
      end
    end

    property "variance / mean equals overdispersion index (1/p)" do
      check all(
              r <- integer(1..10),
              p <- float(min: 0.1, max: 0.9)
            ) do
        dist = NegativeBinomial.new(r, p)
        mean = NegativeBinomial.mean(dist)
        variance = NegativeBinomial.variance(dist)

        if mean > 1.0e-10 do
          assert_in_delta variance / mean, 1 / p, 1.0e-9
        end
      end
    end
  end

  # =============================================================================
  # Cross-Distribution Properties
  # =============================================================================

  describe "Cross-distribution mathematical relationships" do
    property "Bernoulli is special case of Binomial (n=1)" do
      check all(p <- float(min: 0.0, max: 1.0)) do
        bern = Bernoulli.new(p)
        binom = Binomial.new(1, p)

        # Same distribution parameters
        assert_in_delta Bernoulli.mean(bern), Binomial.mean(binom), 1.0e-10
        assert_in_delta Bernoulli.variance(bern), Binomial.variance(binom), 1.0e-10

        # Same PMF
        assert_in_delta Bernoulli.pmf(bern, 0), Binomial.pmf(binom, 0), 1.0e-10
        assert_in_delta Bernoulli.pmf(bern, 1), Binomial.pmf(binom, 1), 1.0e-10

        # Same CDF
        assert_in_delta Bernoulli.cdf(bern, 0), Binomial.cdf(binom, 0), 1.0e-10
        assert_in_delta Bernoulli.cdf(bern, 1), Binomial.cdf(binom, 1), 1.0e-10
      end
    end

    property "Geometric is special case of Negative Binomial (r=1)" do
      check all(p <- float(min: 0.1, max: 1.0)) do
        geo = Geometric.new(p)
        neg_bin = NegativeBinomial.new(1, p)

        # Same distribution parameters
        assert_in_delta Geometric.mean(geo), NegativeBinomial.mean(neg_bin), 1.0e-10
        assert_in_delta Geometric.variance(geo), NegativeBinomial.variance(neg_bin), 1.0e-10

        # Same PMF for several values
        for k <- 0..15 do
          assert_in_delta Geometric.pmf(geo, k), NegativeBinomial.pmf(neg_bin, k), 1.0e-10
        end
      end
    end

    property "Poisson approximates Binomial for large n, small p" do
      # Poisson(lambda) ~ Binomial(n, lambda/n) for large n
      check all(lambda <- float(min: 1.0, max: 10.0)) do
        n = 1000
        p = lambda / n

        poisson = Poisson.new(lambda)
        binomial = Binomial.new(n, p)

        # Means should be equal
        assert_in_delta Poisson.mean(poisson), Binomial.mean(binomial), 0.1

        # Variances should be close (Poisson: lambda, Binomial: np(1-p) ~ np for small p)
        assert_in_delta Poisson.variance(poisson), Binomial.variance(binomial), lambda * 0.02

        # PMF should be approximately equal for small k
        for k <- 0..min(15, round(lambda + 3 * :math.sqrt(lambda))) do
          assert_in_delta Poisson.pmf(poisson, k), Binomial.pmf(binomial, k), 0.01
        end
      end
    end

    property "Sum of Bernoulli equals Binomial" do
      # Testing indirectly through sample moments
      check all(
              n <- integer(5..20),
              p <- float(min: 0.2, max: 0.8)
            ) do
        bern = Bernoulli.new(p)
        binom = Binomial.new(n, p)

        # Sum of n Bernoulli samples
        sum_samples =
          for _ <- 1..@medium_sample_size do
            Enum.sum(Bernoulli.sample_n(bern, n))
          end

        # Direct Binomial samples
        binom_samples = Binomial.sample_n(binom, @medium_sample_size)

        # Compare empirical means
        sum_mean = Enum.sum(sum_samples) / length(sum_samples)
        binom_mean = Enum.sum(binom_samples) / length(binom_samples)
        theoretical_mean = Binomial.mean(binom)

        assert_in_delta sum_mean, theoretical_mean, theoretical_mean * 0.15
        assert_in_delta binom_mean, theoretical_mean, theoretical_mean * 0.15
      end
    end

    property "Sum of Geometric equals Negative Binomial" do
      # Testing indirectly through sample moments
      check all(
              r <- integer(2..5),
              p <- float(min: 0.3, max: 0.7)
            ) do
        geo = Geometric.new(p)
        neg_bin = NegativeBinomial.new(r, p)

        # Sum of r Geometric samples
        sum_samples =
          for _ <- 1..@medium_sample_size do
            Enum.sum(Geometric.sample_n(geo, r))
          end

        # Direct Negative Binomial samples
        neg_bin_samples = NegativeBinomial.sample_n(neg_bin, @medium_sample_size)

        # Compare empirical means
        sum_mean = Enum.sum(sum_samples) / length(sum_samples)
        neg_bin_mean = Enum.sum(neg_bin_samples) / length(neg_bin_samples)
        theoretical_mean = NegativeBinomial.mean(neg_bin)

        tolerance = theoretical_mean * 0.2 + 1.0
        assert_in_delta sum_mean, theoretical_mean, tolerance
        assert_in_delta neg_bin_mean, theoretical_mean, tolerance
      end
    end
  end

  # =============================================================================
  # Validation Properties
  # =============================================================================

  describe "Parameter validation properties" do
    property "Bernoulli validates p in [0, 1]" do
      check all(p <- float(min: 0.0, max: 1.0)) do
        dist = Bernoulli.new(p)
        assert Bernoulli.validate(dist) == :ok
      end
    end

    property "Bernoulli rejects invalid p" do
      check all(p <- one_of([float(min: -10.0, max: -0.01), float(min: 1.01, max: 10.0)])) do
        dist = %Bernoulli{p: p}
        assert {:error, _} = Bernoulli.validate(dist)
      end
    end

    property "Binomial validates n >= 0 and p in [0, 1]" do
      check all(
              n <- integer(0..100),
              p <- float(min: 0.0, max: 1.0)
            ) do
        dist = Binomial.new(n, p)
        assert Binomial.validate(dist) == :ok
      end
    end

    property "Poisson validates lambda > 0" do
      check all(lambda <- float(min: 0.01, max: 100.0)) do
        dist = Poisson.new(lambda)
        assert Poisson.validate(dist) == :ok
      end
    end

    property "Geometric validates p in (0, 1]" do
      check all(p <- float(min: 0.01, max: 1.0)) do
        dist = Geometric.new(p)
        assert Geometric.validate(dist) == :ok
      end
    end

    property "Negative Binomial validates r > 0 and p in (0, 1]" do
      check all(
              r <- integer(1..50),
              p <- float(min: 0.01, max: 1.0)
            ) do
        dist = NegativeBinomial.new(r, p)
        assert NegativeBinomial.validate(dist) == :ok
      end
    end
  end

  # =============================================================================
  # Quantile Properties
  # =============================================================================

  describe "Quantile function properties" do
    property "quantile(cdf(k)) returns k or k-1 for discrete distributions" do
      check all(p <- float(min: 0.1, max: 0.9)) do
        dist = Bernoulli.new(p)

        for k <- [0, 1] do
          cdf_val = Bernoulli.cdf(dist, k)
          q = Bernoulli.quantile(dist, cdf_val)
          # For discrete distributions, quantile(F(k)) should return k
          assert q == k or q == k + 1
        end
      end
    end

    property "quantile is monotonically non-decreasing" do
      check all(lambda <- float(min: 1.0, max: 10.0)) do
        dist = Poisson.new(lambda)
        probs = [0.1, 0.25, 0.5, 0.75, 0.9, 0.99]
        quantiles = Enum.map(probs, &Poisson.quantile(dist, &1))
        assert quantiles == Enum.sort(quantiles)
      end
    end

    property "quantile(0) returns minimum of support" do
      check all(p <- float(min: 0.1, max: 0.9)) do
        # Bernoulli
        assert Bernoulli.quantile(Bernoulli.new(p), 0.0) == 0

        # Binomial
        assert Binomial.quantile(Binomial.new(10, p), 0.0) == 0

        # Poisson
        assert Poisson.quantile(Poisson.new(5.0), 0.0) == 0

        # Geometric
        assert Geometric.quantile(Geometric.new(p), 0.0) == 0

        # Negative Binomial
        assert NegativeBinomial.quantile(NegativeBinomial.new(5, p), 0.0) == 0
      end
    end

    property "CDF(quantile(p)) >= p" do
      check all(
              prob <- float(min: 0.01, max: 0.99),
              lambda <- float(min: 1.0, max: 20.0)
            ) do
        dist = Poisson.new(lambda)
        q = Poisson.quantile(dist, prob)
        cdf_val = Poisson.cdf(dist, q)
        assert cdf_val >= prob - 1.0e-9
      end
    end
  end

  # =============================================================================
  # Helper Functions
  # =============================================================================

  # Check if a value is NaN
  defp is_nan(x) when is_float(x), do: x != x
  defp is_nan(_), do: false

  # Log factorial for small integers
  defp log_factorial(0), do: 0.0
  defp log_factorial(1), do: 0.0

  defp log_factorial(n) when n > 0 and n <= 20 do
    # Direct computation for small n
    Enum.reduce(1..n, 0.0, fn k, acc -> acc + :math.log(k) end)
  end

  defp log_factorial(n) when n > 20 do
    # Stirling's approximation for larger n
    n_f = n * 1.0
    n_f * :math.log(n_f) - n_f + 0.5 * :math.log(2 * :math.pi() * n_f) + 1 / (12 * n_f)
  end
end
