defmodule PrismaticMonteCarlo.Distributions.GumbelTest do
  use ExUnit.Case, async: true

  alias PrismaticMonteCarlo.Distributions.Gumbel

  doctest Gumbel

  describe "new/1" do
    test "creates distribution with valid params" do
      dist = Gumbel.new(mu: 0.0, beta: 1.0)
      assert dist.mu == 0.0
      assert dist.beta == 1.0
    end

    test "creates distribution with different params" do
      dist = Gumbel.new(mu: 5.0, beta: 2.0)
      assert dist.mu == 5.0
      assert dist.beta == 2.0
    end

    test "creates distribution with negative location" do
      dist = Gumbel.new(mu: -3.0, beta: 0.5)
      assert dist.mu == -3.0
      assert dist.beta == 0.5
    end
  end

  describe "sample/1" do
    test "returns float" do
      dist = Gumbel.new(mu: 0.0, beta: 1.0)
      sample = Gumbel.sample(dist)
      assert is_float(sample)
    end

    test "samples have approximately correct mean" do
      dist = Gumbel.new(mu: 0.0, beta: 1.0)
      samples = Gumbel.sample_n(dist, 10_000)
      mean = Enum.sum(samples) / length(samples)
      # Expected mean is approximately 0.5772 (Euler-Mascheroni constant)
      assert_in_delta mean, 0.5772, 0.2
    end
  end

  describe "sample_n/2" do
    test "returns correct number of samples" do
      dist = Gumbel.new(mu: 0.0, beta: 1.0)
      samples = Gumbel.sample_n(dist, 100)
      assert length(samples) == 100
    end

    test "all samples are floats" do
      dist = Gumbel.new(mu: 0.0, beta: 0.5)
      samples = Gumbel.sample_n(dist, 50)
      assert Enum.all?(samples, &is_float/1)
    end
  end

  describe "pdf/2" do
    test "returns correct density at mode" do
      dist = Gumbel.new(mu: 0.0, beta: 1.0)
      pdf = Gumbel.pdf(dist, 0.0)
      assert_in_delta pdf, 0.3679, 0.001
    end

    test "pdf is positive for all x" do
      dist = Gumbel.new(mu: 0.0, beta: 1.0)
      assert Gumbel.pdf(dist, -10.0) > 0
      assert Gumbel.pdf(dist, 10.0) > 0
    end

    test "pdf at mode for scaled distribution" do
      dist = Gumbel.new(mu: 5.0, beta: 2.0)
      pdf = Gumbel.pdf(dist, 5.0)
      assert_in_delta pdf, 0.1839, 0.001
    end
  end

  describe "cdf/2" do
    test "returns approximately 0.3679 at mode" do
      dist = Gumbel.new(mu: 0.0, beta: 1.0)
      cdf = Gumbel.cdf(dist, 0.0)
      assert_in_delta cdf, 0.3679, 0.001
    end

    test "cdf increases with x" do
      dist = Gumbel.new(mu: 0.0, beta: 1.0)
      cdf1 = Gumbel.cdf(dist, -2.0)
      cdf2 = Gumbel.cdf(dist, 0.0)
      cdf3 = Gumbel.cdf(dist, 2.0)
      assert cdf1 < cdf2
      assert cdf2 < cdf3
    end

    test "cdf approaches 1 for large x" do
      dist = Gumbel.new(mu: 0.0, beta: 1.0)
      cdf = Gumbel.cdf(dist, 10.0)
      assert cdf > 0.9999
    end
  end

  describe "quantile/2" do
    test "returns approximately 0.3665 at p=0.5" do
      dist = Gumbel.new(mu: 0.0, beta: 1.0)
      q = Gumbel.quantile(dist, 0.5)
      assert_in_delta q, 0.3665, 0.001
    end

    test "returns neg_infinity at p=0" do
      dist = Gumbel.new(mu: 0.0, beta: 1.0)
      assert Gumbel.quantile(dist, 0.0) == :neg_infinity
    end

    test "returns infinity at p=1" do
      dist = Gumbel.new(mu: 0.0, beta: 1.0)
      assert Gumbel.quantile(dist, 1.0) == :infinity
    end

    test "returns correct 90th percentile" do
      dist = Gumbel.new(mu: 0.0, beta: 1.0)
      q = Gumbel.quantile(dist, 0.9)
      assert_in_delta q, 2.2504, 0.001
    end
  end

  describe "mean/1" do
    test "returns mu + beta * gamma" do
      dist = Gumbel.new(mu: 0.0, beta: 1.0)
      mean = Gumbel.mean(dist)
      assert_in_delta mean, 0.5772, 0.001
    end

    test "returns correct mean for scaled distribution" do
      dist = Gumbel.new(mu: 5.0, beta: 2.0)
      mean = Gumbel.mean(dist)
      assert_in_delta mean, 6.1544, 0.001
    end
  end

  describe "variance/1" do
    test "returns (pi^2/6) * beta^2" do
      dist = Gumbel.new(mu: 0.0, beta: 1.0)
      variance = Gumbel.variance(dist)
      assert_in_delta variance, 1.6449, 0.001
    end

    test "returns correct variance for scaled distribution" do
      dist = Gumbel.new(mu: 0.0, beta: 2.0)
      variance = Gumbel.variance(dist)
      assert_in_delta variance, 6.5797, 0.001
    end
  end

  describe "validate/1" do
    test "returns :ok for valid distribution" do
      dist = %Gumbel{mu: 0.0, beta: 1.0}
      assert Gumbel.validate(dist) == :ok
    end

    test "returns error for non-positive beta" do
      dist = %Gumbel{mu: 0.0, beta: -1.0}
      assert {:error, :beta_must_be_positive} = Gumbel.validate(dist)
    end
  end

  describe "additional statistics" do
    test "skewness is approximately 1.1395" do
      dist = Gumbel.new(mu: 0.0, beta: 1.0)
      skewness = Gumbel.skewness(dist)
      assert_in_delta skewness, 1.1395, 0.001
    end

    test "kurtosis is 12/5 = 2.4" do
      dist = Gumbel.new(mu: 0.0, beta: 1.0)
      assert Gumbel.kurtosis(dist) == 2.4
    end

    test "mode equals mu" do
      dist = Gumbel.new(mu: 5.0, beta: 2.0)
      assert Gumbel.mode(dist) == 5.0
    end

    test "median = mu - beta * ln(ln(2))" do
      dist = Gumbel.new(mu: 0.0, beta: 1.0)
      median = Gumbel.median(dist)
      assert_in_delta median, 0.3665, 0.001
    end

    test "entropy = ln(beta) + gamma + 1" do
      dist = Gumbel.new(mu: 0.0, beta: 1.0)
      entropy = Gumbel.entropy(dist)
      assert_in_delta entropy, 1.5772, 0.001
    end

    test "support is (-infinity, infinity)" do
      dist = Gumbel.new(mu: 0.0, beta: 1.0)
      assert Gumbel.support(dist) == {:neg_infinity, :infinity}
    end

    test "mgf at t=0 is 1" do
      dist = Gumbel.new(mu: 0.0, beta: 1.0)
      mgf = Gumbel.mgf(dist, 0.0)
      assert_in_delta mgf, 1.0, 0.001
    end

    test "mgf is undefined for large t" do
      dist = Gumbel.new(mu: 0.0, beta: 1.0)
      assert Gumbel.mgf(dist, 2.0) == :undefined
    end

    test "characteristic function at t=0" do
      dist = Gumbel.new(mu: 0.0, beta: 1.0)
      {real, imag} = Gumbel.characteristic_fn(dist, 0.0)
      assert_in_delta real, 1.0, 0.001
      assert_in_delta imag, 0.0, 0.001
    end
  end
end
