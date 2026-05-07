defmodule PrismaticMonteCarlo.Distributions.StudentTTest do
  use ExUnit.Case, async: true

  alias PrismaticMonteCarlo.Distributions.StudentT

  doctest StudentT

  describe "new/1" do
    test "creates distribution with valid nu" do
      dist = StudentT.new(nu: 10.0)
      assert dist.nu == 10.0
    end

    test "creates distribution with nu = 1 (Cauchy)" do
      dist = StudentT.new(nu: 1.0)
      assert dist.nu == 1.0
    end

    test "creates distribution with large nu" do
      dist = StudentT.new(nu: 100.0)
      assert dist.nu == 100.0
    end
  end

  describe "sample/1" do
    test "returns float" do
      dist = StudentT.new(nu: 10.0)
      sample = StudentT.sample(dist)
      assert is_float(sample)
    end

    test "samples are centered around 0" do
      dist = StudentT.new(nu: 30.0)
      samples = StudentT.sample_n(dist, 10_000)
      mean = Enum.sum(samples) / length(samples)
      # Should be close to 0
      assert_in_delta mean, 0.0, 0.2
    end
  end

  describe "sample_n/2" do
    test "returns correct number of samples" do
      dist = StudentT.new(nu: 10.0)
      samples = StudentT.sample_n(dist, 100)
      assert length(samples) == 100
    end

    test "all samples are floats" do
      dist = StudentT.new(nu: 5.0)
      samples = StudentT.sample_n(dist, 50)
      assert Enum.all?(samples, &is_float/1)
    end
  end

  describe "pdf/2" do
    test "returns correct density at x=0" do
      dist = StudentT.new(nu: 10.0)
      pdf = StudentT.pdf(dist, 0.0)
      assert_in_delta pdf, 0.3891, 0.001
    end

    test "pdf is symmetric around 0" do
      dist = StudentT.new(nu: 5.0)
      pdf_left = StudentT.pdf(dist, -2.0)
      pdf_right = StudentT.pdf(dist, 2.0)
      assert_in_delta pdf_left, pdf_right, 0.000001
    end

    test "pdf for nu=1 (Cauchy) at x=0" do
      dist = StudentT.new(nu: 1.0)
      pdf = StudentT.pdf(dist, 0.0)
      assert_in_delta pdf, 0.3183, 0.001
    end
  end

  describe "cdf/2" do
    test "returns 0.5 at x=0" do
      dist = StudentT.new(nu: 10.0)
      cdf = StudentT.cdf(dist, 0.0)
      assert_in_delta cdf, 0.5, 0.0001
    end

    test "cdf increases with x" do
      dist = StudentT.new(nu: 5.0)
      cdf1 = StudentT.cdf(dist, -2.0)
      cdf2 = StudentT.cdf(dist, 0.0)
      cdf3 = StudentT.cdf(dist, 2.0)
      assert cdf1 < cdf2
      assert cdf2 < cdf3
    end

    test "cdf is approximately correct at critical value" do
      dist = StudentT.new(nu: 10.0)
      cdf = StudentT.cdf(dist, 2.228)
      assert cdf > 0.97
    end
  end

  describe "quantile/2" do
    test "returns 0 at p=0.5" do
      dist = StudentT.new(nu: 10.0)
      q = StudentT.quantile(dist, 0.5)
      assert_in_delta q, 0.0, 0.001
    end

    test "returns neg_infinity at p=0" do
      dist = StudentT.new(nu: 10.0)
      assert StudentT.quantile(dist, 0.0) == :neg_infinity
    end

    test "returns infinity at p=1" do
      dist = StudentT.new(nu: 10.0)
      assert StudentT.quantile(dist, 1.0) == :infinity
    end

    test "returns approximately correct 97.5th percentile" do
      dist = StudentT.new(nu: 10.0)
      q = StudentT.quantile(dist, 0.975)
      assert_in_delta q, 2.23, 0.05
    end
  end

  describe "mean/1" do
    test "returns 0 for nu > 1" do
      dist = StudentT.new(nu: 10.0)
      assert StudentT.mean(dist) == 0.0
    end

    test "returns 0 for nu = 2" do
      dist = StudentT.new(nu: 2.0)
      assert StudentT.mean(dist) == 0.0
    end
  end

  describe "variance/1" do
    test "returns nu/(nu-2) for nu > 2" do
      dist = StudentT.new(nu: 10.0)
      variance = StudentT.variance(dist)
      assert_in_delta variance, 1.25, 0.0001
    end

    test "returns infinity for 1 < nu <= 2" do
      dist = StudentT.new(nu: 1.5)
      assert StudentT.variance(dist) == :infinity
    end
  end

  describe "validate/1" do
    test "returns :ok for valid distribution" do
      dist = %StudentT{nu: 10.0}
      assert StudentT.validate(dist) == :ok
    end

    test "returns error for non-positive nu" do
      dist = %StudentT{nu: -1.0}
      assert {:error, :nu_must_be_positive} = StudentT.validate(dist)
    end
  end

  describe "additional statistics" do
    test "skewness is 0 for nu > 3" do
      dist = StudentT.new(nu: 10.0)
      assert StudentT.skewness(dist) == 0.0
    end

    test "kurtosis = 6/(nu-4) for nu > 4" do
      dist = StudentT.new(nu: 10.0)
      kurt = StudentT.kurtosis(dist)
      assert_in_delta kurt, 1.0, 0.0001
    end

    test "mode is 0" do
      dist = StudentT.new(nu: 10.0)
      assert StudentT.mode(dist) == 0.0
    end

    test "median is 0" do
      dist = StudentT.new(nu: 10.0)
      assert StudentT.median(dist) == 0.0
    end

    test "entropy is positive" do
      dist = StudentT.new(nu: 10.0)
      entropy = StudentT.entropy(dist)
      assert entropy > 1.0
    end

    test "support is (-infinity, infinity)" do
      dist = StudentT.new(nu: 10.0)
      assert StudentT.support(dist) == {:neg_infinity, :infinity}
    end
  end
end
