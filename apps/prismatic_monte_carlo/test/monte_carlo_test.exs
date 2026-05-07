defmodule PrismaticMonteCarloTest do
  @moduledoc """
  Comprehensive tests for Prismatic Monte Carlo simulation engine.

  Tests cover:
  - Distribution sampling
  - Sequential and parallel simulation
  - Statistical analysis
  - Convergence detection
  - Sensitivity analysis
  - Risk metrics (VaR, CVaR)
  """
  use ExUnit.Case, async: true

  alias PrismaticMonteCarlo, as: MonteCarlo

  # ===========================================================================
  # Distribution Sampling Tests
  # ===========================================================================

  describe "sample/2 - uniform distribution" do
    test "samples within specified range" do
      samples = for _ <- 1..1000, do: MonteCarlo.sample(:uniform, min: 0, max: 10)

      assert Enum.all?(samples, &(&1 >= 0 and &1 <= 10))
    end

    test "uses default range [0, 1]" do
      samples = for _ <- 1..1000, do: MonteCarlo.sample(:uniform)

      assert Enum.all?(samples, &(&1 >= 0 and &1 <= 1))
    end

    test "approximates uniform distribution" do
      samples = for _ <- 1..10_000, do: MonteCarlo.sample(:uniform, min: 0, max: 100)
      mean = Enum.sum(samples) / length(samples)

      # Mean should be close to 50
      assert abs(mean - 50) < 2
    end
  end

  describe "sample/2 - normal distribution" do
    test "generates values around mean" do
      samples = for _ <- 1..10_000, do: MonteCarlo.sample(:normal, mean: 100, std: 15)
      mean = Enum.sum(samples) / length(samples)

      # Mean should be close to 100
      assert abs(mean - 100) < 1
    end

    test "respects standard deviation" do
      samples = for _ <- 1..10_000, do: MonteCarlo.sample(:normal, mean: 0, std: 1)
      variance = compute_variance(samples)
      std_dev = :math.sqrt(variance)

      # Std dev should be close to 1
      assert abs(std_dev - 1) < 0.1
    end

    test "uses default mean=0, std=1" do
      samples = for _ <- 1..10_000, do: MonteCarlo.sample(:normal)
      mean = Enum.sum(samples) / length(samples)

      assert abs(mean) < 0.1
    end
  end

  describe "sample/2 - beta distribution" do
    test "samples in [0, 1] range" do
      samples = for _ <- 1..1000, do: MonteCarlo.sample(:beta, alpha: 2, beta: 5)

      assert Enum.all?(samples, &(&1 >= 0 and &1 <= 1))
    end

    test "alpha=beta=1 approximates uniform" do
      samples = for _ <- 1..10_000, do: MonteCarlo.sample(:beta, alpha: 1, beta: 1)
      mean = Enum.sum(samples) / length(samples)

      assert abs(mean - 0.5) < 0.05
    end

    test "alpha > beta skews toward 1" do
      samples = for _ <- 1..10_000, do: MonteCarlo.sample(:beta, alpha: 5, beta: 2)
      mean = Enum.sum(samples) / length(samples)

      # Mean should be > 0.5
      assert mean > 0.6
    end
  end

  describe "sample/2 - exponential distribution" do
    test "generates non-negative values" do
      samples = for _ <- 1..1000, do: MonteCarlo.sample(:exponential, lambda: 1)

      assert Enum.all?(samples, &(&1 >= 0))
    end

    test "mean approximates 1/lambda" do
      lambda = 2.0
      samples = for _ <- 1..10_000, do: MonteCarlo.sample(:exponential, lambda: lambda)
      mean = Enum.sum(samples) / length(samples)

      # Mean should be close to 1/lambda = 0.5
      assert abs(mean - 0.5) < 0.05
    end
  end

  describe "sample/2 - poisson distribution" do
    test "generates non-negative integers" do
      samples = for _ <- 1..1000, do: MonteCarlo.sample(:poisson, lambda: 5)

      assert Enum.all?(samples, &(&1 >= 0))
    end

    test "mean approximates lambda" do
      lambda = 10
      samples = for _ <- 1..10_000, do: MonteCarlo.sample(:poisson, lambda: lambda)
      mean = Enum.sum(samples) / length(samples)

      assert abs(mean - lambda) < 0.5
    end
  end

  describe "sample/2 - bernoulli distribution" do
    test "generates 0 or 1" do
      samples = for _ <- 1..1000, do: MonteCarlo.sample(:bernoulli, p: 0.5)

      assert Enum.all?(samples, &(&1 == 0.0 or &1 == 1.0))
    end

    test "proportion approximates p" do
      p = 0.7
      samples = for _ <- 1..10_000, do: MonteCarlo.sample(:bernoulli, p: p)
      proportion = Enum.sum(samples) / length(samples)

      assert abs(proportion - p) < 0.02
    end
  end

  describe "sample/2 - custom distribution" do
    test "uses custom sampler function" do
      custom_sampler = fn opts ->
        # Always return the 'value' option
        Keyword.get(opts, :value, 42)
      end

      result = MonteCarlo.sample({:custom, custom_sampler}, value: 123)

      assert result == 123
    end
  end

  describe "sample_n/3" do
    test "returns specified number of samples" do
      samples = MonteCarlo.sample_n(:uniform, 100)

      assert length(samples) == 100
    end

    test "passes options to sampler" do
      samples = MonteCarlo.sample_n(:normal, 100, mean: 500, std: 10)
      mean = Enum.sum(samples) / length(samples)

      assert abs(mean - 500) < 10
    end
  end

  # ===========================================================================
  # Simulation Tests
  # ===========================================================================

  describe "simulate/3" do
    test "runs specified number of iterations" do
      simulation_fn = fn i, _params -> i end

      {:ok, result} = MonteCarlo.simulate(simulation_fn, %{}, iterations: 100)

      assert result.iterations == 100
      assert length(result.samples) == 100
    end

    test "passes params to simulation function" do
      simulation_fn = fn _i, params -> params.multiplier * 10 end

      {:ok, result} =
        MonteCarlo.simulate(
          simulation_fn,
          %{multiplier: 5},
          iterations: 10
        )

      assert Enum.all?(result.samples, &(&1 == 50))
    end

    test "computes statistics" do
      simulation_fn = fn _i, _params -> MonteCarlo.sample(:normal, mean: 100, std: 10) end

      {:ok, result} = MonteCarlo.simulate(simulation_fn, %{}, iterations: 1000)

      assert is_float(result.statistics.mean)
      assert is_float(result.statistics.variance)
      assert is_float(result.statistics.std_dev)
      assert abs(result.statistics.mean - 100) < 2
    end

    test "tracks execution time" do
      simulation_fn = fn _i, _params ->
        :timer.sleep(1)
        1
      end

      {:ok, result} = MonteCarlo.simulate(simulation_fn, %{}, iterations: 10)

      assert result.execution_time_ms >= 10
    end

    test "uses seed for reproducibility" do
      simulation_fn = fn _i, _params -> MonteCarlo.sample(:uniform) end

      {:ok, result1} = MonteCarlo.simulate(simulation_fn, %{}, iterations: 100, seed: 12_345)
      {:ok, result2} = MonteCarlo.simulate(simulation_fn, %{}, iterations: 100, seed: 12_345)

      assert result1.samples == result2.samples
    end

    test "does not collect samples when collect_samples: false" do
      simulation_fn = fn _i, _params -> 1 end

      {:ok, result} =
        MonteCarlo.simulate(
          simulation_fn,
          %{},
          iterations: 100,
          collect_samples: false
        )

      assert result.samples == []
      assert result.iterations == 100
    end

    test "includes metadata" do
      simulation_fn = fn _i, _params -> 1 end

      {:ok, result} =
        MonteCarlo.simulate(
          simulation_fn,
          %{test: true},
          iterations: 10,
          seed: 999
        )

      assert result.metadata.seed == 999
      assert result.metadata.params.test == true
    end
  end

  describe "simulate/3 - parallel mode" do
    test "runs in parallel when parallel: true" do
      simulation_fn = fn _i, _params ->
        :timer.sleep(10)
        MonteCarlo.sample(:uniform)
      end

      # Sequential should be slower
      {seq_time, {:ok, _seq_result}} =
        :timer.tc(fn ->
          MonteCarlo.simulate(simulation_fn, %{}, iterations: 20, parallel: false)
        end)

      # Parallel should be faster (if multiple cores)
      {par_time, {:ok, _par_result}} =
        :timer.tc(fn ->
          MonteCarlo.simulate(simulation_fn, %{}, iterations: 20, parallel: true)
        end)

      # On multi-core, parallel should be faster
      if System.schedulers_online() > 1 do
        assert par_time < seq_time
      end
    end

    test "produces correct results in parallel" do
      simulation_fn = fn i, _params -> i end

      {:ok, result} =
        MonteCarlo.simulate(
          simulation_fn,
          %{},
          iterations: 100,
          parallel: true
        )

      assert length(result.samples) == 100
      assert Enum.sum(result.samples) == Enum.sum(1..100)
    end
  end

  describe "simulate_until_converged/3" do
    test "stops when converged" do
      # Constant function should converge immediately
      simulation_fn = fn _i, _params -> 100.0 end

      {:ok, result} =
        MonteCarlo.simulate_until_converged(
          simulation_fn,
          %{},
          convergence_threshold: 0.01,
          min_iterations: 100,
          max_iterations: 10_000,
          batch_size: 100
        )

      assert result.converged == true
      # Should converge quickly
      assert result.iterations <= 1000
    end

    test "respects max_iterations" do
      # Highly variable function won't converge easily
      simulation_fn = fn i, _params -> rem(i, 2) * 1000 end

      {:ok, result} =
        MonteCarlo.simulate_until_converged(
          simulation_fn,
          %{},
          # Very tight threshold
          convergence_threshold: 0.0001,
          min_iterations: 100,
          max_iterations: 500,
          batch_size: 100
        )

      assert result.iterations <= 500
    end

    test "respects min_iterations" do
      simulation_fn = fn _i, _params -> 1.0 end

      {:ok, result} =
        MonteCarlo.simulate_until_converged(
          simulation_fn,
          %{},
          min_iterations: 1000,
          max_iterations: 10_000,
          batch_size: 100
        )

      assert result.iterations >= 1000
    end
  end

  describe "simulate_ensemble/4" do
    test "runs multiple independent simulations" do
      simulation_fn = fn _i, _params -> MonteCarlo.sample(:uniform) end

      {:ok, results} =
        MonteCarlo.simulate_ensemble(
          simulation_fn,
          %{},
          5,
          iterations: 100
        )

      assert length(results) == 5

      # Each result should have different samples (different seeds)
      means = Enum.map(results, & &1.statistics.mean)
      assert length(Enum.uniq(means)) > 1
    end
  end

  # ===========================================================================
  # Statistics Tests
  # ===========================================================================

  describe "compute_statistics/1" do
    test "computes mean correctly" do
      samples = [1, 2, 3, 4, 5]
      stats = MonteCarlo.compute_statistics(samples)

      assert stats.mean == 3.0
    end

    test "computes variance correctly" do
      samples = [2, 4, 4, 4, 5, 5, 7, 9]
      stats = MonteCarlo.compute_statistics(samples)

      # Sample variance
      # Rounded
      expected_variance = 4.571429
      assert abs(stats.variance - expected_variance) < 0.01
    end

    test "computes min and max" do
      samples = [5, 1, 9, 3, 7]
      stats = MonteCarlo.compute_statistics(samples)

      assert stats.min == 1
      assert stats.max == 9
    end

    test "computes median" do
      samples = [1, 2, 3, 4, 5]
      stats = MonteCarlo.compute_statistics(samples)

      assert stats.median == 3.0
    end

    test "computes percentiles" do
      samples = Enum.to_list(1..100)
      stats = MonteCarlo.compute_statistics(samples)

      # Median
      assert stats.percentiles[50] == 50.5
      assert stats.percentiles[25] == 25.75
      assert stats.percentiles[75] == 75.25
    end

    test "computes confidence intervals" do
      samples = for _ <- 1..1000, do: MonteCarlo.sample(:normal, mean: 100, std: 10)
      stats = MonteCarlo.compute_statistics(samples)

      {ci_low, ci_high} = stats.confidence_interval_95

      # 95% CI should contain the true mean
      assert ci_low < 100
      assert ci_high > 100
    end

    test "handles empty list" do
      stats = MonteCarlo.compute_statistics([])

      assert stats.mean == 0.0
      assert stats.variance == 0.0
    end

    test "extracts numeric values from maps" do
      samples = [
        %{value: 10, other: "text"},
        %{value: 20, other: "text"},
        %{value: 30, other: "text"}
      ]

      stats = MonteCarlo.compute_statistics(samples)

      assert stats.mean == 20.0
    end
  end

  describe "histogram/2" do
    test "creates specified number of bins" do
      samples = for _ <- 1..1000, do: MonteCarlo.sample(:uniform, min: 0, max: 100)
      hist = MonteCarlo.histogram(samples, 10)

      assert length(hist) == 10
    end

    test "bins cover full range" do
      samples = [0, 25, 50, 75, 100]
      hist = MonteCarlo.histogram(samples, 4)

      assert hd(hist).lower == 0
      assert List.last(hist).upper == 100
    end

    test "frequencies sum to 1" do
      samples = for _ <- 1..1000, do: MonteCarlo.sample(:normal)
      hist = MonteCarlo.histogram(samples, 20)

      total_freq = Enum.sum(Enum.map(hist, & &1.frequency))
      assert abs(total_freq - 1.0) < 0.01
    end

    test "handles empty samples" do
      hist = MonteCarlo.histogram([], 10)
      assert hist == []
    end
  end

  describe "value_at_risk/2" do
    test "computes VaR at 95% confidence" do
      # Generate negative returns (losses)
      samples = for _ <- 1..10_000, do: MonteCarlo.sample(:normal, mean: -0.05, std: 0.1)
      var_95 = MonteCarlo.value_at_risk(samples, 0.95)

      # VaR should be a loss value in the tail
      assert var_95 < 0
    end

    test "higher confidence means more extreme VaR" do
      samples = for _ <- 1..10_000, do: MonteCarlo.sample(:normal, mean: 0, std: 1)
      var_95 = MonteCarlo.value_at_risk(samples, 0.95)
      var_99 = MonteCarlo.value_at_risk(samples, 0.99)

      # 99% VaR is more extreme
      assert var_99 < var_95
    end
  end

  describe "expected_shortfall/2" do
    test "CVaR is more extreme than VaR" do
      samples = for _ <- 1..10_000, do: MonteCarlo.sample(:normal, mean: 0, std: 1)
      var_95 = MonteCarlo.value_at_risk(samples, 0.95)
      es_95 = MonteCarlo.expected_shortfall(samples, 0.95)

      # ES is average of tail, so more extreme
      assert es_95 <= var_95
    end
  end

  describe "sensitivity_analysis/5" do
    test "varies parameter and captures results" do
      simulation_fn = fn _i, params ->
        params.base * params.multiplier + MonteCarlo.sample(:normal, mean: 0, std: 1)
      end

      base_params = %{base: 100, multiplier: 1.0}
      multiplier_values = [0.5, 1.0, 1.5, 2.0]

      {:ok, results} =
        MonteCarlo.sensitivity_analysis(
          simulation_fn,
          base_params,
          :multiplier,
          multiplier_values,
          iterations: 100
        )

      assert length(results) == 4

      # Higher multiplier should give higher mean
      means = Enum.map(results, & &1.result.statistics.mean)
      assert Enum.sort(means) == means
    end
  end

  # ===========================================================================
  # Utility Tests
  # ===========================================================================

  describe "set_seed/1" do
    test "makes sampling deterministic" do
      MonteCarlo.set_seed(42)
      samples1 = MonteCarlo.sample_n(:uniform, 10)

      MonteCarlo.set_seed(42)
      samples2 = MonteCarlo.sample_n(:uniform, 10)

      assert samples1 == samples2
    end
  end

  describe "generate_seed/0" do
    test "generates positive integer" do
      seed = MonteCarlo.generate_seed()

      assert is_integer(seed)
      assert seed > 0
    end

    test "generates different seeds" do
      seeds = for _ <- 1..10, do: MonteCarlo.generate_seed()

      assert length(Enum.uniq(seeds)) > 1
    end
  end

  # ===========================================================================
  # Integration Tests
  # ===========================================================================

  describe "full workflow" do
    test "investment portfolio simulation" do
      # Simulate portfolio returns
      simulation_fn = fn _i, params ->
        stock_return = MonteCarlo.sample(:normal, mean: 0.08, std: 0.20)
        bond_return = MonteCarlo.sample(:normal, mean: 0.04, std: 0.05)

        portfolio_return =
          params.stock_weight * stock_return +
            params.bond_weight * bond_return

        params.initial_value * (1 + portfolio_return)
      end

      params = %{
        initial_value: 100_000,
        stock_weight: 0.6,
        bond_weight: 0.4
      }

      {:ok, result} = MonteCarlo.simulate(simulation_fn, params, iterations: 10_000)

      # Expected return should be positive
      assert result.statistics.mean > params.initial_value

      # VaR calculation
      var_95 = MonteCarlo.value_at_risk(result.samples, 0.95)
      # Worst case is a loss
      assert var_95 < params.initial_value
    end

    test "risk assessment with multiple factors" do
      simulation_fn = fn _i, params ->
        market_risk = MonteCarlo.sample(:normal, mean: 0, std: params.market_vol)
        credit_risk = MonteCarlo.sample(:beta, alpha: 2, beta: 8)
        op_risk = MonteCarlo.sample(:exponential, lambda: 10)

        total_loss =
          abs(market_risk) * params.market_exposure +
            credit_risk * params.credit_exposure +
            op_risk * params.op_exposure

        total_loss
      end

      params = %{
        market_vol: 0.15,
        market_exposure: 1_000_000,
        credit_exposure: 500_000,
        op_exposure: 100_000
      }

      {:ok, result} = MonteCarlo.simulate(simulation_fn, params, iterations: 10_000)

      assert result.statistics.mean > 0
      assert result.statistics.percentiles[99] > result.statistics.percentiles[95]
    end
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  defp compute_variance(samples) do
    n = length(samples)
    mean = Enum.sum(samples) / n
    sum_sq = Enum.reduce(samples, 0, fn x, acc -> acc + (x - mean) * (x - mean) end)
    sum_sq / (n - 1)
  end
end
