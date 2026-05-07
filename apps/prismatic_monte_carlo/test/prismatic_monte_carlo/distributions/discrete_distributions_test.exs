defmodule PrismaticMonteCarlo.Distributions.DiscreteDistributionsTest do
  use ExUnit.Case, async: true

  alias PrismaticMonteCarlo.Distributions.{
    Bernoulli,
    Binomial,
    Geometric,
    NegativeBinomial,
    Poisson
  }

  doctest Bernoulli
  doctest Binomial
  doctest Poisson
  doctest Geometric
  doctest NegativeBinomial

  describe "Bernoulli distribution" do
    test "mean equals p" do
      dist = %Bernoulli{p: 0.7}
      assert Bernoulli.mean(dist) == 0.7
    end

    test "variance equals p(1-p)" do
      dist = %Bernoulli{p: 0.5}
      assert Bernoulli.variance(dist) == 0.25
    end

    test "pmf sums to 1" do
      dist = %Bernoulli{p: 0.3}
      assert_in_delta Bernoulli.pmf(dist, 0) + Bernoulli.pmf(dist, 1), 1.0, 1.0e-10
    end

    test "cdf at 0 equals 1-p" do
      dist = %Bernoulli{p: 0.4}
      assert Bernoulli.cdf(dist, 0) == 0.6
    end

    test "cdf at 1 equals 1" do
      dist = %Bernoulli{p: 0.4}
      assert Bernoulli.cdf(dist, 1) == 1.0
    end

    test "sampling produces only 0 or 1" do
      dist = %Bernoulli{p: 0.5}
      samples = Bernoulli.sample_n(dist, 100)
      assert Enum.all?(samples, &(&1 in [0, 1]))
    end

    test "validation passes for valid p" do
      assert Bernoulli.validate(%Bernoulli{p: 0.5}) == :ok
      assert Bernoulli.validate(%Bernoulli{p: 0.0}) == :ok
      assert Bernoulli.validate(%Bernoulli{p: 1.0}) == :ok
    end

    test "validation fails for invalid p" do
      assert {:error, _} = Bernoulli.validate(%Bernoulli{p: -0.1})
      assert {:error, _} = Bernoulli.validate(%Bernoulli{p: 1.5})
    end
  end

  describe "Binomial distribution" do
    test "mean equals n*p" do
      dist = %Binomial{n: 10, p: 0.5}
      assert Binomial.mean(dist) == 5.0
    end

    test "variance equals n*p*(1-p)" do
      dist = %Binomial{n: 10, p: 0.5}
      assert Binomial.variance(dist) == 2.5
    end

    test "pmf sums to 1" do
      dist = %Binomial{n: 5, p: 0.5}
      sum = Enum.sum(for k <- 0..5, do: Binomial.pmf(dist, k))
      assert_in_delta sum, 1.0, 1.0e-10
    end

    test "cdf at n equals 1" do
      dist = %Binomial{n: 10, p: 0.5}
      assert Binomial.cdf(dist, 10) == 1.0
    end

    test "sampling produces values in valid range" do
      dist = %Binomial{n: 10, p: 0.5}
      samples = Binomial.sample_n(dist, 100)
      assert Enum.all?(samples, &(&1 >= 0 and &1 <= 10))
    end

    test "validation passes for valid parameters" do
      assert Binomial.validate(%Binomial{n: 10, p: 0.5}) == :ok
      assert Binomial.validate(%Binomial{n: 0, p: 0.5}) == :ok
    end

    test "validation fails for invalid parameters" do
      assert {:error, _} = Binomial.validate(%Binomial{n: -1, p: 0.5})
      assert {:error, _} = Binomial.validate(%Binomial{n: 10, p: 1.5})
    end
  end

  describe "Poisson distribution" do
    test "mean equals lambda" do
      dist = %Poisson{lambda: 5.0}
      assert Poisson.mean(dist) == 5.0
    end

    test "variance equals lambda" do
      dist = %Poisson{lambda: 5.0}
      assert Poisson.variance(dist) == 5.0
    end

    test "pmf is positive for non-negative k" do
      dist = %Poisson{lambda: 3.0}

      for k <- 0..10 do
        assert Poisson.pmf(dist, k) >= 0
      end
    end

    test "sampling produces non-negative values" do
      dist = %Poisson{lambda: 5.0}
      samples = Poisson.sample_n(dist, 100)
      assert Enum.all?(samples, &(&1 >= 0))
    end

    test "validation passes for valid lambda" do
      assert Poisson.validate(%Poisson{lambda: 5.0}) == :ok
      assert Poisson.validate(%Poisson{lambda: 0.1}) == :ok
    end

    test "validation fails for invalid lambda" do
      assert {:error, _} = Poisson.validate(%Poisson{lambda: 0.0})
      assert {:error, _} = Poisson.validate(%Poisson{lambda: -1.0})
    end
  end

  describe "Geometric distribution" do
    test "mean equals (1-p)/p" do
      dist = %Geometric{p: 0.5}
      assert Geometric.mean(dist) == 1.0
    end

    test "variance equals (1-p)/p^2" do
      dist = %Geometric{p: 0.5}
      assert Geometric.variance(dist) == 2.0
    end

    test "pmf at 0 equals p" do
      dist = %Geometric{p: 0.3}
      assert Geometric.pmf(dist, 0) == 0.3
    end

    test "cdf is monotonically increasing" do
      dist = %Geometric{p: 0.5}
      cdfs = for k <- 0..10, do: Geometric.cdf(dist, k)
      assert cdfs == Enum.sort(cdfs)
    end

    test "sampling produces non-negative values" do
      dist = %Geometric{p: 0.5}
      samples = Geometric.sample_n(dist, 100)
      assert Enum.all?(samples, &(&1 >= 0))
    end

    test "validation passes for valid p" do
      assert Geometric.validate(%Geometric{p: 0.5}) == :ok
      assert Geometric.validate(%Geometric{p: 1.0}) == :ok
    end

    test "validation fails for invalid p" do
      assert {:error, _} = Geometric.validate(%Geometric{p: 0.0})
      assert {:error, _} = Geometric.validate(%Geometric{p: 1.5})
    end
  end

  describe "Negative Binomial distribution" do
    test "mean equals r*(1-p)/p" do
      dist = %NegativeBinomial{r: 5, p: 0.5}
      assert NegativeBinomial.mean(dist) == 5.0
    end

    test "variance equals r*(1-p)/p^2" do
      dist = %NegativeBinomial{r: 5, p: 0.5}
      assert NegativeBinomial.variance(dist) == 10.0
    end

    test "reduces to geometric when r=1" do
      neg_bin = %NegativeBinomial{r: 1, p: 0.5}
      geo = %Geometric{p: 0.5}

      assert NegativeBinomial.mean(neg_bin) == Geometric.mean(geo)
      assert NegativeBinomial.variance(neg_bin) == Geometric.variance(geo)
    end

    test "pmf is positive for non-negative k" do
      dist = %NegativeBinomial{r: 5, p: 0.5}

      for k <- 0..10 do
        assert NegativeBinomial.pmf(dist, k) >= 0
      end
    end

    test "sampling produces non-negative values" do
      dist = %NegativeBinomial{r: 5, p: 0.5}
      samples = NegativeBinomial.sample_n(dist, 100)
      assert Enum.all?(samples, &(&1 >= 0))
    end

    test "validation passes for valid parameters" do
      assert NegativeBinomial.validate(%NegativeBinomial{r: 5, p: 0.5}) == :ok
      assert NegativeBinomial.validate(%NegativeBinomial{r: 1, p: 1.0}) == :ok
    end

    test "validation fails for invalid parameters" do
      assert {:error, _} = NegativeBinomial.validate(%NegativeBinomial{r: 0, p: 0.5})
      assert {:error, _} = NegativeBinomial.validate(%NegativeBinomial{r: 5, p: 0.0})
    end
  end
end
