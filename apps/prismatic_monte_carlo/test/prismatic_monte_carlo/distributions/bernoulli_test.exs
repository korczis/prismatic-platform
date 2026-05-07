defmodule PrismaticMonteCarlo.Distributions.BernoulliTest do
  use ExUnit.Case, async: true

  alias PrismaticMonteCarlo.Distributions.Bernoulli

  doctest Bernoulli

  describe "new/1" do
    test "creates distribution with p=0.5" do
      dist = Bernoulli.new(0.5)
      assert dist.p == 0.5
    end

    test "creates distribution with p=0.0" do
      dist = Bernoulli.new(0.0)
      assert dist.p == 0.0
    end

    test "creates distribution with p=1.0" do
      dist = Bernoulli.new(1.0)
      assert dist.p == 1.0
    end

    test "creates distribution with p=0.7" do
      dist = Bernoulli.new(0.7)
      assert dist.p == 0.7
    end
  end

  describe "sample/1" do
    test "returns 0 or 1" do
      dist = Bernoulli.new(0.5)
      sample = Bernoulli.sample(dist)
      assert sample in [0, 1]
    end

    test "p=0 always returns 0" do
      dist = Bernoulli.new(0.0)
      samples = Bernoulli.sample_n(dist, 100)
      assert Enum.all?(samples, &(&1 == 0))
    end

    test "p=1 always returns 1" do
      dist = Bernoulli.new(1.0)
      samples = Bernoulli.sample_n(dist, 100)
      assert Enum.all?(samples, &(&1 == 1))
    end

    test "samples have approximately correct mean" do
      dist = Bernoulli.new(0.7)
      samples = Bernoulli.sample_n(dist, 10_000)
      mean = Enum.sum(samples) / length(samples)
      assert_in_delta mean, 0.7, 0.05
    end
  end

  describe "sample_n/2" do
    test "returns correct number of samples" do
      dist = Bernoulli.new(0.5)
      samples = Bernoulli.sample_n(dist, 100)
      assert length(samples) == 100
    end

    test "all samples are 0 or 1" do
      dist = Bernoulli.new(0.5)
      samples = Bernoulli.sample_n(dist, 50)
      assert Enum.all?(samples, &(&1 in [0, 1]))
    end
  end

  describe "pmf/2" do
    test "returns p for k=1" do
      dist = Bernoulli.new(0.7)
      assert Bernoulli.pmf(dist, 1) == 0.7
    end

    test "returns 1-p for k=0" do
      dist = Bernoulli.new(0.7)
      assert_in_delta Bernoulli.pmf(dist, 0), 0.3, 0.0001
    end

    test "returns 0 for k outside {0, 1}" do
      dist = Bernoulli.new(0.5)
      assert Bernoulli.pmf(dist, 2) == 0.0
      assert Bernoulli.pmf(dist, -1) == 0.0
    end
  end

  describe "pdf/2" do
    test "pdf equals pmf for integer values" do
      dist = Bernoulli.new(0.6)
      assert Bernoulli.pdf(dist, 0) == Bernoulli.pmf(dist, 0)
      assert Bernoulli.pdf(dist, 1) == Bernoulli.pmf(dist, 1)
    end
  end

  describe "cdf/2" do
    test "returns 0 for x < 0" do
      dist = Bernoulli.new(0.3)
      assert Bernoulli.cdf(dist, -1) == 0.0
    end

    test "returns 1-p for 0 <= x < 1" do
      dist = Bernoulli.new(0.3)
      assert Bernoulli.cdf(dist, 0) == 0.7
      assert Bernoulli.cdf(dist, 0.5) == 0.7
    end

    test "returns 1 for x >= 1" do
      dist = Bernoulli.new(0.3)
      assert Bernoulli.cdf(dist, 1) == 1.0
      assert Bernoulli.cdf(dist, 2) == 1.0
    end
  end

  describe "quantile/2" do
    test "returns 0 when prob <= 1-p" do
      dist = Bernoulli.new(0.3)
      assert Bernoulli.quantile(dist, 0.5) == 0
      assert Bernoulli.quantile(dist, 0.7) == 0
    end

    test "returns 1 when prob > 1-p" do
      dist = Bernoulli.new(0.3)
      assert Bernoulli.quantile(dist, 0.8) == 1
    end

    test "returns 0 at p=0" do
      dist = Bernoulli.new(0.7)
      assert Bernoulli.quantile(dist, 0.2) == 0
    end
  end

  describe "mean/1" do
    test "returns p" do
      dist = Bernoulli.new(0.7)
      assert Bernoulli.mean(dist) == 0.7
    end

    test "returns 0 for p=0" do
      dist = Bernoulli.new(0.0)
      assert Bernoulli.mean(dist) == 0.0
    end

    test "returns 1 for p=1" do
      dist = Bernoulli.new(1.0)
      assert Bernoulli.mean(dist) == 1.0
    end
  end

  describe "variance/1" do
    test "returns p*(1-p)" do
      dist = Bernoulli.new(0.5)
      assert Bernoulli.variance(dist) == 0.25
    end

    test "returns correct variance for p=0.3" do
      dist = Bernoulli.new(0.3)
      assert_in_delta Bernoulli.variance(dist), 0.21, 0.0001
    end

    test "returns 0 for extreme p values" do
      dist0 = Bernoulli.new(0.0)
      dist1 = Bernoulli.new(1.0)
      assert Bernoulli.variance(dist0) == 0.0
      assert Bernoulli.variance(dist1) == 0.0
    end
  end

  describe "validate/1" do
    test "returns :ok for valid distribution" do
      dist = %Bernoulli{p: 0.5}
      assert Bernoulli.validate(dist) == :ok
    end

    test "returns error for p > 1" do
      dist = %Bernoulli{p: 1.5}
      assert {:error, _} = Bernoulli.validate(dist)
    end

    test "returns error for p < 0" do
      dist = %Bernoulli{p: -0.1}
      assert {:error, _} = Bernoulli.validate(dist)
    end
  end

  describe "additional statistics" do
    test "skewness is 0 for p=0.5" do
      dist = Bernoulli.new(0.5)
      assert Bernoulli.skewness(dist) == 0.0
    end

    test "skewness is positive for p < 0.5" do
      dist = Bernoulli.new(0.3)
      assert Bernoulli.skewness(dist) > 0
    end

    test "kurtosis is -2 for p=0.5" do
      dist = Bernoulli.new(0.5)
      assert Bernoulli.kurtosis(dist) == -2.0
    end

    test "mode equals 0 for p < 0.5" do
      dist = Bernoulli.new(0.3)
      assert Bernoulli.mode(dist) == 0
    end

    test "mode equals 1 for p > 0.5" do
      dist = Bernoulli.new(0.7)
      assert Bernoulli.mode(dist) == 1
    end

    test "mode is [0, 1] for p = 0.5" do
      dist = Bernoulli.new(0.5)
      assert Bernoulli.mode(dist) == [0, 1]
    end

    test "entropy is maximum at p=0.5" do
      dist = Bernoulli.new(0.5)
      entropy = Bernoulli.entropy(dist)
      assert_in_delta entropy, 0.6931, 0.001
    end

    test "entropy is 0 for extreme p values" do
      dist0 = Bernoulli.new(0.0)
      dist1 = Bernoulli.new(1.0)
      assert Bernoulli.entropy(dist0) == 0.0
      assert Bernoulli.entropy(dist1) == 0.0
    end

    test "support is {0, 1}" do
      dist = Bernoulli.new(0.5)
      assert Bernoulli.support(dist) == {0, 1}
    end
  end
end
