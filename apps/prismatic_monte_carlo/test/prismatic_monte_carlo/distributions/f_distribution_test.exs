defmodule PrismaticMonteCarlo.Distributions.FDistributionTest do
  use ExUnit.Case, async: true

  alias PrismaticMonteCarlo.Distributions.FDistribution

  doctest FDistribution

  describe "new/1" do
    test "creates distribution with valid params" do
      dist = FDistribution.new(d1: 5.0, d2: 10.0)
      assert dist.d1 == 5.0
      assert dist.d2 == 10.0
    end

    test "creates distribution with different params" do
      dist = FDistribution.new(d1: 100.0, d2: 200.0)
      assert dist.d1 == 100.0
      assert dist.d2 == 200.0
    end
  end

  describe "sample/1" do
    test "returns non-negative float" do
      dist = FDistribution.new(d1: 5.0, d2: 10.0)
      sample = FDistribution.sample(dist)
      assert is_float(sample) or is_integer(sample)
      assert sample >= 0
    end

    test "all samples are non-negative" do
      dist = FDistribution.new(d1: 10.0, d2: 20.0)
      samples = FDistribution.sample_n(dist, 1000)
      assert Enum.all?(samples, &(&1 >= 0))
    end
  end

  describe "sample_n/2" do
    test "returns correct number of samples" do
      dist = FDistribution.new(d1: 5.0, d2: 10.0)
      samples = FDistribution.sample_n(dist, 100)
      assert length(samples) == 100
    end

    test "all samples are non-negative" do
      dist = FDistribution.new(d1: 3.0, d2: 7.0)
      samples = FDistribution.sample_n(dist, 500)
      assert Enum.all?(samples, &(&1 >= 0))
    end
  end

  describe "pdf/2" do
    test "returns positive density for x > 0" do
      dist = FDistribution.new(d1: 5.0, d2: 10.0)
      pdf = FDistribution.pdf(dist, 1.0)
      assert pdf > 0
    end

    test "returns 0 for x <= 0" do
      dist = FDistribution.new(d1: 10.0, d2: 20.0)
      assert FDistribution.pdf(dist, 0.0) == 0.0
      assert FDistribution.pdf(dist, -1.0) == 0.0
    end

    test "pdf decreases for large x" do
      dist = FDistribution.new(d1: 5.0, d2: 10.0)
      pdf1 = FDistribution.pdf(dist, 1.0)
      pdf2 = FDistribution.pdf(dist, 5.0)
      assert pdf1 > pdf2
    end
  end

  describe "cdf/2" do
    test "returns 0 at x=0" do
      dist = FDistribution.new(d1: 5.0, d2: 10.0)
      assert FDistribution.cdf(dist, 0.0) == 0.0
    end

    test "cdf increases with x" do
      dist = FDistribution.new(d1: 5.0, d2: 10.0)
      cdf1 = FDistribution.cdf(dist, 0.5)
      cdf2 = FDistribution.cdf(dist, 1.0)
      cdf3 = FDistribution.cdf(dist, 2.0)
      assert cdf1 < cdf2
      assert cdf2 < cdf3
    end

    test "cdf approaches 1 for large x" do
      dist = FDistribution.new(d1: 10.0, d2: 20.0)
      cdf = FDistribution.cdf(dist, 10.0)
      assert cdf > 0.99
    end
  end

  describe "quantile/2" do
    test "returns 0 at p=0" do
      dist = FDistribution.new(d1: 5.0, d2: 10.0)
      assert FDistribution.quantile(dist, 0.0) == 0.0
    end

    test "returns infinity at p=1" do
      dist = FDistribution.new(d1: 5.0, d2: 10.0)
      assert FDistribution.quantile(dist, 1.0) == :infinity
    end

    test "median is in reasonable range" do
      dist = FDistribution.new(d1: 5.0, d2: 10.0)
      q = FDistribution.quantile(dist, 0.5)
      assert q > 0.5 and q < 1.5
    end
  end

  describe "mean/1" do
    test "returns d2/(d2-2) for d2 > 2" do
      dist = FDistribution.new(d1: 5.0, d2: 10.0)
      mean = FDistribution.mean(dist)
      assert_in_delta mean, 1.25, 0.0001
    end

    test "returns :nan for d2 <= 2" do
      dist = FDistribution.new(d1: 5.0, d2: 2.0)
      assert FDistribution.mean(dist) == :nan
    end
  end

  describe "variance/1" do
    test "returns correct variance for d2 > 4" do
      dist = FDistribution.new(d1: 5.0, d2: 10.0)
      variance = FDistribution.variance(dist)
      assert variance > 0
    end

    test "returns :nan for d2 <= 4" do
      dist = FDistribution.new(d1: 5.0, d2: 4.0)
      assert FDistribution.variance(dist) == :nan
    end
  end

  describe "validate/1" do
    test "returns :ok for valid distribution" do
      dist = %FDistribution{d1: 5.0, d2: 10.0}
      assert FDistribution.validate(dist) == :ok
    end

    test "returns error for non-positive d1" do
      dist = %FDistribution{d1: -1.0, d2: 10.0}
      assert {:error, :d1_must_be_positive} = FDistribution.validate(dist)
    end

    test "returns error for non-positive d2" do
      dist = %FDistribution{d1: 5.0, d2: 0.0}
      assert {:error, :d2_must_be_positive} = FDistribution.validate(dist)
    end
  end

  describe "additional statistics" do
    test "skewness is positive for d2 > 6" do
      dist = FDistribution.new(d1: 10.0, d2: 20.0)
      skewness = FDistribution.skewness(dist)
      assert skewness > 0
    end

    test "kurtosis is positive for d2 > 8" do
      dist = FDistribution.new(d1: 10.0, d2: 20.0)
      kurtosis = FDistribution.kurtosis(dist)
      assert kurtosis > 0
    end

    test "mode is positive for d1 > 2" do
      dist = FDistribution.new(d1: 5.0, d2: 10.0)
      mode = FDistribution.mode(dist)
      assert mode > 0
    end

    test "mode is nil for d1 <= 2" do
      dist = FDistribution.new(d1: 1.0, d2: 10.0)
      assert FDistribution.mode(dist) == nil
    end

    test "median is positive" do
      dist = FDistribution.new(d1: 5.0, d2: 10.0)
      median = FDistribution.median(dist)
      assert median > 0.5 and median < 1.5
    end

    test "entropy is a float" do
      dist = FDistribution.new(d1: 5.0, d2: 10.0)
      entropy = FDistribution.entropy(dist)
      assert is_float(entropy)
    end

    test "support is [0, infinity)" do
      dist = FDistribution.new(d1: 5.0, d2: 10.0)
      assert FDistribution.support(dist) == {0.0, :infinity}
    end
  end
end
