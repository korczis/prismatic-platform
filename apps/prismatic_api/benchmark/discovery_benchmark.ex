defmodule PrismaticApi.Benchmark.DiscoveryBenchmark do
  @moduledoc """
  Module discovery performance benchmarks for Prismatic API.

  Measures:
  - Full module scan time
  - Individual module scan time
  - Module filtering efficiency
  - Function filtering efficiency
  - Spec extraction time

  ## Usage

  ```elixir
  # Run all discovery benchmarks
  PrismaticApi.Benchmark.DiscoveryBenchmark.run()

  # Run specific benchmarks
  PrismaticApi.Benchmark.DiscoveryBenchmark.benchmark_full_scan()
  PrismaticApi.Benchmark.DiscoveryBenchmark.benchmark_module_filter()
  ```
  """

  require Logger

  alias PrismaticApi.Discovery.{FunctionFilter, ModuleFilter, Scanner}

  @default_opts [
    warmup: 2,
    time: 5,
    memory_time: 2
  ]

  @doc """
  Runs all discovery benchmarks.
  """
  @spec run(keyword()) :: :ok
  def run(opts \\ []) do
    opts = Keyword.merge(@default_opts, opts)

    Logger.info("Starting Discovery Benchmarks")

    # Ensure application is started
    ensure_started()

    benchmarks = %{
      "full_scan" => fn -> benchmark_full_scan() end,
      "discover_modules" => fn -> benchmark_discover_modules() end,
      "module_filter" => fn -> benchmark_module_filter() end,
      "function_filter" => fn -> benchmark_function_filter() end,
      "spec_extraction" => fn -> benchmark_spec_extraction() end,
      "param_parsing" => fn -> benchmark_param_parsing() end
    }

    result =
      if Code.ensure_loaded?(Benchee) and function_exported?(Benchee, :run, 2) do
        apply(Benchee, :run, [benchmarks, opts])
      else
        {:error, :benchee_not_available}
      end

    case result do
      {:error, :benchee_not_available} = error -> error
      _ -> :ok
    end
  end

  @doc """
  Benchmarks a complete module scan.
  """
  @spec benchmark_full_scan() :: [any()]
  def benchmark_full_scan do
    Scanner.scan_all()
  end

  @doc """
  Benchmarks module discovery (before scanning).
  """
  @spec benchmark_discover_modules() :: [module()]
  def benchmark_discover_modules do
    Scanner.discover_facade_modules()
  end

  @doc """
  Benchmarks the module filter.
  """
  @spec benchmark_module_filter() :: [module()]
  def benchmark_module_filter do
    modules = get_all_modules()

    Enum.filter(modules, fn mod ->
      ModuleFilter.allowed?(mod)
    end)
  end

  @doc """
  Benchmarks the function filter.
  """
  @spec benchmark_function_filter() :: boolean()
  def benchmark_function_filter do
    # Get a real module to test
    module = PrismaticStorage

    specs =
      case Code.Typespec.fetch_specs(module) do
        {:ok, specs} -> specs
        :error -> []
      end

    docs =
      case Code.fetch_docs(module) do
        {:docs_v1, _anno, _lang, _format, _moduledoc, _meta, docs} -> docs
        _ -> []
      end

    # Test function filtering
    Enum.all?(module.__info__(:functions), fn {fun, arity} ->
      FunctionFilter.should_expose?(fun, arity, specs, docs)
      true
    end)
  end

  @doc """
  Benchmarks spec extraction from a module.
  """
  @spec benchmark_spec_extraction() :: any()
  def benchmark_spec_extraction do
    module = PrismaticStorage
    Code.Typespec.fetch_specs(module)
  end

  @doc """
  Benchmarks parameter parsing from a spec AST.
  """
  @spec benchmark_param_parsing() :: [map()]
  def benchmark_param_parsing do
    # A typical function spec AST
    spec_ast =
      {:type, 0, :fun,
       [
         {:type, 0, :product,
          [
            {:type, 0, :binary, []},
            {:type, 0, :integer, []},
            {:type, 0, :list, [{:type, 0, :tuple, [{:type, 0, :atom, []}, {:type, 0, :any, []}]}]}
          ]},
         {:type, 0, :union,
          [
            {:type, 0, :tuple, [{:atom, 0, :ok}, {:type, 0, :map, :any}]},
            {:type, 0, :tuple, [{:atom, 0, :error}, {:type, 0, :atom, []}]}
          ]}
       ]}

    Scanner.parse_param_specs(spec_ast, "Sample function documentation")
  end

  @doc """
  Runs detailed scan analysis with timing for each phase.
  """
  @spec detailed_scan_analysis() :: map()
  def detailed_scan_analysis do
    ensure_started()

    # Phase 1: Module discovery
    {discovery_time, modules} =
      :timer.tc(fn ->
        Scanner.discover_facade_modules()
      end)

    # Phase 2: Individual module scans
    {scan_times, endpoints} =
      Enum.map_reduce(modules, [], fn mod, acc ->
        {time, results} = :timer.tc(fn -> Scanner.scan_module(mod) end)
        {{mod, time, length(results)}, acc ++ results}
      end)

    # Aggregate stats
    total_scan_time = Enum.sum(Enum.map(scan_times, fn {_, time, _} -> time end))

    slowest_modules =
      scan_times
      |> Enum.sort_by(fn {_, time, _} -> time end, :desc)
      |> Enum.take(5)
      |> Enum.map(fn {mod, time, count} ->
        %{module: mod, time_us: time, endpoint_count: count}
      end)

    %{
      summary: %{
        module_count: length(modules),
        endpoint_count: length(endpoints),
        discovery_time_us: discovery_time,
        total_scan_time_us: total_scan_time,
        avg_scan_time_us: if(modules == [], do: 0, else: div(total_scan_time, length(modules)))
      },
      slowest_modules: slowest_modules,
      endpoints_per_module:
        Enum.frequencies_by(scan_times, fn {_, _, count} ->
          cond do
            count == 0 -> "0"
            count < 5 -> "1-4"
            count < 10 -> "5-9"
            count < 20 -> "10-19"
            true -> "20+"
          end
        end)
    }
  end

  @doc """
  Measures incremental scan performance (single module rescan).
  """
  @spec benchmark_incremental_scan(module()) :: map()
  def benchmark_incremental_scan(module \\ PrismaticStorage) do
    ensure_started()

    iterations = 1000

    # Warmup
    for _ <- 1..100 do
      Scanner.scan_module(module)
    end

    # Measure
    results =
      for _ <- 1..iterations do
        {time, _} = :timer.tc(fn -> Scanner.scan_module(module) end)
        time
      end

    sorted = Enum.sort(results)
    count = length(sorted)

    %{
      module: module,
      iterations: iterations,
      avg_time_us: Enum.sum(results) / count,
      min_time_us: Enum.min(sorted),
      max_time_us: Enum.max(sorted),
      p50_us: Enum.at(sorted, div(count, 2)),
      p95_us: Enum.at(sorted, trunc(count * 0.95)),
      p99_us: Enum.at(sorted, trunc(count * 0.99))
    }
  end

  # Private functions

  defp get_all_modules do
    :code.all_loaded()
    |> Enum.map(fn {mod, _} -> mod end)
    |> Enum.filter(fn mod ->
      name = Atom.to_string(mod)
      String.starts_with?(name, "Elixir.Prismatic")
    end)
  end

  defp ensure_started do
    Application.ensure_all_started(:prismatic_api)
  rescue
    e in [RuntimeError, ArgumentError] ->
      Logger.debug("Failed to start prismatic_api: #{inspect(e)}")
      :ok
  end
end

# Allow running directly
if Mix.env() != :test do
  PrismaticApi.Benchmark.DiscoveryBenchmark.run()
end
