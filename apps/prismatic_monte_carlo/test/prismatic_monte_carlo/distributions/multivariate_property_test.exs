defmodule PrismaticMonteCarlo.Distributions.MultivariatePropertyTest do
  @moduledoc """
  Property-based tests for multivariate and special distributions.

  Tests mathematical invariants and statistical properties for:
  - Multinomial distribution
  - Dirichlet distribution
  - Von Mises (circular) distribution
  - Zipf distribution
  - Hypergeometric distribution
  """
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticMonteCarlo.Distributions.{
    Dirichlet,
    Hypergeometric,
    Multinomial,
    VonMises,
    Zipf
  }

  # =============================================================================
  # Multinomial Distribution Properties
  # =============================================================================

  describe "Multinomial distribution properties" do
    property "samples sum to n (trials)" do
      check all(
              n <- integer(1..100),
              k <- integer(2..5)
            ) do
        probs = List.duplicate(1 / k, k)
        dist = Multinomial.new(trials: n, probabilities: probs)
        sample = Multinomial.sample(dist)

        assert Enum.sum(sample) == n
      end
    end

    property "each component is bounded [0, n]" do
      check all(
              n <- integer(1..50),
              k <- integer(2..4)
            ) do
        probs = List.duplicate(1 / k, k)
        dist = Multinomial.new(trials: n, probabilities: probs)
        sample = Multinomial.sample(dist)

        assert Enum.all?(sample, &(&1 >= 0 and &1 <= n))
      end
    end

    property "sample has k components matching probabilities length" do
      check all(
              n <- integer(1..50),
              k <- integer(2..6)
            ) do
        probs = List.duplicate(1 / k, k)
        dist = Multinomial.new(trials: n, probabilities: probs)
        sample = Multinomial.sample(dist)

        assert length(sample) == k
      end
    end

    property "all sample counts are non-negative integers" do
      check all(
              n <- integer(1..100),
              k <- integer(2..4)
            ) do
        probs = List.duplicate(1 / k, k)
        dist = Multinomial.new(trials: n, probabilities: probs)
        sample = Multinomial.sample(dist)

        assert Enum.all?(sample, &(is_integer(&1) and &1 >= 0))
      end
    end

    property "mean components sum to n" do
      check all(
              n <- integer(1..100),
              k <- integer(2..5)
            ) do
        probs = List.duplicate(1 / k, k)
        dist = Multinomial.new(trials: n, probabilities: probs)
        means = Multinomial.mean(dist)

        assert_in_delta Enum.sum(means), n, 0.0001
      end
    end

    property "mean_i = n * p_i for each component" do
      check all(
              n <- integer(10..100),
              k <- integer(2..4)
            ) do
        probs = List.duplicate(1 / k, k)
        dist = Multinomial.new(trials: n, probabilities: probs)
        means = Multinomial.mean(dist)

        Enum.zip(means, probs)
        |> Enum.each(fn {mean_i, p_i} ->
          assert_in_delta mean_i, n * p_i, 0.0001
        end)
      end
    end

    property "variance is non-negative for all components" do
      check all(
              n <- integer(1..100),
              k <- integer(2..5)
            ) do
        probs = List.duplicate(1 / k, k)
        dist = Multinomial.new(trials: n, probabilities: probs)
        vars = Multinomial.variance(dist)

        assert Enum.all?(vars, &(&1 >= 0))
      end
    end

    property "PMF is non-negative for valid outcomes" do
      check all(
              n <- integer(5..20),
              k <- integer(2..3)
            ) do
        probs = List.duplicate(1 / k, k)
        dist = Multinomial.new(trials: n, probabilities: probs)
        sample = Multinomial.sample(dist)
        pmf_val = Multinomial.pmf(dist, sample)

        assert pmf_val >= 0.0
      end
    end

    property "PMF is zero for outcomes not summing to n" do
      check all(
              n <- integer(10..50),
              k <- integer(2..4)
            ) do
        probs = List.duplicate(1 / k, k)
        dist = Multinomial.new(trials: n, probabilities: probs)
        # Create outcome summing to n+1
        invalid_outcome = [n + 1] ++ List.duplicate(0, k - 1)

        assert Multinomial.pmf(dist, invalid_outcome) == 0.0
      end
    end

    property "covariance matrix is square with dimension k" do
      check all(
              n <- integer(10..50),
              k <- integer(2..5)
            ) do
        probs = List.duplicate(1 / k, k)
        dist = Multinomial.new(trials: n, probabilities: probs)
        cov_matrix = Multinomial.covariance_matrix(dist)

        assert length(cov_matrix) == k
        assert Enum.all?(cov_matrix, &(length(&1) == k))
      end
    end

    property "covariance diagonal equals variance" do
      check all(
              n <- integer(10..50),
              k <- integer(2..4)
            ) do
        probs = List.duplicate(1 / k, k)
        dist = Multinomial.new(trials: n, probabilities: probs)
        cov_matrix = Multinomial.covariance_matrix(dist)
        vars = Multinomial.variance(dist)

        diagonal = Enum.with_index(cov_matrix) |> Enum.map(fn {row, i} -> Enum.at(row, i) end)

        Enum.zip(diagonal, vars)
        |> Enum.each(fn {cov_ii, var_i} ->
          assert_in_delta cov_ii, var_i, 0.0001
        end)
      end
    end

    property "off-diagonal covariances are non-positive" do
      check all(
              n <- integer(10..50),
              k <- integer(2..4)
            ) do
        probs = List.duplicate(1 / k, k)
        dist = Multinomial.new(trials: n, probabilities: probs)
        cov_matrix = Multinomial.covariance_matrix(dist)

        for i <- 0..(k - 1), j <- 0..(k - 1), i != j do
          cov_ij = Enum.at(Enum.at(cov_matrix, i), j)
          assert cov_ij <= 0.0001
        end
      end
    end

    property "sample_n returns n samples all with correct structure" do
      check all(
              trials <- integer(5..20),
              k <- integer(2..4),
              num_samples <- integer(10..50)
            ) do
        probs = List.duplicate(1 / k, k)
        dist = Multinomial.new(trials: trials, probabilities: probs)
        samples = Multinomial.sample_n(dist, num_samples)

        assert length(samples) == num_samples

        Enum.each(samples, fn sample ->
          assert length(sample) == k
          assert Enum.sum(sample) == trials
          assert Enum.all?(sample, &(&1 >= 0))
        end)
      end
    end
  end

  # =============================================================================
  # Dirichlet Distribution Properties
  # =============================================================================

  describe "Dirichlet distribution properties" do
    property "samples sum to 1 (probability simplex constraint)" do
      check all(
              k <- integer(2..5),
              alpha_val <- float(min: 0.1, max: 10.0)
            ) do
        alphas = List.duplicate(alpha_val, k)
        dist = Dirichlet.new(alpha: alphas)
        sample = Dirichlet.sample(dist)

        assert_in_delta Enum.sum(sample), 1.0, 1.0e-10
      end
    end

    property "each component is in (0, 1)" do
      check all(
              k <- integer(2..5),
              alpha_val <- float(min: 0.5, max: 10.0)
            ) do
        alphas = List.duplicate(alpha_val, k)
        dist = Dirichlet.new(alpha: alphas)
        sample = Dirichlet.sample(dist)

        assert Enum.all?(sample, &(&1 > 0 and &1 < 1))
      end
    end

    property "sample has k components matching alpha length" do
      check all(
              k <- integer(2..6),
              alpha_val <- float(min: 0.5, max: 5.0)
            ) do
        alphas = List.duplicate(alpha_val, k)
        dist = Dirichlet.new(alpha: alphas)
        sample = Dirichlet.sample(dist)

        assert length(sample) == k
      end
    end

    property "mean components sum to 1" do
      check all(
              k <- integer(2..5),
              alpha_val <- float(min: 0.1, max: 10.0)
            ) do
        alphas = List.duplicate(alpha_val, k)
        dist = Dirichlet.new(alpha: alphas)
        means = Dirichlet.mean(dist)

        assert_in_delta Enum.sum(means), 1.0, 1.0e-10
      end
    end

    property "mean_i = alpha_i / alpha_0 for each component" do
      check all(
              k <- integer(2..4),
              alpha_val <- float(min: 0.5, max: 5.0)
            ) do
        alphas = List.duplicate(alpha_val, k)
        dist = Dirichlet.new(alpha: alphas)
        means = Dirichlet.mean(dist)
        alpha_0 = Enum.sum(alphas)

        Enum.zip(means, alphas)
        |> Enum.each(fn {mean_i, alpha_i} ->
          assert_in_delta mean_i, alpha_i / alpha_0, 1.0e-10
        end)
      end
    end

    property "variance is non-negative for all components (#2)" do
      check all(
              k <- integer(2..5),
              alpha_val <- float(min: 0.1, max: 10.0)
            ) do
        alphas = List.duplicate(alpha_val, k)
        dist = Dirichlet.new(alpha: alphas)
        vars = Dirichlet.variance(dist)

        assert Enum.all?(vars, &(&1 >= 0))
      end
    end

    property "variance components are bounded by 1/4 (maximum for Bernoulli)" do
      check all(
              k <- integer(2..5),
              alpha_val <- float(min: 0.1, max: 10.0)
            ) do
        alphas = List.duplicate(alpha_val, k)
        dist = Dirichlet.new(alpha: alphas)
        vars = Dirichlet.variance(dist)

        # Each component is bounded [0,1], so variance <= 0.25
        assert Enum.all?(vars, &(&1 <= 0.25 + 1.0e-10))
      end
    end

    property "higher concentration leads to lower variance" do
      check all(
              k <- integer(2..4),
              alpha_low <- float(min: 0.5, max: 2.0),
              alpha_high <- float(min: 5.0, max: 20.0)
            ) do
        dist_low = Dirichlet.new(alpha: List.duplicate(alpha_low, k))
        dist_high = Dirichlet.new(alpha: List.duplicate(alpha_high, k))

        var_low = Dirichlet.variance(dist_low) |> Enum.sum()
        var_high = Dirichlet.variance(dist_high) |> Enum.sum()

        assert var_high < var_low
      end
    end

    property "PDF is non-negative on valid simplex points" do
      check all(
              k <- integer(2..4),
              alpha_val <- float(min: 1.0, max: 5.0)
            ) do
        alphas = List.duplicate(alpha_val, k)
        dist = Dirichlet.new(alpha: alphas)
        sample = Dirichlet.sample(dist)
        pdf_val = Dirichlet.pdf(dist, sample)

        assert pdf_val >= 0.0
      end
    end

    property "PDF is zero for points not on simplex" do
      check all(
              k <- integer(2..4),
              alpha_val <- float(min: 1.0, max: 5.0)
            ) do
        alphas = List.duplicate(alpha_val, k)
        dist = Dirichlet.new(alpha: alphas)
        # Point not summing to 1
        invalid_point = List.duplicate(0.5, k)
        pdf_val = Dirichlet.pdf(dist, invalid_point)

        if abs(Enum.sum(invalid_point) - 1.0) > 1.0e-10 do
          assert pdf_val == 0.0
        end
      end
    end

    property "covariance matrix is square with dimension k (#2)" do
      check all(
              k <- integer(2..5),
              alpha_val <- float(min: 0.5, max: 5.0)
            ) do
        alphas = List.duplicate(alpha_val, k)
        dist = Dirichlet.new(alpha: alphas)
        cov_matrix = Dirichlet.covariance_matrix(dist)

        assert length(cov_matrix) == k
        assert Enum.all?(cov_matrix, &(length(&1) == k))
      end
    end

    property "covariance diagonal equals variance (#2)" do
      check all(
              k <- integer(2..4),
              alpha_val <- float(min: 0.5, max: 5.0)
            ) do
        alphas = List.duplicate(alpha_val, k)
        dist = Dirichlet.new(alpha: alphas)
        cov_matrix = Dirichlet.covariance_matrix(dist)
        vars = Dirichlet.variance(dist)

        diagonal = Enum.with_index(cov_matrix) |> Enum.map(fn {row, i} -> Enum.at(row, i) end)

        Enum.zip(diagonal, vars)
        |> Enum.each(fn {cov_ii, var_i} ->
          assert_in_delta cov_ii, var_i, 1.0e-10
        end)
      end
    end

    property "off-diagonal covariances are non-positive (#2)" do
      check all(
              k <- integer(2..4),
              alpha_val <- float(min: 0.5, max: 5.0)
            ) do
        alphas = List.duplicate(alpha_val, k)
        dist = Dirichlet.new(alpha: alphas)
        cov_matrix = Dirichlet.covariance_matrix(dist)

        for i <- 0..(k - 1), j <- 0..(k - 1), i != j do
          cov_ij = Enum.at(Enum.at(cov_matrix, i), j)
          assert cov_ij <= 1.0e-10
        end
      end
    end

    property "symmetric alpha leads to symmetric mean" do
      check all(
              k <- integer(2..5),
              alpha_val <- float(min: 0.1, max: 10.0)
            ) do
        alphas = List.duplicate(alpha_val, k)
        dist = Dirichlet.new(alpha: alphas)
        means = Dirichlet.mean(dist)

        # All means should be equal for symmetric alpha
        first_mean = hd(means)
        assert Enum.all?(means, &(abs(&1 - first_mean) < 1.0e-10))
      end
    end

    property "sample_n returns n samples all summing to 1" do
      check all(
              k <- integer(2..4),
              alpha_val <- float(min: 1.0, max: 5.0),
              num_samples <- integer(10..50)
            ) do
        alphas = List.duplicate(alpha_val, k)
        dist = Dirichlet.new(alpha: alphas)
        samples = Dirichlet.sample_n(dist, num_samples)

        assert length(samples) == num_samples

        Enum.each(samples, fn sample ->
          assert length(sample) == k
          assert_in_delta Enum.sum(sample), 1.0, 1.0e-10
          assert Enum.all?(sample, &(&1 >= 0 and &1 <= 1))
        end)
      end
    end
  end

  # =============================================================================
  # Von Mises Distribution Properties (Circular)
  # =============================================================================

  describe "Von Mises distribution properties" do
    @two_pi 2 * :math.pi()

    property "samples are in [0, 2*pi)" do
      check all(
              mu <- float(min: 0.0, max: @two_pi - 0.01),
              kappa <- float(min: 0.0, max: 10.0)
            ) do
        dist = VonMises.new(mu: mu, kappa: kappa)
        sample = VonMises.sample(dist)

        assert sample >= 0.0 and sample < @two_pi
      end
    end

    property "samples are in valid circular range for negative mu" do
      check all(
              mu <- float(min: -:math.pi(), max: 0.0),
              kappa <- float(min: 0.1, max: 5.0)
            ) do
        dist = VonMises.new(mu: mu, kappa: kappa)
        sample = VonMises.sample(dist)

        # mu is normalized to [0, 2*pi)
        assert sample >= 0.0 and sample < @two_pi
      end
    end

    property "mean direction is normalized to [0, 2*pi)" do
      check all(
              mu <- float(min: -10.0, max: 10.0),
              kappa <- float(min: 0.0, max: 5.0)
            ) do
        dist = VonMises.new(mu: mu, kappa: kappa)
        mean_dir = VonMises.mean(dist)

        assert mean_dir >= 0.0 and mean_dir < @two_pi
      end
    end

    property "circular variance is bounded [0, 1]" do
      check all(
              mu <- float(min: 0.0, max: :math.pi()),
              kappa <- float(min: 0.0, max: 20.0)
            ) do
        dist = VonMises.new(mu: mu, kappa: kappa)
        var = VonMises.variance(dist)

        assert var >= 0.0 and var <= 1.0
      end
    end

    property "kappa=0 gives uniform distribution (variance=1)" do
      check all(mu <- float(min: 0.0, max: @two_pi - 0.01)) do
        dist = VonMises.new(mu: mu, kappa: 0.0)
        var = VonMises.variance(dist)

        assert_in_delta var, 1.0, 0.01
      end
    end

    property "higher kappa leads to lower circular variance" do
      check all(
              mu <- float(min: 0.0, max: :math.pi()),
              kappa_low <- float(min: 0.1, max: 1.0),
              kappa_high <- float(min: 5.0, max: 20.0)
            ) do
        dist_low = VonMises.new(mu: mu, kappa: kappa_low)
        dist_high = VonMises.new(mu: mu, kappa: kappa_high)

        var_low = VonMises.variance(dist_low)
        var_high = VonMises.variance(dist_high)

        assert var_high < var_low
      end
    end

    property "PDF is non-negative everywhere" do
      check all(
              mu <- float(min: 0.0, max: :math.pi()),
              kappa <- float(min: 0.0, max: 10.0),
              x <- float(min: 0.0, max: @two_pi - 0.01)
            ) do
        dist = VonMises.new(mu: mu, kappa: kappa)
        pdf_val = VonMises.pdf(dist, x)

        assert pdf_val >= 0.0
      end
    end

    property "PDF integrates to approximately 1" do
      check all(
              mu <- float(min: 0.0, max: :math.pi()),
              kappa <- float(min: 0.1, max: 5.0)
            ) do
        dist = VonMises.new(mu: mu, kappa: kappa)

        # Numerical integration using trapezoidal rule
        n_steps = 100
        step = @two_pi / n_steps

        integral =
          0..(n_steps - 1)
          |> Enum.reduce(0.0, fn i, acc ->
            x0 = i * step
            x1 = (i + 1) * step
            acc + (VonMises.pdf(dist, x0) + VonMises.pdf(dist, x1)) * step / 2
          end)

        assert_in_delta integral, 1.0, 0.05
      end
    end

    property "CDF is monotonically increasing on [0, 2*pi]" do
      check all(
              mu <- float(min: 0.0, max: :math.pi()),
              kappa <- float(min: 0.1, max: 5.0)
            ) do
        dist = VonMises.new(mu: mu, kappa: kappa)

        points = [0.0, :math.pi() / 2, :math.pi(), 3 * :math.pi() / 2, @two_pi]
        cdfs = Enum.map(points, &VonMises.cdf(dist, &1))

        pairs = Enum.chunk_every(cdfs, 2, 1, :discard)

        Enum.each(pairs, fn [cdf1, cdf2] ->
          assert cdf2 >= cdf1 - 0.001
        end)
      end
    end

    property "CDF at 0 is 0 and at 2*pi is approximately 1" do
      check all(
              mu <- float(min: 0.0, max: :math.pi()),
              kappa <- float(min: 0.0, max: 5.0)
            ) do
        dist = VonMises.new(mu: mu, kappa: kappa)

        assert_in_delta VonMises.cdf(dist, 0.0), 0.0, 0.001
        assert_in_delta VonMises.cdf(dist, @two_pi), 1.0, 0.05
      end
    end

    property "mode equals mean direction" do
      check all(
              mu <- float(min: 0.0, max: :math.pi()),
              kappa <- float(min: 0.0, max: 10.0)
            ) do
        dist = VonMises.new(mu: mu, kappa: kappa)

        assert_in_delta VonMises.mode(dist), VonMises.mean(dist), 1.0e-10
      end
    end

    property "mean resultant length is bounded [0, 1]" do
      check all(
              mu <- float(min: 0.0, max: :math.pi()),
              kappa <- float(min: 0.0, max: 20.0)
            ) do
        dist = VonMises.new(mu: mu, kappa: kappa)
        r = VonMises.mean_resultant_length(dist)

        assert r >= 0.0 and r <= 1.0
      end
    end

    property "mean resultant length increases with kappa" do
      check all(
              mu <- float(min: 0.0, max: :math.pi()),
              kappa_low <- float(min: 0.1, max: 1.0),
              kappa_high <- float(min: 5.0, max: 20.0)
            ) do
        dist_low = VonMises.new(mu: mu, kappa: kappa_low)
        dist_high = VonMises.new(mu: mu, kappa: kappa_high)

        r_low = VonMises.mean_resultant_length(dist_low)
        r_high = VonMises.mean_resultant_length(dist_high)

        assert r_high > r_low
      end
    end

    property "sample_n returns n valid samples" do
      check all(
              mu <- float(min: 0.0, max: :math.pi()),
              kappa <- float(min: 0.5, max: 5.0),
              num_samples <- integer(10..50)
            ) do
        dist = VonMises.new(mu: mu, kappa: kappa)
        samples = VonMises.sample_n(dist, num_samples)

        assert length(samples) == num_samples
        assert Enum.all?(samples, &(&1 >= 0.0 and &1 < @two_pi))
      end
    end
  end

  # =============================================================================
  # Zipf Distribution Properties
  # =============================================================================

  describe "Zipf distribution properties" do
    property "samples are positive integers (finite support)" do
      check all(
              s <- float(min: 1.5, max: 4.0),
              n <- integer(10..100)
            ) do
        dist = Zipf.new(s: s, n: n)
        sample = Zipf.sample(dist)

        assert is_integer(sample) and sample >= 1 and sample <= n
      end
    end

    property "samples are positive integers (infinite support)" do
      check all(s <- float(min: 1.5, max: 4.0)) do
        dist = Zipf.new(s: s)
        sample = Zipf.sample(dist)

        assert is_integer(sample) and sample >= 1
      end
    end

    property "PMF is non-negative for valid k" do
      check all(
              s <- float(min: 1.5, max: 4.0),
              n <- integer(10..50),
              k <- integer(1..10)
            ) do
        dist = Zipf.new(s: s, n: n)
        pmf_val = Zipf.pmf(dist, k)

        assert pmf_val >= 0.0
      end
    end

    property "PMF is zero for k > n (finite support)" do
      check all(
              s <- float(min: 1.5, max: 4.0),
              n <- integer(10..50)
            ) do
        dist = Zipf.new(s: s, n: n)
        pmf_val = Zipf.pmf(dist, n + 1)

        assert pmf_val == 0.0
      end
    end

    property "PMF is zero for k <= 0" do
      check all(
              s <- float(min: 1.5, max: 4.0),
              n <- integer(10..50)
            ) do
        dist = Zipf.new(s: s, n: n)

        assert Zipf.pmf(dist, 0) == 0.0
        assert Zipf.pmf(dist, -1) == 0.0
      end
    end

    property "PMF sums to 1 for finite support" do
      check all(
              s <- float(min: 1.5, max: 4.0),
              n <- integer(10..50)
            ) do
        dist = Zipf.new(s: s, n: n)
        total_pmf = Enum.sum(for k <- 1..n, do: Zipf.pmf(dist, k))

        assert_in_delta total_pmf, 1.0, 0.0001
      end
    end

    property "PMF follows power law: P(k) proportional to k^(-s)" do
      check all(
              s <- float(min: 2.0, max: 4.0),
              n <- integer(20..50)
            ) do
        dist = Zipf.new(s: s, n: n)

        # Check ratio P(1)/P(2) approximately equals 2^s
        p1 = Zipf.pmf(dist, 1)
        p2 = Zipf.pmf(dist, 2)
        expected_ratio = :math.pow(2, s)

        assert_in_delta p1 / p2, expected_ratio, expected_ratio * 0.01
      end
    end

    property "CDF is monotonically increasing" do
      check all(
              s <- float(min: 1.5, max: 4.0),
              n <- integer(10..30)
            ) do
        dist = Zipf.new(s: s, n: n)

        cdfs = for k <- 1..n, do: Zipf.cdf(dist, k)
        pairs = Enum.chunk_every(cdfs, 2, 1, :discard)

        Enum.each(pairs, fn [cdf1, cdf2] ->
          assert cdf2 >= cdf1 - 0.0001
        end)
      end
    end

    property "CDF at n equals 1 (finite support)" do
      check all(
              s <- float(min: 1.5, max: 4.0),
              n <- integer(10..50)
            ) do
        dist = Zipf.new(s: s, n: n)

        assert_in_delta Zipf.cdf(dist, n), 1.0, 0.0001
      end
    end

    property "CDF at 0 is 0" do
      check all(
              s <- float(min: 1.5, max: 4.0),
              n <- integer(10..50)
            ) do
        dist = Zipf.new(s: s, n: n)

        assert Zipf.cdf(dist, 0) == 0.0
      end
    end

    property "mode is always 1" do
      check all(
              s <- float(min: 1.5, max: 4.0),
              n <- integer(10..100)
            ) do
        dist = Zipf.new(s: s, n: n)

        assert Zipf.mode(dist) == 1
      end
    end

    property "mean is greater than mode (right-skewed)" do
      check all(
              s <- float(min: 2.5, max: 4.0),
              n <- integer(20..100)
            ) do
        dist = Zipf.new(s: s, n: n)
        mean = Zipf.mean(dist)

        assert mean > 1.0
      end
    end

    property "variance is non-negative" do
      check all(
              s <- float(min: 3.5, max: 5.0),
              n <- integer(10..50)
            ) do
        dist = Zipf.new(s: s, n: n)
        var = Zipf.variance(dist)

        assert var >= 0 or var == :infinity
      end
    end

    property "support returns correct bounds" do
      check all(
              s <- float(min: 1.5, max: 4.0),
              n <- integer(10..100)
            ) do
        dist = Zipf.new(s: s, n: n)
        {min_k, max_k} = Zipf.support(dist)

        assert min_k == 1
        assert max_k == n
      end
    end

    property "support is infinite when n is nil" do
      check all(s <- float(min: 1.5, max: 4.0)) do
        dist = Zipf.new(s: s)
        {min_k, max_k} = Zipf.support(dist)

        assert min_k == 1
        assert max_k == :infinity
      end
    end

    property "entropy is non-negative" do
      check all(
              s <- float(min: 1.5, max: 4.0),
              n <- integer(10..50)
            ) do
        dist = Zipf.new(s: s, n: n)
        entropy = Zipf.entropy(dist)

        assert entropy >= 0.0
      end
    end

    property "sample_n returns n valid samples (#2)" do
      check all(
              s <- float(min: 2.0, max: 4.0),
              n <- integer(10..50),
              num_samples <- integer(10..30)
            ) do
        dist = Zipf.new(s: s, n: n)
        samples = Zipf.sample_n(dist, num_samples)

        assert length(samples) == num_samples
        assert Enum.all?(samples, &(&1 >= 1 and &1 <= n))
      end
    end
  end

  # =============================================================================
  # Hypergeometric Distribution Properties
  # =============================================================================

  describe "Hypergeometric distribution properties" do
    property "samples are in valid range [max(0, n+K-N), min(K, n)]" do
      check all(
              pop_size <- integer(20..100),
              success_ratio <- float(min: 0.1, max: 0.9),
              draw_ratio <- float(min: 0.1, max: 0.5)
            ) do
        success_states = round(pop_size * success_ratio)
        draws = round(pop_size * draw_ratio)

        dist =
          Hypergeometric.new(
            population_size: pop_size,
            success_states: success_states,
            draws: draws
          )

        sample = Hypergeometric.sample(dist)
        {min_k, max_k} = Hypergeometric.support(dist)

        assert sample >= min_k and sample <= max_k
      end
    end

    property "samples are non-negative integers" do
      check all(
              pop_size <- integer(20..100),
              success_ratio <- float(min: 0.1, max: 0.9),
              draw_ratio <- float(min: 0.1, max: 0.5)
            ) do
        success_states = round(pop_size * success_ratio)
        draws = round(pop_size * draw_ratio)

        dist =
          Hypergeometric.new(
            population_size: pop_size,
            success_states: success_states,
            draws: draws
          )

        sample = Hypergeometric.sample(dist)

        assert is_integer(sample) and sample >= 0
      end
    end

    property "samples do not exceed draws" do
      check all(
              pop_size <- integer(20..100),
              success_ratio <- float(min: 0.1, max: 0.9),
              draw_ratio <- float(min: 0.1, max: 0.5)
            ) do
        success_states = round(pop_size * success_ratio)
        draws = round(pop_size * draw_ratio)

        dist =
          Hypergeometric.new(
            population_size: pop_size,
            success_states: success_states,
            draws: draws
          )

        sample = Hypergeometric.sample(dist)

        assert sample <= draws
      end
    end

    property "samples do not exceed success states" do
      check all(
              pop_size <- integer(20..100),
              success_ratio <- float(min: 0.1, max: 0.9),
              draw_ratio <- float(min: 0.1, max: 0.5)
            ) do
        success_states = round(pop_size * success_ratio)
        draws = round(pop_size * draw_ratio)

        dist =
          Hypergeometric.new(
            population_size: pop_size,
            success_states: success_states,
            draws: draws
          )

        sample = Hypergeometric.sample(dist)

        assert sample <= success_states
      end
    end

    property "PMF is non-negative for valid k (#2)" do
      check all(
              pop_size <- integer(20..50),
              success_ratio <- float(min: 0.2, max: 0.8),
              draw_ratio <- float(min: 0.1, max: 0.4)
            ) do
        success_states = round(pop_size * success_ratio)
        draws = round(pop_size * draw_ratio)

        dist =
          Hypergeometric.new(
            population_size: pop_size,
            success_states: success_states,
            draws: draws
          )

        {min_k, max_k} = Hypergeometric.support(dist)

        for k <- min_k..max_k do
          pmf_val = Hypergeometric.pmf(dist, k)
          assert pmf_val >= 0.0
        end
      end
    end

    property "PMF sums to 1 over valid support" do
      check all(
              pop_size <- integer(20..50),
              success_ratio <- float(min: 0.2, max: 0.8),
              draw_ratio <- float(min: 0.1, max: 0.4)
            ) do
        success_states = round(pop_size * success_ratio)
        draws = round(pop_size * draw_ratio)

        dist =
          Hypergeometric.new(
            population_size: pop_size,
            success_states: success_states,
            draws: draws
          )

        {min_k, max_k} = Hypergeometric.support(dist)
        total_pmf = Enum.sum(for k <- min_k..max_k, do: Hypergeometric.pmf(dist, k))

        assert_in_delta total_pmf, 1.0, 0.0001
      end
    end

    property "PMF is zero outside valid support" do
      check all(
              pop_size <- integer(20..50),
              success_ratio <- float(min: 0.2, max: 0.8),
              draw_ratio <- float(min: 0.1, max: 0.4)
            ) do
        success_states = round(pop_size * success_ratio)
        draws = round(pop_size * draw_ratio)

        dist =
          Hypergeometric.new(
            population_size: pop_size,
            success_states: success_states,
            draws: draws
          )

        {min_k, max_k} = Hypergeometric.support(dist)

        if min_k > 0 do
          assert Hypergeometric.pmf(dist, min_k - 1) == 0.0
        end

        assert Hypergeometric.pmf(dist, max_k + 1) == 0.0
      end
    end

    property "mean equals n * K / N" do
      check all(
              pop_size <- integer(20..100),
              success_ratio <- float(min: 0.1, max: 0.9),
              draw_ratio <- float(min: 0.1, max: 0.5)
            ) do
        success_states = round(pop_size * success_ratio)
        draws = round(pop_size * draw_ratio)

        dist =
          Hypergeometric.new(
            population_size: pop_size,
            success_states: success_states,
            draws: draws
          )

        expected_mean = draws * success_states / pop_size

        assert_in_delta Hypergeometric.mean(dist), expected_mean, 0.0001
      end
    end

    property "mean is bounded by [0, min(K, n)]" do
      check all(
              pop_size <- integer(20..100),
              success_ratio <- float(min: 0.1, max: 0.9),
              draw_ratio <- float(min: 0.1, max: 0.5)
            ) do
        success_states = round(pop_size * success_ratio)
        draws = round(pop_size * draw_ratio)

        dist =
          Hypergeometric.new(
            population_size: pop_size,
            success_states: success_states,
            draws: draws
          )

        mean = Hypergeometric.mean(dist)
        max_possible = min(success_states, draws)

        assert mean >= 0.0 and mean <= max_possible
      end
    end

    property "variance is non-negative (#2)" do
      check all(
              pop_size <- integer(20..100),
              success_ratio <- float(min: 0.1, max: 0.9),
              draw_ratio <- float(min: 0.1, max: 0.5)
            ) do
        success_states = round(pop_size * success_ratio)
        draws = round(pop_size * draw_ratio)

        dist =
          Hypergeometric.new(
            population_size: pop_size,
            success_states: success_states,
            draws: draws
          )

        assert Hypergeometric.variance(dist) >= 0.0
      end
    end

    property "variance is less than corresponding binomial variance" do
      # Hypergeometric has finite population correction factor
      check all(
              pop_size <- integer(30..100),
              success_ratio <- float(min: 0.2, max: 0.8),
              draw_ratio <- float(min: 0.1, max: 0.3)
            ) do
        success_states = round(pop_size * success_ratio)
        draws = round(pop_size * draw_ratio)
        p = success_states / pop_size

        dist =
          Hypergeometric.new(
            population_size: pop_size,
            success_states: success_states,
            draws: draws
          )

        hyper_var = Hypergeometric.variance(dist)
        # Binomial variance = n * p * (1-p)
        binom_var = draws * p * (1 - p)

        # Hypergeometric variance <= Binomial variance due to finite population
        assert hyper_var <= binom_var + 0.0001
      end
    end

    property "CDF is monotonically increasing (#2)" do
      check all(
              pop_size <- integer(20..50),
              success_ratio <- float(min: 0.2, max: 0.8),
              draw_ratio <- float(min: 0.1, max: 0.4)
            ) do
        success_states = round(pop_size * success_ratio)
        draws = round(pop_size * draw_ratio)

        dist =
          Hypergeometric.new(
            population_size: pop_size,
            success_states: success_states,
            draws: draws
          )

        {min_k, max_k} = Hypergeometric.support(dist)
        cdfs = for k <- min_k..max_k, do: Hypergeometric.cdf(dist, k)
        pairs = Enum.chunk_every(cdfs, 2, 1, :discard)

        Enum.each(pairs, fn [cdf1, cdf2] ->
          assert cdf2 >= cdf1 - 0.0001
        end)
      end
    end

    property "CDF at max_k equals 1" do
      check all(
              pop_size <- integer(20..50),
              success_ratio <- float(min: 0.2, max: 0.8),
              draw_ratio <- float(min: 0.1, max: 0.4)
            ) do
        success_states = round(pop_size * success_ratio)
        draws = round(pop_size * draw_ratio)

        dist =
          Hypergeometric.new(
            population_size: pop_size,
            success_states: success_states,
            draws: draws
          )

        {_min_k, max_k} = Hypergeometric.support(dist)

        assert_in_delta Hypergeometric.cdf(dist, max_k), 1.0, 0.0001
      end
    end

    property "mode is in valid support" do
      check all(
              pop_size <- integer(20..100),
              success_ratio <- float(min: 0.1, max: 0.9),
              draw_ratio <- float(min: 0.1, max: 0.5)
            ) do
        success_states = round(pop_size * success_ratio)
        draws = round(pop_size * draw_ratio)

        dist =
          Hypergeometric.new(
            population_size: pop_size,
            success_states: success_states,
            draws: draws
          )

        mode = Hypergeometric.mode(dist)
        {min_k, max_k} = Hypergeometric.support(dist)

        assert mode >= min_k and mode <= max_k
      end
    end

    property "sample_n returns n valid samples (#3)" do
      check all(
              pop_size <- integer(30..60),
              success_ratio <- float(min: 0.2, max: 0.8),
              draw_ratio <- float(min: 0.1, max: 0.4),
              num_samples <- integer(10..30)
            ) do
        success_states = round(pop_size * success_ratio)
        draws = round(pop_size * draw_ratio)

        dist =
          Hypergeometric.new(
            population_size: pop_size,
            success_states: success_states,
            draws: draws
          )

        samples = Hypergeometric.sample_n(dist, num_samples)
        {min_k, max_k} = Hypergeometric.support(dist)

        assert length(samples) == num_samples
        assert Enum.all?(samples, &(&1 >= min_k and &1 <= max_k))
      end
    end
  end

  # =============================================================================
  # Cross-Distribution Invariants
  # =============================================================================

  describe "cross-distribution invariants" do
    property "Dirichlet with k=2 relates to Beta distribution" do
      check all(
              alpha1 <- float(min: 0.5, max: 5.0),
              alpha2 <- float(min: 0.5, max: 5.0)
            ) do
        dist = Dirichlet.new(alpha: [alpha1, alpha2])
        sample = Dirichlet.sample(dist)

        # First component should be like Beta(alpha1, alpha2)
        assert hd(sample) >= 0 and hd(sample) <= 1
        # Components must sum to 1
        assert_in_delta hd(sample) + Enum.at(sample, 1), 1.0, 1.0e-10
      end
    end

    property "Multinomial with k=2 relates to Binomial distribution" do
      check all(
              n <- integer(5..50),
              p <- float(min: 0.1, max: 0.9)
            ) do
        dist = Multinomial.new(trials: n, probabilities: [p, 1 - p])
        sample = Multinomial.sample(dist)

        # First component should be like Binomial(n, p)
        x1 = hd(sample)
        assert x1 >= 0 and x1 <= n
        # Components must sum to n
        assert hd(sample) + Enum.at(sample, 1) == n
      end
    end

    property "all distributions have consistent sample_n behavior" do
      check all(n <- integer(10..30)) do
        # Test sample_n returns correct count for all distributions
        multi_dist = Multinomial.new(trials: 10, probabilities: [0.5, 0.5])
        dir_dist = Dirichlet.new(alpha: [1.0, 1.0])
        vm_dist = VonMises.new(mu: 0.0, kappa: 1.0)
        zipf_dist = Zipf.new(s: 2.0, n: 20)
        hyper_dist = Hypergeometric.new(population_size: 50, success_states: 10, draws: 5)

        assert length(Multinomial.sample_n(multi_dist, n)) == n
        assert length(Dirichlet.sample_n(dir_dist, n)) == n
        assert length(VonMises.sample_n(vm_dist, n)) == n
        assert length(Zipf.sample_n(zipf_dist, n)) == n
        assert length(Hypergeometric.sample_n(hyper_dist, n)) == n
      end
    end
  end
end
