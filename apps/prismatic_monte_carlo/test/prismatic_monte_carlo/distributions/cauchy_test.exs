defmodule PrismaticMonteCarlo.Distributions.CauchyTest do
  use ExUnit.Case, async: true

  alias PrismaticMonteCarlo.Distributions.Cauchy

  doctest Cauchy

  describe "new/1" do
    test "creates distribution with valid params" do
      dist = Cauchy.new(location: 0.0, scale: 1.0)
      assert dist.location == 0.0
      assert dist.scale == 1.0
    end

    test "creates distribution with different params" do
      dist = Cauchy.new(location: 5.0, scale: 2.0)
      assert dist.location == 5.0
      assert dist.scale == 2.0
    end

    test "returns error for invalid scale (non-positive)" do
      assert {:error, :scale_must_be_positive} = Cauchy.new(location: 0.0, scale: -1.0)
      assert {:error, :scale_must_be_positive} = Cauchy.new(location: 0.0, scale: 0.0)
    end
  end

  describe "sample/1" do
    test "returns float" do
      dist = Cauchy.new(location: 0.0, scale: 1.0)
      sample = Cauchy.sample(dist)
      assert is_float(sample)
    end

    test "samples are distributed around location" do
      dist = Cauchy.new(location: 10.0, scale: 1.0)
      samples = Cauchy.sample_n(dist, 10_000)
      sorted = Enum.sort(samples)
      median = Enum.at(sorted, 5000)
      # Median should be close to location
      assert_in_delta median, 10.0, 1.0
    end
  end

  describe "sample_n/2" do
    test "returns correct number of samples" do
      dist = Cauchy.new(location: 0.0, scale: 1.0)
      samples = Cauchy.sample_n(dist, 100)
      assert length(samples) == 100
    end

    test "all samples are floats" do
      dist = Cauchy.new(location: 0.0, scale: 1.0)
      samples = Cauchy.sample_n(dist, 50)
      assert Enum.all?(samples, &is_float/1)
    end
  end

  describe "pdf/2" do
    test "returns correct density at location" do
      dist = Cauchy.new(location: 0.0, scale: 1.0)
      pdf = Cauchy.pdf(dist, 0.0)
      assert_in_delta pdf, 0.3183, 0.001
    end

    test "pdf is symmetric around location" do
      dist = Cauchy.new(location: 0.0, scale: 1.0)
      pdf_left = Cauchy.pdf(dist, -2.0)
      pdf_right = Cauchy.pdf(dist, 2.0)
      assert_in_delta pdf_left, pdf_right, 0.000001
    end

    test "pdf at x=1 for standard Cauchy" do
      dist = Cauchy.new(location: 0.0, scale: 1.0)
      pdf = Cauchy.pdf(dist, 1.0)
      assert_in_delta pdf, 0.1592, 0.001
    end
  end

  describe "cdf/2" do
    test "returns 0.5 at location" do
      dist = Cauchy.new(location: 0.0, scale: 1.0)
      cdf = Cauchy.cdf(dist, 0.0)
      assert_in_delta cdf, 0.5, 0.0001
    end

    test "returns 0.75 at location + scale" do
      dist = Cauchy.new(location: 0.0, scale: 1.0)
      cdf = Cauchy.cdf(dist, 1.0)
      assert_in_delta cdf, 0.75, 0.0001
    end

    test "returns 0.25 at location - scale" do
      dist = Cauchy.new(location: 0.0, scale: 1.0)
      cdf = Cauchy.cdf(dist, -1.0)
      assert_in_delta cdf, 0.25, 0.0001
    end
  end

  describe "quantile/2" do
    test "returns location at p=0.5" do
      dist = Cauchy.new(location: 0.0, scale: 1.0)
      q = Cauchy.quantile(dist, 0.5)
      assert_in_delta q, 0.0, 0.0001
    end

    test "returns neg_infinity at p=0" do
      dist = Cauchy.new(location: 0.0, scale: 1.0)
      assert Cauchy.quantile(dist, 0) == :neg_infinity
    end

    test "returns infinity at p=1" do
      dist = Cauchy.new(location: 0.0, scale: 1.0)
      assert Cauchy.quantile(dist, 1) == :infinity
    end

    test "returns location + scale at p=0.75" do
      dist = Cauchy.new(location: 0.0, scale: 1.0)
      q = Cauchy.quantile(dist, 0.75)
      assert_in_delta q, 1.0, 0.0001
    end
  end

  describe "mean/1" do
    test "returns :undefined (mean does not exist)" do
      dist = Cauchy.new(location: 0.0, scale: 1.0)
      assert Cauchy.mean(dist) == :undefined
    end
  end

  describe "variance/1" do
    test "returns :undefined (variance does not exist)" do
      dist = Cauchy.new(location: 0.0, scale: 1.0)
      assert Cauchy.variance(dist) == :undefined
    end
  end

  describe "validate/1" do
    test "returns :ok for valid distribution" do
      dist = %Cauchy{location: 0.0, scale: 1.0}
      assert Cauchy.validate(dist) == :ok
    end

    test "returns error for non-positive scale" do
      dist = %Cauchy{location: 0.0, scale: -1.0}
      assert {:error, :scale_must_be_positive} = Cauchy.validate(dist)
    end
  end

  describe "additional statistics" do
    test "std_dev is undefined" do
      dist = Cauchy.new(location: 0.0, scale: 1.0)
      assert Cauchy.std_dev(dist) == :undefined
    end

    test "mode equals location" do
      dist = Cauchy.new(location: 5.0, scale: 2.0)
      assert Cauchy.mode(dist) == 5.0
    end

    test "median equals location" do
      dist = Cauchy.new(location: 5.0, scale: 2.0)
      assert Cauchy.median(dist) == 5.0
    end

    test "skewness is undefined" do
      dist = Cauchy.new(location: 0.0, scale: 1.0)
      assert Cauchy.skewness(dist) == :undefined
    end

    test "kurtosis is undefined" do
      dist = Cauchy.new(location: 0.0, scale: 1.0)
      assert Cauchy.kurtosis(dist) == :undefined
    end

    test "entropy" do
      dist = Cauchy.new(location: 0.0, scale: 1.0)
      entropy = Cauchy.entropy(dist)
      assert_in_delta entropy, 2.5310, 0.001
    end

    test "support is (-infinity, infinity)" do
      dist = Cauchy.new(location: 0.0, scale: 1.0)
      assert Cauchy.support(dist) == {:neg_infinity, :infinity}
    end

    test "IQR is 2*scale" do
      dist = Cauchy.new(location: 0.0, scale: 1.0)
      assert Cauchy.iqr(dist) == 2.0

      dist2 = Cauchy.new(location: 5.0, scale: 2.0)
      assert Cauchy.iqr(dist2) == 4.0
    end

    test "FWHM is 2*scale" do
      dist = Cauchy.new(location: 0.0, scale: 1.0)
      assert Cauchy.fwhm(dist) == 2.0
    end
  end
end
