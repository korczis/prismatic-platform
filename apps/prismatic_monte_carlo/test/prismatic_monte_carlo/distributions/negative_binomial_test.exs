defmodule PrismaticMonteCarlo.Distributions.NegativeBinomialTest do
  use ExUnit.Case, async: true

  alias PrismaticMonteCarlo.Distributions.NegativeBinomial

  doctest NegativeBinomial

  describe "new/2" do
    test "creates distribution with valid params" do
      dist = NegativeBinomial.new(5, 0.5)
      assert dist.r == 5
      assert dist.p == 0.5
    end

    test "creates distribution with r=1 (geometric)" do
      dist = NegativeBinomial.new(1, 0.5)
      assert dist.r == 1
      assert dist.p == 0.5
    end

    test "creates distribution with non-integer r" do
      dist = NegativeBinomial.new(2.5, 0.5)
      assert dist.r == 2.5
    end
  end

  describe "sample/1" do
    test "returns non-negative integer" do
      dist = NegativeBinomial.new(5, 0.5)
      sample = NegativeBinomial.sample(dist)
      assert is_integer(sample)
      assert sample >= 0
    end

    test "p=1 always returns 0" do
      dist = NegativeBinomial.new(5, 1.0)
      samples = NegativeBinomial.sample_n(dist, 100)
      assert Enum.all?(samples, &(&1 == 0))
    end

    test "samples have approximately correct mean" do
      dist = NegativeBinomial.new(5, 0.5)
      samples = NegativeBinomial.sample_n(dist, 5000)
      mean = Enum.sum(samples) / length(samples)
      # Mean should be r*(1-p)/p = 5*0.5/0.5 = 5
      assert_in_delta mean, 5.0, 0.5
    end
  end

  describe "sample_n/2" do
    test "returns correct number of samples" do
      dist = NegativeBinomial.new(5, 0.5)
      samples = NegativeBinomial.sample_n(dist, 100)
      assert length(samples) == 100
    end

    test "all samples are non-negative" do
      dist = NegativeBinomial.new(3, 0.5)
      samples = NegativeBinomial.sample_n(dist, 50)
      assert Enum.all?(samples, &(&1 >= 0))
    end
  end

  describe "pmf/2" do
    test "r=1 gives geometric pmf at k=0" do
      dist = NegativeBinomial.new(1, 0.5)
      pmf = NegativeBinomial.pmf(dist, 0)
      assert_in_delta pmf, 0.5, 0.01
    end

    test "r=1 gives geometric pmf at k=1" do
      dist = NegativeBinomial.new(1, 0.5)
      pmf = NegativeBinomial.pmf(dist, 1)
      assert_in_delta pmf, 0.25, 0.01
    end

    test "returns correct pmf for r=3" do
      dist = NegativeBinomial.new(3, 0.5)
      pmf = NegativeBinomial.pmf(dist, 2)
      assert_in_delta pmf, 0.1875, 0.001
    end

    test "returns 0 for negative k" do
      dist = NegativeBinomial.new(5, 0.5)
      assert NegativeBinomial.pmf(dist, -1) == 0.0
    end
  end

  describe "cdf/2" do
    test "returns 0 for x < 0" do
      dist = NegativeBinomial.new(5, 0.5)
      assert NegativeBinomial.cdf(dist, -1) == 0.0
    end

    test "r=1 gives geometric cdf at k=0" do
      dist = NegativeBinomial.new(1, 0.5)
      cdf = NegativeBinomial.cdf(dist, 0)
      assert_in_delta cdf, 0.5, 0.01
    end

    test "cdf increases with x" do
      dist = NegativeBinomial.new(5, 0.5)
      cdf1 = NegativeBinomial.cdf(dist, 2)
      cdf2 = NegativeBinomial.cdf(dist, 5)
      cdf3 = NegativeBinomial.cdf(dist, 10)
      assert cdf1 < cdf2
      assert cdf2 < cdf3
    end
  end

  describe "quantile/2" do
    test "returns 0 at p=0" do
      dist = NegativeBinomial.new(5, 0.5)
      assert NegativeBinomial.quantile(dist, 0.0) == 0
    end

    test "returns approximately mean at p=0.5" do
      dist = NegativeBinomial.new(5, 0.5)
      q = NegativeBinomial.quantile(dist, 0.5)
      assert q == 4
    end

    test "r=1 gives geometric quantile" do
      dist = NegativeBinomial.new(1, 0.5)
      assert NegativeBinomial.quantile(dist, 0.75) == 1
    end
  end

  describe "mean/1" do
    test "returns r*(1-p)/p" do
      dist = NegativeBinomial.new(5, 0.5)
      assert NegativeBinomial.mean(dist) == 5.0
    end

    test "r=1 gives geometric mean" do
      dist = NegativeBinomial.new(1, 0.5)
      assert NegativeBinomial.mean(dist) == 1.0
    end

    test "returns correct mean for different params" do
      dist = NegativeBinomial.new(10, 0.25)
      assert NegativeBinomial.mean(dist) == 30.0
    end
  end

  describe "variance/1" do
    test "returns r*(1-p)/p^2" do
      dist = NegativeBinomial.new(5, 0.5)
      assert NegativeBinomial.variance(dist) == 10.0
    end

    test "r=1 gives geometric variance" do
      dist = NegativeBinomial.new(1, 0.5)
      assert NegativeBinomial.variance(dist) == 2.0
    end

    test "returns correct variance for different params" do
      dist = NegativeBinomial.new(10, 0.25)
      assert NegativeBinomial.variance(dist) == 120.0
    end
  end

  describe "validate/1" do
    test "returns :ok for valid distribution" do
      dist = %NegativeBinomial{r: 5, p: 0.5}
      assert NegativeBinomial.validate(dist) == :ok
    end

    test "returns error for r=0" do
      dist = %NegativeBinomial{r: 0, p: 0.5}
      assert {:error, _} = NegativeBinomial.validate(dist)
    end

    test "returns error for p=0" do
      dist = %NegativeBinomial{r: 5, p: 0.0}
      assert {:error, _} = NegativeBinomial.validate(dist)
    end

    test "returns error for p > 1" do
      dist = %NegativeBinomial{r: 5, p: 1.5}
      assert {:error, _} = NegativeBinomial.validate(dist)
    end
  end

  describe "additional statistics" do
    test "skewness is (2-p)/sqrt(r*(1-p))" do
      dist = NegativeBinomial.new(5, 0.5)
      skewness = NegativeBinomial.skewness(dist)
      assert_in_delta skewness, 0.9487, 0.001
    end

    test "r=1 gives geometric skewness" do
      dist = NegativeBinomial.new(1, 0.5)
      skewness = NegativeBinomial.skewness(dist)
      assert_in_delta skewness, 2.1213, 0.001
    end

    test "kurtosis is 6/r + p^2/(r*(1-p))" do
      dist = NegativeBinomial.new(5, 0.5)
      kurtosis = NegativeBinomial.kurtosis(dist)
      assert_in_delta kurtosis, 1.3, 0.01
    end

    test "mode is 0 for r <= 1" do
      dist = NegativeBinomial.new(1, 0.5)
      assert NegativeBinomial.mode(dist) == 0
    end

    test "mode is floor((r-1)*(1-p)/p) for r > 1" do
      dist = NegativeBinomial.new(5, 0.5)
      assert NegativeBinomial.mode(dist) == 4
    end

    test "entropy is positive" do
      dist = NegativeBinomial.new(5, 0.5)
      assert NegativeBinomial.entropy(dist) > 0
    end

    test "entropy is 0 for p=1" do
      dist = NegativeBinomial.new(5, 1.0)
      assert NegativeBinomial.entropy(dist) == 0.0
    end

    test "support is {0, :infinity}" do
      dist = NegativeBinomial.new(5, 0.5)
      assert NegativeBinomial.support(dist) == {0, :infinity}
    end

    test "overdispersion is 1/p" do
      dist = NegativeBinomial.new(5, 0.5)
      assert NegativeBinomial.overdispersion(dist) == 2.0
    end
  end
end
