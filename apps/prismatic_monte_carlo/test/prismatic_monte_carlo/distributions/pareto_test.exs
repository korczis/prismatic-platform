defmodule PrismaticMonteCarlo.Distributions.ParetoTest do
  use ExUnit.Case, async: true

  alias PrismaticMonteCarlo.Distributions.Pareto

  doctest Pareto

  describe "new/1" do
    test "creates distribution with valid params" do
      dist = Pareto.new(scale: 1.0, shape: 2.0)
      assert dist.scale == 1.0
      assert dist.shape == 2.0
    end

    test "creates distribution with different params" do
      dist = Pareto.new(scale: 100.0, shape: 1.5)
      assert dist.scale == 100.0
      assert dist.shape == 1.5
    end

    test "returns error for invalid scale (non-positive)" do
      assert {:error, :scale_must_be_positive} = Pareto.new(scale: -1.0, shape: 2.0)
      assert {:error, :scale_must_be_positive} = Pareto.new(scale: 0, shape: 2.0)
    end

    test "returns error for invalid shape (non-positive)" do
      assert {:error, :shape_must_be_positive} = Pareto.new(scale: 1.0, shape: -1.0)
      assert {:error, :shape_must_be_positive} = Pareto.new(scale: 1.0, shape: 0)
    end
  end

  describe "sample/1" do
    test "returns float >= scale" do
      dist = Pareto.new(scale: 1.0, shape: 2.0)
      sample = Pareto.sample(dist)
      assert is_float(sample)
      assert sample >= 1.0
    end

    test "samples respect minimum (scale)" do
      dist = Pareto.new(scale: 5.0, shape: 3.0)
      samples = Pareto.sample_n(dist, 1000)
      assert Enum.all?(samples, &(&1 >= 5.0))
    end
  end

  describe "sample_n/2" do
    test "returns correct number of samples" do
      dist = Pareto.new(scale: 1.0, shape: 2.0)
      samples = Pareto.sample_n(dist, 100)
      assert length(samples) == 100
    end

    test "all samples are >= scale" do
      dist = Pareto.new(scale: 1.0, shape: 2.0)
      samples = Pareto.sample_n(dist, 1000)
      assert Enum.all?(samples, &(&1 >= 1.0))
    end
  end

  describe "pdf/2" do
    test "returns correct density at scale" do
      dist = Pareto.new(scale: 1.0, shape: 2.0)
      pdf = Pareto.pdf(dist, 1.0)
      assert_in_delta pdf, 2.0, 0.0001
    end

    test "returns 0 for x < scale" do
      dist = Pareto.new(scale: 1.0, shape: 2.0)
      assert Pareto.pdf(dist, 0.5) == 0.0
    end

    test "pdf decreases with x (power law)" do
      dist = Pareto.new(scale: 1.0, shape: 2.0)
      pdf1 = Pareto.pdf(dist, 1.0)
      pdf2 = Pareto.pdf(dist, 2.0)
      pdf3 = Pareto.pdf(dist, 4.0)
      assert pdf1 > pdf2
      assert pdf2 > pdf3
    end
  end

  describe "cdf/2" do
    test "returns 0 at scale" do
      dist = Pareto.new(scale: 1.0, shape: 2.0)
      assert Pareto.cdf(dist, 1.0) == 0.0
    end

    test "returns 0 for x < scale" do
      dist = Pareto.new(scale: 1.0, shape: 2.0)
      assert Pareto.cdf(dist, 0.5) == 0.0
    end

    test "returns 0.75 at x=2 for shape=2" do
      dist = Pareto.new(scale: 1.0, shape: 2.0)
      cdf = Pareto.cdf(dist, 2.0)
      assert_in_delta cdf, 0.75, 0.0001
    end
  end

  describe "quantile/2" do
    test "returns scale at p=0" do
      dist = Pareto.new(scale: 1.0, shape: 2.0)
      q = Pareto.quantile(dist, 0.0)
      assert_in_delta q, 1.0, 0.0001
    end

    test "returns infinity at p=1" do
      dist = Pareto.new(scale: 1.0, shape: 2.0)
      assert Pareto.quantile(dist, 1) == :infinity
    end

    test "returns 2 at p=0.75 for shape=2" do
      dist = Pareto.new(scale: 1.0, shape: 2.0)
      q = Pareto.quantile(dist, 0.75)
      assert_in_delta q, 2.0, 0.0001
    end
  end

  describe "mean/1" do
    test "returns correct mean for shape > 1" do
      dist = Pareto.new(scale: 1.0, shape: 3.0)
      mean = Pareto.mean(dist)
      assert_in_delta mean, 1.5, 0.0001
    end

    test "returns infinity for shape <= 1" do
      dist = Pareto.new(scale: 1.0, shape: 1.0)
      assert Pareto.mean(dist) == :infinity
    end
  end

  describe "variance/1" do
    test "returns correct variance for shape > 2" do
      dist = Pareto.new(scale: 1.0, shape: 3.0)
      var = Pareto.variance(dist)
      assert_in_delta var, 0.75, 0.0001
    end

    test "returns infinity for 1 < shape <= 2" do
      dist = Pareto.new(scale: 1.0, shape: 1.5)
      assert Pareto.variance(dist) == :infinity
    end

    test "returns undefined for shape <= 1" do
      dist = Pareto.new(scale: 1.0, shape: 1.0)
      assert Pareto.variance(dist) == :undefined
    end
  end

  describe "validate/1" do
    test "returns :ok for valid distribution" do
      dist = %Pareto{scale: 1.0, shape: 2.0}
      assert Pareto.validate(dist) == :ok
    end

    test "returns error for non-positive scale" do
      dist = %Pareto{scale: -1.0, shape: 2.0}
      assert {:error, :scale_must_be_positive} = Pareto.validate(dist)
    end

    test "returns error for non-positive shape" do
      dist = %Pareto{scale: 1.0, shape: 0.0}
      assert {:error, :shape_must_be_positive} = Pareto.validate(dist)
    end
  end

  describe "additional statistics" do
    test "std_dev for shape > 2" do
      dist = Pareto.new(scale: 1.0, shape: 3.0)
      std = Pareto.std_dev(dist)
      assert_in_delta std, 0.866, 0.001
    end

    test "std_dev is infinity for 1 < shape <= 2" do
      dist = Pareto.new(scale: 1.0, shape: 1.5)
      assert Pareto.std_dev(dist) == :infinity
    end

    test "mode equals scale" do
      dist = Pareto.new(scale: 1.0, shape: 2.0)
      assert Pareto.mode(dist) == 1.0

      dist2 = Pareto.new(scale: 100.0, shape: 3.0)
      assert Pareto.mode(dist2) == 100.0
    end

    test "median calculation" do
      dist = Pareto.new(scale: 1.0, shape: 1.0)
      assert Pareto.median(dist) == 2.0

      dist2 = Pareto.new(scale: 1.0, shape: 2.0)
      median = Pareto.median(dist2)
      assert_in_delta median, 1.4142, 0.001
    end

    test "skewness for shape > 3" do
      dist = Pareto.new(scale: 1.0, shape: 4.0)
      skew = Pareto.skewness(dist)
      assert skew > 0
    end

    test "skewness is undefined for shape <= 3" do
      dist = Pareto.new(scale: 1.0, shape: 2.5)
      assert Pareto.skewness(dist) == :undefined
    end

    test "kurtosis for shape > 4" do
      dist = Pareto.new(scale: 1.0, shape: 5.0)
      kurt = Pareto.kurtosis(dist)
      assert kurt > 0
    end

    test "kurtosis is undefined for shape <= 4" do
      dist = Pareto.new(scale: 1.0, shape: 3.5)
      assert Pareto.kurtosis(dist) == :undefined
    end

    test "entropy" do
      dist = Pareto.new(scale: 1.0, shape: 1.0)
      entropy = Pareto.entropy(dist)
      assert_in_delta entropy, 2.0, 0.0001
    end

    test "support is [scale, infinity)" do
      dist = Pareto.new(scale: 1.0, shape: 2.0)
      assert Pareto.support(dist) == {1.0, :infinity}

      dist2 = Pareto.new(scale: 100.0, shape: 3.0)
      assert Pareto.support(dist2) == {100.0, :infinity}
    end

    test "survival function" do
      dist = Pareto.new(scale: 1.0, shape: 2.0)
      surv = Pareto.survival(dist, 2.0)
      assert_in_delta surv, 0.25, 0.0001
    end

    test "hazard function" do
      dist = Pareto.new(scale: 1.0, shape: 2.0)
      hazard = Pareto.hazard(dist, 2.0)
      assert_in_delta hazard, 1.0, 0.0001
    end
  end
end
