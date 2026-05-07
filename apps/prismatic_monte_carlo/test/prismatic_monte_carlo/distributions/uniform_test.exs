defmodule PrismaticMonteCarlo.Distributions.UniformTest do
  use ExUnit.Case, async: true

  alias PrismaticMonteCarlo.Distributions.Uniform

  doctest Uniform

  describe "new/2" do
    test "creates distribution with valid params" do
      dist = Uniform.new(0.0, 10.0)
      assert dist.min == 0.0
      assert dist.max == 10.0
    end

    test "converts integers to floats" do
      dist = Uniform.new(0, 100)
      assert dist.min == 0.0
      assert dist.max == 100.0
    end

    test "allows negative bounds" do
      dist = Uniform.new(-10.0, 10.0)
      assert dist.min == -10.0
      assert dist.max == 10.0
    end

    test "raises on invalid bounds (max <= min)" do
      assert_raise FunctionClauseError, fn -> Uniform.new(10.0, 0.0) end
      assert_raise FunctionClauseError, fn -> Uniform.new(5.0, 5.0) end
    end
  end

  describe "standard/0" do
    test "creates standard uniform distribution" do
      dist = Uniform.standard()
      assert dist.min == 0.0
      assert dist.max == 1.0
    end
  end

  describe "sample/1" do
    test "returns float within bounds" do
      dist = Uniform.new(0.0, 10.0)
      sample = Uniform.sample(dist)
      assert is_float(sample)
      assert sample >= 0.0
      assert sample <= 10.0
    end

    test "samples are uniformly distributed" do
      dist = Uniform.new(0.0, 10.0)
      samples = Uniform.sample_n(dist, 10_000)
      mean = Enum.sum(samples) / length(samples)
      # Expected mean is 5.0
      assert_in_delta mean, 5.0, 0.2
    end
  end

  describe "sample_n/2" do
    test "returns correct number of samples" do
      dist = Uniform.new(0.0, 1.0)
      samples = Uniform.sample_n(dist, 100)
      assert length(samples) == 100
    end

    test "all samples are within bounds" do
      dist = Uniform.new(-5.0, 5.0)
      samples = Uniform.sample_n(dist, 1000)
      assert Enum.all?(samples, &(&1 >= -5.0 and &1 <= 5.0))
    end
  end

  describe "pdf/2" do
    test "returns correct density within bounds" do
      dist = Uniform.new(0.0, 10.0)
      assert Uniform.pdf(dist, 5.0) == 0.1
    end

    test "returns 0 outside bounds" do
      dist = Uniform.new(0.0, 10.0)
      assert Uniform.pdf(dist, -1.0) == 0.0
      assert Uniform.pdf(dist, 11.0) == 0.0
    end

    test "returns correct density at boundaries" do
      dist = Uniform.new(0.0, 10.0)
      assert Uniform.pdf(dist, 0.0) == 0.1
      assert Uniform.pdf(dist, 10.0) == 0.1
    end
  end

  describe "cdf/2" do
    test "returns 0 below min" do
      dist = Uniform.new(0.0, 10.0)
      assert Uniform.cdf(dist, -1.0) == 0.0
    end

    test "returns 1 above max" do
      dist = Uniform.new(0.0, 10.0)
      assert Uniform.cdf(dist, 11.0) == 1.0
    end

    test "returns 0.5 at midpoint" do
      dist = Uniform.new(0.0, 10.0)
      assert Uniform.cdf(dist, 5.0) == 0.5
    end

    test "returns correct values at boundaries" do
      dist = Uniform.new(0.0, 10.0)
      assert Uniform.cdf(dist, 0.0) == 0.0
      assert Uniform.cdf(dist, 10.0) == 1.0
    end
  end

  describe "quantile/2" do
    test "returns min at p=0" do
      dist = Uniform.new(0.0, 10.0)
      assert Uniform.quantile(dist, 0.0) == 0.0
    end

    test "returns max at p=1" do
      dist = Uniform.new(0.0, 10.0)
      assert Uniform.quantile(dist, 1.0) == 10.0
    end

    test "returns midpoint at p=0.5" do
      dist = Uniform.new(0.0, 10.0)
      assert Uniform.quantile(dist, 0.5) == 5.0
    end
  end

  describe "mean/1" do
    test "returns correct mean" do
      dist = Uniform.new(0.0, 10.0)
      assert Uniform.mean(dist) == 5.0
    end

    test "returns 0 for symmetric distribution" do
      dist = Uniform.new(-5.0, 5.0)
      assert Uniform.mean(dist) == 0.0
    end
  end

  describe "variance/1" do
    test "returns correct variance" do
      dist = Uniform.new(0.0, 12.0)
      assert Uniform.variance(dist) == 12.0
    end

    test "returns correct variance for standard uniform" do
      dist = Uniform.standard()
      assert_in_delta Uniform.variance(dist), 1 / 12, 0.0001
    end
  end

  describe "validate/1" do
    test "returns :ok for valid distribution" do
      dist = Uniform.new(0.0, 10.0)
      assert Uniform.validate(dist) == :ok
    end

    test "returns error for invalid max" do
      dist = %Uniform{min: 10.0, max: 0.0}
      assert {:error, :max_must_be_greater_than_min} = Uniform.validate(dist)
    end
  end

  describe "additional statistics" do
    test "skewness is zero" do
      dist = Uniform.new(0.0, 10.0)
      assert Uniform.skewness(dist) == 0.0
    end

    test "kurtosis is -1.2" do
      dist = Uniform.new(0.0, 10.0)
      assert Uniform.kurtosis(dist) == -1.2
    end

    test "mode equals mean" do
      dist = Uniform.new(0.0, 10.0)
      assert Uniform.mode(dist) == Uniform.mean(dist)
    end

    test "median equals mean" do
      dist = Uniform.new(0.0, 10.0)
      assert Uniform.median(dist) == Uniform.mean(dist)
    end

    test "entropy is log of range" do
      dist = Uniform.standard()
      assert Uniform.entropy(dist) == 0.0
    end

    test "support returns bounds" do
      dist = Uniform.new(0.0, 10.0)
      assert Uniform.support(dist) == {0.0, 10.0}
    end

    test "range returns difference" do
      dist = Uniform.new(0.0, 10.0)
      assert Uniform.range(dist) == 10.0
    end
  end
end
