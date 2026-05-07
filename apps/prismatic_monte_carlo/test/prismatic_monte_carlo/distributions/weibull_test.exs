defmodule PrismaticMonteCarlo.Distributions.WeibullTest do
  use ExUnit.Case, async: true

  alias PrismaticMonteCarlo.Distributions.Weibull

  doctest Weibull

  describe "new/1" do
    test "creates distribution with valid params" do
      dist = Weibull.new(shape: 2.0, scale: 1.0)
      assert dist.shape == 2.0
      assert dist.scale == 1.0
    end

    test "creates distribution with different params" do
      dist = Weibull.new(shape: 1.5, scale: 3.0)
      assert dist.shape == 1.5
      assert dist.scale == 3.0
    end

    test "returns error for invalid shape (non-positive)" do
      assert {:error, :shape_must_be_positive} = Weibull.new(shape: -1.0, scale: 1.0)
      assert {:error, :shape_must_be_positive} = Weibull.new(shape: 0, scale: 1.0)
    end

    test "returns error for invalid scale (non-positive)" do
      assert {:error, :scale_must_be_positive} = Weibull.new(shape: 1.0, scale: -1.0)
      assert {:error, :scale_must_be_positive} = Weibull.new(shape: 1.0, scale: 0)
    end
  end

  describe "sample/1" do
    test "returns non-negative float" do
      dist = Weibull.new(shape: 2.0, scale: 1.0)
      sample = Weibull.sample(dist)
      assert is_float(sample)
      assert sample >= 0
    end

    test "samples have approximately correct mean" do
      dist = Weibull.new(shape: 2.0, scale: 1.0)
      samples = Weibull.sample_n(dist, 10_000)
      mean = Enum.sum(samples) / length(samples)
      # Expected mean is approximately 0.8862
      assert_in_delta mean, 0.8862, 0.1
    end
  end

  describe "sample_n/2" do
    test "returns correct number of samples" do
      dist = Weibull.new(shape: 2.0, scale: 1.0)
      samples = Weibull.sample_n(dist, 100)
      assert length(samples) == 100
    end

    test "all samples are non-negative" do
      dist = Weibull.new(shape: 1.0, scale: 1.0)
      samples = Weibull.sample_n(dist, 1000)
      assert Enum.all?(samples, &(&1 >= 0))
    end
  end

  describe "pdf/2" do
    test "returns correct density" do
      dist = Weibull.new(shape: 2.0, scale: 1.0)
      pdf = Weibull.pdf(dist, 1.0)
      assert_in_delta pdf, 0.7358, 0.001
    end

    test "returns 0 for negative x" do
      dist = Weibull.new(shape: 2.0, scale: 1.0)
      assert Weibull.pdf(dist, -1.0) == 0.0
    end

    test "pdf at x=0 for shape=1" do
      dist = Weibull.new(shape: 1.0, scale: 1.0)
      assert_in_delta Weibull.pdf(dist, 0.0), 1.0, 0.001
    end
  end

  describe "cdf/2" do
    test "returns 0 at x=0" do
      dist = Weibull.new(shape: 2.0, scale: 1.0)
      assert Weibull.cdf(dist, 0.0) == 0.0
    end

    test "returns 0 for negative x" do
      dist = Weibull.new(shape: 2.0, scale: 1.0)
      assert Weibull.cdf(dist, -1.0) == 0.0
    end

    test "returns approximately 0.6321 at x=1 for exponential" do
      dist = Weibull.new(shape: 1.0, scale: 1.0)
      cdf = Weibull.cdf(dist, 1.0)
      assert_in_delta cdf, 0.6321, 0.001
    end
  end

  describe "quantile/2" do
    test "returns 0 at p=0" do
      dist = Weibull.new(shape: 2.0, scale: 1.0)
      assert Weibull.quantile(dist, 0) == 0.0
    end

    test "returns infinity at p=1" do
      dist = Weibull.new(shape: 2.0, scale: 1.0)
      assert Weibull.quantile(dist, 1) == :infinity
    end

    test "returns correct median" do
      dist = Weibull.new(shape: 2.0, scale: 1.0)
      q = Weibull.quantile(dist, 0.5)
      assert_in_delta q, 0.8326, 0.001
    end
  end

  describe "mean/1" do
    test "returns correct mean for exponential" do
      dist = Weibull.new(shape: 1.0, scale: 1.0)
      assert_in_delta Weibull.mean(dist), 1.0, 0.0001
    end

    test "returns correct mean for shape=2" do
      dist = Weibull.new(shape: 2.0, scale: 1.0)
      mean = Weibull.mean(dist)
      assert_in_delta mean, 0.8862, 0.001
    end
  end

  describe "variance/1" do
    test "returns correct variance for exponential" do
      dist = Weibull.new(shape: 1.0, scale: 1.0)
      assert_in_delta Weibull.variance(dist), 1.0, 0.0001
    end

    test "variance is positive" do
      dist = Weibull.new(shape: 2.0, scale: 1.0)
      assert Weibull.variance(dist) > 0
    end
  end

  describe "validate/1" do
    test "returns :ok for valid distribution" do
      dist = %Weibull{shape: 2.0, scale: 1.0}
      assert Weibull.validate(dist) == :ok
    end

    test "returns error for non-positive shape" do
      dist = %Weibull{shape: -1.0, scale: 1.0}
      assert {:error, :shape_must_be_positive} = Weibull.validate(dist)
    end

    test "returns error for non-positive scale" do
      dist = %Weibull{shape: 1.0, scale: 0.0}
      assert {:error, :scale_must_be_positive} = Weibull.validate(dist)
    end
  end

  describe "additional statistics" do
    test "mode is 0 for shape <= 1" do
      dist = Weibull.new(shape: 1.0, scale: 1.0)
      assert Weibull.mode(dist) == 0.0

      dist2 = Weibull.new(shape: 0.5, scale: 1.0)
      assert Weibull.mode(dist2) == 0.0
    end

    test "mode for shape > 1" do
      dist = Weibull.new(shape: 2.0, scale: 1.0)
      mode = Weibull.mode(dist)
      assert_in_delta mode, 0.7071, 0.001
    end

    test "median calculation" do
      dist = Weibull.new(shape: 1.0, scale: 1.0)
      median = Weibull.median(dist)
      assert_in_delta median, 0.6931, 0.001
    end

    test "skewness for exponential is 2" do
      dist = Weibull.new(shape: 1.0, scale: 1.0)
      skew = Weibull.skewness(dist)
      assert_in_delta skew, 2.0, 0.001
    end

    test "kurtosis for exponential is 6" do
      dist = Weibull.new(shape: 1.0, scale: 1.0)
      kurt = Weibull.kurtosis(dist)
      assert_in_delta kurt, 6.0, 0.001
    end

    test "entropy for exponential" do
      dist = Weibull.new(shape: 1.0, scale: 1.0)
      entropy = Weibull.entropy(dist)
      assert_in_delta entropy, 1.0, 0.001
    end

    test "support is [0, infinity)" do
      dist = Weibull.new(shape: 2.0, scale: 1.0)
      assert Weibull.support(dist) == {0, :infinity}
    end

    test "survival function" do
      dist = Weibull.new(shape: 2.0, scale: 1.0)
      surv = Weibull.survival(dist, 1.0)
      assert_in_delta surv, 0.3679, 0.001
    end

    test "hazard function" do
      dist = Weibull.new(shape: 2.0, scale: 1.0)
      hazard = Weibull.hazard(dist, 1.0)
      assert_in_delta hazard, 2.0, 0.001
    end
  end
end
