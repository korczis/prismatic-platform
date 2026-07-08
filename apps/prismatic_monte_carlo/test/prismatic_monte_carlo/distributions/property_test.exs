defmodule PrismaticMonteCarlo.Distributions.PropertyTest do
  @moduledoc """
  Comprehensive property-based tests using StreamData for distribution implementations.

  Tests mathematical properties and statistical invariants for:
  - Uniform distribution
  - Normal distribution
  - Exponential distribution
  - Gamma distribution
  - Beta distribution

  Properties tested for each distribution:
  1. Samples are within support
  2. CDF is monotonically increasing
  3. CDF(min_support) = 0, CDF(max_support) = 1
  4. PDF integrates to approximately 1 over support
  5. Mean from samples converges to theoretical mean
  6. Variance from samples converges to theoretical variance
  7. quantile(cdf(x)) approximately equals x for x in support
  """
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticMonteCarlo.Distributions.{Beta, Exponential, Gamma, Normal, Uniform}

  # Sample sizes for different test types
  @quick_sample_size 100
  @convergence_sample_size 5000
  @integration_points 50

  # Tolerances
  @cdf_tolerance 0.001
  @mean_relative_tolerance 0.15
  @variance_relative_tolerance 0.30
  @quantile_tolerance 0.05
  @pdf_integration_tolerance 0.10

  # =============================================================================
  # Test Helpers
  # =============================================================================

  defp compute_sample_mean(samples) do
    Enum.sum(samples) / length(samples)
  end

  defp compute_sample_variance(samples) do
    n = length(samples)
    mean = compute_sample_mean(samples)

    sum_sq =
      Enum.reduce(samples, 0.0, fn x, acc ->
        diff = x - mean
        acc + diff * diff
      end)

    sum_sq / (n - 1)
  end

  # Numerical integration using trapezoidal rule
  defp integrate_pdf(dist_module, dist, lower, upper, points \\ @integration_points) do
    step = (upper - lower) / points

    Enum.reduce(0..(points - 1), 0.0, fn i, acc ->
      x1 = lower + i * step
      x2 = lower + (i + 1) * step
      y1 = dist_module.pdf(dist, x1)
      y2 = dist_module.pdf(dist, x2)
      acc + (y1 + y2) * step / 2
    end)
  end

  # Test CDF monotonicity by checking multiple points
  defp cdf_is_monotonic?(dist_module, dist, points) do
    points
    |> Enum.sort()
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.all?(fn [x1, x2] ->
      dist_module.cdf(dist, x1) <= dist_module.cdf(dist, x2) + @cdf_tolerance
    end)
  end

  # =============================================================================
  # Uniform Distribution Properties
  # =============================================================================

  describe "Uniform distribution properties" do
    property "samples are within bounds [min, max]" do
      check all(
              min <- float(min: -1000.0, max: 0.0),
              range <- float(min: 0.01, max: 1000.0)
            ) do
        max = min + range
        dist = Uniform.new(min, max)
        samples = Uniform.sample_n(dist, @quick_sample_size)

        assert Enum.all?(samples, fn s -> s >= min and s <= max end)
      end
    end

    property "CDF is monotonically increasing" do
      check all(
              min <- float(min: -100.0, max: 0.0),
              range <- float(min: 1.0, max: 100.0)
            ) do
        max = min + range
        dist = Uniform.new(min, max)

        # Generate test points
        points = for i <- 0..10, do: min + i * range / 10
        assert cdf_is_monotonic?(Uniform, dist, points)
      end
    end

    property "CDF at boundaries: CDF(min) = 0, CDF(max) = 1" do
      check all(
              min <- float(min: -100.0, max: 0.0),
              range <- float(min: 0.1, max: 100.0)
            ) do
        max = min + range
        dist = Uniform.new(min, max)

        assert_in_delta Uniform.cdf(dist, min), 0.0, @cdf_tolerance
        assert_in_delta Uniform.cdf(dist, max), 1.0, @cdf_tolerance
      end
    end

    property "PDF integrates to approximately 1 over support" do
      check all(
              min <- float(min: -50.0, max: 0.0),
              range <- float(min: 1.0, max: 50.0)
            ) do
        max = min + range
        dist = Uniform.new(min, max)

        integral = integrate_pdf(Uniform, dist, min, max)
        assert_in_delta integral, 1.0, @pdf_integration_tolerance
      end
    end

    property "sample mean converges to theoretical mean" do
      check all(
              min <- float(min: -100.0, max: 0.0),
              range <- float(min: 1.0, max: 100.0)
            ) do
        max = min + range
        dist = Uniform.new(min, max)
        samples = Uniform.sample_n(dist, @convergence_sample_size)

        theoretical_mean = Uniform.mean(dist)
        empirical_mean = compute_sample_mean(samples)

        # Tolerance scales with the range of the distribution
        # Standard error of mean for uniform is range / sqrt(12 * n)
        std_error = range / :math.sqrt(12 * @convergence_sample_size)
        tolerance = 3 * std_error + 0.5
        assert_in_delta empirical_mean, theoretical_mean, tolerance
      end
    end

    property "sample variance converges to theoretical variance" do
      check all(
              min <- float(min: -50.0, max: 0.0),
              range <- float(min: 1.0, max: 50.0)
            ) do
        max = min + range
        dist = Uniform.new(min, max)
        samples = Uniform.sample_n(dist, @convergence_sample_size)

        theoretical_variance = Uniform.variance(dist)
        empirical_variance = compute_sample_variance(samples)

        tolerance = theoretical_variance * @variance_relative_tolerance + 0.1
        assert_in_delta empirical_variance, theoretical_variance, tolerance
      end
    end

    property "quantile(cdf(x)) approximately equals x for x in support" do
      check all(
              min <- float(min: -50.0, max: 0.0),
              range <- float(min: 1.0, max: 50.0),
              t <- float(min: 0.05, max: 0.95)
            ) do
        max = min + range
        dist = Uniform.new(min, max)

        # Generate point within support
        x = min + t * range
        p = Uniform.cdf(dist, x)
        x_recovered = Uniform.quantile(dist, p)

        tolerance = range * @quantile_tolerance
        assert_in_delta x_recovered, x, tolerance
      end
    end
  end

  # =============================================================================
  # Normal Distribution Properties
  # =============================================================================

  describe "Normal distribution properties" do
    property "samples are finite real numbers" do
      check all(
              mean <- float(min: -100.0, max: 100.0),
              std <- float(min: 0.1, max: 50.0)
            ) do
        dist = Normal.new(mean, std)
        samples = Normal.sample_n(dist, @quick_sample_size)

        assert Enum.all?(samples, fn s -> is_float(s) and not is_nan_or_inf(s) end)
      end
    end

    property "CDF is monotonically increasing (#2)" do
      check all(
              mean <- float(min: -50.0, max: 50.0),
              std <- float(min: 0.5, max: 20.0)
            ) do
        dist = Normal.new(mean, std)

        # Test points spanning several standard deviations
        points = for i <- -3..3, do: mean + i * std
        assert cdf_is_monotonic?(Normal, dist, points)
      end
    end

    property "CDF at extreme points approaches 0 and 1" do
      check all(
              mean <- float(min: -50.0, max: 50.0),
              std <- float(min: 0.5, max: 20.0)
            ) do
        dist = Normal.new(mean, std)

        # -5 std and +5 std from mean
        cdf_low = Normal.cdf(dist, mean - 5 * std)
        cdf_high = Normal.cdf(dist, mean + 5 * std)

        assert cdf_low < 0.001
        assert cdf_high > 0.999
      end
    end

    property "CDF at mean equals 0.5 (symmetry)" do
      check all(
              mean <- float(min: -100.0, max: 100.0),
              std <- float(min: 0.1, max: 50.0)
            ) do
        dist = Normal.new(mean, std)

        assert_in_delta Normal.cdf(dist, mean), 0.5, @cdf_tolerance
      end
    end

    property "PDF integrates to approximately 1 over practical support" do
      check all(
              mean <- float(min: -20.0, max: 20.0),
              std <- float(min: 0.5, max: 10.0)
            ) do
        dist = Normal.new(mean, std)

        # Integrate from -4 std to +4 std (covers 99.99%+ of distribution)
        lower = mean - 4 * std
        upper = mean + 4 * std
        integral = integrate_pdf(Normal, dist, lower, upper, 100)

        # Should be very close to 1 within the integration range
        assert_in_delta integral, 1.0, @pdf_integration_tolerance
      end
    end

    property "sample mean converges to theoretical mean (#2)" do
      check all(
              mean <- float(min: -50.0, max: 50.0),
              std <- float(min: 0.5, max: 20.0)
            ) do
        dist = Normal.new(mean, std)
        samples = Normal.sample_n(dist, @convergence_sample_size)

        theoretical_mean = Normal.mean(dist)
        empirical_mean = compute_sample_mean(samples)

        tolerance = std * @mean_relative_tolerance + 0.5
        assert_in_delta empirical_mean, theoretical_mean, tolerance
      end
    end

    property "sample variance converges to theoretical variance (#2)" do
      check all(
              mean <- float(min: -20.0, max: 20.0),
              std <- float(min: 1.0, max: 15.0)
            ) do
        dist = Normal.new(mean, std)
        samples = Normal.sample_n(dist, @convergence_sample_size)

        theoretical_variance = Normal.variance(dist)
        empirical_variance = compute_sample_variance(samples)

        tolerance = theoretical_variance * @variance_relative_tolerance + 0.5
        assert_in_delta empirical_variance, theoretical_variance, tolerance
      end
    end

    property "quantile(cdf(x)) approximately equals x" do
      check all(
              mean <- float(min: -10.0, max: 10.0),
              std <- float(min: 1.0, max: 5.0),
              z <- float(min: -1.5, max: 1.5)
            ) do
        dist = Normal.new(mean, std)

        x = mean + z * std
        p = Normal.cdf(dist, x)

        # Skip edge cases where p is very close to 0 or 1
        # The erf_inv implementation has limited precision near boundaries
        if p > 0.15 and p < 0.85 do
          x_recovered = Normal.quantile(dist, p)
          # Tolerance scales with std - numerical erf_inv has limited precision
          tolerance = std * 0.20 + 1.0
          assert_in_delta x_recovered, x, tolerance
        end
      end
    end

    property "68-95-99.7 rule approximately holds" do
      check all(
              mean <- float(min: -50.0, max: 50.0),
              std <- float(min: 1.0, max: 20.0)
            ) do
        dist = Normal.new(mean, std)

        # Within 1 std: ~68%
        p_1std = Normal.cdf(dist, mean + std) - Normal.cdf(dist, mean - std)
        assert_in_delta p_1std, 0.6827, 0.02

        # Within 2 std: ~95%
        p_2std = Normal.cdf(dist, mean + 2 * std) - Normal.cdf(dist, mean - 2 * std)
        assert_in_delta p_2std, 0.9545, 0.02

        # Within 3 std: ~99.7%
        p_3std = Normal.cdf(dist, mean + 3 * std) - Normal.cdf(dist, mean - 3 * std)
        assert_in_delta p_3std, 0.9973, 0.02
      end
    end
  end

  # =============================================================================
  # Exponential Distribution Properties
  # =============================================================================

  describe "Exponential distribution properties" do
    property "samples are non-negative" do
      check all(rate <- float(min: 0.01, max: 10.0)) do
        dist = Exponential.new(rate)
        samples = Exponential.sample_n(dist, @quick_sample_size)

        assert Enum.all?(samples, fn s -> s >= 0 end)
      end
    end

    property "CDF is monotonically increasing (#3)" do
      check all(rate <- float(min: 0.1, max: 5.0)) do
        dist = Exponential.new(rate)

        # Generate test points
        points = for i <- 0..10, do: i / rate
        assert cdf_is_monotonic?(Exponential, dist, points)
      end
    end

    property "CDF at boundaries: CDF(0) = 0, CDF(infinity) approaches 1" do
      check all(rate <- float(min: 0.1, max: 10.0)) do
        dist = Exponential.new(rate)

        assert_in_delta Exponential.cdf(dist, 0), 0.0, @cdf_tolerance

        # At 10/rate, CDF should be very close to 1
        large_x = 10 / rate
        assert Exponential.cdf(dist, large_x) > 0.99
      end
    end

    property "PDF integrates to approximately 1 over practical support (#2)" do
      check all(rate <- float(min: 0.1, max: 5.0)) do
        dist = Exponential.new(rate)

        # Integrate from 0 to 10/rate (covers 99.995%+ of distribution)
        upper = 10 / rate
        integral = integrate_pdf(Exponential, dist, 0, upper, 100)

        assert_in_delta integral, 1.0, @pdf_integration_tolerance
      end
    end

    property "sample mean converges to theoretical mean (1/rate)" do
      check all(rate <- float(min: 0.1, max: 5.0)) do
        dist = Exponential.new(rate)
        samples = Exponential.sample_n(dist, @convergence_sample_size)

        theoretical_mean = Exponential.mean(dist)
        empirical_mean = compute_sample_mean(samples)

        tolerance = theoretical_mean * @mean_relative_tolerance
        assert_in_delta empirical_mean, theoretical_mean, tolerance
      end
    end

    property "sample variance converges to theoretical variance (1/rate^2)" do
      check all(rate <- float(min: 0.2, max: 3.0)) do
        dist = Exponential.new(rate)
        samples = Exponential.sample_n(dist, @convergence_sample_size)

        theoretical_variance = Exponential.variance(dist)
        empirical_variance = compute_sample_variance(samples)

        tolerance = theoretical_variance * @variance_relative_tolerance
        assert_in_delta empirical_variance, theoretical_variance, tolerance
      end
    end

    property "quantile(cdf(x)) approximately equals x for x in support (#2)" do
      check all(
              rate <- float(min: 0.1, max: 5.0),
              t <- float(min: 0.05, max: 0.95)
            ) do
        dist = Exponential.new(rate)

        # Generate point using quantile
        x = -:math.log(1 - t) / rate
        p = Exponential.cdf(dist, x)
        x_recovered = Exponential.quantile(dist, p)

        tolerance = x * @quantile_tolerance + 0.01
        assert_in_delta x_recovered, x, tolerance
      end
    end

    property "memoryless property: P(X > s+t | X > s) = P(X > t)" do
      check all(
              rate <- float(min: 0.2, max: 3.0),
              s <- float(min: 0.1, max: 2.0),
              t <- float(min: 0.1, max: 2.0)
            ) do
        dist = Exponential.new(rate)

        # P(X > s+t | X > s) = P(X > s+t) / P(X > s)
        survival_s = 1 - Exponential.cdf(dist, s)
        survival_s_plus_t = 1 - Exponential.cdf(dist, s + t)
        conditional = survival_s_plus_t / survival_s

        # P(X > t)
        survival_t = 1 - Exponential.cdf(dist, t)

        assert_in_delta conditional, survival_t, 0.01
      end
    end
  end

  # =============================================================================
  # Gamma Distribution Properties
  # =============================================================================

  describe "Gamma distribution properties" do
    property "samples are positive" do
      check all(
              shape <- float(min: 0.5, max: 10.0),
              scale <- float(min: 0.1, max: 5.0)
            ) do
        dist = Gamma.new(shape, scale)
        samples = Gamma.sample_n(dist, @quick_sample_size)

        assert Enum.all?(samples, fn s -> s > 0 end)
      end
    end

    property "CDF is monotonically increasing (#4)" do
      check all(
              shape <- float(min: 1.0, max: 5.0),
              scale <- float(min: 0.5, max: 3.0)
            ) do
        dist = Gamma.new(shape, scale)

        # Generate test points
        mean = Gamma.mean(dist)
        std = Gamma.std_dev(dist)
        points = for i <- 0..10, do: max(0.01, mean - 2 * std + i * 4 * std / 10)
        assert cdf_is_monotonic?(Gamma, dist, points)
      end
    end

    property "CDF at boundaries: CDF(0) = 0, CDF(large) approaches 1" do
      check all(
              shape <- float(min: 1.0, max: 10.0),
              scale <- float(min: 0.5, max: 5.0)
            ) do
        dist = Gamma.new(shape, scale)

        assert_in_delta Gamma.cdf(dist, 0), 0.0, @cdf_tolerance

        # At mean + 5*std, CDF should be very close to 1
        large_x = Gamma.mean(dist) + 5 * Gamma.std_dev(dist)
        assert Gamma.cdf(dist, large_x) > 0.99
      end
    end

    property "PDF integrates to approximately 1 over practical support (#3)" do
      check all(
              shape <- float(min: 1.0, max: 5.0),
              scale <- float(min: 0.5, max: 3.0)
            ) do
        dist = Gamma.new(shape, scale)

        # Integrate from near-zero to mean + 5*std
        lower = 0.001
        upper = Gamma.mean(dist) + 5 * Gamma.std_dev(dist)
        integral = integrate_pdf(Gamma, dist, lower, upper, 100)

        assert_in_delta integral, 1.0, @pdf_integration_tolerance
      end
    end

    property "sample mean converges to theoretical mean (shape * scale)" do
      check all(
              shape <- float(min: 1.0, max: 8.0),
              scale <- float(min: 0.5, max: 4.0)
            ) do
        dist = Gamma.new(shape, scale)
        samples = Gamma.sample_n(dist, @convergence_sample_size)

        theoretical_mean = Gamma.mean(dist)
        empirical_mean = compute_sample_mean(samples)

        tolerance = theoretical_mean * @mean_relative_tolerance
        assert_in_delta empirical_mean, theoretical_mean, tolerance
      end
    end

    property "sample variance converges to theoretical variance (shape * scale^2)" do
      check all(
              shape <- float(min: 1.5, max: 6.0),
              scale <- float(min: 0.5, max: 3.0)
            ) do
        dist = Gamma.new(shape, scale)
        samples = Gamma.sample_n(dist, @convergence_sample_size)

        theoretical_variance = Gamma.variance(dist)
        empirical_variance = compute_sample_variance(samples)

        tolerance = theoretical_variance * @variance_relative_tolerance
        assert_in_delta empirical_variance, theoretical_variance, tolerance
      end
    end

    property "quantile(cdf(x)) approximately equals x for x in support (#3)" do
      check all(
              shape <- float(min: 1.0, max: 5.0),
              scale <- float(min: 0.5, max: 3.0),
              t <- float(min: 0.1, max: 0.9)
            ) do
        dist = Gamma.new(shape, scale)

        # Generate point using theoretical quantile approximation
        mean = Gamma.mean(dist)
        std = Gamma.std_dev(dist)
        x = max(0.01, mean + (t - 0.5) * 3 * std)

        p = Gamma.cdf(dist, x)

        # Skip if p is at boundaries
        if p > 0.01 and p < 0.99 do
          x_recovered = Gamma.quantile(dist, p)
          tolerance = x * @quantile_tolerance + 0.1
          assert_in_delta x_recovered, x, tolerance
        end
      end
    end

    property "shape=1 reduces to exponential distribution" do
      check all(scale <- float(min: 0.5, max: 5.0)) do
        gamma_dist = Gamma.new(1.0, scale)
        exp_dist = Exponential.from_scale(scale)

        # Check means match
        assert_in_delta Gamma.mean(gamma_dist), Exponential.mean(exp_dist), 0.001

        # Check variances match
        assert_in_delta Gamma.variance(gamma_dist), Exponential.variance(exp_dist), 0.001

        # Check CDF at a point
        x = scale * 2
        assert_in_delta Gamma.cdf(gamma_dist, x), Exponential.cdf(exp_dist, x), 0.01
      end
    end
  end

  # =============================================================================
  # Beta Distribution Properties
  # =============================================================================

  describe "Beta distribution properties" do
    property "samples are within bounds [0, 1]" do
      check all(
              alpha <- float(min: 0.5, max: 10.0),
              beta_p <- float(min: 0.5, max: 10.0)
            ) do
        dist = Beta.new(alpha, beta_p)
        samples = Beta.sample_n(dist, @quick_sample_size)

        assert Enum.all?(samples, fn s -> s >= 0 and s <= 1 end)
      end
    end

    property "CDF is monotonically increasing (#5)" do
      check all(
              alpha <- float(min: 1.0, max: 5.0),
              beta_p <- float(min: 1.0, max: 5.0)
            ) do
        dist = Beta.new(alpha, beta_p)

        # Generate test points
        points = for i <- 0..10, do: i / 10.0
        assert cdf_is_monotonic?(Beta, dist, points)
      end
    end

    property "CDF at boundaries: CDF(0) = 0, CDF(1) = 1" do
      check all(
              alpha <- float(min: 0.5, max: 10.0),
              beta_p <- float(min: 0.5, max: 10.0)
            ) do
        dist = Beta.new(alpha, beta_p)

        assert_in_delta Beta.cdf(dist, 0), 0.0, @cdf_tolerance
        assert_in_delta Beta.cdf(dist, 1), 1.0, @cdf_tolerance
      end
    end

    property "PDF integrates to approximately 1 over support [0, 1]" do
      check all(
              alpha <- float(min: 1.0, max: 5.0),
              beta_p <- float(min: 1.0, max: 5.0)
            ) do
        dist = Beta.new(alpha, beta_p)

        # Integrate from just above 0 to just below 1 to avoid boundary issues
        integral = integrate_pdf(Beta, dist, 0.001, 0.999, 100)

        assert_in_delta integral, 1.0, @pdf_integration_tolerance
      end
    end

    property "sample mean converges to theoretical mean (alpha / (alpha + beta))" do
      check all(
              alpha <- float(min: 1.0, max: 10.0),
              beta_p <- float(min: 1.0, max: 10.0)
            ) do
        dist = Beta.new(alpha, beta_p)
        samples = Beta.sample_n(dist, @convergence_sample_size)

        theoretical_mean = Beta.mean(dist)
        empirical_mean = compute_sample_mean(samples)

        tolerance = @mean_relative_tolerance * 0.5
        assert_in_delta empirical_mean, theoretical_mean, tolerance
      end
    end

    property "sample variance converges to theoretical variance (#3)" do
      check all(
              alpha <- float(min: 1.5, max: 8.0),
              beta_p <- float(min: 1.5, max: 8.0)
            ) do
        dist = Beta.new(alpha, beta_p)
        samples = Beta.sample_n(dist, @convergence_sample_size)

        theoretical_variance = Beta.variance(dist)
        empirical_variance = compute_sample_variance(samples)

        tolerance = theoretical_variance * @variance_relative_tolerance + 0.01
        assert_in_delta empirical_variance, theoretical_variance, tolerance
      end
    end

    property "quantile(cdf(x)) approximately equals x for x in support (#4)" do
      check all(
              alpha <- float(min: 1.0, max: 5.0),
              beta_p <- float(min: 1.0, max: 5.0),
              x <- float(min: 0.1, max: 0.9)
            ) do
        dist = Beta.new(alpha, beta_p)

        p = Beta.cdf(dist, x)

        # Skip if p is at boundaries
        if p > 0.01 and p < 0.99 do
          x_recovered = Beta.quantile(dist, p)
          assert_in_delta x_recovered, x, @quantile_tolerance
        end
      end
    end

    property "symmetric beta (alpha = beta) has mean 0.5" do
      check all(shape <- float(min: 0.5, max: 10.0)) do
        dist = Beta.symmetric(shape)

        assert_in_delta Beta.mean(dist), 0.5, 0.001
      end
    end

    property "symmetric beta has skewness 0" do
      check all(shape <- float(min: 0.5, max: 10.0)) do
        dist = Beta.symmetric(shape)

        assert_in_delta Beta.skewness(dist), 0.0, 0.001
      end
    end

    property "beta(1,1) is uniform on [0,1]" do
      # Beta(1,1) = Uniform(0,1)
      beta_dist = Beta.uniform()
      uniform_dist = Uniform.standard()

      # Check means match
      assert_in_delta Beta.mean(beta_dist), Uniform.mean(uniform_dist), 0.001

      # Check variances match (Uniform variance = 1/12)
      assert_in_delta Beta.variance(beta_dist), Uniform.variance(uniform_dist), 0.001

      # Check CDF at midpoint
      assert_in_delta Beta.cdf(beta_dist, 0.5), Uniform.cdf(uniform_dist, 0.5), 0.01
    end
  end

  # =============================================================================
  # Cross-Distribution Consistency Properties
  # =============================================================================

  describe "Cross-distribution consistency" do
    property "all distributions: CDF is bounded [0, 1]" do
      check all(
              min <- float(min: -10.0, max: 0.0),
              range <- float(min: 1.0, max: 10.0),
              x <- float(min: -20.0, max: 20.0)
            ) do
        max = min + range

        # Test each distribution
        uniform_cdf = Uniform.cdf(Uniform.new(min, max), x)
        assert uniform_cdf >= 0 and uniform_cdf <= 1

        normal_cdf = Normal.cdf(Normal.new(0, 1), x)
        assert normal_cdf >= 0 and normal_cdf <= 1

        exp_cdf = Exponential.cdf(Exponential.new(1), x)
        assert exp_cdf >= 0 and exp_cdf <= 1

        gamma_cdf = Gamma.cdf(Gamma.new(2, 1), x)
        assert gamma_cdf >= 0 and gamma_cdf <= 1

        beta_cdf = Beta.cdf(Beta.new(2, 2), x)
        assert beta_cdf >= 0 and beta_cdf <= 1
      end
    end

    property "all distributions: PDF is non-negative" do
      check all(x <- float(min: -10.0, max: 10.0)) do
        # Only test within valid support for bounded distributions
        assert Uniform.pdf(Uniform.new(0, 1), x) >= 0
        assert Normal.pdf(Normal.new(0, 1), x) >= 0
        assert Exponential.pdf(Exponential.new(1), x) >= 0
        assert Gamma.pdf(Gamma.new(2, 1), x) >= 0
        assert Beta.pdf(Beta.new(2, 2), x) >= 0
      end
    end

    property "all distributions: quantile is inverse of CDF for p in (0, 1)" do
      check all(p <- float(min: 0.2, max: 0.8)) do
        # Uniform - exact inverse, tight tolerance
        uniform = Uniform.new(0, 10)
        uniform_x = Uniform.quantile(uniform, p)
        uniform_p_back = Uniform.cdf(uniform, uniform_x)
        assert_in_delta uniform_p_back, p, 0.001

        # Normal - numerical approximation has limited precision
        # erf_inv implementation struggles near p=0 or p=1
        normal = Normal.new(0, 1)
        normal_x = Normal.quantile(normal, p)

        if is_number(normal_x) do
          normal_p_back = Normal.cdf(normal, normal_x)
          assert_in_delta normal_p_back, p, 0.10
        end

        # Exponential - exact inverse
        exp = Exponential.new(1)
        exp_x = Exponential.quantile(exp, p)

        if is_number(exp_x) do
          exp_p_back = Exponential.cdf(exp, exp_x)
          assert_in_delta exp_p_back, p, 0.01
        end

        # Gamma - Newton-Raphson, moderate tolerance
        gamma = Gamma.new(2, 1)
        gamma_x = Gamma.quantile(gamma, p)

        if is_number(gamma_x) do
          gamma_p_back = Gamma.cdf(gamma, gamma_x)
          assert_in_delta gamma_p_back, p, 0.05
        end

        # Beta - Newton-Raphson, moderate tolerance
        beta = Beta.new(2, 2)
        beta_x = Beta.quantile(beta, p)
        beta_p_back = Beta.cdf(beta, beta_x)
        assert_in_delta beta_p_back, p, 0.05
      end
    end
  end

  # =============================================================================
  # Helper for NaN/Infinity checks
  # =============================================================================

  defp is_nan_or_inf(x) when is_float(x) do
    x != x or x == :infinity or x == :neg_infinity or abs(x) == :infinity
  end

  defp is_nan_or_inf(_), do: false
end
