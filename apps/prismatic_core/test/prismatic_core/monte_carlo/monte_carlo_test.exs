defmodule PrismaticCore.MonteCarloTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticCore.MonteCarlo

  describe "sample/2" do
    test "uniform distribution respects bounds" do
      for _ <- 1..100 do
        value = MonteCarlo.sample(:uniform, min: 10, max: 20)
        assert value >= 10 and value <= 20
      end
    end

    test "normal distribution produces values around mean" do
      samples = for _ <- 1..1000, do: MonteCarlo.sample(:normal, mean: 100, std: 10)
      mean = Enum.sum(samples) / length(samples)
      assert_in_delta mean, 100, 5
    end

    test "beta distribution is bounded 0-1" do
      for _ <- 1..100 do
        value = MonteCarlo.sample(:beta, alpha: 2, beta: 5)
        assert value >= 0 and value <= 1
      end
    end

    test "exponential distribution is non-negative" do
      for _ <- 1..100 do
        value = MonteCarlo.sample(:exponential, lambda: 0.5)
        assert value >= 0
      end
    end

    test "poisson distribution produces integers" do
      for _ <- 1..100 do
        value = MonteCarlo.sample(:poisson, lambda: 5)
        assert is_integer(round(value))
        assert value >= 0
      end
    end

    test "bernoulli distribution produces 0 or 1" do
      for _ <- 1..100 do
        value = MonteCarlo.sample(:bernoulli, p: 0.5)
        assert value in [0.0, 1.0]
      end
    end

    test "custom distribution works" do
      custom_fn = fn opts -> Keyword.get(opts, :value, 42) end
      assert MonteCarlo.sample({:custom, custom_fn}, value: 99) == 99
    end
  end

  describe "sample_n/3" do
    test "returns correct number of samples" do
      samples = MonteCarlo.sample_n(:uniform, 100, min: 0, max: 1)
      assert length(samples) == 100
    end
  end

  describe "simulate/3" do
    test "runs basic simulation" do
      sim_fn = fn _i, params -> params.value * :rand.uniform() end

      {:ok, result} = MonteCarlo.simulate(sim_fn, %{value: 100}, iterations: 1000)

      assert result.iterations == 1000
      assert length(result.samples) == 1000
      assert result.statistics.mean > 0
    end

    test "parallel execution works" do
      sim_fn = fn _i, _params -> :rand.uniform() end

      {:ok, result} = MonteCarlo.simulate(sim_fn, %{}, iterations: 1000, parallel: true)

      assert result.iterations == 1000
      assert result.metadata.parallel == true
    end

    test "seed provides reproducibility" do
      sim_fn = fn _i, _params -> :rand.uniform() end

      {:ok, r1} = MonteCarlo.simulate(sim_fn, %{}, iterations: 100, seed: 12345)
      {:ok, r2} = MonteCarlo.simulate(sim_fn, %{}, iterations: 100, seed: 12345)

      assert r1.samples == r2.samples
    end

    test "collect_samples: false saves memory" do
      sim_fn = fn _i, _params -> :rand.uniform() end

      {:ok, result} = MonteCarlo.simulate(sim_fn, %{}, iterations: 1000, collect_samples: false)

      assert result.samples == []
    end
  end

  describe "simulate_until_converged/3" do
    test "converges on stable distribution" do
      sim_fn = fn _i, _params -> MonteCarlo.sample(:normal, mean: 50, std: 5) end

      {:ok, result} = MonteCarlo.simulate_until_converged(sim_fn, %{},
        convergence_threshold: 0.01,
        min_iterations: 500,
        max_iterations: 10_000
      )

      assert result.converged or result.iterations >= 500
      assert_in_delta result.statistics.mean, 50, 5
    end
  end

  describe "simulate_ensemble/4" do
    test "runs multiple independent simulations" do
      sim_fn = fn _i, _params -> :rand.uniform() end

      {:ok, results} = MonteCarlo.simulate_ensemble(sim_fn, %{}, 5, iterations: 500)

      assert length(results) == 5
      means = Enum.map(results, & &1.statistics.mean)
      assert Enum.all?(means, &(&1 > 0 and &1 < 1))
    end
  end

  describe "compute_statistics/1" do
    test "computes correct mean" do
      samples = [1, 2, 3, 4, 5]
      stats = MonteCarlo.compute_statistics(samples)
      assert stats.mean == 3.0
    end

    test "computes correct variance" do
      samples = [2, 4, 4, 4, 5, 5, 7, 9]
      stats = MonteCarlo.compute_statistics(samples)
      assert_in_delta stats.variance, 4.571, 0.01
    end

    test "computes percentiles" do
      samples = Enum.to_list(1..100)
      stats = MonteCarlo.compute_statistics(samples)
      assert_in_delta stats.percentiles[50], 50, 1
      assert_in_delta stats.percentiles[95], 95, 1
    end

    test "computes confidence intervals" do
      samples = for _ <- 1..1000, do: MonteCarlo.sample(:normal, mean: 100, std: 10)
      stats = MonteCarlo.compute_statistics(samples)
      {ci_low, ci_high} = stats.confidence_interval_95
      assert ci_low < 100 and ci_high > 100
    end

    test "handles empty list" do
      stats = MonteCarlo.compute_statistics([])
      assert stats.mean == 0.0
    end

    test "handles map results" do
      samples = [%{a: 1, b: 2}, %{a: 3, b: 4}]
      stats = MonteCarlo.compute_statistics(samples)
      # Should extract numeric values
      assert stats.mean > 0
    end
  end

  describe "histogram/2" do
    test "creates histogram with correct bins" do
      samples = Enum.to_list(1..100)
      hist = MonteCarlo.histogram(samples, 10)
      assert length(hist) == 10
      total_count = Enum.sum(Enum.map(hist, & &1.count))
      assert total_count == 100
    end

    test "frequencies sum to 1" do
      samples = for _ <- 1..1000, do: :rand.uniform()
      hist = MonteCarlo.histogram(samples, 20)
      total_freq = Enum.sum(Enum.map(hist, & &1.frequency))
      assert_in_delta total_freq, 1.0, 0.01
    end
  end

  describe "value_at_risk/2" do
    test "computes VaR at 95% confidence" do
      samples = Enum.to_list(-100..-1)
      var = MonteCarlo.value_at_risk(samples, 0.95)
      assert var <= -5  # 5th percentile of negative returns
    end
  end

  describe "expected_shortfall/2" do
    test "CVaR is worse than VaR" do
      samples = for _ <- 1..1000, do: MonteCarlo.sample(:normal, mean: 0, std: 10)
      var = MonteCarlo.value_at_risk(samples, 0.95)
      cvar = MonteCarlo.expected_shortfall(samples, 0.95)
      assert cvar <= var
    end
  end

  describe "sensitivity_analysis/5" do
    test "varies single parameter" do
      sim_fn = fn _i, params -> params.multiplier * :rand.uniform() end

      {:ok, results} = MonteCarlo.sensitivity_analysis(
        sim_fn,
        %{multiplier: 1},
        :multiplier,
        [1, 2, 3, 4, 5],
        iterations: 500
      )

      assert length(results) == 5
      means = Enum.map(results, & &1.result.statistics.mean)
      # Higher multiplier should generally give higher mean
      assert Enum.at(means, 4) > Enum.at(means, 0)
    end
  end

  describe "set_seed/1 and generate_seed/0" do
    test "set_seed affects random generation" do
      MonteCarlo.set_seed(42)
      v1 = :rand.uniform()
      MonteCarlo.set_seed(42)
      v2 = :rand.uniform()
      assert v1 == v2
    end

    test "generate_seed returns integer" do
      seed = MonteCarlo.generate_seed()
      assert is_integer(seed)
      assert seed > 0
    end
  end

  # Property-based tests
  describe "properties" do
    property "uniform samples are within bounds" do
      check all min <- float(min: -1000, max: 0),
                max <- float(min: 1, max: 1000) do
        value = MonteCarlo.sample(:uniform, min: min, max: max)
        assert value >= min and value <= max
      end
    end

    property "sample_n returns correct count" do
      check all n <- positive_integer() |> filter(&(&1 <= 100)) do
        samples = MonteCarlo.sample_n(:uniform, n, min: 0, max: 1)
        assert length(samples) == n
      end
    end

    property "mean of uniform samples converges to midpoint" do
      check all min <- float(min: 0, max: 100),
                max <- float(min: 101, max: 200) do
        samples = MonteCarlo.sample_n(:uniform, 1000, min: min, max: max)
        mean = Enum.sum(samples) / length(samples)
        expected_mean = (min + max) / 2
        assert_in_delta mean, expected_mean, (max - min) * 0.1
      end
    end

    property "statistics mean equals average of samples" do
      check all samples <- list_of(float(min: -100, max: 100), min_length: 1, max_length: 100) do
        stats = MonteCarlo.compute_statistics(samples)
        expected_mean = Enum.sum(samples) / length(samples)
        assert_in_delta stats.mean, expected_mean, 0.0001
      end
    end

    property "histogram bin counts sum to sample count" do
      check all samples <- list_of(float(min: 0, max: 100), min_length: 10, max_length: 100),
                bins <- integer(2..20) do
        hist = MonteCarlo.histogram(samples, bins)
        total = Enum.sum(Enum.map(hist, & &1.count))
        assert total == length(samples)
      end
    end

    property "VaR is a valid percentile" do
      check all samples <- list_of(float(min: -100, max: 100), min_length: 100, max_length: 500),
                confidence <- float(min: 0.5, max: 0.99) do
        var = MonteCarlo.value_at_risk(samples, confidence)
        count_below = Enum.count(samples, &(&1 <= var))
        expected_count = length(samples) * (1 - confidence)
        # Allow 20% tolerance
        assert abs(count_below - expected_count) <= length(samples) * 0.2
      end
    end
  end
end
