defmodule PrismaticMonteCarlo.Distributions.ExponentialTest do
  use ExUnit.Case, async: true

  alias PrismaticMonteCarlo.Distributions.Exponential

  doctest Exponential

  describe "new/1" do
    test "creates distribution with valid rate" do
      dist = Exponential.new(2.0)
      assert dist.rate == 2.0
    end

    test "converts integer to float" do
      dist = Exponential.new(2)
      assert dist.rate == 2.0
    end

    test "raises on invalid rate (non-positive)" do
      assert_raise FunctionClauseError, fn -> Exponential.new(-1.0) end
      assert_raise FunctionClauseError, fn -> Exponential.new(0) end
    end
  end

  describe "standard/0" do
    test "creates standard exponential distribution" do
      dist = Exponential.standard()
      assert dist.rate == 1.0
    end
  end

  describe "from_scale/1" do
    test "creates distribution from scale parameter" do
      dist = Exponential.from_scale(2.0)
      assert dist.rate == 0.5
    end
  end

  describe "sample/1" do
    test "returns non-negative float" do
      dist = Exponential.new(1.0)
      sample = Exponential.sample(dist)
      assert is_float(sample)
      assert sample >= 0.0
    end

    test "samples have correct mean" do
      dist = Exponential.new(1.0)
      samples = Exponential.sample_n(dist, 10_000)
      mean = Enum.sum(samples) / length(samples)
      # Expected mean is 1/rate = 1.0
      assert_in_delta mean, 1.0, 0.1
    end
  end

  describe "sample_n/2" do
    test "returns correct number of samples" do
      dist = Exponential.new(1.0)
      samples = Exponential.sample_n(dist, 100)
      assert length(samples) == 100
    end

    test "all samples are non-negative" do
      dist = Exponential.new(1.0)
      samples = Exponential.sample_n(dist, 1000)
      assert Enum.all?(samples, &(&1 >= 0.0))
    end
  end

  describe "pdf/2" do
    test "returns rate at x=0" do
      dist = Exponential.new(1.0)
      assert Exponential.pdf(dist, 0.0) == 1.0
    end

    test "returns 2 at x=0 for rate=2" do
      dist = Exponential.new(2.0)
      assert Exponential.pdf(dist, 0.0) == 2.0
    end

    test "returns 0 for negative x" do
      dist = Exponential.new(1.0)
      assert Exponential.pdf(dist, -1.0) == 0.0
    end

    test "pdf decreases exponentially" do
      dist = Exponential.new(1.0)
      pdf0 = Exponential.pdf(dist, 0)
      pdf1 = Exponential.pdf(dist, 1)
      pdf2 = Exponential.pdf(dist, 2)
      assert pdf0 > pdf1
      assert pdf1 > pdf2
    end
  end

  describe "cdf/2" do
    test "returns 0 at x=0" do
      dist = Exponential.new(1.0)
      assert Exponential.cdf(dist, 0.0) == 0.0
    end

    test "returns 0 for negative x" do
      dist = Exponential.new(1.0)
      assert Exponential.cdf(dist, -1.0) == 0.0
    end

    test "returns approximately 0.6321 at x=1 for rate=1" do
      dist = Exponential.new(1.0)
      cdf = Exponential.cdf(dist, 1.0)
      assert_in_delta cdf, 0.6321, 0.001
    end
  end

  describe "quantile/2" do
    test "returns 0 at p=0" do
      dist = Exponential.new(1.0)
      assert Exponential.quantile(dist, 0.0) == 0.0
    end

    test "returns infinity at p=1" do
      dist = Exponential.new(1.0)
      assert Exponential.quantile(dist, 1.0) == :infinity
    end

    test "returns approximately 0.6931 at p=0.5 for rate=1" do
      dist = Exponential.new(1.0)
      q = Exponential.quantile(dist, 0.5)
      assert_in_delta q, 0.6931, 0.001
    end
  end

  describe "mean/1" do
    test "returns 1/rate" do
      dist = Exponential.new(1.0)
      assert Exponential.mean(dist) == 1.0

      dist2 = Exponential.new(0.5)
      assert Exponential.mean(dist2) == 2.0
    end
  end

  describe "variance/1" do
    test "returns 1/rate^2" do
      dist = Exponential.new(1.0)
      assert Exponential.variance(dist) == 1.0

      dist2 = Exponential.new(0.5)
      assert Exponential.variance(dist2) == 4.0
    end
  end

  describe "validate/1" do
    test "returns :ok for valid distribution" do
      dist = Exponential.new(1.0)
      assert Exponential.validate(dist) == :ok
    end

    test "returns error for non-positive rate" do
      dist = %Exponential{rate: -1.0}
      assert {:error, :rate_must_be_positive} = Exponential.validate(dist)
    end
  end

  describe "additional statistics" do
    test "skewness is 2" do
      dist = Exponential.new(1.0)
      assert Exponential.skewness(dist) == 2.0
    end

    test "kurtosis is 6" do
      dist = Exponential.new(1.0)
      assert Exponential.kurtosis(dist) == 6.0
    end

    test "mode is 0" do
      dist = Exponential.new(1.0)
      assert Exponential.mode(dist) == 0.0
    end

    test "median is log(2)/rate" do
      dist = Exponential.new(1.0)
      median = Exponential.median(dist)
      assert_in_delta median, 0.6931, 0.001
    end

    test "entropy for standard exponential is 1" do
      dist = Exponential.standard()
      assert Exponential.entropy(dist) == 1.0
    end

    test "support is [0, infinity)" do
      dist = Exponential.new(1.0)
      assert Exponential.support(dist) == {0.0, :infinity}
    end

    test "survival function" do
      dist = Exponential.new(1.0)
      assert Exponential.survival(dist, 0.0) == 1.0
      assert_in_delta Exponential.survival(dist, 1.0), 0.3679, 0.001
    end

    test "hazard function is constant" do
      dist = Exponential.new(2.0)
      assert Exponential.hazard(dist, 0.0) == 2.0
      assert Exponential.hazard(dist, 100.0) == 2.0
    end

    test "scale returns 1/rate" do
      dist = Exponential.new(0.5)
      assert Exponential.scale(dist) == 2.0
    end
  end
end
