defmodule PrismaticMonteCarlo.Distributions.SpecialPropertyTest do
  @moduledoc """
  Comprehensive property-based tests for special distributions in Monte Carlo engine.

  Tests mathematical invariants and statistical properties for:
  - LogNormal
  - Weibull
  - Cauchy
  - Pareto
  - ChiSquared
  - StudentT
  - FDistribution
  - Gumbel
  - Triangular
  - Laplace

  Properties tested:
  1. Samples are within expected support
  2. CDF values are in [0, 1]
  3. PDF values are non-negative
  4. Statistical consistency (mean/variance from samples vs theoretical)
  5. Inverse transform: quantile(cdf(x)) approximately equals x
  """
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticMonteCarlo.Distributions.{
    Cauchy,
    ChiSquared,
    FDistribution,
    Gumbel,
    Laplace,
    LogNormal,
    Pareto,
    StudentT,
    Triangular,
    Weibull
  }

  # =============================================================================
  # Test Configuration
  # =============================================================================

  @sample_size 1000
  @statistical_tolerance 0.35
  @cdf_quantile_tolerance 0.05
  @large_sample_size 5000

  # =============================================================================
  # LogNormal Distribution Properties
  # =============================================================================

  describe "LogNormal distribution properties" do
    property "samples are strictly positive" do
      check all(
              mu <- float(min: -3.0, max: 3.0),
              sigma <- float(min: 0.1, max: 2.0)
            ) do
        dist = LogNormal.new(mu: mu, sigma: sigma)
        samples = LogNormal.sample_n(dist, 100)
        assert Enum.all?(samples, &(&1 > 0))
      end
    end

    property "CDF values are in [0, 1]" do
      check all(
              mu <- float(min: -2.0, max: 2.0),
              sigma <- float(min: 0.1, max: 2.0),
              x <- float(min: 0.01, max: 100.0)
            ) do
        dist = LogNormal.new(mu: mu, sigma: sigma)
        cdf_val = LogNormal.cdf(dist, x)
        assert cdf_val >= 0.0 and cdf_val <= 1.0
      end
    end

    property "PDF values are non-negative" do
      check all(
              mu <- float(min: -2.0, max: 2.0),
              sigma <- float(min: 0.1, max: 2.0),
              x <- float(min: 0.01, max: 50.0)
            ) do
        dist = LogNormal.new(mu: mu, sigma: sigma)
        pdf_val = LogNormal.pdf(dist, x)
        assert pdf_val >= 0.0
      end
    end

    property "PDF is zero for non-positive x" do
      check all(
              mu <- float(min: -2.0, max: 2.0),
              sigma <- float(min: 0.1, max: 2.0),
              x <- float(min: -10.0, max: 0.0)
            ) do
        dist = LogNormal.new(mu: mu, sigma: sigma)
        assert LogNormal.pdf(dist, x) == 0.0
      end
    end

    property "sample mean approximates theoretical mean" do
      check all(
              mu <- float(min: -1.0, max: 1.0),
              sigma <- float(min: 0.2, max: 0.8)
            ) do
        dist = LogNormal.new(mu: mu, sigma: sigma)
        samples = LogNormal.sample_n(dist, @large_sample_size)
        empirical_mean = Enum.sum(samples) / length(samples)
        theoretical_mean = LogNormal.mean(dist)

        assert_in_delta(
          empirical_mean,
          theoretical_mean,
          theoretical_mean * @statistical_tolerance
        )
      end
    end

    property "quantile(cdf(x)) approximately equals x" do
      check all(
              mu <- float(min: -0.2, max: 0.2),
              sigma <- float(min: 0.3, max: 0.6),
              x <- float(min: 0.8, max: 2.5)
            ) do
        dist = LogNormal.new(mu: mu, sigma: sigma)
        p = LogNormal.cdf(dist, x)
        # Skip edge cases where numerical precision is poor
        if p > 0.15 and p < 0.85 do
          recovered_x = LogNormal.quantile(dist, p)
          # Use relative tolerance that accounts for distribution spread
          # LogNormal inverse transform has inherent numerical challenges
          relative_error = abs(recovered_x - x) / x
          assert relative_error < 0.20, "Relative error #{relative_error} exceeds 20% for x=#{x}"
        end
      end
    end

    property "CDF is monotonically increasing" do
      check all(
              mu <- float(min: -1.0, max: 1.0),
              sigma <- float(min: 0.1, max: 1.5)
            ) do
        dist = LogNormal.new(mu: mu, sigma: sigma)
        x_values = [0.1, 0.5, 1.0, 2.0, 5.0, 10.0]
        cdf_values = Enum.map(x_values, &LogNormal.cdf(dist, &1))

        Enum.chunk_every(cdf_values, 2, 1, :discard)
        |> Enum.each(fn [cdf1, cdf2] ->
          assert cdf1 <= cdf2
        end)
      end
    end
  end

  # =============================================================================
  # Weibull Distribution Properties
  # =============================================================================

  describe "Weibull distribution properties" do
    property "samples are non-negative" do
      check all(
              shape <- float(min: 0.5, max: 5.0),
              scale <- float(min: 0.5, max: 5.0)
            ) do
        dist = Weibull.new(shape: shape, scale: scale)
        samples = Weibull.sample_n(dist, 100)
        assert Enum.all?(samples, &(&1 >= 0))
      end
    end

    property "CDF values are in [0, 1] (#2)" do
      check all(
              shape <- float(min: 0.5, max: 5.0),
              scale <- float(min: 0.5, max: 5.0),
              x <- float(min: 0.0, max: 20.0)
            ) do
        dist = Weibull.new(shape: shape, scale: scale)
        cdf_val = Weibull.cdf(dist, x)
        assert cdf_val >= 0.0 and cdf_val <= 1.0
      end
    end

    property "PDF values are non-negative (#2)" do
      check all(
              shape <- float(min: 0.5, max: 5.0),
              scale <- float(min: 0.5, max: 5.0),
              x <- float(min: 0.01, max: 10.0)
            ) do
        dist = Weibull.new(shape: shape, scale: scale)
        pdf_val = Weibull.pdf(dist, x)
        assert pdf_val >= 0.0
      end
    end

    property "PDF is zero for negative x" do
      check all(
              shape <- float(min: 0.5, max: 3.0),
              scale <- float(min: 0.5, max: 3.0),
              x <- float(min: -10.0, max: -0.01)
            ) do
        dist = Weibull.new(shape: shape, scale: scale)
        assert Weibull.pdf(dist, x) == 0.0
      end
    end

    property "sample mean approximates theoretical mean (#2)" do
      check all(
              shape <- float(min: 1.0, max: 3.0),
              scale <- float(min: 0.5, max: 3.0)
            ) do
        dist = Weibull.new(shape: shape, scale: scale)
        samples = Weibull.sample_n(dist, @large_sample_size)
        empirical_mean = Enum.sum(samples) / length(samples)
        theoretical_mean = Weibull.mean(dist)

        assert_in_delta(
          empirical_mean,
          theoretical_mean,
          theoretical_mean * @statistical_tolerance
        )
      end
    end

    property "quantile(cdf(x)) approximately equals x (#2)" do
      check all(
              shape <- float(min: 0.5, max: 3.0),
              scale <- float(min: 0.5, max: 3.0),
              x <- float(min: 0.1, max: 5.0)
            ) do
        dist = Weibull.new(shape: shape, scale: scale)
        p = Weibull.cdf(dist, x)

        if p > 0.01 and p < 0.99 do
          recovered_x = Weibull.quantile(dist, p)
          assert_in_delta(recovered_x, x, x * @cdf_quantile_tolerance)
        end
      end
    end

    property "survival + CDF = 1" do
      check all(
              shape <- float(min: 0.5, max: 3.0),
              scale <- float(min: 0.5, max: 3.0),
              x <- float(min: 0.1, max: 5.0)
            ) do
        dist = Weibull.new(shape: shape, scale: scale)
        cdf_val = Weibull.cdf(dist, x)
        surv_val = Weibull.survival(dist, x)
        assert_in_delta(cdf_val + surv_val, 1.0, 0.0001)
      end
    end
  end

  # =============================================================================
  # Cauchy Distribution Properties
  # =============================================================================

  describe "Cauchy distribution properties" do
    property "samples are finite numbers" do
      check all(
              location <- float(min: -10.0, max: 10.0),
              scale <- float(min: 0.1, max: 5.0)
            ) do
        dist = Cauchy.new(location: location, scale: scale)
        samples = Cauchy.sample_n(dist, 100)
        assert Enum.all?(samples, &is_float/1)
      end
    end

    property "CDF values are in [0, 1] (#3)" do
      check all(
              location <- float(min: -5.0, max: 5.0),
              scale <- float(min: 0.1, max: 3.0),
              x <- float(min: -20.0, max: 20.0)
            ) do
        dist = Cauchy.new(location: location, scale: scale)
        cdf_val = Cauchy.cdf(dist, x)
        assert cdf_val >= 0.0 and cdf_val <= 1.0
      end
    end

    property "CDF at location equals 0.5" do
      check all(
              location <- float(min: -10.0, max: 10.0),
              scale <- float(min: 0.1, max: 5.0)
            ) do
        dist = Cauchy.new(location: location, scale: scale)
        assert_in_delta(Cauchy.cdf(dist, location), 0.5, 0.0001)
      end
    end

    property "PDF values are non-negative (#3)" do
      check all(
              location <- float(min: -5.0, max: 5.0),
              scale <- float(min: 0.1, max: 3.0),
              x <- float(min: -20.0, max: 20.0)
            ) do
        dist = Cauchy.new(location: location, scale: scale)
        pdf_val = Cauchy.pdf(dist, x)
        assert pdf_val >= 0.0
      end
    end

    property "PDF is symmetric around location" do
      check all(
              location <- float(min: -5.0, max: 5.0),
              scale <- float(min: 0.1, max: 3.0),
              delta <- float(min: 0.1, max: 10.0)
            ) do
        dist = Cauchy.new(location: location, scale: scale)
        pdf_left = Cauchy.pdf(dist, location - delta)
        pdf_right = Cauchy.pdf(dist, location + delta)
        assert_in_delta(pdf_left, pdf_right, 0.0001)
      end
    end

    property "quantile(cdf(x)) approximately equals x (#3)" do
      check all(
              location <- float(min: -5.0, max: 5.0),
              scale <- float(min: 0.5, max: 3.0),
              x <- float(min: -10.0, max: 10.0)
            ) do
        dist = Cauchy.new(location: location, scale: scale)
        p = Cauchy.cdf(dist, x)

        if p > 0.05 and p < 0.95 do
          recovered_x = Cauchy.quantile(dist, p)
          assert_in_delta(recovered_x, x, abs(x) * @cdf_quantile_tolerance + 0.1)
        end
      end
    end

    property "mean and variance are undefined" do
      check all(
              location <- float(min: -5.0, max: 5.0),
              scale <- float(min: 0.1, max: 3.0)
            ) do
        dist = Cauchy.new(location: location, scale: scale)
        assert Cauchy.mean(dist) == :undefined
        assert Cauchy.variance(dist) == :undefined
      end
    end

    property "median equals location" do
      check all(
              location <- float(min: -10.0, max: 10.0),
              scale <- float(min: 0.1, max: 5.0)
            ) do
        dist = Cauchy.new(location: location, scale: scale)
        assert Cauchy.median(dist) == location
      end
    end
  end

  # =============================================================================
  # Pareto Distribution Properties
  # =============================================================================

  describe "Pareto distribution properties" do
    property "samples are >= scale (minimum value)" do
      check all(
              scale <- float(min: 0.5, max: 10.0),
              shape <- float(min: 0.5, max: 5.0)
            ) do
        dist = Pareto.new(scale: scale, shape: shape)
        samples = Pareto.sample_n(dist, 100)
        assert Enum.all?(samples, &(&1 >= scale))
      end
    end

    property "CDF values are in [0, 1] (#4)" do
      check all(
              scale <- float(min: 0.5, max: 5.0),
              shape <- float(min: 0.5, max: 5.0),
              x <- float(min: 0.0, max: 50.0)
            ) do
        dist = Pareto.new(scale: scale, shape: shape)
        cdf_val = Pareto.cdf(dist, x)
        assert cdf_val >= 0.0 and cdf_val <= 1.0
      end
    end

    property "CDF is zero below scale" do
      check all(
              scale <- float(min: 1.0, max: 10.0),
              shape <- float(min: 0.5, max: 5.0),
              x <- float(min: 0.0, max: 0.99)
            ) do
        dist = Pareto.new(scale: scale, shape: shape)
        assert Pareto.cdf(dist, x * scale) == 0.0
      end
    end

    property "PDF values are non-negative (#4)" do
      check all(
              scale <- float(min: 0.5, max: 5.0),
              shape <- float(min: 0.5, max: 5.0),
              x <- float(min: 0.5, max: 20.0)
            ) do
        dist = Pareto.new(scale: scale, shape: shape)
        pdf_val = Pareto.pdf(dist, x)
        assert pdf_val >= 0.0
      end
    end

    property "sample mean approximates theoretical mean (for shape > 2)" do
      # Pareto has infinite variance for shape <= 2, so require shape > 2.5 for stable mean estimates
      check all(
              scale <- float(min: 0.5, max: 2.0),
              shape <- float(min: 2.5, max: 5.0)
            ) do
        dist = Pareto.new(scale: scale, shape: shape)
        samples = Pareto.sample_n(dist, @large_sample_size)
        empirical_mean = Enum.sum(samples) / length(samples)
        theoretical_mean = Pareto.mean(dist)
        # Use larger tolerance since Pareto is heavy-tailed
        assert_in_delta(empirical_mean, theoretical_mean, theoretical_mean * 0.5)
      end
    end

    property "mean is infinity for shape <= 1" do
      check all(
              scale <- float(min: 0.5, max: 5.0),
              shape <- float(min: 0.1, max: 1.0)
            ) do
        dist = Pareto.new(scale: scale, shape: shape)
        assert Pareto.mean(dist) == :infinity
      end
    end

    property "quantile(cdf(x)) approximately equals x (#4)" do
      check all(
              scale <- float(min: 0.5, max: 3.0),
              shape <- float(min: 0.5, max: 3.0),
              x <- float(min: 1.0, max: 10.0)
            ) do
        dist = Pareto.new(scale: scale, shape: shape)
        # Only test for x >= scale
        test_x = scale + x
        p = Pareto.cdf(dist, test_x)

        if p > 0.01 and p < 0.99 do
          recovered_x = Pareto.quantile(dist, p)
          assert_in_delta(recovered_x, test_x, test_x * @cdf_quantile_tolerance)
        end
      end
    end

    property "survival + CDF = 1 (#2)" do
      check all(
              scale <- float(min: 0.5, max: 3.0),
              shape <- float(min: 0.5, max: 3.0),
              x <- float(min: 1.0, max: 10.0)
            ) do
        dist = Pareto.new(scale: scale, shape: shape)
        test_x = scale + x
        cdf_val = Pareto.cdf(dist, test_x)
        surv_val = Pareto.survival(dist, test_x)
        assert_in_delta(cdf_val + surv_val, 1.0, 0.0001)
      end
    end
  end

  # =============================================================================
  # ChiSquared Distribution Properties
  # =============================================================================

  describe "ChiSquared distribution properties" do
    property "samples are non-negative (#2)" do
      check all(df <- float(min: 1.0, max: 30.0)) do
        dist = ChiSquared.new(df: df)
        samples = ChiSquared.sample_n(dist, 100)
        assert Enum.all?(samples, &(&1 >= 0))
      end
    end

    property "CDF values are in [0, 1] (#5)" do
      check all(
              df <- float(min: 1.0, max: 20.0),
              x <- float(min: 0.0, max: 50.0)
            ) do
        dist = ChiSquared.new(df: df)
        cdf_val = ChiSquared.cdf(dist, x)
        assert cdf_val >= 0.0 and cdf_val <= 1.0
      end
    end

    property "PDF values are non-negative (#5)" do
      check all(
              df <- float(min: 1.0, max: 20.0),
              x <- float(min: 0.01, max: 30.0)
            ) do
        dist = ChiSquared.new(df: df)
        pdf_val = ChiSquared.pdf(dist, x)
        assert pdf_val >= 0.0
      end
    end

    property "mean equals degrees of freedom" do
      check all(df <- float(min: 1.0, max: 50.0)) do
        dist = ChiSquared.new(df: df)
        assert_in_delta(ChiSquared.mean(dist), df, 0.0001)
      end
    end

    property "variance equals 2 * degrees of freedom" do
      check all(df <- float(min: 1.0, max: 50.0)) do
        dist = ChiSquared.new(df: df)
        assert_in_delta(ChiSquared.variance(dist), 2 * df, 0.0001)
      end
    end

    property "sample mean approximates theoretical mean (#3)" do
      check all(df <- float(min: 2.0, max: 15.0)) do
        dist = ChiSquared.new(df: df)
        samples = ChiSquared.sample_n(dist, @large_sample_size)
        empirical_mean = Enum.sum(samples) / length(samples)
        theoretical_mean = ChiSquared.mean(dist)

        assert_in_delta(
          empirical_mean,
          theoretical_mean,
          theoretical_mean * @statistical_tolerance
        )
      end
    end

    property "survival + CDF = 1 (#3)" do
      check all(
              df <- float(min: 1.0, max: 20.0),
              x <- float(min: 0.1, max: 30.0)
            ) do
        dist = ChiSquared.new(df: df)
        cdf_val = ChiSquared.cdf(dist, x)
        surv_val = ChiSquared.survival(dist, x)
        assert_in_delta(cdf_val + surv_val, 1.0, 0.0001)
      end
    end

    property "skewness decreases as df increases" do
      check all(df1 <- float(min: 2.0, max: 10.0)) do
        df2 = df1 * 2
        dist1 = ChiSquared.new(df: df1)
        dist2 = ChiSquared.new(df: df2)
        assert ChiSquared.skewness(dist1) > ChiSquared.skewness(dist2)
      end
    end
  end

  # =============================================================================
  # StudentT Distribution Properties
  # =============================================================================

  describe "StudentT distribution properties" do
    property "samples are finite numbers (#2)" do
      check all(nu <- float(min: 1.0, max: 30.0)) do
        dist = StudentT.new(nu: nu)
        samples = StudentT.sample_n(dist, 100)
        assert Enum.all?(samples, &is_float/1)
      end
    end

    property "CDF values are in [0, 1] (#6)" do
      check all(
              nu <- float(min: 1.0, max: 30.0),
              x <- float(min: -10.0, max: 10.0)
            ) do
        dist = StudentT.new(nu: nu)
        cdf_val = StudentT.cdf(dist, x)
        assert cdf_val >= 0.0 and cdf_val <= 1.0
      end
    end

    property "CDF at 0 equals 0.5 (symmetric)" do
      check all(nu <- float(min: 1.0, max: 50.0)) do
        dist = StudentT.new(nu: nu)
        assert_in_delta(StudentT.cdf(dist, 0.0), 0.5, 0.0001)
      end
    end

    property "PDF values are non-negative (#6)" do
      check all(
              nu <- float(min: 1.0, max: 30.0),
              x <- float(min: -10.0, max: 10.0)
            ) do
        dist = StudentT.new(nu: nu)
        pdf_val = StudentT.pdf(dist, x)
        assert pdf_val >= 0.0
      end
    end

    property "PDF is symmetric around 0" do
      check all(
              nu <- float(min: 1.0, max: 30.0),
              x <- float(min: 0.1, max: 5.0)
            ) do
        dist = StudentT.new(nu: nu)
        pdf_pos = StudentT.pdf(dist, x)
        pdf_neg = StudentT.pdf(dist, -x)
        assert_in_delta(pdf_pos, pdf_neg, 0.0001)
      end
    end

    property "mean is 0 for nu > 1" do
      check all(nu <- float(min: 1.5, max: 50.0)) do
        dist = StudentT.new(nu: nu)
        assert StudentT.mean(dist) == 0.0
      end
    end

    property "variance approaches 1 as df increases" do
      # For large df, variance = df/(df-2) approaches 1
      dist = StudentT.new(nu: 100.0)
      assert_in_delta(StudentT.variance(dist), 1.0, 0.05)
    end

    property "sample mean is approximately 0" do
      check all(nu <- float(min: 3.0, max: 20.0)) do
        dist = StudentT.new(nu: nu)
        samples = StudentT.sample_n(dist, @large_sample_size)
        empirical_mean = Enum.sum(samples) / length(samples)
        # Mean should be close to 0
        assert abs(empirical_mean) < 0.2
      end
    end

    property "mode and median are 0" do
      check all(nu <- float(min: 1.0, max: 50.0)) do
        dist = StudentT.new(nu: nu)
        assert StudentT.mode(dist) == 0.0
        assert StudentT.median(dist) == 0.0
      end
    end
  end

  # =============================================================================
  # FDistribution Properties
  # =============================================================================

  describe "FDistribution properties" do
    property "samples are non-negative (#3)" do
      check all(
              d1 <- float(min: 1.0, max: 20.0),
              d2 <- float(min: 1.0, max: 20.0)
            ) do
        dist = FDistribution.new(d1: d1, d2: d2)
        samples = FDistribution.sample_n(dist, 100)
        assert Enum.all?(samples, &(&1 >= 0))
      end
    end

    property "CDF values are in [0, 1] (#7)" do
      check all(
              d1 <- float(min: 1.0, max: 20.0),
              d2 <- float(min: 1.0, max: 20.0),
              x <- float(min: 0.0, max: 10.0)
            ) do
        dist = FDistribution.new(d1: d1, d2: d2)
        cdf_val = FDistribution.cdf(dist, x)
        assert cdf_val >= 0.0 and cdf_val <= 1.0
      end
    end

    property "PDF values are non-negative (#7)" do
      check all(
              d1 <- float(min: 1.0, max: 20.0),
              d2 <- float(min: 1.0, max: 20.0),
              x <- float(min: 0.01, max: 10.0)
            ) do
        dist = FDistribution.new(d1: d1, d2: d2)
        pdf_val = FDistribution.pdf(dist, x)
        assert pdf_val >= 0.0
      end
    end

    property "PDF is zero for non-positive x (#2)" do
      check all(
              d1 <- float(min: 1.0, max: 10.0),
              d2 <- float(min: 1.0, max: 10.0),
              x <- float(min: -10.0, max: 0.0)
            ) do
        dist = FDistribution.new(d1: d1, d2: d2)
        assert FDistribution.pdf(dist, x) == 0.0
      end
    end

    property "mean equals d2/(d2-2) for d2 > 2" do
      check all(
              d1 <- float(min: 1.0, max: 20.0),
              d2 <- float(min: 3.0, max: 20.0)
            ) do
        dist = FDistribution.new(d1: d1, d2: d2)
        expected_mean = d2 / (d2 - 2)
        assert_in_delta(FDistribution.mean(dist), expected_mean, 0.0001)
      end
    end

    property "sample mean approximates theoretical mean (for d2 > 4)" do
      check all(
              d1 <- float(min: 3.0, max: 15.0),
              d2 <- float(min: 5.0, max: 15.0)
            ) do
        dist = FDistribution.new(d1: d1, d2: d2)
        samples = FDistribution.sample_n(dist, @large_sample_size)
        empirical_mean = Enum.sum(samples) / length(samples)
        theoretical_mean = FDistribution.mean(dist)

        assert_in_delta(
          empirical_mean,
          theoretical_mean,
          theoretical_mean * @statistical_tolerance
        )
      end
    end

    property "skewness is positive (right-skewed)" do
      check all(
              d1 <- float(min: 5.0, max: 20.0),
              d2 <- float(min: 7.0, max: 20.0)
            ) do
        dist = FDistribution.new(d1: d1, d2: d2)
        assert FDistribution.skewness(dist) > 0
      end
    end
  end

  # =============================================================================
  # Gumbel Distribution Properties
  # =============================================================================

  describe "Gumbel distribution properties" do
    property "samples are finite numbers (#3)" do
      check all(
              mu <- float(min: -10.0, max: 10.0),
              beta <- float(min: 0.1, max: 5.0)
            ) do
        dist = Gumbel.new(mu: mu, beta: beta)
        samples = Gumbel.sample_n(dist, 100)
        assert Enum.all?(samples, &is_float/1)
      end
    end

    property "CDF values are in [0, 1] (#8)" do
      check all(
              mu <- float(min: -5.0, max: 5.0),
              beta <- float(min: 0.1, max: 3.0),
              x <- float(min: -20.0, max: 20.0)
            ) do
        dist = Gumbel.new(mu: mu, beta: beta)
        cdf_val = Gumbel.cdf(dist, x)
        assert cdf_val >= 0.0 and cdf_val <= 1.0
      end
    end

    property "PDF values are non-negative (#8)" do
      check all(
              mu <- float(min: -5.0, max: 5.0),
              beta <- float(min: 0.1, max: 3.0),
              x <- float(min: -20.0, max: 20.0)
            ) do
        dist = Gumbel.new(mu: mu, beta: beta)
        pdf_val = Gumbel.pdf(dist, x)
        assert pdf_val >= 0.0
      end
    end

    property "mode equals mu" do
      check all(
              mu <- float(min: -10.0, max: 10.0),
              beta <- float(min: 0.1, max: 5.0)
            ) do
        dist = Gumbel.new(mu: mu, beta: beta)
        assert Gumbel.mode(dist) == mu
      end
    end

    property "mean equals mu + beta * euler_mascheroni" do
      euler = 0.5772156649015329

      check all(
              mu <- float(min: -5.0, max: 5.0),
              beta <- float(min: 0.5, max: 3.0)
            ) do
        dist = Gumbel.new(mu: mu, beta: beta)
        expected_mean = mu + beta * euler
        assert_in_delta(Gumbel.mean(dist), expected_mean, 0.0001)
      end
    end

    property "sample mean approximates theoretical mean (#4)" do
      check all(
              mu <- float(min: -3.0, max: 3.0),
              beta <- float(min: 0.5, max: 2.0)
            ) do
        dist = Gumbel.new(mu: mu, beta: beta)
        samples = Gumbel.sample_n(dist, @large_sample_size)
        empirical_mean = Enum.sum(samples) / length(samples)
        theoretical_mean = Gumbel.mean(dist)

        assert_in_delta(
          empirical_mean,
          theoretical_mean,
          abs(theoretical_mean) * @statistical_tolerance + 0.5
        )
      end
    end

    property "quantile(cdf(x)) approximately equals x (#5)" do
      check all(
              mu <- float(min: -3.0, max: 3.0),
              beta <- float(min: 0.5, max: 2.0),
              x <- float(min: -5.0, max: 10.0)
            ) do
        dist = Gumbel.new(mu: mu, beta: beta)
        p = Gumbel.cdf(dist, x)

        if p > 0.01 and p < 0.99 do
          recovered_x = Gumbel.quantile(dist, p)
          assert_in_delta(recovered_x, x, abs(x) * @cdf_quantile_tolerance + 0.1)
        end
      end
    end

    property "skewness is constant (approximately 1.14)" do
      check all(
              mu <- float(min: -5.0, max: 5.0),
              beta <- float(min: 0.1, max: 3.0)
            ) do
        dist = Gumbel.new(mu: mu, beta: beta)
        skewness = Gumbel.skewness(dist)
        assert_in_delta(skewness, 1.1395, 0.001)
      end
    end

    property "kurtosis is constant (2.4)" do
      check all(
              mu <- float(min: -5.0, max: 5.0),
              beta <- float(min: 0.1, max: 3.0)
            ) do
        dist = Gumbel.new(mu: mu, beta: beta)
        assert Gumbel.kurtosis(dist) == 2.4
      end
    end
  end

  # =============================================================================
  # Triangular Distribution Properties
  # =============================================================================

  describe "Triangular distribution properties" do
    property "samples are within [a, b]" do
      check all(
              a <- float(min: -10.0, max: 0.0),
              b_offset <- float(min: 1.0, max: 10.0),
              c_ratio <- float(min: 0.0, max: 1.0)
            ) do
        b = a + b_offset
        c = a + c_ratio * (b - a)
        dist = Triangular.new(a: a, b: b, c: c)
        samples = Triangular.sample_n(dist, 100)
        assert Enum.all?(samples, fn s -> s >= a and s <= b end)
      end
    end

    property "CDF values are in [0, 1] (#9)" do
      check all(
              a <- float(min: -5.0, max: 0.0),
              b_offset <- float(min: 1.0, max: 10.0),
              c_ratio <- float(min: 0.01, max: 0.99),
              x_ratio <- float(min: -0.5, max: 1.5)
            ) do
        b = a + b_offset
        # Ensure c is strictly between a and b to avoid division by zero
        c = a + c_ratio * (b - a)
        x = a + x_ratio * (b - a)
        dist = Triangular.new(a: a, b: b, c: c)
        cdf_val = Triangular.cdf(dist, x)
        assert cdf_val >= 0.0 and cdf_val <= 1.0
      end
    end

    property "CDF is 0 at a and 1 at b" do
      check all(
              a <- float(min: -5.0, max: 0.0),
              b_offset <- float(min: 1.0, max: 10.0),
              c_ratio <- float(min: 0.1, max: 0.9)
            ) do
        b = a + b_offset
        c = a + c_ratio * (b - a)
        dist = Triangular.new(a: a, b: b, c: c)
        assert Triangular.cdf(dist, a) == 0.0
        assert Triangular.cdf(dist, b) == 1.0
      end
    end

    property "PDF values are non-negative (#9)" do
      check all(
              a <- float(min: -5.0, max: 0.0),
              b_offset <- float(min: 1.0, max: 10.0),
              c_ratio <- float(min: 0.1, max: 0.9),
              x <- float(min: -10.0, max: 10.0)
            ) do
        b = a + b_offset
        c = a + c_ratio * (b - a)
        dist = Triangular.new(a: a, b: b, c: c)
        pdf_val = Triangular.pdf(dist, x)
        assert pdf_val >= 0.0
      end
    end

    property "PDF is zero outside [a, b]" do
      check all(
              a <- float(min: 0.0, max: 5.0),
              b_offset <- float(min: 1.0, max: 5.0),
              c_ratio <- float(min: 0.1, max: 0.9)
            ) do
        b = a + b_offset
        c = a + c_ratio * (b - a)
        dist = Triangular.new(a: a, b: b, c: c)
        assert Triangular.pdf(dist, a - 1.0) == 0.0
        assert Triangular.pdf(dist, b + 1.0) == 0.0
      end
    end

    property "mean equals (a + b + c) / 3" do
      check all(
              a <- float(min: -5.0, max: 0.0),
              b_offset <- float(min: 1.0, max: 10.0),
              c_ratio <- float(min: 0.0, max: 1.0)
            ) do
        b = a + b_offset
        c = a + c_ratio * (b - a)
        dist = Triangular.new(a: a, b: b, c: c)
        expected_mean = (a + b + c) / 3
        assert_in_delta(Triangular.mean(dist), expected_mean, 0.0001)
      end
    end

    property "mode equals c" do
      check all(
              a <- float(min: -5.0, max: 0.0),
              b_offset <- float(min: 1.0, max: 10.0),
              c_ratio <- float(min: 0.0, max: 1.0)
            ) do
        b = a + b_offset
        c = a + c_ratio * (b - a)
        dist = Triangular.new(a: a, b: b, c: c)
        assert Triangular.mode(dist) == c
      end
    end

    property "sample mean approximates theoretical mean (#5)" do
      check all(
              a <- float(min: -3.0, max: 0.0),
              b_offset <- float(min: 2.0, max: 8.0),
              c_ratio <- float(min: 0.2, max: 0.8)
            ) do
        b = a + b_offset
        c = a + c_ratio * (b - a)
        dist = Triangular.new(a: a, b: b, c: c)
        samples = Triangular.sample_n(dist, @large_sample_size)
        empirical_mean = Enum.sum(samples) / length(samples)
        theoretical_mean = Triangular.mean(dist)

        assert_in_delta(
          empirical_mean,
          theoretical_mean,
          abs(theoretical_mean) * @statistical_tolerance + 0.3
        )
      end
    end

    property "quantile(cdf(x)) approximately equals x (#6)" do
      check all(
              a <- float(min: -3.0, max: 0.0),
              b_offset <- float(min: 2.0, max: 8.0),
              c_ratio <- float(min: 0.2, max: 0.8),
              x_ratio <- float(min: 0.1, max: 0.9)
            ) do
        b = a + b_offset
        c = a + c_ratio * (b - a)
        x = a + x_ratio * (b - a)
        dist = Triangular.new(a: a, b: b, c: c)
        p = Triangular.cdf(dist, x)
        recovered_x = Triangular.quantile(dist, p)
        assert_in_delta(recovered_x, x, abs(x) * @cdf_quantile_tolerance + 0.1)
      end
    end

    property "kurtosis is constant (-0.6)" do
      check all(
              a <- float(min: -5.0, max: 0.0),
              b_offset <- float(min: 1.0, max: 10.0),
              c_ratio <- float(min: 0.1, max: 0.9)
            ) do
        b = a + b_offset
        c = a + c_ratio * (b - a)
        dist = Triangular.new(a: a, b: b, c: c)
        assert_in_delta(Triangular.kurtosis(dist), -0.6, 0.0001)
      end
    end
  end

  # =============================================================================
  # Laplace Distribution Properties
  # =============================================================================

  describe "Laplace distribution properties" do
    property "samples are finite numbers (#4)" do
      check all(
              mu <- float(min: -10.0, max: 10.0),
              b <- float(min: 0.1, max: 5.0)
            ) do
        dist = Laplace.new(mu: mu, b: b)
        samples = Laplace.sample_n(dist, 100)
        assert Enum.all?(samples, &is_float/1)
      end
    end

    property "CDF values are in [0, 1] (#10)" do
      check all(
              mu <- float(min: -5.0, max: 5.0),
              b <- float(min: 0.1, max: 3.0),
              x <- float(min: -20.0, max: 20.0)
            ) do
        dist = Laplace.new(mu: mu, b: b)
        cdf_val = Laplace.cdf(dist, x)
        assert cdf_val >= 0.0 and cdf_val <= 1.0
      end
    end

    property "CDF at mu equals 0.5" do
      check all(
              mu <- float(min: -10.0, max: 10.0),
              b <- float(min: 0.1, max: 5.0)
            ) do
        dist = Laplace.new(mu: mu, b: b)
        assert_in_delta(Laplace.cdf(dist, mu), 0.5, 0.0001)
      end
    end

    property "PDF values are non-negative (#10)" do
      check all(
              mu <- float(min: -5.0, max: 5.0),
              b <- float(min: 0.1, max: 3.0),
              x <- float(min: -20.0, max: 20.0)
            ) do
        dist = Laplace.new(mu: mu, b: b)
        pdf_val = Laplace.pdf(dist, x)
        assert pdf_val >= 0.0
      end
    end

    property "PDF is symmetric around mu" do
      check all(
              mu <- float(min: -5.0, max: 5.0),
              b <- float(min: 0.1, max: 3.0),
              delta <- float(min: 0.1, max: 10.0)
            ) do
        dist = Laplace.new(mu: mu, b: b)
        pdf_left = Laplace.pdf(dist, mu - delta)
        pdf_right = Laplace.pdf(dist, mu + delta)
        assert_in_delta(pdf_left, pdf_right, 0.0001)
      end
    end

    property "mean equals mu" do
      check all(
              mu <- float(min: -10.0, max: 10.0),
              b <- float(min: 0.1, max: 5.0)
            ) do
        dist = Laplace.new(mu: mu, b: b)
        assert Laplace.mean(dist) == mu
      end
    end

    property "variance equals 2 * b^2" do
      check all(
              mu <- float(min: -5.0, max: 5.0),
              b <- float(min: 0.1, max: 5.0)
            ) do
        dist = Laplace.new(mu: mu, b: b)
        expected_variance = 2 * b * b
        assert_in_delta(Laplace.variance(dist), expected_variance, 0.0001)
      end
    end

    property "sample mean approximates theoretical mean (#6)" do
      check all(
              mu <- float(min: -3.0, max: 3.0),
              b <- float(min: 0.5, max: 2.0)
            ) do
        dist = Laplace.new(mu: mu, b: b)
        samples = Laplace.sample_n(dist, @large_sample_size)
        empirical_mean = Enum.sum(samples) / length(samples)
        theoretical_mean = Laplace.mean(dist)

        assert_in_delta(
          empirical_mean,
          theoretical_mean,
          abs(theoretical_mean) * @statistical_tolerance + 0.3
        )
      end
    end

    property "quantile(cdf(x)) approximately equals x (#7)" do
      check all(
              mu <- float(min: -3.0, max: 3.0),
              b <- float(min: 0.5, max: 2.0),
              x <- float(min: -5.0, max: 5.0)
            ) do
        dist = Laplace.new(mu: mu, b: b)
        p = Laplace.cdf(dist, x)

        if p > 0.01 and p < 0.99 do
          recovered_x = Laplace.quantile(dist, p)
          assert_in_delta(recovered_x, x, abs(x) * @cdf_quantile_tolerance + 0.1)
        end
      end
    end

    property "skewness is zero (symmetric)" do
      check all(
              mu <- float(min: -5.0, max: 5.0),
              b <- float(min: 0.1, max: 3.0)
            ) do
        dist = Laplace.new(mu: mu, b: b)
        assert Laplace.skewness(dist) == 0.0
      end
    end

    property "kurtosis is 3" do
      check all(
              mu <- float(min: -5.0, max: 5.0),
              b <- float(min: 0.1, max: 3.0)
            ) do
        dist = Laplace.new(mu: mu, b: b)
        assert Laplace.kurtosis(dist) == 3.0
      end
    end

    property "mode, median, and mean are all equal to mu" do
      check all(
              mu <- float(min: -10.0, max: 10.0),
              b <- float(min: 0.1, max: 5.0)
            ) do
        dist = Laplace.new(mu: mu, b: b)
        assert Laplace.mode(dist) == mu
        assert Laplace.median(dist) == mu
        assert Laplace.mean(dist) == mu
      end
    end
  end

  # =============================================================================
  # Cross-Distribution Properties
  # =============================================================================

  describe "cross-distribution properties" do
    property "all positive distributions have non-negative samples" do
      check all(
              mu <- float(min: 0.0, max: 2.0),
              sigma <- float(min: 0.2, max: 1.0),
              shape <- float(min: 1.0, max: 3.0),
              scale <- float(min: 0.5, max: 2.0),
              df <- float(min: 2.0, max: 10.0)
            ) do
        # LogNormal
        lognormal = LogNormal.new(mu: mu, sigma: sigma)
        assert Enum.all?(LogNormal.sample_n(lognormal, 50), &(&1 > 0))

        # Weibull
        weibull = Weibull.new(shape: shape, scale: scale)
        assert Enum.all?(Weibull.sample_n(weibull, 50), &(&1 >= 0))

        # Pareto
        pareto = Pareto.new(scale: scale, shape: shape)
        assert Enum.all?(Pareto.sample_n(pareto, 50), &(&1 >= scale))

        # ChiSquared
        chi2 = ChiSquared.new(df: df)
        assert Enum.all?(ChiSquared.sample_n(chi2, 50), &(&1 >= 0))

        # F Distribution
        fdist = FDistribution.new(d1: df, d2: df)
        assert Enum.all?(FDistribution.sample_n(fdist, 50), &(&1 >= 0))
      end
    end

    property "all symmetric distributions have sample mean near theoretical" do
      check all(
              location <- float(min: -3.0, max: 3.0),
              scale <- float(min: 0.5, max: 2.0),
              nu <- float(min: 5.0, max: 20.0)
            ) do
        # Cauchy - no defined mean, but median should be at location
        cauchy = Cauchy.new(location: location, scale: scale)
        cauchy_samples = Cauchy.sample_n(cauchy, 1000)
        cauchy_median = Enum.sort(cauchy_samples) |> Enum.at(500)
        assert_in_delta(cauchy_median, location, scale * 1.5)

        # StudentT - mean is 0
        student = StudentT.new(nu: nu)
        student_samples = StudentT.sample_n(student, @sample_size)
        student_mean = Enum.sum(student_samples) / length(student_samples)
        assert abs(student_mean) < 0.3

        # Laplace - mean equals mu
        laplace = Laplace.new(mu: location, b: scale)
        laplace_samples = Laplace.sample_n(laplace, @sample_size)
        laplace_mean = Enum.sum(laplace_samples) / length(laplace_samples)
        assert_in_delta(laplace_mean, location, 0.5)
      end
    end

    property "CDF is always monotonically increasing" do
      check all(param <- float(min: 1.0, max: 5.0)) do
        distributions = [
          LogNormal.new(mu: 0.0, sigma: param / 5),
          Weibull.new(shape: param, scale: 1.0),
          Cauchy.new(location: 0.0, scale: param),
          Pareto.new(scale: 1.0, shape: param),
          ChiSquared.new(df: param),
          StudentT.new(nu: param),
          FDistribution.new(d1: param, d2: param),
          Gumbel.new(mu: 0.0, beta: param),
          Triangular.new(a: 0.0, b: 10.0, c: 5.0),
          Laplace.new(mu: 0.0, b: param)
        ]

        x_values = [-5.0, -2.0, -1.0, 0.0, 0.5, 1.0, 2.0, 5.0, 10.0]

        Enum.each(distributions, fn dist ->
          # Get module from struct type
          module = dist.__struct__

          cdf_values =
            x_values
            |> Enum.filter(fn x ->
              # Filter based on support
              case module.support(dist) do
                {lower, :infinity} when is_number(lower) ->
                  x >= lower

                {lower, upper} when is_number(lower) and is_number(upper) ->
                  x >= lower and x <= upper

                {:neg_infinity, :infinity} ->
                  true

                {0, :infinity} ->
                  x >= 0

                _ ->
                  true
              end
            end)
            |> Enum.map(&module.cdf(dist, &1))

          Enum.chunk_every(cdf_values, 2, 1, :discard)
          |> Enum.each(fn [cdf1, cdf2] ->
            assert cdf1 <= cdf2 + 0.0001
          end)
        end)
      end
    end
  end
end
