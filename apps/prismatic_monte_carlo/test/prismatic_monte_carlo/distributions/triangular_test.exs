defmodule PrismaticMonteCarlo.Distributions.TriangularTest do
  use ExUnit.Case, async: true

  alias PrismaticMonteCarlo.Distributions.Triangular

  doctest Triangular

  describe "new/1" do
    test "creates distribution with valid params" do
      dist = Triangular.new(a: 0.0, b: 10.0, c: 5.0)
      assert dist.a == 0.0
      assert dist.b == 10.0
      assert dist.c == 5.0
    end

    test "creates distribution with different params" do
      dist = Triangular.new(a: 1.0, b: 6.0, c: 2.0)
      assert dist.a == 1.0
      assert dist.b == 6.0
      assert dist.c == 2.0
    end

    test "creates distribution with negative values" do
      dist = Triangular.new(a: -5.0, b: 5.0, c: 0.0)
      assert dist.a == -5.0
      assert dist.b == 5.0
      assert dist.c == 0.0
    end
  end

  describe "sample/1" do
    test "returns value in range [a, b]" do
      dist = Triangular.new(a: 0.0, b: 10.0, c: 5.0)
      sample = Triangular.sample(dist)
      assert sample >= 0.0 and sample <= 10.0
    end

    test "all samples are in range" do
      dist = Triangular.new(a: 1.0, b: 6.0, c: 4.0)
      samples = Triangular.sample_n(dist, 1000)
      assert Enum.all?(samples, fn s -> s >= 1.0 and s <= 6.0 end)
    end
  end

  describe "sample_n/2" do
    test "returns correct number of samples" do
      dist = Triangular.new(a: 0.0, b: 10.0, c: 5.0)
      samples = Triangular.sample_n(dist, 100)
      assert length(samples) == 100
    end

    test "samples respect bounds" do
      dist = Triangular.new(a: -5.0, b: 5.0, c: 0.0)
      samples = Triangular.sample_n(dist, 500)
      assert Enum.all?(samples, fn s -> s >= -5.0 and s <= 5.0 end)
    end
  end

  describe "pdf/2" do
    test "returns correct density at mode" do
      dist = Triangular.new(a: 0.0, b: 10.0, c: 5.0)
      pdf = Triangular.pdf(dist, 5.0)
      assert_in_delta pdf, 0.2, 0.0001
    end

    test "returns 0 at boundaries" do
      dist = Triangular.new(a: 0.0, b: 10.0, c: 5.0)
      assert Triangular.pdf(dist, 0.0) == 0.0
    end

    test "returns 0 outside range" do
      dist = Triangular.new(a: 0.0, b: 10.0, c: 5.0)
      assert Triangular.pdf(dist, -1.0) == 0.0
      assert Triangular.pdf(dist, 15.0) == 0.0
    end
  end

  describe "cdf/2" do
    test "returns 0.5 at symmetric mode" do
      dist = Triangular.new(a: 0.0, b: 10.0, c: 5.0)
      cdf = Triangular.cdf(dist, 5.0)
      assert_in_delta cdf, 0.5, 0.0001
    end

    test "returns 0 at lower bound" do
      dist = Triangular.new(a: 0.0, b: 10.0, c: 5.0)
      assert Triangular.cdf(dist, 0.0) == 0.0
    end

    test "returns 1 at upper bound" do
      dist = Triangular.new(a: 0.0, b: 10.0, c: 5.0)
      assert Triangular.cdf(dist, 10.0) == 1.0
    end

    test "cdf increases with x" do
      dist = Triangular.new(a: 0.0, b: 10.0, c: 5.0)
      cdf1 = Triangular.cdf(dist, 2.0)
      cdf2 = Triangular.cdf(dist, 5.0)
      cdf3 = Triangular.cdf(dist, 8.0)
      assert cdf1 < cdf2
      assert cdf2 < cdf3
    end
  end

  describe "quantile/2" do
    test "returns mode at p=0.5 for symmetric distribution" do
      dist = Triangular.new(a: 0.0, b: 10.0, c: 5.0)
      q = Triangular.quantile(dist, 0.5)
      assert_in_delta q, 5.0, 0.0001
    end

    test "returns a at p=0" do
      dist = Triangular.new(a: 0.0, b: 10.0, c: 5.0)
      assert Triangular.quantile(dist, 0.0) == 0.0
    end

    test "returns b at p=1" do
      dist = Triangular.new(a: 0.0, b: 10.0, c: 5.0)
      assert Triangular.quantile(dist, 1.0) == 10.0
    end
  end

  describe "mean/1" do
    test "returns (a+b+c)/3" do
      dist = Triangular.new(a: 0.0, b: 10.0, c: 5.0)
      assert Triangular.mean(dist) == 5.0
    end

    test "returns correct mean for skewed distribution" do
      dist = Triangular.new(a: 0.0, b: 10.0, c: 7.0)
      mean = Triangular.mean(dist)
      assert_in_delta mean, 5.6667, 0.001
    end
  end

  describe "variance/1" do
    test "returns correct variance" do
      dist = Triangular.new(a: 0.0, b: 10.0, c: 5.0)
      variance = Triangular.variance(dist)
      assert_in_delta variance, 4.1667, 0.001
    end

    test "returns correct variance for different params" do
      dist = Triangular.new(a: 1.0, b: 6.0, c: 4.0)
      variance = Triangular.variance(dist)
      assert_in_delta variance, 1.0556, 0.001
    end
  end

  describe "validate/1" do
    test "returns :ok for valid distribution" do
      dist = %Triangular{a: 0.0, b: 10.0, c: 5.0}
      assert Triangular.validate(dist) == :ok
    end

    test "returns error when a >= b" do
      dist = %Triangular{a: 10.0, b: 5.0, c: 7.0}
      assert {:error, :a_must_be_less_than_b} = Triangular.validate(dist)
    end

    test "returns error when c not between a and b" do
      dist = %Triangular{a: 0.0, b: 10.0, c: 15.0}
      assert {:error, :c_must_be_between_a_and_b} = Triangular.validate(dist)
    end
  end

  describe "additional statistics" do
    test "mode equals c" do
      dist = Triangular.new(a: 0.0, b: 10.0, c: 5.0)
      assert Triangular.mode(dist) == 5.0

      dist2 = Triangular.new(a: 1.0, b: 6.0, c: 2.0)
      assert Triangular.mode(dist2) == 2.0
    end

    test "skewness is 0 for symmetric distribution" do
      dist = Triangular.new(a: 0.0, b: 10.0, c: 5.0)
      skewness = Triangular.skewness(dist)
      assert abs(skewness) < 0.001
    end

    test "skewness is positive for left-skewed" do
      dist = Triangular.new(a: 0.0, b: 10.0, c: 2.0)
      skewness = Triangular.skewness(dist)
      assert skewness > 0
    end

    test "kurtosis is always -0.6" do
      dist = Triangular.new(a: 0.0, b: 10.0, c: 5.0)
      kurtosis = Triangular.kurtosis(dist)
      assert_in_delta kurtosis, -0.6, 0.0001
    end

    test "median for symmetric distribution" do
      dist = Triangular.new(a: 0.0, b: 10.0, c: 5.0)
      median = Triangular.median(dist)
      assert_in_delta median, 5.0, 0.01
    end

    test "entropy is positive" do
      dist = Triangular.new(a: 0.0, b: 10.0, c: 5.0)
      entropy = Triangular.entropy(dist)
      assert entropy > 1.0
    end

    test "support is [a, b]" do
      dist = Triangular.new(a: 0.0, b: 10.0, c: 5.0)
      assert Triangular.support(dist) == {0.0, 10.0}
    end
  end
end
