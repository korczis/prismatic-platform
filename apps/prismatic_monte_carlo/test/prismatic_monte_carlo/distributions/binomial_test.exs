defmodule PrismaticMonteCarlo.Distributions.BinomialTest do
  use ExUnit.Case, async: true

  alias PrismaticMonteCarlo.Distributions.Binomial

  doctest Binomial

  describe "new/2" do
    test "creates distribution with valid params" do
      dist = Binomial.new(10, 0.5)
      assert dist.n == 10
      assert dist.p == 0.5
    end

    test "creates distribution with n=0" do
      dist = Binomial.new(0, 0.5)
      assert dist.n == 0
      assert dist.p == 0.5
    end

    test "creates distribution with extreme p values" do
      dist1 = Binomial.new(10, 0.0)
      dist2 = Binomial.new(10, 1.0)
      assert dist1.p == 0.0
      assert dist2.p == 1.0
    end
  end

  describe "sample/1" do
    test "returns non-negative integer <= n" do
      dist = Binomial.new(10, 0.5)
      sample = Binomial.sample(dist)
      assert is_integer(sample)
      assert sample >= 0 and sample <= 10
    end

    test "p=0 always returns 0" do
      dist = Binomial.new(10, 0.0)
      samples = Binomial.sample_n(dist, 100)
      assert Enum.all?(samples, &(&1 == 0))
    end

    test "p=1 always returns n" do
      dist = Binomial.new(10, 1.0)
      samples = Binomial.sample_n(dist, 100)
      assert Enum.all?(samples, &(&1 == 10))
    end

    test "samples have approximately correct mean" do
      dist = Binomial.new(100, 0.3)
      samples = Binomial.sample_n(dist, 5000)
      mean = Enum.sum(samples) / length(samples)
      assert_in_delta mean, 30.0, 2.0
    end
  end

  describe "sample_n/2" do
    test "returns correct number of samples" do
      dist = Binomial.new(10, 0.5)
      samples = Binomial.sample_n(dist, 100)
      assert length(samples) == 100
    end

    test "all samples are in valid range" do
      dist = Binomial.new(10, 0.5)
      samples = Binomial.sample_n(dist, 50)
      assert Enum.all?(samples, &(&1 >= 0 and &1 <= 10))
    end
  end

  describe "pmf/2" do
    test "returns correct probability at k=0" do
      dist = Binomial.new(5, 0.5)
      pmf = Binomial.pmf(dist, 0)
      assert_in_delta pmf, 0.03125, 0.0001
    end

    test "returns correct probability at k=n" do
      dist = Binomial.new(5, 0.5)
      pmf = Binomial.pmf(dist, 5)
      assert_in_delta pmf, 0.03125, 0.0001
    end

    test "pmf sums to 1" do
      dist = Binomial.new(10, 0.3)
      total = Enum.sum(for k <- 0..10, do: Binomial.pmf(dist, k))
      assert_in_delta total, 1.0, 0.0001
    end

    test "returns 0 for k outside range" do
      dist = Binomial.new(10, 0.5)
      assert Binomial.pmf(dist, -1) == 0.0
      assert Binomial.pmf(dist, 11) == 0.0
    end
  end

  describe "cdf/2" do
    test "returns 0 for x < 0" do
      dist = Binomial.new(5, 0.5)
      assert Binomial.cdf(dist, -1) == 0.0
    end

    test "returns 1 for x >= n" do
      dist = Binomial.new(5, 0.5)
      assert Binomial.cdf(dist, 5) == 1.0
      assert Binomial.cdf(dist, 10) == 1.0
    end

    test "cdf at median is approximately 0.5" do
      dist = Binomial.new(5, 0.5)
      cdf = Binomial.cdf(dist, 2)
      assert_in_delta cdf, 0.5, 0.01
    end

    test "cdf increases with x" do
      dist = Binomial.new(10, 0.5)
      cdf1 = Binomial.cdf(dist, 3)
      cdf2 = Binomial.cdf(dist, 5)
      cdf3 = Binomial.cdf(dist, 7)
      assert cdf1 < cdf2
      assert cdf2 < cdf3
    end
  end

  describe "quantile/2" do
    test "returns 0 at p=0" do
      dist = Binomial.new(10, 0.5)
      assert Binomial.quantile(dist, 0.0) == 0
    end

    test "returns n at p=1" do
      dist = Binomial.new(10, 0.5)
      assert Binomial.quantile(dist, 1.0) == 10
    end

    test "returns median at p=0.5" do
      dist = Binomial.new(10, 0.5)
      q = Binomial.quantile(dist, 0.5)
      assert q == 5
    end
  end

  describe "mean/1" do
    test "returns n*p" do
      dist = Binomial.new(10, 0.5)
      assert Binomial.mean(dist) == 5.0
    end

    test "returns correct mean for different params" do
      dist = Binomial.new(20, 0.3)
      assert Binomial.mean(dist) == 6.0
    end

    test "returns 0 for n=0" do
      dist = Binomial.new(0, 0.5)
      assert Binomial.mean(dist) == 0.0
    end
  end

  describe "variance/1" do
    test "returns n*p*(1-p)" do
      dist = Binomial.new(10, 0.5)
      assert Binomial.variance(dist) == 2.5
    end

    test "returns correct variance for different params" do
      dist = Binomial.new(10, 0.3)
      assert_in_delta Binomial.variance(dist), 2.1, 0.01
    end

    test "returns 0 for extreme p values" do
      dist1 = Binomial.new(10, 0.0)
      dist2 = Binomial.new(10, 1.0)
      assert Binomial.variance(dist1) == 0.0
      assert Binomial.variance(dist2) == 0.0
    end
  end

  describe "validate/1" do
    test "returns :ok for valid distribution" do
      dist = %Binomial{n: 10, p: 0.5}
      assert Binomial.validate(dist) == :ok
    end

    test "returns error for negative n" do
      dist = %Binomial{n: -1, p: 0.5}
      assert {:error, _} = Binomial.validate(dist)
    end

    test "returns error for p outside [0, 1]" do
      dist1 = %Binomial{n: 10, p: -0.1}
      dist2 = %Binomial{n: 10, p: 1.5}
      assert {:error, _} = Binomial.validate(dist1)
      assert {:error, _} = Binomial.validate(dist2)
    end
  end

  describe "additional statistics" do
    test "skewness is 0 for p=0.5" do
      dist = Binomial.new(10, 0.5)
      assert Binomial.skewness(dist) == 0.0
    end

    test "skewness is positive for p < 0.5" do
      dist = Binomial.new(10, 0.3)
      assert Binomial.skewness(dist) > 0
    end

    test "kurtosis is negative for p=0.5" do
      dist = Binomial.new(10, 0.5)
      assert Binomial.kurtosis(dist) == -0.2
    end

    test "mode is floor((n+1)*p)" do
      dist = Binomial.new(10, 0.5)
      assert Binomial.mode(dist) == 5
    end

    test "entropy is positive" do
      dist = Binomial.new(10, 0.5)
      assert Binomial.entropy(dist) > 0
    end

    test "support is {0, n}" do
      dist = Binomial.new(10, 0.5)
      assert Binomial.support(dist) == {0, 10}
    end
  end
end
