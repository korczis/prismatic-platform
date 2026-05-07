defmodule PrismaticMonteCarlo.Distributions.PoissonTest do
  use ExUnit.Case, async: true

  alias PrismaticMonteCarlo.Distributions.Poisson

  doctest Poisson

  describe "new/1" do
    test "creates distribution with valid lambda" do
      dist = Poisson.new(5.0)
      assert dist.lambda == 5.0
    end

    test "creates distribution with small lambda" do
      dist = Poisson.new(0.5)
      assert dist.lambda == 0.5
    end

    test "creates distribution with large lambda" do
      dist = Poisson.new(100)
      assert dist.lambda == 100.0
    end
  end

  describe "sample/1" do
    test "returns non-negative integer" do
      dist = Poisson.new(5.0)
      sample = Poisson.sample(dist)
      assert is_integer(sample)
      assert sample >= 0
    end

    test "samples have approximately correct mean" do
      dist = Poisson.new(5.0)
      samples = Poisson.sample_n(dist, 10_000)
      mean = Enum.sum(samples) / length(samples)
      assert_in_delta mean, 5.0, 0.3
    end

    test "all samples are non-negative" do
      dist = Poisson.new(2.0)
      samples = Poisson.sample_n(dist, 1000)
      assert Enum.all?(samples, &(&1 >= 0))
    end
  end

  describe "sample_n/2" do
    test "returns correct number of samples" do
      dist = Poisson.new(5.0)
      samples = Poisson.sample_n(dist, 100)
      assert length(samples) == 100
    end

    test "all samples are integers" do
      dist = Poisson.new(3.0)
      samples = Poisson.sample_n(dist, 50)
      assert Enum.all?(samples, &is_integer/1)
    end
  end

  describe "pmf/2" do
    test "returns correct density at k=0 for lambda=1" do
      dist = Poisson.new(1.0)
      pmf = Poisson.pmf(dist, 0)
      assert_in_delta pmf, 0.3679, 0.001
    end

    test "returns correct density at k=lambda" do
      dist = Poisson.new(5.0)
      pmf = Poisson.pmf(dist, 5)
      assert_in_delta pmf, 0.1755, 0.001
    end

    test "returns 0 for negative k" do
      dist = Poisson.new(5.0)
      assert Poisson.pmf(dist, -1) == 0.0
    end

    test "pmf decreases for large k" do
      dist = Poisson.new(3.0)
      pmf10 = Poisson.pmf(dist, 10)
      pmf20 = Poisson.pmf(dist, 20)
      assert pmf10 > pmf20
    end
  end

  describe "cdf/2" do
    test "returns 0 for x < 0" do
      dist = Poisson.new(1.0)
      assert Poisson.cdf(dist, -1) == 0.0
    end

    test "returns correct value at x=0" do
      dist = Poisson.new(1.0)
      cdf = Poisson.cdf(dist, 0)
      assert_in_delta cdf, 0.3679, 0.001
    end

    test "cdf increases with x" do
      dist = Poisson.new(5.0)
      cdf1 = Poisson.cdf(dist, 2)
      cdf2 = Poisson.cdf(dist, 5)
      cdf3 = Poisson.cdf(dist, 10)
      assert cdf1 < cdf2
      assert cdf2 < cdf3
    end

    test "cdf approaches 1 for large x" do
      dist = Poisson.new(1.0)
      cdf = Poisson.cdf(dist, 10)
      assert cdf > 0.999
    end
  end

  describe "quantile/2" do
    test "returns 0 at p=0" do
      dist = Poisson.new(5.0)
      assert Poisson.quantile(dist, 0.0) == 0
    end

    test "returns approximately lambda at p=0.5" do
      dist = Poisson.new(5.0)
      q = Poisson.quantile(dist, 0.5)
      assert q == 5
    end

    test "returns correct 99th percentile" do
      dist = Poisson.new(1.0)
      q = Poisson.quantile(dist, 0.99)
      assert q == 4
    end
  end

  describe "mean/1" do
    test "returns lambda" do
      dist = Poisson.new(5.0)
      assert Poisson.mean(dist) == 5.0
    end

    test "returns correct mean for different lambda" do
      dist = Poisson.new(0.5)
      assert Poisson.mean(dist) == 0.5
    end
  end

  describe "variance/1" do
    test "returns lambda (mean equals variance)" do
      dist = Poisson.new(5.0)
      assert Poisson.variance(dist) == 5.0
    end

    test "variance equals mean" do
      dist = Poisson.new(10.0)
      assert Poisson.variance(dist) == Poisson.mean(dist)
    end
  end

  describe "validate/1" do
    test "returns :ok for valid distribution" do
      dist = %Poisson{lambda: 5.0}
      assert Poisson.validate(dist) == :ok
    end

    test "returns error for lambda = 0" do
      dist = %Poisson{lambda: 0.0}
      assert {:error, _} = Poisson.validate(dist)
    end

    test "returns error for negative lambda" do
      dist = %Poisson{lambda: -1.0}
      assert {:error, _} = Poisson.validate(dist)
    end
  end

  describe "additional statistics" do
    test "skewness is 1/sqrt(lambda)" do
      dist = Poisson.new(4.0)
      assert Poisson.skewness(dist) == 0.5
    end

    test "kurtosis is 1/lambda" do
      dist = Poisson.new(4.0)
      assert Poisson.kurtosis(dist) == 0.25
    end

    test "mode is floor(lambda)" do
      dist = Poisson.new(5.5)
      assert Poisson.mode(dist) == 5
    end

    test "median is approximately lambda" do
      dist = Poisson.new(5.0)
      median = Poisson.median(dist)
      assert median == 5
    end

    test "entropy is positive" do
      dist = Poisson.new(5.0)
      assert Poisson.entropy(dist) > 0
    end

    test "entropy increases with lambda" do
      dist1 = Poisson.new(1.0)
      dist10 = Poisson.new(10.0)
      assert Poisson.entropy(dist10) > Poisson.entropy(dist1)
    end

    test "support is {0, :infinity}" do
      dist = Poisson.new(5.0)
      assert Poisson.support(dist) == {0, :infinity}
    end
  end
end
