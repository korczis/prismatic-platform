defmodule PrismaticMonteCarlo.Distributions.LogNormalTest do
  use ExUnit.Case, async: true

  alias PrismaticMonteCarlo.Distributions.LogNormal

  doctest LogNormal

  describe "new/1" do
    test "creates distribution with valid params" do
      dist = LogNormal.new(mu: 0.0, sigma: 1.0)
      assert dist.mu == 0.0
      assert dist.sigma == 1.0
    end

    test "creates distribution with different params" do
      dist = LogNormal.new(mu: 2.0, sigma: 0.5)
      assert dist.mu == 2.0
      assert dist.sigma == 0.5
    end

    test "returns error for invalid sigma (non-positive)" do
      assert {:error, :sigma_must_be_positive} = LogNormal.new(mu: 0.0, sigma: -1.0)
      assert {:error, :sigma_must_be_positive} = LogNormal.new(mu: 0.0, sigma: 0.0)
    end
  end

  describe "sample/1" do
    test "returns positive float" do
      dist = LogNormal.new(mu: 0.0, sigma: 1.0)
      sample = LogNormal.sample(dist)
      assert is_float(sample)
      assert sample > 0
    end

    test "samples have approximately correct median" do
      dist = LogNormal.new(mu: 0.0, sigma: 1.0)
      samples = LogNormal.sample_n(dist, 10_000)
      sorted = Enum.sort(samples)
      median = Enum.at(sorted, 5000)
      # Expected median is exp(mu) = exp(0) = 1.0
      assert_in_delta median, 1.0, 0.2
    end
  end

  describe "sample_n/2" do
    test "returns correct number of samples" do
      dist = LogNormal.new(mu: 0.0, sigma: 1.0)
      samples = LogNormal.sample_n(dist, 100)
      assert length(samples) == 100
    end

    test "all samples are positive" do
      dist = LogNormal.new(mu: 1.0, sigma: 0.5)
      samples = LogNormal.sample_n(dist, 1000)
      assert Enum.all?(samples, &(&1 > 0))
    end
  end

  describe "pdf/2" do
    test "returns approximately correct density at x=1 for standard log-normal" do
      dist = LogNormal.new(mu: 0.0, sigma: 1.0)
      pdf = LogNormal.pdf(dist, 1.0)
      assert_in_delta pdf, 0.3989, 0.001
    end

    test "returns 0 for non-positive x" do
      dist = LogNormal.new(mu: 0.0, sigma: 1.0)
      assert LogNormal.pdf(dist, 0.0) == 0.0
      assert LogNormal.pdf(dist, -1.0) == 0.0
    end

    test "pdf is positive for positive x" do
      dist = LogNormal.new(mu: 2.0, sigma: 0.5)
      assert LogNormal.pdf(dist, 5.0) > 0
    end
  end

  describe "cdf/2" do
    test "returns 0.5 at median" do
      dist = LogNormal.new(mu: 0.0, sigma: 1.0)
      cdf = LogNormal.cdf(dist, 1.0)
      assert_in_delta cdf, 0.5, 0.0001
    end

    test "returns 0 for non-positive x" do
      dist = LogNormal.new(mu: 0.0, sigma: 1.0)
      assert LogNormal.cdf(dist, 0.0) == 0.0
    end

    test "cdf increases with x" do
      dist = LogNormal.new(mu: 0.0, sigma: 1.0)
      cdf1 = LogNormal.cdf(dist, 0.5)
      cdf2 = LogNormal.cdf(dist, 1.0)
      cdf3 = LogNormal.cdf(dist, 2.0)
      assert cdf1 < cdf2
      assert cdf2 < cdf3
    end
  end

  describe "quantile/2" do
    test "returns median at p=0.5" do
      dist = LogNormal.new(mu: 0.0, sigma: 1.0)
      q = LogNormal.quantile(dist, 0.5)
      assert_in_delta q, 1.0, 0.0001
    end

    test "returns 0 at p=0" do
      dist = LogNormal.new(mu: 0.0, sigma: 1.0)
      assert LogNormal.quantile(dist, 0) == 0.0
    end

    test "returns infinity at p=1" do
      dist = LogNormal.new(mu: 0.0, sigma: 1.0)
      assert LogNormal.quantile(dist, 1) == :infinity
    end
  end

  describe "mean/1" do
    test "returns exp(mu + sigma^2/2)" do
      dist = LogNormal.new(mu: 0.0, sigma: 1.0)
      mean = LogNormal.mean(dist)
      assert_in_delta mean, 1.6487, 0.001
    end

    test "returns correct mean for different params" do
      dist = LogNormal.new(mu: 2.0, sigma: 0.5)
      mean = LogNormal.mean(dist)
      assert_in_delta mean, 8.3728, 0.001
    end
  end

  describe "variance/1" do
    test "returns correct variance" do
      dist = LogNormal.new(mu: 0.0, sigma: 1.0)
      var = LogNormal.variance(dist)
      assert_in_delta var, 4.6708, 0.001
    end

    test "variance is positive" do
      dist = LogNormal.new(mu: 2.0, sigma: 0.5)
      assert LogNormal.variance(dist) > 0
    end
  end

  describe "validate/1" do
    test "returns :ok for valid distribution" do
      dist = %LogNormal{mu: 0.0, sigma: 1.0}
      assert LogNormal.validate(dist) == :ok
    end

    test "returns error for non-positive sigma" do
      dist = %LogNormal{mu: 0.0, sigma: -1.0}
      assert {:error, :sigma_must_be_positive} = LogNormal.validate(dist)
    end
  end

  describe "additional statistics" do
    test "mode is exp(mu - sigma^2)" do
      dist = LogNormal.new(mu: 0.0, sigma: 1.0)
      mode = LogNormal.mode(dist)
      assert_in_delta mode, 0.3679, 0.001
    end

    test "median is exp(mu)" do
      dist = LogNormal.new(mu: 0.0, sigma: 1.0)
      assert LogNormal.median(dist) == 1.0

      dist2 = LogNormal.new(mu: 2.0, sigma: 0.5)
      assert_in_delta LogNormal.median(dist2), 7.39, 0.01
    end

    test "skewness is always positive" do
      dist = LogNormal.new(mu: 0.0, sigma: 1.0)
      assert LogNormal.skewness(dist) > 0
    end

    test "kurtosis is always positive" do
      dist = LogNormal.new(mu: 0.0, sigma: 1.0)
      assert LogNormal.kurtosis(dist) > 0
    end

    test "entropy" do
      dist = LogNormal.new(mu: 0.0, sigma: 1.0)
      entropy = LogNormal.entropy(dist)
      assert_in_delta entropy, 1.4189, 0.001
    end

    test "support is (0, infinity)" do
      dist = LogNormal.new(mu: 0.0, sigma: 1.0)
      assert LogNormal.support(dist) == {0, :infinity}
    end
  end
end
