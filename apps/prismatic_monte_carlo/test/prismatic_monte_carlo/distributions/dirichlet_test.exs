defmodule PrismaticMonteCarlo.Distributions.DirichletTest do
  use ExUnit.Case, async: true

  alias PrismaticMonteCarlo.Distributions.Dirichlet

  doctest Dirichlet

  describe "new/1" do
    test "creates distribution with valid alpha" do
      dist = Dirichlet.new(alpha: [1.0, 1.0, 1.0])
      assert dist.alpha == [1.0, 1.0, 1.0]
    end

    test "creates distribution with two components (Beta equivalent)" do
      dist = Dirichlet.new(alpha: [2.0, 2.0])
      assert length(dist.alpha) == 2
    end

    test "creates distribution with different concentrations" do
      dist = Dirichlet.new(alpha: [10.0, 5.0, 2.0, 1.0])
      assert length(dist.alpha) == 4
    end
  end

  describe "sample/1" do
    test "returns list summing to 1" do
      dist = Dirichlet.new(alpha: [1.0, 1.0, 1.0])
      sample = Dirichlet.sample(dist)
      assert is_list(sample)
      assert length(sample) == 3
      assert_in_delta Enum.sum(sample), 1.0, 0.0001
    end

    test "all components are non-negative" do
      dist = Dirichlet.new(alpha: [10.0, 10.0])
      sample = Dirichlet.sample(dist)
      assert Enum.all?(sample, &(&1 >= 0 and &1 <= 1))
    end

    test "samples respect simplex constraint" do
      dist = Dirichlet.new(alpha: [0.5, 0.5])
      samples = for _ <- 1..100, do: Dirichlet.sample(dist)
      assert Enum.all?(samples, &(abs(Enum.sum(&1) - 1.0) < 0.0001))
    end
  end

  describe "sample_n/2" do
    test "returns correct number of samples" do
      dist = Dirichlet.new(alpha: [1.0, 1.0])
      samples = Dirichlet.sample_n(dist, 100)
      assert length(samples) == 100
    end

    test "all samples are valid simplex points" do
      dist = Dirichlet.new(alpha: [2.0, 3.0, 5.0])
      samples = Dirichlet.sample_n(dist, 50)

      assert Enum.all?(samples, fn sample ->
               abs(Enum.sum(sample) - 1.0) < 0.0001 and Enum.all?(sample, &(&1 >= 0))
             end)
    end
  end

  describe "pdf/2" do
    test "returns 1 for uniform Dirichlet at center" do
      dist = Dirichlet.new(alpha: [1.0, 1.0])
      pdf = Dirichlet.pdf(dist, [0.5, 0.5])
      assert_in_delta pdf, 1.0, 0.001
    end

    test "returns higher density for concentrated distribution at mean" do
      dist = Dirichlet.new(alpha: [2.0, 2.0])
      pdf = Dirichlet.pdf(dist, [0.5, 0.5])
      assert pdf > 1.4 and pdf < 1.6
    end

    test "returns 0 for wrong dimension" do
      dist = Dirichlet.new(alpha: [1.0, 1.0, 1.0])
      assert Dirichlet.pdf(dist, [0.5, 0.5]) == 0.0
    end

    test "returns 0 for point not on simplex" do
      dist = Dirichlet.new(alpha: [1.0, 1.0])
      assert Dirichlet.pdf(dist, [0.3, 0.3]) == 0.0
    end
  end

  describe "cdf/2" do
    test "returns 0 (not well-defined for multivariate)" do
      dist = Dirichlet.new(alpha: [1.0, 1.0])
      assert Dirichlet.cdf(dist, [0.5, 0.5]) == 0.0
    end
  end

  describe "quantile/2" do
    test "returns nil (not well-defined for multivariate)" do
      dist = Dirichlet.new(alpha: [1.0, 1.0])
      assert Dirichlet.quantile(dist, 0.5) == nil
    end
  end

  describe "mean/1" do
    test "returns alpha_i / alpha_0 for each component" do
      dist = Dirichlet.new(alpha: [1.0, 1.0])
      means = Dirichlet.mean(dist)
      assert means == [0.5, 0.5]
    end

    test "means sum to 1" do
      dist = Dirichlet.new(alpha: [2.0, 3.0, 5.0])
      means = Dirichlet.mean(dist)
      assert_in_delta Enum.sum(means), 1.0, 0.0001
    end

    test "returns correct means for different params" do
      dist = Dirichlet.new(alpha: [10.0, 20.0, 30.0, 40.0])
      [m1, m2, m3, m4] = Dirichlet.mean(dist)
      assert_in_delta m1, 0.1, 0.001
      assert_in_delta m4, 0.4, 0.001
    end
  end

  describe "variance/1" do
    test "returns positive variances" do
      dist = Dirichlet.new(alpha: [1.0, 1.0])
      vars = Dirichlet.variance(dist)
      assert Enum.all?(vars, &(&1 > 0))
    end

    test "variance decreases with concentration" do
      dist_low = Dirichlet.new(alpha: [1.0, 1.0])
      dist_high = Dirichlet.new(alpha: [10.0, 10.0])
      vars_low = Dirichlet.variance(dist_low)
      vars_high = Dirichlet.variance(dist_high)
      assert hd(vars_low) > hd(vars_high)
    end

    test "returns correct variance formula" do
      dist = Dirichlet.new(alpha: [1.0, 1.0])
      vars = Dirichlet.variance(dist)
      # Var = alpha_i * (alpha_0 - alpha_i) / (alpha_0^2 * (alpha_0 + 1))
      # = 1 * 1 / (4 * 3) = 1/12 = 0.0833...
      assert Enum.all?(vars, &(abs(&1 - 0.0833333) < 0.001))
    end
  end

  describe "validate/1" do
    test "returns :ok for valid distribution" do
      dist = Dirichlet.new(alpha: [1.0, 2.0, 3.0])
      assert Dirichlet.validate(dist) == :ok
    end

    test "returns error for negative alpha" do
      dist = %Dirichlet{alpha: [-1.0, 1.0]}
      assert {:error, :alpha_must_be_positive} = Dirichlet.validate(dist)
    end

    test "returns error for single dimension" do
      dist = %Dirichlet{alpha: [1.0]}
      assert {:error, :need_at_least_two_dimensions} = Dirichlet.validate(dist)
    end
  end

  describe "additional statistics" do
    test "covariance_matrix has correct dimensions" do
      dist = Dirichlet.new(alpha: [1.0, 1.0])
      cov = Dirichlet.covariance_matrix(dist)
      assert length(cov) == 2
      assert length(hd(cov)) == 2
    end

    test "covariance diagonal equals variance" do
      dist = Dirichlet.new(alpha: [2.0, 3.0])
      cov = Dirichlet.covariance_matrix(dist)
      vars = Dirichlet.variance(dist)

      assert_in_delta hd(hd(cov)), hd(vars), 0.001
    end

    test "off-diagonal covariance is negative" do
      dist = Dirichlet.new(alpha: [1.0, 1.0])
      cov = Dirichlet.covariance_matrix(dist)
      assert Enum.at(hd(cov), 1) < 0
    end

    test "concentration returns sum of alphas" do
      dist = Dirichlet.new(alpha: [1.0, 2.0, 3.0])
      assert Dirichlet.concentration(dist) == 6.0
    end

    test "dimensions returns k" do
      dist = Dirichlet.new(alpha: [1.0, 1.0, 1.0, 1.0])
      assert Dirichlet.dimensions(dist) == 4
    end

    test "entropy is a float" do
      dist = Dirichlet.new(alpha: [1.0, 1.0])
      entropy = Dirichlet.entropy(dist)
      assert is_float(entropy)
    end

    test "mode exists when all alpha > 1" do
      dist = Dirichlet.new(alpha: [2.0, 3.0, 4.0])
      mode = Dirichlet.mode(dist)
      assert is_list(mode) and length(mode) == 3
    end

    test "mode is nil when some alpha <= 1" do
      dist = Dirichlet.new(alpha: [0.5, 0.5])
      assert Dirichlet.mode(dist) == nil
    end

    test "support returns simplex description" do
      dist = Dirichlet.new(alpha: [1.0, 1.0, 1.0])
      assert Dirichlet.support(dist) == {:simplex, 3}
    end
  end
end
