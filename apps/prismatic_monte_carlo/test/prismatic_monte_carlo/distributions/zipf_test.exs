defmodule PrismaticMonteCarlo.Distributions.ZipfTest do
  use ExUnit.Case, async: true

  alias PrismaticMonteCarlo.Distributions.Zipf

  doctest Zipf

  describe "new/1" do
    test "creates distribution with s only (infinite support)" do
      dist = Zipf.new(s: 2.0)
      assert dist.s == 2.0
      assert dist.n == nil
    end

    test "creates distribution with s and n (finite support)" do
      dist = Zipf.new(s: 1.5, n: 100)
      assert dist.s == 1.5
      assert dist.n == 100
    end

    test "creates distribution with large s" do
      dist = Zipf.new(s: 3.0)
      assert dist.s == 3.0
    end
  end

  describe "sample/1" do
    test "returns positive integer for finite support" do
      dist = Zipf.new(s: 2.0, n: 100)
      sample = Zipf.sample(dist)
      assert is_integer(sample)
      assert sample >= 1 and sample <= 100
    end

    test "returns positive integer for infinite support" do
      dist = Zipf.new(s: 2.0)
      sample = Zipf.sample(dist)
      assert is_integer(sample)
      assert sample >= 1
    end

    test "samples respect finite bounds" do
      dist = Zipf.new(s: 1.5, n: 50)
      samples = for _ <- 1..100, do: Zipf.sample(dist)
      assert Enum.all?(samples, &(&1 >= 1 and &1 <= 50))
    end

    test "samples are concentrated at low values" do
      dist = Zipf.new(s: 2.0, n: 100)
      samples = for _ <- 1..1000, do: Zipf.sample(dist)
      # Most samples should be small due to power law
      low_samples = Enum.count(samples, &(&1 <= 5))
      assert low_samples > 800
    end
  end

  describe "sample_n/2" do
    test "returns correct number of samples" do
      dist = Zipf.new(s: 2.0, n: 100)
      samples = Zipf.sample_n(dist, 100)
      assert length(samples) == 100
    end
  end

  describe "pmf/2" do
    test "returns highest probability at k=1" do
      dist = Zipf.new(s: 2.0, n: 10)
      pmf = Zipf.pmf(dist, 1)
      assert pmf > 0.6 and pmf < 0.7
    end

    test "returns 0 for k=0" do
      dist = Zipf.new(s: 2.0, n: 10)
      assert Zipf.pmf(dist, 0) == 0.0
    end

    test "returns 0 for k > n" do
      dist = Zipf.new(s: 2.0, n: 10)
      assert Zipf.pmf(dist, 11) == 0.0
    end

    test "pmf sums to 1 for finite support" do
      dist = Zipf.new(s: 2.0, n: 10)
      total = Enum.sum(for k <- 1..10, do: Zipf.pmf(dist, k))
      assert_in_delta total, 1.0, 0.0001
    end

    test "pmf decreases with k" do
      dist = Zipf.new(s: 2.0, n: 10)
      pmf1 = Zipf.pmf(dist, 1)
      pmf2 = Zipf.pmf(dist, 2)
      pmf5 = Zipf.pmf(dist, 5)
      assert pmf1 > pmf2
      assert pmf2 > pmf5
    end
  end

  describe "pdf/2" do
    test "pdf equals pmf" do
      dist = Zipf.new(s: 2.0, n: 10)
      assert Zipf.pdf(dist, 3) == Zipf.pmf(dist, 3)
    end
  end

  describe "cdf/2" do
    test "returns 0 for x < 1" do
      dist = Zipf.new(s: 2.0, n: 10)
      assert Zipf.cdf(dist, 0) == 0.0
    end

    test "returns high value at k=1" do
      dist = Zipf.new(s: 2.0, n: 10)
      cdf = Zipf.cdf(dist, 1)
      assert cdf > 0.6
    end

    test "returns 1 at k=n for finite support" do
      dist = Zipf.new(s: 2.0, n: 10)
      cdf = Zipf.cdf(dist, 10)
      assert_in_delta cdf, 1.0, 0.0001
    end

    test "cdf increases with x" do
      dist = Zipf.new(s: 2.0, n: 20)
      cdf1 = Zipf.cdf(dist, 1)
      cdf5 = Zipf.cdf(dist, 5)
      cdf10 = Zipf.cdf(dist, 10)
      assert cdf1 < cdf5
      assert cdf5 < cdf10
    end
  end

  describe "quantile/2" do
    test "returns 1 at p=0" do
      dist = Zipf.new(s: 2.0, n: 10)
      assert Zipf.quantile(dist, 0.0) == 1
    end

    test "returns n at p=1 for finite support" do
      dist = Zipf.new(s: 2.0, n: 10)
      assert Zipf.quantile(dist, 1.0) == 10
    end

    test "returns small value at p=0.5" do
      dist = Zipf.new(s: 2.0, n: 100)
      q = Zipf.quantile(dist, 0.5)
      assert q >= 1
    end
  end

  describe "mean/1" do
    test "returns finite mean for s > 2 infinite support" do
      dist = Zipf.new(s: 3.0)
      mean = Zipf.mean(dist)
      assert mean > 1.0 and mean < 2.0
    end

    test "returns infinity for s <= 2 infinite support" do
      dist = Zipf.new(s: 1.5)
      mean = Zipf.mean(dist)
      assert mean == :infinity or mean > 100
    end

    test "returns finite mean for finite support" do
      dist = Zipf.new(s: 2.0, n: 10)
      mean = Zipf.mean(dist)
      assert mean > 1.0 and mean < 3.0
    end
  end

  describe "variance/1" do
    test "returns finite variance for s > 3 infinite support" do
      dist = Zipf.new(s: 4.0)
      var = Zipf.variance(dist)
      assert var > 0 and var < 1
    end

    test "returns infinity for s <= 3 infinite support" do
      dist = Zipf.new(s: 2.5)
      var = Zipf.variance(dist)
      assert var == :infinity or var > 100
    end

    test "returns finite variance for finite support" do
      dist = Zipf.new(s: 2.0, n: 10)
      var = Zipf.variance(dist)
      assert var > 0
    end
  end

  describe "validate/1" do
    test "returns :ok for valid distribution with finite support" do
      dist = Zipf.new(s: 2.0, n: 100)
      assert Zipf.validate(dist) == :ok
    end

    test "returns :ok for valid distribution with infinite support" do
      dist = Zipf.new(s: 2.0)
      assert Zipf.validate(dist) == :ok
    end

    test "returns error for s <= 1 with infinite support" do
      dist = %Zipf{s: 0.5, n: nil}
      assert {:error, :s_must_be_greater_than_one_for_infinite_support} = Zipf.validate(dist)
    end

    test "returns error for n <= 0" do
      dist = %Zipf{s: 2.0, n: 0}
      assert {:error, :n_must_be_positive} = Zipf.validate(dist)
    end
  end

  describe "additional statistics" do
    test "mode is always 1" do
      dist = Zipf.new(s: 2.0)
      assert Zipf.mode(dist) == 1
    end

    test "entropy is positive" do
      dist = Zipf.new(s: 2.0, n: 100)
      entropy = Zipf.entropy(dist)
      assert entropy > 0
    end

    test "entropy increases with n" do
      dist10 = Zipf.new(s: 2.0, n: 10)
      dist100 = Zipf.new(s: 2.0, n: 100)
      assert Zipf.entropy(dist100) > Zipf.entropy(dist10)
    end

    test "support returns correct bounds for finite" do
      dist = Zipf.new(s: 2.0, n: 100)
      assert Zipf.support(dist) == {1, 100}
    end

    test "support returns infinity for infinite" do
      dist = Zipf.new(s: 2.0)
      assert Zipf.support(dist) == {1, :infinity}
    end

    test "skewness is positive for finite support" do
      dist = Zipf.new(s: 4.0, n: 100)
      skew = Zipf.skewness(dist)
      assert skew > 0
    end
  end
end
