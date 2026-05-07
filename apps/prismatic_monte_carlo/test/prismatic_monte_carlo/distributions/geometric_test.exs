defmodule PrismaticMonteCarlo.Distributions.GeometricTest do
  use ExUnit.Case, async: true

  alias PrismaticMonteCarlo.Distributions.Geometric

  doctest Geometric

  describe "new/1" do
    test "creates distribution with valid p" do
      dist = Geometric.new(0.5)
      assert dist.p == 0.5
    end

    test "creates distribution with small p" do
      dist = Geometric.new(0.1)
      assert dist.p == 0.1
    end

    test "creates distribution with p=1" do
      dist = Geometric.new(1.0)
      assert dist.p == 1.0
    end
  end

  describe "sample/1" do
    test "returns non-negative integer" do
      dist = Geometric.new(0.5)
      sample = Geometric.sample(dist)
      assert is_integer(sample)
      assert sample >= 0
    end

    test "p=1 always returns 0" do
      dist = Geometric.new(1.0)
      samples = Geometric.sample_n(dist, 100)
      assert Enum.all?(samples, &(&1 == 0))
    end

    test "samples have approximately correct mean" do
      dist = Geometric.new(0.5)
      samples = Geometric.sample_n(dist, 10_000)
      mean = Enum.sum(samples) / length(samples)
      # Mean should be (1-p)/p = 0.5/0.5 = 1.0
      assert_in_delta mean, 1.0, 0.2
    end
  end

  describe "sample_n/2" do
    test "returns correct number of samples" do
      dist = Geometric.new(0.5)
      samples = Geometric.sample_n(dist, 100)
      assert length(samples) == 100
    end

    test "all samples are non-negative" do
      dist = Geometric.new(0.3)
      samples = Geometric.sample_n(dist, 50)
      assert Enum.all?(samples, &(&1 >= 0))
    end
  end

  describe "pmf/2" do
    test "returns p at k=0" do
      dist = Geometric.new(0.5)
      assert Geometric.pmf(dist, 0) == 0.5
    end

    test "returns p*(1-p) at k=1" do
      dist = Geometric.new(0.5)
      assert Geometric.pmf(dist, 1) == 0.25
    end

    test "returns p*(1-p)^2 at k=2" do
      dist = Geometric.new(0.5)
      assert Geometric.pmf(dist, 2) == 0.125
    end

    test "returns 0 for negative k" do
      dist = Geometric.new(0.5)
      assert Geometric.pmf(dist, -1) == 0.0
    end

    test "pmf decreases geometrically" do
      dist = Geometric.new(0.3)
      pmf0 = Geometric.pmf(dist, 0)
      pmf1 = Geometric.pmf(dist, 1)
      pmf2 = Geometric.pmf(dist, 2)
      assert_in_delta pmf1 / pmf0, 0.7, 0.0001
      assert_in_delta pmf2 / pmf1, 0.7, 0.0001
    end
  end

  describe "cdf/2" do
    test "returns 0 for x < 0" do
      dist = Geometric.new(0.5)
      assert Geometric.cdf(dist, -1) == 0.0
    end

    test "returns p at k=0" do
      dist = Geometric.new(0.5)
      assert Geometric.cdf(dist, 0) == 0.5
    end

    test "cdf formula is 1 - (1-p)^(k+1)" do
      dist = Geometric.new(0.5)
      assert Geometric.cdf(dist, 1) == 0.75
      assert Geometric.cdf(dist, 2) == 0.875
    end

    test "cdf increases with x" do
      dist = Geometric.new(0.3)
      cdf1 = Geometric.cdf(dist, 1)
      cdf2 = Geometric.cdf(dist, 3)
      cdf3 = Geometric.cdf(dist, 5)
      assert cdf1 < cdf2
      assert cdf2 < cdf3
    end
  end

  describe "quantile/2" do
    test "returns 0 at p=0" do
      dist = Geometric.new(0.5)
      assert Geometric.quantile(dist, 0.0) == 0
    end

    test "returns 0 for prob <= p" do
      dist = Geometric.new(0.5)
      assert Geometric.quantile(dist, 0.5) == 0
    end

    test "returns 1 for prob > p and <= 1-(1-p)^2" do
      dist = Geometric.new(0.5)
      assert Geometric.quantile(dist, 0.75) == 1
    end

    test "returns correct 90th percentile" do
      dist = Geometric.new(0.5)
      q = Geometric.quantile(dist, 0.9)
      assert q == 3
    end
  end

  describe "mean/1" do
    test "returns (1-p)/p" do
      dist = Geometric.new(0.5)
      assert Geometric.mean(dist) == 1.0
    end

    test "returns 3 for p=0.25" do
      dist = Geometric.new(0.25)
      assert Geometric.mean(dist) == 3.0
    end

    test "returns 0 for p=1" do
      dist = Geometric.new(1.0)
      assert Geometric.mean(dist) == 0.0
    end
  end

  describe "variance/1" do
    test "returns (1-p)/p^2" do
      dist = Geometric.new(0.5)
      assert Geometric.variance(dist) == 2.0
    end

    test "returns 12 for p=0.25" do
      dist = Geometric.new(0.25)
      assert Geometric.variance(dist) == 12.0
    end

    test "returns 0 for p=1" do
      dist = Geometric.new(1.0)
      assert Geometric.variance(dist) == 0.0
    end
  end

  describe "validate/1" do
    test "returns :ok for valid distribution" do
      dist = %Geometric{p: 0.5}
      assert Geometric.validate(dist) == :ok
    end

    test "returns error for p=0" do
      dist = %Geometric{p: 0.0}
      assert {:error, _} = Geometric.validate(dist)
    end

    test "returns error for p > 1" do
      dist = %Geometric{p: 1.5}
      assert {:error, _} = Geometric.validate(dist)
    end
  end

  describe "additional statistics" do
    test "skewness is (2-p)/sqrt(1-p)" do
      dist = Geometric.new(0.5)
      skewness = Geometric.skewness(dist)
      assert_in_delta skewness, 2.1213, 0.001
    end

    test "kurtosis is 6 + p^2/(1-p)" do
      dist = Geometric.new(0.5)
      assert Geometric.kurtosis(dist) == 6.5
    end

    test "mode is always 0" do
      dist = Geometric.new(0.5)
      assert Geometric.mode(dist) == 0

      dist2 = Geometric.new(0.1)
      assert Geometric.mode(dist2) == 0
    end

    test "median for p=0.5 is 0" do
      dist = Geometric.new(0.5)
      assert Geometric.median(dist) == 0
    end

    test "median for p=0.1 is larger" do
      dist = Geometric.new(0.1)
      median = Geometric.median(dist)
      assert median == 6
    end

    test "entropy is positive" do
      dist = Geometric.new(0.5)
      entropy = Geometric.entropy(dist)
      assert_in_delta entropy, 1.3863, 0.001
    end

    test "entropy is 0 for p=1" do
      dist = Geometric.new(1.0)
      assert Geometric.entropy(dist) == 0.0
    end

    test "support is {0, :infinity}" do
      dist = Geometric.new(0.5)
      assert Geometric.support(dist) == {0, :infinity}
    end

    test "survival function gives memoryless property" do
      dist = Geometric.new(0.3)
      p_gt_5 = Geometric.survival(dist, 5)
      assert p_gt_5 > 0
      assert p_gt_5 < 1
    end
  end
end
