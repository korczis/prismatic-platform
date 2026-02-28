defmodule PrismaticMonteCarlo.DistributionsTest do
  @moduledoc """
  Comprehensive hierarchical test suite for all probability distributions.

  ## Test Hierarchy (via naming convention)

  ```
  Distributions
  ├── Continuous Distributions
  │   ├── Bounded: Uniform, Beta, Triangular
  │   ├── Unbounded Symmetric: Normal, Student's t, Cauchy
  │   └── Unbounded Positive: Exponential, Log-Normal, Weibull, Pareto, Chi-Squared
  └── Discrete Distributions: Poisson, Bernoulli
  ```

  Each distribution is tested for:
  - Range validity (samples within expected bounds)
  - Statistical properties (mean, variance approximation)
  - Parameter sensitivity
  - Edge cases and boundary conditions
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticMonteCarlo, as: MC

  @sample_size 10_000
  # 15% tolerance for statistical tests
  @tolerance 0.15

  # ===========================================================================
  # Continuous Bounded: Uniform Distribution
  # ===========================================================================

  describe "Uniform Distribution (Continuous/Bounded)" do
    test "samples within [min, max] range" do
      samples = MC.sample_n(:uniform, @sample_size, min: 10, max: 20)
      assert Enum.all?(samples, fn x -> x >= 10 and x <= 20 end)
    end

    test "mean approximately (min + max) / 2" do
      samples = MC.sample_n(:uniform, @sample_size, min: 0, max: 100)
      mean = Enum.sum(samples) / length(samples)
      assert_in_delta mean, 50, 50 * @tolerance
    end

    test "variance approximately (max - min)^2 / 12" do
      samples = MC.sample_n(:uniform, @sample_size, min: 0, max: 12)
      var = variance(samples)
      # 12
      expected_variance = 144 / 12
      assert_in_delta var, expected_variance, expected_variance * @tolerance
    end

    property "uniform respects bounds for any valid range" do
      check all(
              min <- StreamData.float(min: -1000, max: 1000),
              spread <- StreamData.float(min: 0.1, max: 100)
            ) do
        max = min + spread
        sample = MC.sample(:uniform, min: min, max: max)
        assert sample >= min and sample <= max
      end
    end
  end

  # ===========================================================================
  # Continuous Bounded: Beta Distribution
  # ===========================================================================

  describe "Beta Distribution (Continuous/Bounded)" do
    test "samples within [0, 1] range" do
      samples = MC.sample_n(:beta, @sample_size, alpha: 2, beta: 5)
      assert Enum.all?(samples, fn x -> x >= 0 and x <= 1 end)
    end

    test "mean approximately alpha / (alpha + beta)" do
      alpha = 2.0
      beta_param = 5.0
      expected_mean = alpha / (alpha + beta_param)
      samples = MC.sample_n(:beta, @sample_size, alpha: alpha, beta: beta_param)
      mean = Enum.sum(samples) / length(samples)
      assert_in_delta mean, expected_mean, expected_mean * @tolerance
    end

    test "symmetric beta (alpha = beta) has mean 0.5" do
      samples = MC.sample_n(:beta, @sample_size, alpha: 3, beta: 3)
      mean = Enum.sum(samples) / length(samples)
      assert_in_delta mean, 0.5, 0.5 * @tolerance
    end

    property "beta always in [0, 1] for any positive alpha, beta" do
      check all(
              alpha <- StreamData.float(min: 0.5, max: 10),
              beta_param <- StreamData.float(min: 0.5, max: 10)
            ) do
        sample = MC.sample(:beta, alpha: alpha, beta: beta_param)
        assert sample >= 0 and sample <= 1
      end
    end
  end

  # ===========================================================================
  # Continuous Bounded: Triangular Distribution
  # ===========================================================================

  describe "Triangular Distribution (Continuous/Bounded)" do
    test "samples within [min, max] range" do
      samples = MC.sample_n(:triangular, @sample_size, min: 0, mode: 50, max: 100)
      assert Enum.all?(samples, fn x -> x >= 0 and x <= 100 end)
    end

    test "mean approximately (min + mode + max) / 3" do
      a = 0.0
      c = 50.0
      b = 100.0
      expected_mean = (a + b + c) / 3
      samples = MC.sample_n(:triangular, @sample_size, min: a, mode: c, max: b)
      mean = Enum.sum(samples) / length(samples)
      assert_in_delta mean, expected_mean, expected_mean * @tolerance
    end

    test "mode at center produces symmetric-ish distribution" do
      samples = MC.sample_n(:triangular, @sample_size, min: 0, mode: 50, max: 100)
      mean = Enum.sum(samples) / length(samples)
      median = Enum.sort(samples) |> Enum.at(div(@sample_size, 2))
      # Mean and median should be close
      assert_in_delta mean, median, 10
    end

    property "triangular respects bounds" do
      check all(
              min <- StreamData.float(min: 0, max: 100),
              spread1 <- StreamData.float(min: 0.1, max: 50),
              spread2 <- StreamData.float(min: 0.1, max: 50)
            ) do
        mode = min + spread1
        max = mode + spread2
        sample = MC.sample(:triangular, min: min, mode: mode, max: max)
        assert sample >= min and sample <= max
      end
    end
  end

  # ===========================================================================
  # Continuous Unbounded Symmetric: Normal Distribution
  # ===========================================================================

  describe "Normal Distribution (Continuous/Unbounded/Symmetric)" do
    test "mean approximately equals specified mean" do
      samples = MC.sample_n(:normal, @sample_size, mean: 100, std: 15)
      mean = Enum.sum(samples) / length(samples)
      assert_in_delta mean, 100, 100 * @tolerance
    end

    test "std dev approximately equals specified std" do
      samples = MC.sample_n(:normal, @sample_size, mean: 0, std: 10)
      var = variance(samples)
      std_dev = :math.sqrt(var)
      assert_in_delta std_dev, 10, 10 * @tolerance
    end

    test "approximately 68% within 1 std dev (empirical rule)" do
      samples = MC.sample_n(:normal, @sample_size, mean: 100, std: 15)
      within_1_std = Enum.count(samples, fn x -> x >= 85 and x <= 115 end)
      proportion = within_1_std / @sample_size
      assert_in_delta proportion, 0.68, 0.05
    end

    property "normal is symmetric around mean" do
      check all(
              mean <- StreamData.float(min: -100, max: 100),
              std <- StreamData.float(min: 0.1, max: 50)
            ) do
        samples = MC.sample_n(:normal, 1000, mean: mean, std: std)
        sample_mean = Enum.sum(samples) / length(samples)
        # Mean should be close to specified mean
        assert abs(sample_mean - mean) < std * 0.3
      end
    end
  end

  # ===========================================================================
  # Continuous Unbounded Symmetric: Student's t Distribution
  # ===========================================================================

  describe "Student's t Distribution (Continuous/Unbounded/Symmetric)" do
    test "mean approximately 0 for df > 1" do
      samples = MC.sample_n(:students_t, @sample_size, df: 5)
      mean = Enum.sum(samples) / length(samples)
      assert_in_delta mean, 0, 0.2
    end

    test "heavier tails than normal (more extreme values)" do
      normal_samples = MC.sample_n(:normal, @sample_size, mean: 0, std: 1)
      t_samples = MC.sample_n(:students_t, @sample_size, df: 3)

      normal_extremes = Enum.count(normal_samples, fn x -> abs(x) > 3 end)
      t_extremes = Enum.count(t_samples, fn x -> abs(x) > 3 end)

      # t distribution should have more extreme values
      assert t_extremes > normal_extremes
    end

    test "converges to normal as df increases" do
      low_df_samples = MC.sample_n(:students_t, @sample_size, df: 3)
      high_df_samples = MC.sample_n(:students_t, @sample_size, df: 100)

      # Higher df should have variance closer to 1 (like standard normal)
      low_var = variance(low_df_samples)
      high_var = variance(high_df_samples)

      assert high_var < low_var
      assert_in_delta high_var, 1.0, 0.2
    end
  end

  # ===========================================================================
  # Continuous Unbounded Symmetric: Cauchy Distribution
  # ===========================================================================

  describe "Cauchy Distribution (Continuous/Unbounded/Symmetric)" do
    test "median approximately equals location parameter" do
      samples = MC.sample_n(:cauchy, @sample_size, location: 10, scale: 1)
      median = Enum.sort(samples) |> Enum.at(div(@sample_size, 2))
      assert_in_delta median, 10, 2
    end

    test "extremely heavy tails (many extreme values)" do
      samples = MC.sample_n(:cauchy, @sample_size, location: 0, scale: 1)
      extreme_count = Enum.count(samples, fn x -> abs(x) > 10 end)
      # Cauchy has much heavier tails than normal
      assert extreme_count > 100
    end

    test "scale parameter affects spread" do
      narrow = MC.sample_n(:cauchy, @sample_size, location: 0, scale: 1)
      wide = MC.sample_n(:cauchy, @sample_size, location: 0, scale: 5)

      # Use interquartile range since variance is undefined
      narrow_iqr = iqr(narrow)
      wide_iqr = iqr(wide)

      assert wide_iqr > narrow_iqr * 2
    end
  end

  # ===========================================================================
  # Continuous Unbounded Positive: Exponential Distribution
  # ===========================================================================

  describe "Exponential Distribution (Continuous/Unbounded/Positive)" do
    test "all samples are positive" do
      samples = MC.sample_n(:exponential, @sample_size, lambda: 2)
      assert Enum.all?(samples, fn x -> x >= 0 end)
    end

    test "mean approximately 1/lambda" do
      lambda = 2.0
      expected_mean = 1 / lambda
      samples = MC.sample_n(:exponential, @sample_size, lambda: lambda)
      mean = Enum.sum(samples) / length(samples)
      assert_in_delta mean, expected_mean, expected_mean * @tolerance
    end

    test "memoryless property - conditional distribution same as original" do
      samples = MC.sample_n(:exponential, @sample_size, lambda: 1)
      threshold = 0.5
      conditional = samples |> Enum.filter(&(&1 > threshold)) |> Enum.map(&(&1 - threshold))

      # Mean of conditional should approximately equal mean of original
      if length(conditional) > 100 do
        orig_mean = Enum.sum(samples) / length(samples)
        cond_mean = Enum.sum(conditional) / length(conditional)
        assert_in_delta cond_mean, orig_mean, orig_mean * 0.3
      end
    end
  end

  # ===========================================================================
  # Continuous Unbounded Positive: Log-Normal Distribution
  # ===========================================================================

  describe "Log-Normal Distribution (Continuous/Unbounded/Positive)" do
    test "all samples are positive" do
      samples = MC.sample_n(:log_normal, @sample_size, mu: 0, sigma: 1)
      assert Enum.all?(samples, fn x -> x > 0 end)
    end

    test "median approximately exp(mu)" do
      mu = 1.0
      samples = MC.sample_n(:log_normal, @sample_size, mu: mu, sigma: 0.5)
      median = Enum.sort(samples) |> Enum.at(div(@sample_size, 2))
      expected_median = :math.exp(mu)
      assert_in_delta median, expected_median, expected_median * @tolerance
    end

    test "log of samples is normally distributed" do
      samples = MC.sample_n(:log_normal, @sample_size, mu: 2, sigma: 0.5)
      log_samples = Enum.map(samples, &:math.log/1)

      mean = Enum.sum(log_samples) / length(log_samples)
      assert_in_delta mean, 2, 2 * @tolerance
    end
  end

  # ===========================================================================
  # Continuous Unbounded Positive: Weibull Distribution
  # ===========================================================================

  describe "Weibull Distribution (Continuous/Unbounded/Positive)" do
    test "all samples are positive" do
      samples = MC.sample_n(:weibull, @sample_size, shape: 2, scale: 1)
      assert Enum.all?(samples, fn x -> x > 0 end)
    end

    test "shape = 1 equals exponential distribution" do
      weibull_samples = MC.sample_n(:weibull, @sample_size, shape: 1, scale: 2)
      exp_samples = MC.sample_n(:exponential, @sample_size, lambda: 0.5)

      # Means should be similar (both should be ~2)
      weibull_mean = Enum.sum(weibull_samples) / length(weibull_samples)
      exp_mean = Enum.sum(exp_samples) / length(exp_samples)
      assert_in_delta weibull_mean, exp_mean, exp_mean * 0.2
    end

    test "scale parameter shifts distribution" do
      scale1 = MC.sample_n(:weibull, @sample_size, shape: 2, scale: 1)
      scale5 = MC.sample_n(:weibull, @sample_size, shape: 2, scale: 5)

      mean1 = Enum.sum(scale1) / length(scale1)
      mean5 = Enum.sum(scale5) / length(scale5)

      assert mean5 > mean1 * 3
    end
  end

  # ===========================================================================
  # Continuous Unbounded Positive: Pareto Distribution
  # ===========================================================================

  describe "Pareto Distribution (Continuous/Unbounded/Positive)" do
    test "all samples are >= x_min" do
      x_min = 10.0
      samples = MC.sample_n(:pareto, @sample_size, alpha: 2, x_min: x_min)
      assert Enum.all?(samples, fn x -> x >= x_min end)
    end

    test "mean approximately x_min * alpha / (alpha - 1) for alpha > 1" do
      alpha = 3.0
      x_min = 1.0
      expected_mean = x_min * alpha / (alpha - 1)
      samples = MC.sample_n(:pareto, @sample_size, alpha: alpha, x_min: x_min)
      mean = Enum.sum(samples) / length(samples)
      assert_in_delta mean, expected_mean, expected_mean * @tolerance
    end

    test "heavy tailed - few extreme values dominate" do
      samples = MC.sample_n(:pareto, @sample_size, alpha: 1.5, x_min: 1)
      max_val = Enum.max(samples)
      mean = Enum.sum(samples) / length(samples)
      # Max should be much larger than mean
      assert max_val > mean * 5
    end
  end

  # ===========================================================================
  # Continuous Unbounded Positive: Chi-Squared Distribution
  # ===========================================================================

  describe "Chi-Squared Distribution (Continuous/Unbounded/Positive)" do
    test "all samples are positive" do
      samples = MC.sample_n(:chi_squared, @sample_size, df: 5)
      assert Enum.all?(samples, fn x -> x > 0 end)
    end

    test "mean approximately equals df" do
      df = 10.0
      samples = MC.sample_n(:chi_squared, @sample_size, df: df)
      mean = Enum.sum(samples) / length(samples)
      assert_in_delta mean, df, df * @tolerance
    end

    test "variance approximately 2 * df" do
      df = 5.0
      samples = MC.sample_n(:chi_squared, @sample_size, df: df)
      var = variance(samples)
      assert_in_delta var, 2 * df, 2 * df * @tolerance
    end
  end

  # ===========================================================================
  # Discrete: Poisson Distribution
  # ===========================================================================

  describe "Poisson Distribution (Discrete)" do
    test "all samples are non-negative integers" do
      samples = MC.sample_n(:poisson, @sample_size, lambda: 5)
      assert Enum.all?(samples, fn x -> x >= 0 and x == trunc(x) end)
    end

    test "mean approximately equals lambda" do
      lambda = 7.0
      samples = MC.sample_n(:poisson, @sample_size, lambda: lambda)
      mean = Enum.sum(samples) / length(samples)
      assert_in_delta mean, lambda, lambda * @tolerance
    end

    test "variance approximately equals lambda" do
      lambda = 5.0
      samples = MC.sample_n(:poisson, @sample_size, lambda: lambda)
      var = variance(samples)
      assert_in_delta var, lambda, lambda * @tolerance
    end

    property "poisson is always non-negative" do
      check all(lambda <- StreamData.float(min: 0.1, max: 50)) do
        sample = MC.sample(:poisson, lambda: lambda)
        assert sample >= 0
      end
    end
  end

  # ===========================================================================
  # Discrete: Bernoulli Distribution
  # ===========================================================================

  describe "Bernoulli Distribution (Discrete)" do
    test "all samples are 0 or 1" do
      samples = MC.sample_n(:bernoulli, @sample_size, p: 0.7)
      assert Enum.all?(samples, fn x -> x == 0.0 or x == 1.0 end)
    end

    test "mean approximately equals p" do
      p = 0.3
      samples = MC.sample_n(:bernoulli, @sample_size, p: p)
      mean = Enum.sum(samples) / length(samples)
      assert_in_delta mean, p, p * @tolerance
    end

    test "p = 0 always returns 0" do
      samples = MC.sample_n(:bernoulli, 100, p: 0)
      assert Enum.all?(samples, fn x -> x == 0.0 end)
    end

    test "p = 1 always returns 1" do
      samples = MC.sample_n(:bernoulli, 100, p: 1)
      assert Enum.all?(samples, fn x -> x == 1.0 end)
    end

    property "bernoulli respects probability" do
      check all(p <- StreamData.float(min: 0.1, max: 0.9)) do
        samples = MC.sample_n(:bernoulli, 1000, p: p)
        mean = Enum.sum(samples) / length(samples)
        assert abs(mean - p) < 0.15
      end
    end
  end

  # ===========================================================================
  # Custom Distributions
  # ===========================================================================

  describe "Custom Distributions" do
    test "custom sampler function is called correctly" do
      custom_fn = fn opts ->
        base = Keyword.get(opts, :base, 0)
        base + :rand.uniform()
      end

      sample = MC.sample({:custom, custom_fn}, base: 100)
      assert sample >= 100 and sample < 101
    end

    test "custom distribution integrates with sample_n" do
      custom_fn = fn opts ->
        Keyword.get(opts, :value, 42)
      end

      samples = MC.sample_n({:custom, custom_fn}, 100, value: 99)
      assert Enum.all?(samples, fn x -> x == 99 end)
    end
  end

  # ===========================================================================
  # Cross-Distribution Comparison Tests
  # ===========================================================================

  describe "Cross-Distribution Comparisons" do
    test "exponential(lambda) equals weibull(shape=1, scale=1/lambda)" do
      lambda = 2.0
      exp_samples = MC.sample_n(:exponential, @sample_size, lambda: lambda)
      weibull_samples = MC.sample_n(:weibull, @sample_size, shape: 1, scale: 1 / lambda)

      exp_mean = Enum.sum(exp_samples) / length(exp_samples)
      weibull_mean = Enum.sum(weibull_samples) / length(weibull_samples)

      assert_in_delta exp_mean, weibull_mean, weibull_mean * 0.15
    end

    test "chi_squared(df=2) is exponential(lambda=0.5)" do
      chi2_samples = MC.sample_n(:chi_squared, @sample_size, df: 2)
      exp_samples = MC.sample_n(:exponential, @sample_size, lambda: 0.5)

      chi2_mean = Enum.sum(chi2_samples) / length(chi2_samples)
      exp_mean = Enum.sum(exp_samples) / length(exp_samples)

      # Both should have mean = 2
      assert_in_delta chi2_mean, 2, 2 * @tolerance
      assert_in_delta exp_mean, 2, 2 * @tolerance
    end

    test "students_t with high df approximates normal" do
      t_samples = MC.sample_n(:students_t, @sample_size, df: 100)
      normal_samples = MC.sample_n(:normal, @sample_size, mean: 0, std: 1)

      t_var = variance(t_samples)
      normal_var = variance(normal_samples)

      # Both variances should be close to 1
      assert_in_delta t_var, 1.0, 0.2
      assert_in_delta normal_var, 1.0, 0.2
    end
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  defp variance(samples) do
    n = length(samples)
    if n < 2, do: 0.0, else: do_variance(samples, n)
  end

  defp do_variance(samples, n) do
    mean = Enum.sum(samples) / n
    Enum.sum(Enum.map(samples, fn x -> (x - mean) * (x - mean) end)) / (n - 1)
  end

  defp iqr(samples) do
    sorted = Enum.sort(samples)
    n = length(sorted)
    q1_idx = div(n, 4)
    q3_idx = div(3 * n, 4)
    Enum.at(sorted, q3_idx) - Enum.at(sorted, q1_idx)
  end
end
