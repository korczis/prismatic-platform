defmodule PrismaticMonteCarlo.Distributions.MultinomialTest do
  use ExUnit.Case, async: true

  alias PrismaticMonteCarlo.Distributions.Multinomial

  doctest Multinomial

  describe "new/1" do
    test "creates distribution with valid params" do
      dist = Multinomial.new(trials: 10, probabilities: [0.2, 0.3, 0.5])
      assert dist.trials == 10
      assert dist.probabilities == [0.2, 0.3, 0.5]
    end

    test "creates distribution with two categories" do
      dist = Multinomial.new(trials: 100, probabilities: [0.5, 0.5])
      assert dist.trials == 100
      assert length(dist.probabilities) == 2
    end

    test "creates distribution with uniform probabilities" do
      dist = Multinomial.new(trials: 60, probabilities: [1 / 3, 1 / 3, 1 / 3])
      assert dist.trials == 60
      assert length(dist.probabilities) == 3
    end
  end

  describe "sample/1" do
    test "returns list of counts summing to n" do
      dist = Multinomial.new(trials: 10, probabilities: [0.5, 0.5])
      sample = Multinomial.sample(dist)
      assert is_list(sample)
      assert length(sample) == 2
      assert Enum.sum(sample) == 10
    end

    test "all counts are non-negative" do
      dist = Multinomial.new(trials: 100, probabilities: [0.25, 0.25, 0.25, 0.25])
      sample = Multinomial.sample(dist)
      assert Enum.all?(sample, &(&1 >= 0))
    end

    test "samples have correct structure" do
      dist = Multinomial.new(trials: 50, probabilities: [0.1, 0.2, 0.3, 0.4])
      sample = Multinomial.sample(dist)
      assert length(sample) == 4
      assert Enum.sum(sample) == 50
    end
  end

  describe "sample_n/2" do
    test "returns correct number of samples" do
      dist = Multinomial.new(trials: 10, probabilities: [0.5, 0.5])
      samples = Multinomial.sample_n(dist, 100)
      assert length(samples) == 100
    end

    test "all samples are valid" do
      dist = Multinomial.new(trials: 20, probabilities: [0.3, 0.3, 0.4])
      samples = Multinomial.sample_n(dist, 50)

      assert Enum.all?(samples, fn sample ->
               Enum.sum(sample) == 20 and length(sample) == 3
             end)
    end
  end

  describe "pmf/2" do
    test "returns correct probability for symmetric case" do
      dist = Multinomial.new(trials: 3, probabilities: [0.5, 0.5])
      pmf = Multinomial.pmf(dist, [1, 2])
      # C(3,1) * 0.5^1 * 0.5^2 = 3 * 0.125 = 0.375
      assert_in_delta pmf, 0.375, 0.001
    end

    test "returns correct probability for four categories" do
      dist = Multinomial.new(trials: 4, probabilities: [0.25, 0.25, 0.25, 0.25])
      pmf = Multinomial.pmf(dist, [1, 1, 1, 1])
      # 4!/(1!*1!*1!*1!) * 0.25^4 = 24 * 0.00390625 = 0.09375
      assert pmf > 0.09 and pmf < 0.10
    end

    test "returns 0 when counts don't sum to n" do
      dist = Multinomial.new(trials: 10, probabilities: [0.5, 0.5])
      assert Multinomial.pmf(dist, [3, 3]) == 0.0
    end

    test "returns 0 for wrong number of categories" do
      dist = Multinomial.new(trials: 10, probabilities: [0.5, 0.5])
      assert Multinomial.pmf(dist, [5, 3, 2]) == 0.0
    end
  end

  describe "pdf/2" do
    test "pdf equals pmf for list input" do
      dist = Multinomial.new(trials: 5, probabilities: [0.3, 0.7])
      assert Multinomial.pdf(dist, [2, 3]) == Multinomial.pmf(dist, [2, 3])
    end
  end

  describe "cdf/2" do
    test "returns 0 (not well-defined for multivariate)" do
      dist = Multinomial.new(trials: 10, probabilities: [0.5, 0.5])
      assert Multinomial.cdf(dist, [5, 5]) == 0.0
    end
  end

  describe "quantile/2" do
    test "returns nil (not well-defined for multivariate)" do
      dist = Multinomial.new(trials: 10, probabilities: [0.5, 0.5])
      assert Multinomial.quantile(dist, 0.5) == nil
    end
  end

  describe "mean/1" do
    test "returns n * p for each component" do
      dist = Multinomial.new(trials: 10, probabilities: [0.2, 0.3, 0.5])
      means = Multinomial.mean(dist)
      assert means == [2.0, 3.0, 5.0]
    end

    test "returns symmetric means for uniform probabilities" do
      dist = Multinomial.new(trials: 100, probabilities: [0.5, 0.5])
      means = Multinomial.mean(dist)
      assert means == [50.0, 50.0]
    end

    test "means sum to n" do
      dist = Multinomial.new(trials: 60, probabilities: [1 / 3, 1 / 3, 1 / 3])
      means = Multinomial.mean(dist)
      assert_in_delta Enum.sum(means), 60.0, 0.001
    end
  end

  describe "variance/1" do
    test "returns n*p*(1-p) for each component" do
      dist = Multinomial.new(trials: 10, probabilities: [0.5, 0.5])
      vars = Multinomial.variance(dist)
      assert Enum.all?(vars, &(abs(&1 - 2.5) < 0.001))
    end

    test "returns correct variance for different params" do
      dist = Multinomial.new(trials: 100, probabilities: [0.2, 0.8])
      [var1, var2] = Multinomial.variance(dist)
      assert_in_delta var1, 16.0, 0.001
      assert_in_delta var2, 16.0, 0.001
    end
  end

  describe "validate/1" do
    test "returns :ok for valid distribution" do
      dist = Multinomial.new(trials: 10, probabilities: [0.3, 0.3, 0.4])
      assert Multinomial.validate(dist) == :ok
    end

    test "returns error for trials <= 0" do
      dist = %Multinomial{trials: 0, probabilities: [0.5, 0.5]}
      assert {:error, :trials_must_be_positive} = Multinomial.validate(dist)
    end

    test "returns error when probabilities don't sum to 1" do
      dist = %Multinomial{trials: 10, probabilities: [0.3, 0.3]}
      assert {:error, :probabilities_must_sum_to_one} = Multinomial.validate(dist)
    end

    test "returns error for negative probabilities" do
      dist = %Multinomial{trials: 10, probabilities: [-0.1, 0.6, 0.5]}
      assert {:error, :probabilities_must_be_non_negative} = Multinomial.validate(dist)
    end
  end

  describe "additional statistics" do
    test "covariance_matrix has correct dimensions" do
      dist = Multinomial.new(trials: 10, probabilities: [0.5, 0.5])
      cov = Multinomial.covariance_matrix(dist)
      assert length(cov) == 2
      assert length(hd(cov)) == 2
    end

    test "covariance diagonal equals variance" do
      dist = Multinomial.new(trials: 10, probabilities: [0.3, 0.7])
      cov = Multinomial.covariance_matrix(dist)
      vars = Multinomial.variance(dist)

      assert_in_delta hd(hd(cov)), hd(vars), 0.001
      assert_in_delta Enum.at(Enum.at(cov, 1), 1), Enum.at(vars, 1), 0.001
    end

    test "off-diagonal covariance is negative" do
      dist = Multinomial.new(trials: 10, probabilities: [0.5, 0.5])
      cov = Multinomial.covariance_matrix(dist)
      # Cov(X_i, X_j) = -n * p_i * p_j for i != j
      assert Enum.at(hd(cov), 1) < 0
    end

    test "categories returns k" do
      dist = Multinomial.new(trials: 10, probabilities: [0.2, 0.3, 0.5])
      assert Multinomial.categories(dist) == 3
    end

    test "entropy is positive" do
      dist = Multinomial.new(trials: 10, probabilities: [0.5, 0.5])
      entropy = Multinomial.entropy(dist)
      assert entropy > 0
    end

    test "mode sums to n" do
      dist = Multinomial.new(trials: 10, probabilities: [0.5, 0.5])
      mode = Multinomial.mode(dist)
      assert Enum.sum(mode) == 10
    end

    test "support returns correct description" do
      dist = Multinomial.new(trials: 10, probabilities: [0.5, 0.5])
      assert Multinomial.support(dist) == {:multinomial, 10, 2}
    end
  end
end
