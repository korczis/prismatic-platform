defmodule PrismaticMonteCarlo.Distributions.ChiSquaredTest do
  use ExUnit.Case, async: true

  alias PrismaticMonteCarlo.Distributions.ChiSquared

  doctest ChiSquared

  describe "new/1" do
    test "creates distribution with valid df" do
      dist = ChiSquared.new(df: 5)
      assert dist.df == 5
    end

    test "creates distribution with non-integer df" do
      dist = ChiSquared.new(df: 10.5)
      assert dist.df == 10.5
    end

    test "returns error for invalid df (non-positive)" do
      assert {:error, :df_must_be_positive} = ChiSquared.new(df: -1)
      assert {:error, :df_must_be_positive} = ChiSquared.new(df: 0)
    end
  end

  describe "sample/1" do
    test "returns non-negative float" do
      dist = ChiSquared.new(df: 5)
      sample = ChiSquared.sample(dist)
      assert is_float(sample)
      assert sample >= 0
    end

    test "samples have approximately correct mean" do
      dist = ChiSquared.new(df: 5)
      samples = ChiSquared.sample_n(dist, 10_000)
      mean = Enum.sum(samples) / length(samples)
      # Expected mean is df = 5
      assert_in_delta mean, 5.0, 0.5
    end
  end

  describe "sample_n/2" do
    test "returns correct number of samples" do
      dist = ChiSquared.new(df: 5)
      samples = ChiSquared.sample_n(dist, 100)
      assert length(samples) == 100
    end

    test "all samples are non-negative" do
      dist = ChiSquared.new(df: 10)
      samples = ChiSquared.sample_n(dist, 1000)
      assert Enum.all?(samples, &(&1 >= 0))
    end
  end

  describe "pdf/2" do
    test "returns correct density" do
      dist = ChiSquared.new(df: 2)
      pdf = ChiSquared.pdf(dist, 2.0)
      assert_in_delta pdf, 0.1839, 0.001
    end

    test "returns 0 for negative x" do
      dist = ChiSquared.new(df: 5)
      assert ChiSquared.pdf(dist, -1.0) == 0.0
    end

    test "pdf is positive for positive x" do
      dist = ChiSquared.new(df: 3)
      assert ChiSquared.pdf(dist, 1.0) > 0
    end
  end

  describe "cdf/2" do
    test "returns 0 for non-positive x" do
      dist = ChiSquared.new(df: 5)
      assert ChiSquared.cdf(dist, 0.0) == 0.0
      assert ChiSquared.cdf(dist, -1.0) == 0.0
    end

    test "returns approximately 0.6321 at x=2 for df=2" do
      dist = ChiSquared.new(df: 2)
      cdf = ChiSquared.cdf(dist, 2.0)
      assert_in_delta cdf, 0.6321, 0.001
    end

    test "cdf increases with x" do
      dist = ChiSquared.new(df: 5)
      cdf1 = ChiSquared.cdf(dist, 2.0)
      cdf2 = ChiSquared.cdf(dist, 5.0)
      cdf3 = ChiSquared.cdf(dist, 10.0)
      assert cdf1 < cdf2
      assert cdf2 < cdf3
    end
  end

  describe "quantile/2" do
    test "returns 0 at p=0" do
      dist = ChiSquared.new(df: 5)
      assert ChiSquared.quantile(dist, 0.0) == 0.0
    end

    test "returns infinity at p=1" do
      dist = ChiSquared.new(df: 5)
      assert ChiSquared.quantile(dist, 1.0) == :infinity
    end

    test "returns approximately correct 95th percentile for df=1" do
      dist = ChiSquared.new(df: 1)
      q = ChiSquared.quantile(dist, 0.95)
      assert q > 3.5 and q < 4.0
    end

    test "median is between 4 and 5 for df=5" do
      dist = ChiSquared.new(df: 5)
      q = ChiSquared.quantile(dist, 0.5)
      assert q > 4.0 and q < 5.0
    end
  end

  describe "mean/1" do
    test "returns df" do
      dist = ChiSquared.new(df: 5)
      assert ChiSquared.mean(dist) == 5.0

      dist2 = ChiSquared.new(df: 10)
      assert ChiSquared.mean(dist2) == 10.0
    end
  end

  describe "variance/1" do
    test "returns 2*df" do
      dist = ChiSquared.new(df: 5)
      assert ChiSquared.variance(dist) == 10.0

      dist2 = ChiSquared.new(df: 10)
      assert ChiSquared.variance(dist2) == 20.0
    end
  end

  describe "validate/1" do
    test "returns :ok for valid distribution" do
      dist = %ChiSquared{df: 5}
      assert ChiSquared.validate(dist) == :ok
    end

    test "returns error for non-positive df" do
      dist = %ChiSquared{df: -1}
      assert {:error, :df_must_be_positive} = ChiSquared.validate(dist)
    end
  end

  describe "additional statistics" do
    test "std_dev" do
      dist = ChiSquared.new(df: 5)
      std = ChiSquared.std_dev(dist)
      assert_in_delta std, 3.1623, 0.001
    end

    test "mode is max(df-2, 0)" do
      dist = ChiSquared.new(df: 5)
      assert ChiSquared.mode(dist) == 3.0

      dist2 = ChiSquared.new(df: 2)
      assert ChiSquared.mode(dist2) == 0.0

      dist3 = ChiSquared.new(df: 1)
      assert ChiSquared.mode(dist3) == 0.0
    end

    test "median approximation" do
      dist = ChiSquared.new(df: 5)
      median = ChiSquared.median(dist)
      assert median > 4.0 and median < 5.0
    end

    test "skewness = sqrt(8/df)" do
      dist = ChiSquared.new(df: 2)
      skew = ChiSquared.skewness(dist)
      assert_in_delta skew, 2.0, 0.0001
    end

    test "kurtosis = 12/df" do
      dist = ChiSquared.new(df: 4)
      kurt = ChiSquared.kurtosis(dist)
      assert_in_delta kurt, 3.0, 0.0001
    end

    test "entropy" do
      dist = ChiSquared.new(df: 2)
      entropy = ChiSquared.entropy(dist)
      assert_in_delta entropy, 1.6931, 0.001
    end

    test "support is [0, infinity)" do
      dist = ChiSquared.new(df: 5)
      assert ChiSquared.support(dist) == {0, :infinity}
    end

    test "survival function" do
      dist = ChiSquared.new(df: 5)
      surv = ChiSquared.survival(dist, 11.07)
      assert surv < 0.1
    end

    test "critical value" do
      dist = ChiSquared.new(df: 5)
      cv = ChiSquared.critical_value(dist, 0.05)
      assert cv > 11.0 and cv < 11.2
    end

    test "p_value" do
      dist = ChiSquared.new(df: 5)
      pval = ChiSquared.p_value(dist, 11.07)
      assert pval < 0.05
    end
  end
end
