defmodule PrismaticMonteCarlo.Distributions.NormalTest do
  use ExUnit.Case, async: true

  alias PrismaticMonteCarlo.Distributions.Normal

  doctest Normal

  describe "new/2" do
    test "creates distribution with valid params" do
      dist = Normal.new(100, 15)
      assert dist.mean == 100.0
      assert dist.std == 15.0
    end

    test "converts integers to floats" do
      dist = Normal.new(0, 1)
      assert dist.mean == 0.0
      assert dist.std == 1.0
    end

    test "allows negative mean" do
      dist = Normal.new(-5.5, 2.3)
      assert dist.mean == -5.5
      assert dist.std == 2.3
    end

    test "raises on invalid std (non-positive)" do
      assert_raise FunctionClauseError, fn -> Normal.new(0, -1) end
      assert_raise FunctionClauseError, fn -> Normal.new(0, 0) end
    end
  end

  describe "standard/0" do
    test "creates standard normal distribution" do
      dist = Normal.standard()
      assert dist.mean == 0.0
      assert dist.std == 1.0
    end
  end

  describe "sample/1" do
    test "returns float" do
      dist = Normal.new(0, 1)
      sample = Normal.sample(dist)
      assert is_float(sample)
    end

    test "samples have correct mean" do
      dist = Normal.new(0, 1)
      samples = Normal.sample_n(dist, 10_000)
      mean = Enum.sum(samples) / length(samples)
      assert_in_delta mean, 0, 0.1
    end

    test "samples have correct standard deviation" do
      dist = Normal.new(0, 1)
      samples = Normal.sample_n(dist, 10_000)
      mean = Enum.sum(samples) / length(samples)
      variance = Enum.sum(Enum.map(samples, &:math.pow(&1 - mean, 2))) / length(samples)
      std = :math.sqrt(variance)
      assert_in_delta std, 1.0, 0.1
    end
  end

  describe "sample_n/2" do
    test "returns correct number of samples" do
      dist = Normal.new(0, 1)
      samples = Normal.sample_n(dist, 100)
      assert length(samples) == 100
    end

    test "all samples are floats" do
      dist = Normal.new(100, 15)
      samples = Normal.sample_n(dist, 1000)
      assert Enum.all?(samples, &is_float/1)
    end
  end

  describe "pdf/2" do
    test "returns correct density at mean" do
      dist = Normal.new(0, 1)
      density = Normal.pdf(dist, 0)
      assert_in_delta density, 0.3989, 0.001
    end

    test "pdf is symmetric around mean" do
      dist = Normal.standard()
      pdf1 = Normal.pdf(dist, 1.0)
      pdf2 = Normal.pdf(dist, -1.0)
      assert_in_delta pdf1, pdf2, 0.0001
    end

    test "pdf decreases away from mean" do
      dist = Normal.standard()
      pdf_at_mean = Normal.pdf(dist, 0)
      pdf_at_1 = Normal.pdf(dist, 1)
      pdf_at_2 = Normal.pdf(dist, 2)
      assert pdf_at_mean > pdf_at_1
      assert pdf_at_1 > pdf_at_2
    end
  end

  describe "cdf/2" do
    test "returns 0.5 at mean" do
      dist = Normal.new(0, 1)
      assert Normal.cdf(dist, 0) == 0.5
    end

    test "returns approximately 0.975 at 1.96 std" do
      dist = Normal.standard()
      cdf = Normal.cdf(dist, 1.96)
      assert_in_delta cdf, 0.975, 0.001
    end

    test "returns approximately 0.025 at -1.96 std" do
      dist = Normal.standard()
      cdf = Normal.cdf(dist, -1.96)
      assert_in_delta cdf, 0.025, 0.001
    end
  end

  describe "quantile/2" do
    test "returns mean at p=0.5" do
      dist = Normal.standard()
      assert Normal.quantile(dist, 0.5) == 0.0
    end

    test "returns approximately 1.96 at p=0.975" do
      dist = Normal.standard()
      q = Normal.quantile(dist, 0.975)
      assert_in_delta q, 1.96, 0.01
    end

    test "returns neg_infinity at p=0" do
      dist = Normal.standard()
      assert Normal.quantile(dist, 0) == :neg_infinity
    end

    test "returns infinity at p=1" do
      dist = Normal.standard()
      assert Normal.quantile(dist, 1) == :infinity
    end
  end

  describe "mean/1" do
    test "returns correct mean" do
      dist = Normal.new(100.0, 15.0)
      assert Normal.mean(dist) == 100.0
    end
  end

  describe "variance/1" do
    test "returns correct variance" do
      dist = Normal.new(100.0, 15.0)
      assert Normal.variance(dist) == 225.0
    end

    test "returns 1 for standard normal" do
      dist = Normal.standard()
      assert Normal.variance(dist) == 1.0
    end
  end

  describe "validate/1" do
    test "returns :ok for valid distribution" do
      dist = Normal.new(0.0, 1.0)
      assert Normal.validate(dist) == :ok
    end

    test "returns error for negative std" do
      dist = %Normal{mean: 0.0, std: -1.0}
      assert {:error, :std_must_be_positive} = Normal.validate(dist)
    end
  end

  describe "additional statistics" do
    test "skewness is zero" do
      dist = Normal.new(100.0, 15.0)
      assert Normal.skewness(dist) == 0.0
    end

    test "kurtosis is zero" do
      dist = Normal.new(100.0, 15.0)
      assert Normal.kurtosis(dist) == 0.0
    end

    test "mode equals mean" do
      dist = Normal.new(100.0, 15.0)
      assert Normal.mode(dist) == 100.0
    end

    test "median equals mean" do
      dist = Normal.new(100.0, 15.0)
      assert Normal.median(dist) == 100.0
    end

    test "entropy for standard normal" do
      dist = Normal.standard()
      entropy = Normal.entropy(dist)
      assert_in_delta entropy, 1.4189, 0.001
    end

    test "support is neg_infinity to infinity" do
      dist = Normal.new(100.0, 15.0)
      assert Normal.support(dist) == {:neg_infinity, :infinity}
    end

    test "z_score calculation" do
      dist = Normal.new(100.0, 15.0)
      assert Normal.z_score(dist, 115.0) == 1.0
      assert Normal.z_score(dist, 85.0) == -1.0
    end

    test "confidence_interval at 95%" do
      dist = Normal.new(100.0, 15.0)
      {lower, upper} = Normal.confidence_interval(dist, 0.95)
      assert_in_delta lower, 70.6, 0.1
      assert_in_delta upper, 129.4, 0.1
    end
  end
end
