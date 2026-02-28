defmodule PrismaticCore.MonteCarlo.TestBehaviour do
  @moduledoc """
  Behaviour protocol for consistent Monte Carlo testing patterns.

  Provides a standardized interface for implementing tests across all
  Monte Carlo modules, ensuring consistent coverage and quality.

  ## Usage

  ```elixir
  defmodule MyDistributionTest do
    use PrismaticCore.MonteCarlo.TestBehaviour

    @impl true
    def module_under_test, do: PrismaticCore.MonteCarlo

    @impl true
    def property_generators do
      %{
        distribution: :uniform,
        params: [min: -100, max: 100],
        bounds: {-100, 100}
      }
    end
  end
  ```

  ## Required Callbacks

  - `module_under_test/0` - Returns the module being tested
  - `property_generators/0` - Returns generators for property tests
  - `edge_cases/0` - Returns list of edge cases to test
  - `performance_thresholds/0` - Returns acceptable performance bounds
  """

  @doc "Returns the module being tested"
  @callback module_under_test() :: module()

  @doc "Returns property generators configuration"
  @callback property_generators() :: map()

  @doc "Returns list of edge cases to test"
  @callback edge_cases() :: [map()]

  @doc "Returns acceptable performance thresholds"
  @callback performance_thresholds() :: map()

  @doc "Returns fuzz testing configuration"
  @callback fuzz_config() :: map()

  @doc "Returns integration test scenarios"
  @callback integration_scenarios() :: [map()]

  @optional_callbacks [fuzz_config: 0, integration_scenarios: 0]

  @doc """
  Macro for using the TestBehaviour in test modules.

  Provides common test helpers and automatic test generation.
  """
  defmacro __using__(opts) do
    quote location: :keep do
      @behaviour PrismaticCore.MonteCarlo.TestBehaviour

      use ExUnit.Case, async: Keyword.get(unquote(opts), :async, true)
      use ExUnitProperties

      import PrismaticCore.MonteCarlo.TestBehaviour.Assertions
      import PrismaticCore.MonteCarlo.TestBehaviour.Helpers

      # Default implementations
      def fuzz_config, do: %{iterations: 1000, seed: nil}
      def integration_scenarios, do: []

      defoverridable [fuzz_config: 0, integration_scenarios: 0]
    end
  end

  defmodule Assertions do
    @moduledoc "Common test assertions for Monte Carlo testing"

    @doc "Asserts that a sample is within expected distribution bounds"
    defmacro assert_bounded(sample, {min, max}) do
      quote do
        sample_val = unquote(sample)
        min_val = unquote(min)
        max_val = unquote(max)
        assert sample_val >= min_val and sample_val <= max_val,
          "Sample #{sample_val} outside bounds [#{min_val}, #{max_val}]"
      end
    end

    @doc "Asserts that empirical mean is close to theoretical mean"
    defmacro assert_mean_convergence(samples, theoretical_mean, tolerance) do
      quote do
        samples_list = unquote(samples)
        expected = unquote(theoretical_mean)
        tol = unquote(tolerance)
        empirical = Enum.sum(samples_list) / length(samples_list)
        assert abs(empirical - expected) <= tol,
          "Empirical mean #{empirical} differs from theoretical #{expected} by more than #{tol}"
      end
    end

    @doc "Asserts that variance is non-negative"
    defmacro assert_valid_variance(stats) do
      quote do
        stats_map = unquote(stats)
        assert stats_map.variance >= 0, "Variance must be non-negative"
        assert stats_map.std_dev >= 0, "Standard deviation must be non-negative"
      end
    end

    @doc "Asserts that percentiles are monotonically increasing"
    defmacro assert_monotonic_percentiles(percentiles) do
      quote do
        p = unquote(percentiles)
        sorted_keys = p |> Map.keys() |> Enum.sort()
        values = Enum.map(sorted_keys, &Map.get(p, &1))

        Enum.chunk_every(values, 2, 1, :discard)
        |> Enum.all?(fn [a, b] -> a <= b end)
        |> assert("Percentiles must be monotonically increasing")
      end
    end

    @doc "Asserts statistical consistency"
    defmacro assert_statistical_consistency(stats) do
      quote do
        s = unquote(stats)
        assert s.min <= s.mean, "Min must be <= mean"
        assert s.mean <= s.max, "Mean must be <= max"
        assert s.min <= s.median, "Min must be <= median"
        assert s.median <= s.max, "Median must be <= max"
        assert_in_delta s.std_dev, :math.sqrt(s.variance), 0.0001
      end
    end

    @doc "Asserts confidence interval validity"
    defmacro assert_valid_ci(ci, mean) do
      quote do
        {low, high} = unquote(ci)
        m = unquote(mean)
        assert low <= m, "CI lower bound must be <= mean"
        assert m <= high, "CI upper bound must be >= mean"
        assert low < high, "CI bounds must be distinct (low < high)"
      end
    end

    @doc "Asserts performance within threshold"
    defmacro assert_performance(execution_time_ms, threshold_ms) do
      quote do
        time = unquote(execution_time_ms)
        threshold = unquote(threshold_ms)
        assert time <= threshold,
          "Execution time #{time}ms exceeded threshold #{threshold}ms"
      end
    end
  end

  defmodule Helpers do
    @moduledoc "Common test helper functions"

    @doc "Generates a deterministic seed from a test identifier"
    def test_seed(test_name) when is_binary(test_name) do
      :erlang.phash2(test_name, 1_000_000_000)
    end

    @doc "Creates a simulation function for testing"
    def create_test_sim_fn(distribution, params \\ []) do
      fn _iter, _sim_params ->
        PrismaticCore.MonteCarlo.sample(distribution, params)
      end
    end

    @doc "Measures execution time of a function"
    def measure_time(fun) do
      start = System.monotonic_time(:microsecond)
      result = fun.()
      elapsed = System.monotonic_time(:microsecond) - start
      {result, elapsed / 1000}  # Return time in milliseconds
    end

    @doc "Computes sample variance"
    def sample_variance(samples) when length(samples) < 2, do: 0.0
    def sample_variance(samples) do
      n = length(samples)
      mean = Enum.sum(samples) / n
      sum_sq = Enum.reduce(samples, 0, fn x, acc -> acc + (x - mean) * (x - mean) end)
      sum_sq / (n - 1)
    end

    @doc "Checks if distribution follows expected shape"
    def check_distribution_shape(samples, expected_shape) do
      stats = PrismaticCore.MonteCarlo.compute_statistics(samples)

      case expected_shape do
        :symmetric ->
          # Mean should be close to median
          abs(stats.mean - stats.median) / max(abs(stats.mean), 0.001) < 0.1

        :right_skewed ->
          stats.mean > stats.median

        :left_skewed ->
          stats.mean < stats.median

        :uniform ->
          # Approximately flat distribution
          stats.skewness |> abs() < 0.5

        _ ->
          true
      end
    end

    @doc "Validates that results are reproducible with same seed"
    def verify_reproducibility(fun, seed, iterations \\ 3) do
      results = for _ <- 1..iterations do
        :rand.seed(:exsplus, {seed, seed, seed})
        fun.()
      end

      # All results should be identical
      Enum.uniq(results) |> length() == 1
    end

    @doc "Computes empirical percentile"
    def empirical_percentile(samples, p) when p >= 0 and p <= 100 do
      sorted = Enum.sort(samples)
      n = length(sorted)
      k = (p / 100) * (n - 1)
      f = floor(k)
      c = ceil(k)

      if f == c do
        Enum.at(sorted, trunc(f))
      else
        lower = Enum.at(sorted, trunc(f))
        upper = Enum.at(sorted, min(trunc(c), n - 1))
        lower + (upper - lower) * (k - f)
      end
    end

    @doc "Generates edge case parameters for distribution"
    def edge_case_params(:uniform) do
      [
        [min: 0, max: 0],           # Degenerate case
        [min: -1.0e10, max: 1.0e10],    # Large range
        [min: 0.0, max: 1.0e-10],     # Tiny range
        [min: -100, max: -50]       # All negative
      ]
    end

    def edge_case_params(:normal) do
      [
        [mean: 0, std: 0.0001],     # Near-zero std
        [mean: 1.0e6, std: 1],        # Large mean
        [mean: -1.0e6, std: 1],       # Large negative mean
        [mean: 0, std: 1000]        # Large std
      ]
    end

    def edge_case_params(:beta) do
      [
        [alpha: 0.1, beta: 0.1],    # U-shaped
        [alpha: 1, beta: 1],        # Uniform
        [alpha: 10, beta: 10],      # Bell-shaped
        [alpha: 0.5, beta: 0.5],    # Arc-sine
        [alpha: 5, beta: 1]         # Right-skewed
      ]
    end

    def edge_case_params(:exponential) do
      [
        [lambda: 0.001],            # Very slow decay
        [lambda: 100],              # Very fast decay
        [lambda: 1]                 # Standard
      ]
    end

    def edge_case_params(:poisson) do
      [
        [lambda: 0.1],              # Very rare events
        [lambda: 1],                # Standard
        [lambda: 50],               # Frequent events (normal approx)
        [lambda: 0.001]             # Extremely rare
      ]
    end

    def edge_case_params(:bernoulli) do
      [
        [p: 0],                     # Always 0
        [p: 1],                     # Always 1
        [p: 0.5],                   # Fair coin
        [p: 0.001],                 # Very rare success
        [p: 0.999]                  # Almost certain success
      ]
    end

    def edge_case_params(_), do: []
  end
end
