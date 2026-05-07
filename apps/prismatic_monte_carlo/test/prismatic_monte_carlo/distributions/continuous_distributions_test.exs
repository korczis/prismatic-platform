defmodule PrismaticMonteCarlo.Distributions.ContinuousDistributionsTest do
  @moduledoc """
  Tests for continuous distributions: StudentT, FDistribution, Triangular, Laplace, Gumbel.
  """
  use ExUnit.Case, async: true

  # Run doctests for all new distributions
  doctest PrismaticMonteCarlo.Distributions.StudentT
  doctest PrismaticMonteCarlo.Distributions.FDistribution
  doctest PrismaticMonteCarlo.Distributions.Triangular
  doctest PrismaticMonteCarlo.Distributions.Laplace
  doctest PrismaticMonteCarlo.Distributions.Gumbel

  alias PrismaticMonteCarlo.Distributions.{StudentT, FDistribution, Triangular, Laplace, Gumbel}

  describe "StudentT distribution" do
    test "sampling produces values with expected mean (large sample)" do
      dist = StudentT.new(nu: 30.0)
      samples = StudentT.sample_n(dist, 5000)

      mean = Enum.sum(samples) / length(samples)
      assert abs(mean) < 0.1
    end

    test "PDF integrates to approximately 1" do
      dist = StudentT.new(nu: 5.0)
      # Numerical integration approximation - use wider range for t-distribution heavy tails
      dx = 0.1

      sum =
        Enum.reduce(-50..50, 0.0, fn i, acc ->
          x = i * dx
          acc + StudentT.pdf(dist, x) * dx
        end)

      assert_in_delta sum, 1.0, 0.05
    end

    test "CDF is 0.5 at x=0 for symmetric distribution" do
      dist = StudentT.new(nu: 10.0)
      assert_in_delta StudentT.cdf(dist, 0.0), 0.5, 0.001
    end

    test "quantile is inverse of CDF" do
      dist = StudentT.new(nu: 10.0)

      for p <- [0.1, 0.25, 0.5, 0.75, 0.9] do
        x = StudentT.quantile(dist, p)
        assert_in_delta StudentT.cdf(dist, x), p, 0.01
      end
    end
  end

  describe "FDistribution" do
    test "sampling produces positive values" do
      dist = FDistribution.new(d1: 5.0, d2: 10.0)
      samples = FDistribution.sample_n(dist, 1000)

      assert Enum.all?(samples, &(&1 >= 0))
    end

    test "mean matches theoretical value" do
      dist = FDistribution.new(d1: 5.0, d2: 10.0)
      samples = FDistribution.sample_n(dist, 10_000)

      sample_mean = Enum.sum(samples) / length(samples)
      theoretical_mean = FDistribution.mean(dist)

      assert_in_delta sample_mean, theoretical_mean, 0.15
    end

    test "CDF starts at 0 for x <= 0" do
      dist = FDistribution.new(d1: 5.0, d2: 10.0)
      assert FDistribution.cdf(dist, 0.0) == 0.0
      assert FDistribution.cdf(dist, -1.0) == 0.0
    end

    test "PDF is zero for negative values" do
      dist = FDistribution.new(d1: 5.0, d2: 10.0)
      assert FDistribution.pdf(dist, -1.0) == 0.0
    end
  end

  describe "Triangular distribution" do
    test "all samples within bounds" do
      dist = Triangular.new(a: 1.0, b: 10.0, c: 5.0)
      samples = Triangular.sample_n(dist, 1000)

      assert Enum.all?(samples, fn s -> s >= 1.0 and s <= 10.0 end)
    end

    test "mode is peak of distribution" do
      dist = Triangular.new(a: 0.0, b: 10.0, c: 7.0)
      assert Triangular.mode(dist) == 7.0
    end

    test "mean is (a + b + c) / 3" do
      dist = Triangular.new(a: 0.0, b: 12.0, c: 6.0)
      assert Triangular.mean(dist) == 6.0
    end

    test "CDF at mode equals F(c)" do
      dist = Triangular.new(a: 0.0, b: 10.0, c: 5.0)
      fc = (5.0 - 0.0) / (10.0 - 0.0)
      assert_in_delta Triangular.cdf(dist, 5.0), fc, 0.001
    end

    test "quantile inverts CDF correctly" do
      dist = Triangular.new(a: 0.0, b: 10.0, c: 5.0)

      for p <- [0.0, 0.25, 0.5, 0.75, 1.0] do
        x = Triangular.quantile(dist, p)
        assert_in_delta Triangular.cdf(dist, x), p, 0.001
      end
    end
  end

  describe "Laplace distribution" do
    test "mean equals location parameter mu" do
      dist = Laplace.new(mu: 5.0, b: 2.0)
      samples = Laplace.sample_n(dist, 5000)

      sample_mean = Enum.sum(samples) / length(samples)
      assert_in_delta sample_mean, 5.0, 0.2
    end

    test "variance equals 2 * b^2" do
      dist = Laplace.new(mu: 0.0, b: 2.0)
      assert Laplace.variance(dist) == 8.0
    end

    test "PDF is symmetric around mu" do
      dist = Laplace.new(mu: 5.0, b: 1.0)
      pdf_left = Laplace.pdf(dist, 3.0)
      pdf_right = Laplace.pdf(dist, 7.0)
      assert_in_delta pdf_left, pdf_right, 0.0001
    end

    test "CDF is 0.5 at mu" do
      dist = Laplace.new(mu: 3.0, b: 1.0)
      assert_in_delta Laplace.cdf(dist, 3.0), 0.5, 0.001
    end

    test "skewness is zero (symmetric)" do
      dist = Laplace.new(mu: 0.0, b: 1.0)
      assert Laplace.skewness(dist) == 0.0
    end
  end

  describe "Gumbel distribution" do
    test "mode equals mu" do
      dist = Gumbel.new(mu: 5.0, beta: 2.0)
      assert Gumbel.mode(dist) == 5.0
    end

    test "variance equals (pi^2 / 6) * beta^2" do
      dist = Gumbel.new(mu: 0.0, beta: 1.0)
      expected_var = :math.pi() * :math.pi() / 6
      assert_in_delta Gumbel.variance(dist), expected_var, 0.0001
    end

    test "kurtosis is always 2.4" do
      dist1 = Gumbel.new(mu: 0.0, beta: 1.0)
      dist2 = Gumbel.new(mu: 5.0, beta: 3.0)

      assert Gumbel.kurtosis(dist1) == 2.4
      assert Gumbel.kurtosis(dist2) == 2.4
    end

    test "quantile inverts CDF" do
      dist = Gumbel.new(mu: 0.0, beta: 1.0)

      for p <- [0.1, 0.25, 0.5, 0.75, 0.9] do
        x = Gumbel.quantile(dist, p)
        assert_in_delta Gumbel.cdf(dist, x), p, 0.001
      end
    end

    test "CDF at mode equals exp(-1)" do
      dist = Gumbel.new(mu: 5.0, beta: 2.0)
      cdf_at_mode = Gumbel.cdf(dist, 5.0)
      expected = :math.exp(-1)
      assert_in_delta cdf_at_mode, expected, 0.0001
    end
  end

  describe "validation" do
    test "StudentT rejects non-positive nu" do
      dist = %StudentT{nu: -1.0}
      assert {:error, :nu_must_be_positive} = StudentT.validate(dist)
    end

    test "FDistribution rejects non-positive d1 or d2" do
      dist1 = %FDistribution{d1: 0.0, d2: 5.0}
      dist2 = %FDistribution{d1: 5.0, d2: -1.0}

      assert {:error, :d1_must_be_positive} = FDistribution.validate(dist1)
      assert {:error, :d2_must_be_positive} = FDistribution.validate(dist2)
    end

    test "Triangular rejects invalid bounds" do
      dist1 = %Triangular{a: 10.0, b: 5.0, c: 7.0}
      dist2 = %Triangular{a: 0.0, b: 10.0, c: 15.0}

      assert {:error, :a_must_be_less_than_b} = Triangular.validate(dist1)
      assert {:error, :c_must_be_between_a_and_b} = Triangular.validate(dist2)
    end

    test "Laplace rejects non-positive scale" do
      dist = %Laplace{mu: 0.0, b: 0.0}
      assert {:error, :b_must_be_positive} = Laplace.validate(dist)
    end

    test "Gumbel rejects non-positive beta" do
      dist = %Gumbel{mu: 0.0, beta: -1.0}
      assert {:error, :beta_must_be_positive} = Gumbel.validate(dist)
    end
  end
end
