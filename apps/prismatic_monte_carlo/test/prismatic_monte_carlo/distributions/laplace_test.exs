defmodule PrismaticMonteCarlo.Distributions.LaplaceTest do
  use ExUnit.Case, async: true

  alias PrismaticMonteCarlo.Distributions.Laplace

  doctest Laplace

  describe "new/1" do
    test "creates distribution with valid params" do
      dist = Laplace.new(mu: 0.0, b: 1.0)
      assert dist.mu == 0.0
      assert dist.b == 1.0
    end

    test "creates distribution with different params" do
      dist = Laplace.new(mu: 5.0, b: 2.0)
      assert dist.mu == 5.0
      assert dist.b == 2.0
    end

    test "creates distribution with negative location" do
      dist = Laplace.new(mu: -3.0, b: 0.5)
      assert dist.mu == -3.0
      assert dist.b == 0.5
    end
  end

  describe "sample/1" do
    test "returns float" do
      dist = Laplace.new(mu: 0.0, b: 1.0)
      sample = Laplace.sample(dist)
      assert is_float(sample)
    end

    test "samples are centered around mu" do
      dist = Laplace.new(mu: 5.0, b: 2.0)
      samples = Laplace.sample_n(dist, 10_000)
      mean = Enum.sum(samples) / length(samples)
      assert_in_delta mean, 5.0, 0.3
    end
  end

  describe "sample_n/2" do
    test "returns correct number of samples" do
      dist = Laplace.new(mu: 0.0, b: 1.0)
      samples = Laplace.sample_n(dist, 100)
      assert length(samples) == 100
    end

    test "all samples are floats" do
      dist = Laplace.new(mu: 0.0, b: 0.5)
      samples = Laplace.sample_n(dist, 50)
      assert Enum.all?(samples, &is_float/1)
    end
  end

  describe "pdf/2" do
    test "returns correct density at location" do
      dist = Laplace.new(mu: 0.0, b: 1.0)
      pdf = Laplace.pdf(dist, 0.0)
      assert_in_delta pdf, 0.5, 0.0001
    end

    test "pdf is symmetric around mu" do
      dist = Laplace.new(mu: 0.0, b: 1.0)
      pdf_left = Laplace.pdf(dist, -2.0)
      pdf_right = Laplace.pdf(dist, 2.0)
      assert_in_delta pdf_left, pdf_right, 0.000001
    end

    test "pdf at x=1 for standard Laplace" do
      dist = Laplace.new(mu: 0.0, b: 1.0)
      pdf = Laplace.pdf(dist, 1.0)
      assert_in_delta pdf, 0.1839, 0.001
    end
  end

  describe "cdf/2" do
    test "returns 0.5 at location" do
      dist = Laplace.new(mu: 0.0, b: 1.0)
      cdf = Laplace.cdf(dist, 0.0)
      assert_in_delta cdf, 0.5, 0.0001
    end

    test "cdf > 0.8 at location + scale" do
      dist = Laplace.new(mu: 0.0, b: 1.0)
      cdf = Laplace.cdf(dist, 1.0)
      assert cdf > 0.8
    end

    test "cdf < 0.2 at location - scale" do
      dist = Laplace.new(mu: 0.0, b: 1.0)
      cdf = Laplace.cdf(dist, -1.0)
      assert cdf < 0.2
    end
  end

  describe "quantile/2" do
    test "returns mu at p=0.5" do
      dist = Laplace.new(mu: 0.0, b: 1.0)
      q = Laplace.quantile(dist, 0.5)
      assert_in_delta q, 0.0, 0.0001
    end

    test "returns neg_infinity at p=0" do
      dist = Laplace.new(mu: 0.0, b: 1.0)
      assert Laplace.quantile(dist, 0.0) == :neg_infinity
    end

    test "returns infinity at p=1" do
      dist = Laplace.new(mu: 0.0, b: 1.0)
      assert Laplace.quantile(dist, 1.0) == :infinity
    end

    test "returns approximately ln(2) at p=0.75" do
      dist = Laplace.new(mu: 0.0, b: 1.0)
      q = Laplace.quantile(dist, 0.75)
      assert_in_delta q, 0.6931, 0.001
    end
  end

  describe "mean/1" do
    test "returns mu" do
      dist = Laplace.new(mu: 0.0, b: 1.0)
      assert Laplace.mean(dist) == 0.0

      dist2 = Laplace.new(mu: 5.0, b: 2.0)
      assert Laplace.mean(dist2) == 5.0
    end
  end

  describe "variance/1" do
    test "returns 2*b^2" do
      dist = Laplace.new(mu: 0.0, b: 1.0)
      assert Laplace.variance(dist) == 2.0

      dist2 = Laplace.new(mu: 0.0, b: 2.0)
      assert Laplace.variance(dist2) == 8.0
    end
  end

  describe "validate/1" do
    test "returns :ok for valid distribution" do
      dist = %Laplace{mu: 0.0, b: 1.0}
      assert Laplace.validate(dist) == :ok
    end

    test "returns error for non-positive b" do
      dist = %Laplace{mu: 0.0, b: -1.0}
      assert {:error, :b_must_be_positive} = Laplace.validate(dist)
    end
  end

  describe "additional statistics" do
    test "skewness is always 0" do
      dist = Laplace.new(mu: 0.0, b: 1.0)
      assert Laplace.skewness(dist) == 0.0
    end

    test "kurtosis is always 3" do
      dist = Laplace.new(mu: 0.0, b: 1.0)
      assert Laplace.kurtosis(dist) == 3.0
    end

    test "mode equals mu" do
      dist = Laplace.new(mu: 5.0, b: 2.0)
      assert Laplace.mode(dist) == 5.0
    end

    test "median equals mu" do
      dist = Laplace.new(mu: 5.0, b: 2.0)
      assert Laplace.median(dist) == 5.0
    end

    test "entropy = 1 + ln(2b)" do
      dist = Laplace.new(mu: 0.0, b: 1.0)
      entropy = Laplace.entropy(dist)
      assert_in_delta entropy, 1.6931, 0.001
    end

    test "support is (-infinity, infinity)" do
      dist = Laplace.new(mu: 0.0, b: 1.0)
      assert Laplace.support(dist) == {:neg_infinity, :infinity}
    end

    test "mgf at t=0 is 1" do
      dist = Laplace.new(mu: 0.0, b: 1.0)
      assert Laplace.mgf(dist, 0.0) == 1.0
    end

    test "mgf is undefined for large t" do
      dist = Laplace.new(mu: 0.0, b: 1.0)
      assert Laplace.mgf(dist, 2.0) == :undefined
    end

    test "characteristic function at t=0" do
      dist = Laplace.new(mu: 0.0, b: 1.0)
      {real, imag} = Laplace.characteristic_fn(dist, 0.0)
      assert_in_delta real, 1.0, 0.0001
      assert_in_delta imag, 0.0, 0.0001
    end
  end
end
