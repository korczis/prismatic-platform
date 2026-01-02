defmodule PrismaticCore.MonteCarlo.Benchmark.Behaviour do
  @moduledoc """
  Benchmark behavior protocol for consistent performance testing.

  Defines a standard interface for implementing benchmarks across
  different Monte Carlo components, ensuring consistent testing
  patterns and reproducible results.

  ## Implementing the Behaviour

  ```elixir
  defmodule MyCustomBenchmark do
    @behaviour PrismaticCore.MonteCarlo.Benchmark.Behaviour

    @impl true
    def benchmark_name, do: "my_custom_benchmark"

    @impl true
    def benchmark_category, do: :custom

    @impl true
    def setup(opts) do
      # Prepare benchmark data
      {:ok, %{data: generate_data(opts)}}
    end

    @impl true
    def run(context) do
      # Execute benchmark operation
      process_data(context.data)
    end

    @impl true
    def teardown(context) do
      # Cleanup resources
      :ok
    end

    @impl true
    def performance_budget do
      %{
        max_average_us: 1000,
        max_memory_kb: 100,
        min_ips: 10_000
      }
    end
  end
  ```

  ## Auto-Discovery

  All modules implementing this behaviour are automatically discovered
  and included in benchmark runs:

  ```elixir
  # Discover all benchmark implementations
  benchmarks = PrismaticCore.MonteCarlo.Benchmark.Behaviour.discover()

  # Run all discovered benchmarks
  results = Enum.map(benchmarks, &run_benchmark/1)
  ```
  """

  @doc """
  Returns the benchmark name for identification and reporting.
  """
  @callback benchmark_name() :: String.t()

  @doc """
  Returns the benchmark category for grouping.

  Categories: :distribution, :statistical, :simulation, :memory, :throughput, :custom
  """
  @callback benchmark_category() :: atom()

  @doc """
  Sets up the benchmark context.

  Called once before benchmark execution. Returns context map
  that will be passed to run/1 and teardown/1.

  ## Options

  - `:warmup` - Warmup time
  - `:iterations` - Number of iterations for setup data
  - Any custom options
  """
  @callback setup(opts :: keyword()) :: {:ok, map()} | {:error, term()}

  @doc """
  Executes the benchmark operation.

  This function is called repeatedly during benchmarking.
  Should return the result of the operation being benchmarked.
  """
  @callback run(context :: map()) :: term()

  @doc """
  Cleans up resources after benchmarking.

  Called once after all benchmark iterations complete.
  """
  @callback teardown(context :: map()) :: :ok | {:error, term()}

  @doc """
  Returns the performance budget for regression detection.

  Budget fields:
  - `:max_average_us` - Maximum average execution time in microseconds
  - `:max_memory_kb` - Maximum memory usage in kilobytes
  - `:min_ips` - Minimum iterations per second
  - `:max_percentile_99_us` - Maximum 99th percentile latency
  """
  @callback performance_budget() :: map()

  @doc """
  Optional: Returns benchmark variants for parameterized testing.

  Default implementation returns single variant.
  Override for testing multiple configurations.

  ```elixir
  @impl true
  def variants do
    [
      %{name: "small", iterations: 100},
      %{name: "medium", iterations: 1000},
      %{name: "large", iterations: 10000}
    ]
  end
  ```
  """
  @callback variants() :: [map()]

  @optional_callbacks [variants: 0]

  # ===========================================================================
  # Discovery and Execution
  # ===========================================================================

  @doc """
  Discovers all modules implementing the benchmark behaviour.

  Searches loaded modules for those implementing
  `PrismaticCore.MonteCarlo.Benchmark.Behaviour`.
  """
  @spec discover() :: [module()]
  def discover do
    # Get all loaded modules
    :code.all_loaded()
    |> Enum.map(&elem(&1, 0))
    |> Enum.filter(&implements_behaviour?/1)
  end

  @doc """
  Discovers benchmarks by category.
  """
  @spec discover(atom()) :: [module()]
  @doc """
  Executes discover.

    iex> PrismaticCore.MonteCarlo.Benchmark.Behaviour.discover(arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.Behaviour.discover(arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.Behaviour.discover(arg_3)
    result
  """
  def discover(category) do
    discover()
    |> Enum.filter(fn mod -> mod.benchmark_category() == category end)
  end

  @doc """
  Runs a single benchmark module.

  Returns standardized benchmark results including timing,
  memory, and performance budget validation.
  """
  @spec run_benchmark(module(), keyword()) :: {:ok, map()} | {:error, term()}
  @doc """
  Runs benchmark given benchmark module.

    iex> PrismaticCore.MonteCarlo.Benchmark.Behaviour.run_benchmark(arg_1, arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.Behaviour.run_benchmark(arg_2, arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.Behaviour.run_benchmark(arg_3, arg_3)
    result
  """
  def run_benchmark(benchmark_module, opts \\ []) do
    name = benchmark_module.benchmark_name()
    category = benchmark_module.benchmark_category()
    budget = benchmark_module.performance_budget()
    variants = get_variants(benchmark_module)

    results =
      Enum.map(variants, fn variant ->
        run_benchmark_variant(benchmark_module, variant, opts)
      end)

    {:ok,
     %{
       name: name,
       category: category,
       variants: results,
       budget: budget,
       budget_violations: check_budget_violations(results, budget)
     }}
  rescue
    e -> {:error, {benchmark_module, Exception.message(e)}}
  end

  @doc """
  Runs all discovered benchmarks.
  """
  @spec run_all(keyword()) :: {:ok, [map()]} | {:error, term()}
  @doc """
  Runs all.

    iex> PrismaticCore.MonteCarlo.Benchmark.Behaviour.run_all(arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.Behaviour.run_all(arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.Behaviour.run_all(arg_3)
    result
  """
  def run_all(opts \\ []) do
    benchmarks = discover()

    results =
      Enum.map(benchmarks, fn mod ->
        case run_benchmark(mod, opts) do
          {:ok, result} -> result
          {:error, reason} -> %{name: mod, error: reason}
        end
      end)

    {:ok, results}
  end

  # ===========================================================================
  # Private Helpers
  # ===========================================================================

  defp implements_behaviour?(module) do
    behaviours = module.__info__(:attributes)[:behaviour] || []
    __MODULE__ in behaviours
  rescue
    _ -> false
  end

  defp get_variants(module) do
    if function_exported?(module, :variants, 0) do
      module.variants()
    else
      [%{name: "default"}]
    end
  end

  defp run_benchmark_variant(module, variant, opts) do
    # Setup
    setup_opts = Keyword.merge(opts, Map.to_list(variant))
    {:ok, context} = module.setup(setup_opts)

    context = Map.put(context, :variant, variant)

    # Run with timing
    {run_time, _result} =
      :timer.tc(fn ->
        iterations = Keyword.get(opts, :iterations, 1000)

        for _ <- 1..iterations do
          module.run(context)
        end
      end)

    # Memory measurement
    memory_before = :erlang.memory(:total)
    _result = module.run(context)
    memory_after = :erlang.memory(:total)
    memory_used = memory_after - memory_before

    # Teardown
    module.teardown(context)

    iterations = Keyword.get(opts, :iterations, 1000)
    average_us = run_time / iterations

    %{
      variant: variant.name,
      average_us: average_us,
      total_time_us: run_time,
      iterations: iterations,
      ips: 1_000_000 / average_us,
      memory_bytes: max(0, memory_used),
      memory_kb: max(0, memory_used) / 1024
    }
  end

  defp check_budget_violations(results, budget) do
    Enum.flat_map(results, fn result ->
      violations = []

      violations =
        if Map.get(budget, :max_average_us) && result.average_us > Map.get(budget, :max_average_us) do
          [
            %{
              type: :average_time,
              actual: result.average_us,
              budget: Map.get(budget, :max_average_us),
              variant: result.variant
            }
            | violations
          ]
        else
          violations
        end

      violations =
        if Map.get(budget, :max_memory_kb) && result.memory_kb > Map.get(budget, :max_memory_kb) do
          [
            %{
              type: :memory,
              actual: result.memory_kb,
              budget: Map.get(budget, :max_memory_kb),
              variant: result.variant
            }
            | violations
          ]
        else
          violations
        end

      violations =
        if Map.get(budget, :min_ips) && result.ips < Map.get(budget, :min_ips) do
          [
            %{
              type: :throughput,
              actual: result.ips,
              budget: Map.get(budget, :min_ips),
              variant: result.variant
            }
            | violations
          ]
        else
          violations
        end

      violations
    end)
  end
end
