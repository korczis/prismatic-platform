defmodule PrismaticMonteCarlo.Distributions.HypergeometricTest do
  use ExUnit.Case, async: true

  alias PrismaticMonteCarlo.Distributions.Hypergeometric

  doctest Hypergeometric

  describe "new/1" do
    test "creates distribution with valid params" do
      dist = Hypergeometric.new(population_size: 50, success_states: 10, draws: 5)
      assert dist.population_size == 50
      assert dist.success_states == 10
      assert dist.draws == 5
    end

    test "creates distribution for card draw scenario" do
      # Drawing 5 cards from deck of 52 with 13 hearts
      dist = Hypergeometric.new(population_size: 52, success_states: 13, draws: 5)
      assert dist.population_size == 52
      assert dist.success_states == 13
      assert dist.draws == 5
    end

    test "creates distribution with small population" do
      dist = Hypergeometric.new(population_size: 10, success_states: 5, draws: 3)
      assert dist.population_size == 10
    end
  end

  describe "sample/1" do
    test "returns non-negative integer within valid range" do
      dist = Hypergeometric.new(population_size: 50, success_states: 10, draws: 5)
      sample = Hypergeometric.sample(dist)
      assert is_integer(sample)
      assert sample >= 0 and sample <= 5
    end

    test "samples respect bounds" do
      dist = Hypergeometric.new(population_size: 20, success_states: 10, draws: 5)
      samples = for _ <- 1..100, do: Hypergeometric.sample(dist)
      assert Enum.all?(samples, &(is_integer(&1) and &1 >= 0 and &1 <= 5))
    end

    test "samples have approximately correct mean" do
      dist = Hypergeometric.new(population_size: 50, success_states: 10, draws: 5)
      samples = for _ <- 1..5000, do: Hypergeometric.sample(dist)
      mean = Enum.sum(samples) / length(samples)
      # Expected mean = n * K / N = 5 * 10 / 50 = 1.0
      assert_in_delta mean, 1.0, 0.15
    end
  end

  describe "sample_n/2" do
    test "returns correct number of samples" do
      dist = Hypergeometric.new(population_size: 50, success_states: 10, draws: 5)
      samples = Hypergeometric.sample_n(dist, 100)
      assert length(samples) == 100
    end
  end

  describe "pmf/2" do
    test "returns positive probability for valid k" do
      dist = Hypergeometric.new(population_size: 50, success_states: 10, draws: 5)
      pmf = Hypergeometric.pmf(dist, 1)
      assert pmf > 0.3 and pmf < 0.5
    end

    test "returns 0 for k outside valid range" do
      dist = Hypergeometric.new(population_size: 20, success_states: 5, draws: 3)
      assert Hypergeometric.pmf(dist, -1) == 0.0
      assert Hypergeometric.pmf(dist, 4) == 0.0
    end

    test "pmf sums to 1" do
      dist = Hypergeometric.new(population_size: 10, success_states: 5, draws: 3)
      total = Enum.sum(for k <- 0..3, do: Hypergeometric.pmf(dist, k))
      assert_in_delta total, 1.0, 0.0001
    end
  end

  describe "pdf/2" do
    test "pdf equals pmf" do
      dist = Hypergeometric.new(population_size: 50, success_states: 10, draws: 5)
      assert Hypergeometric.pdf(dist, 2) == Hypergeometric.pmf(dist, 2)
    end
  end

  describe "cdf/2" do
    test "returns 0 for x below min support" do
      dist = Hypergeometric.new(population_size: 20, success_states: 5, draws: 3)
      assert Hypergeometric.cdf(dist, -1) == 0.0
    end

    test "returns 1 for x at or above max support" do
      dist = Hypergeometric.new(population_size: 30, success_states: 10, draws: 5)
      cdf = Hypergeometric.cdf(dist, 10)
      assert_in_delta cdf, 1.0, 0.0001
    end

    test "cdf increases with x" do
      dist = Hypergeometric.new(population_size: 50, success_states: 10, draws: 5)
      cdf1 = Hypergeometric.cdf(dist, 0)
      cdf2 = Hypergeometric.cdf(dist, 2)
      cdf3 = Hypergeometric.cdf(dist, 4)
      assert cdf1 < cdf2
      assert cdf2 < cdf3
    end
  end

  describe "quantile/2" do
    test "returns valid k for any probability" do
      dist = Hypergeometric.new(population_size: 50, success_states: 10, draws: 5)
      q = Hypergeometric.quantile(dist, 0.5)
      assert is_integer(q) and q >= 0 and q <= 5
    end

    test "returns min support at p=0" do
      dist = Hypergeometric.new(population_size: 100, success_states: 30, draws: 10)
      assert Hypergeometric.quantile(dist, 0.0) == 0
    end

    test "returns max support at p=1" do
      dist = Hypergeometric.new(population_size: 20, success_states: 10, draws: 5)
      q = Hypergeometric.quantile(dist, 1.0)
      assert q == 5
    end
  end

  describe "mean/1" do
    test "returns n * K / N" do
      dist = Hypergeometric.new(population_size: 50, success_states: 10, draws: 5)
      assert Hypergeometric.mean(dist) == 1.0
    end

    test "returns correct mean for symmetric case" do
      dist = Hypergeometric.new(population_size: 100, success_states: 25, draws: 20)
      assert Hypergeometric.mean(dist) == 5.0
    end

    test "returns correct mean for different params" do
      dist = Hypergeometric.new(population_size: 200, success_states: 50, draws: 40)
      assert Hypergeometric.mean(dist) == 10.0
    end
  end

  describe "variance/1" do
    test "returns positive variance" do
      dist = Hypergeometric.new(population_size: 50, success_states: 10, draws: 5)
      var = Hypergeometric.variance(dist)
      assert var > 0.7 and var < 0.8
    end

    test "variance is less than binomial variance" do
      dist = Hypergeometric.new(population_size: 100, success_states: 50, draws: 10)
      var = Hypergeometric.variance(dist)
      # Binomial variance would be n*p*(1-p) = 10*0.5*0.5 = 2.5
      # Hypergeometric has finite population correction
      assert var > 2.0 and var < 2.5
    end
  end

  describe "validate/1" do
    test "returns :ok for valid distribution" do
      dist = Hypergeometric.new(population_size: 50, success_states: 10, draws: 5)
      assert Hypergeometric.validate(dist) == :ok
    end

    test "returns error when success_states > population_size" do
      dist = %Hypergeometric{population_size: 10, success_states: 15, draws: 5}
      assert {:error, :success_states_exceeds_population} = Hypergeometric.validate(dist)
    end

    test "returns error when draws > population_size" do
      dist = %Hypergeometric{population_size: 10, success_states: 5, draws: 15}
      assert {:error, :draws_exceeds_population} = Hypergeometric.validate(dist)
    end
  end

  describe "additional statistics" do
    test "mode is an integer" do
      dist = Hypergeometric.new(population_size: 50, success_states: 10, draws: 5)
      mode = Hypergeometric.mode(dist)
      assert is_integer(mode)
    end

    test "skewness is a float" do
      dist = Hypergeometric.new(population_size: 100, success_states: 50, draws: 20)
      skew = Hypergeometric.skewness(dist)
      assert is_float(skew)
    end

    test "support returns valid bounds" do
      dist = Hypergeometric.new(population_size: 50, success_states: 10, draws: 5)
      {min_val, max_val} = Hypergeometric.support(dist)
      assert min_val >= 0 and max_val <= 5
    end

    test "support for forced successes" do
      # If we draw more than N-K items, some must be successes
      dist = Hypergeometric.new(population_size: 10, success_states: 7, draws: 5)
      {min_val, _max_val} = Hypergeometric.support(dist)
      # min = max(0, draws + K - N) = max(0, 5 + 7 - 10) = 2
      assert min_val == 2
    end
  end
end
