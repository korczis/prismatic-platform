defmodule PrismaticMonteCarlo.Distributions.BetaTest do
  use ExUnit.Case, async: true

  alias PrismaticMonteCarlo.Distributions.Beta

  doctest Beta

  describe "new/2" do
    test "creates distribution with valid params" do
      dist = Beta.new(2.0, 5.0)
      assert dist.alpha == 2.0
      assert dist.beta == 5.0
    end

    test "converts integers to floats" do
      dist = Beta.new(1, 1)
      assert dist.alpha == 1.0
      assert dist.beta == 1.0
    end

    test "allows fractional shape parameters" do
      dist = Beta.new(0.5, 0.5)
      assert dist.alpha == 0.5
      assert dist.beta == 0.5
    end

    test "raises on invalid alpha (non-positive)" do
      assert_raise FunctionClauseError, fn -> Beta.new(-1.0, 2.0) end
      assert_raise FunctionClauseError, fn -> Beta.new(0, 2.0) end
    end

    test "raises on invalid beta (non-positive)" do
      assert_raise FunctionClauseError, fn -> Beta.new(2.0, -1.0) end
      assert_raise FunctionClauseError, fn -> Beta.new(2.0, 0) end
    end
  end

  describe "symmetric/1" do
    test "creates symmetric distribution" do
      dist = Beta.symmetric(3.0)
      assert dist.alpha == 3.0
      assert dist.beta == 3.0
    end
  end

  describe "uniform/0" do
    test "creates uniform distribution" do
      dist = Beta.uniform()
      assert dist.alpha == 1.0
      assert dist.beta == 1.0
    end
  end

  describe "from_mean_concentration/2" do
    test "creates distribution from mean and concentration" do
      {:ok, dist} = Beta.from_mean_concentration(0.3, 10.0)
      mean = Beta.mean(dist)
      assert_in_delta mean, 0.3, 0.001
    end
  end

  describe "sample/1" do
    test "returns float in [0, 1]" do
      dist = Beta.new(2.0, 5.0)
      sample = Beta.sample(dist)
      assert is_float(sample)
      assert sample >= 0.0
      assert sample <= 1.0
    end

    test "samples have approximately correct mean" do
      dist = Beta.new(2.0, 5.0)
      samples = Beta.sample_n(dist, 10_000)
      mean = Enum.sum(samples) / length(samples)
      # Expected mean is alpha / (alpha + beta) = 2/7 ~ 0.2857
      assert_in_delta mean, 0.2857, 0.05
    end
  end

  describe "sample_n/2" do
    test "returns correct number of samples" do
      dist = Beta.new(2.0, 5.0)
      samples = Beta.sample_n(dist, 100)
      assert length(samples) == 100
    end

    test "all samples are in [0, 1]" do
      dist = Beta.new(2.0, 5.0)
      samples = Beta.sample_n(dist, 1000)
      assert Enum.all?(samples, &(&1 >= 0.0 and &1 <= 1.0))
    end
  end

  describe "pdf/2" do
    test "returns 1.0 for uniform at midpoint" do
      dist = Beta.uniform()
      assert Beta.pdf(dist, 0.5) == 1.0
    end

    test "returns approximately 1.5 for Beta(2,2) at midpoint" do
      dist = Beta.new(2.0, 2.0)
      pdf = Beta.pdf(dist, 0.5)
      assert_in_delta pdf, 1.5, 0.001
    end

    test "returns 0 outside [0, 1]" do
      dist = Beta.new(2.0, 5.0)
      assert Beta.pdf(dist, -0.1) == 0.0
      assert Beta.pdf(dist, 1.1) == 0.0
    end
  end

  describe "cdf/2" do
    test "returns 0 at x=0" do
      dist = Beta.new(2.0, 5.0)
      assert Beta.cdf(dist, 0.0) == 0.0
    end

    test "returns 1 at x=1" do
      dist = Beta.new(2.0, 5.0)
      assert Beta.cdf(dist, 1.0) == 1.0
    end

    test "returns 0.5 at midpoint for uniform" do
      dist = Beta.uniform()
      assert Beta.cdf(dist, 0.5) == 0.5
    end
  end

  describe "quantile/2" do
    test "returns 0 at p=0" do
      dist = Beta.new(2.0, 5.0)
      assert Beta.quantile(dist, 0.0) == 0.0
    end

    test "returns 1 at p=1" do
      dist = Beta.new(2.0, 5.0)
      assert Beta.quantile(dist, 1.0) == 1.0
    end

    test "returns 0.5 at p=0.5 for uniform" do
      dist = Beta.uniform()
      assert Beta.quantile(dist, 0.5) == 0.5
    end

    test "returns 0.5 at p=0.5 for symmetric" do
      dist = Beta.new(2.0, 2.0)
      q = Beta.quantile(dist, 0.5)
      assert_in_delta q, 0.5, 0.001
    end
  end

  describe "mean/1" do
    test "returns alpha / (alpha + beta)" do
      dist = Beta.new(2.0, 5.0)
      mean = Beta.mean(dist)
      assert_in_delta mean, 0.2857, 0.001
    end

    test "returns 0.5 for symmetric" do
      dist = Beta.symmetric(3.0)
      assert Beta.mean(dist) == 0.5
    end
  end

  describe "variance/1" do
    test "returns correct variance" do
      dist = Beta.new(2.0, 2.0)
      assert Beta.variance(dist) == 0.05
    end
  end

  describe "validate/1" do
    test "returns :ok for valid distribution" do
      dist = Beta.new(2.0, 5.0)
      assert Beta.validate(dist) == :ok
    end

    test "returns error for non-positive alpha" do
      dist = %Beta{alpha: -1.0, beta: 2.0}
      assert {:error, :alpha_must_be_positive} = Beta.validate(dist)
    end

    test "returns error for non-positive beta" do
      dist = %Beta{alpha: 2.0, beta: -1.0}
      assert {:error, :beta_must_be_positive} = Beta.validate(dist)
    end
  end

  describe "additional statistics" do
    test "skewness is 0 for symmetric" do
      dist = Beta.symmetric(3.0)
      assert Beta.skewness(dist) == 0.0
    end

    test "skewness is positive when alpha < beta" do
      dist = Beta.new(2.0, 5.0)
      assert Beta.skewness(dist) > 0
    end

    test "mode for alpha, beta > 1" do
      dist = Beta.new(2.0, 5.0)
      mode = Beta.mode(dist)
      assert_in_delta mode, 0.2, 0.001
    end

    test "mode is nil for U-shaped" do
      dist = Beta.new(0.5, 0.5)
      assert Beta.mode(dist) == nil
    end

    test "median equals mean for symmetric" do
      dist = Beta.symmetric(3.0)
      median = Beta.median(dist)
      assert_in_delta median, 0.5, 0.001
    end

    test "entropy for uniform is 0" do
      dist = Beta.uniform()
      entropy = Beta.entropy(dist)
      assert_in_delta entropy, 0.0, 0.001
    end

    test "support is [0, 1]" do
      dist = Beta.new(2.0, 5.0)
      assert Beta.support(dist) == {0.0, 1.0}
    end

    test "concentration returns alpha + beta" do
      dist = Beta.new(2.0, 5.0)
      assert Beta.concentration(dist) == 7.0
    end
  end
end
