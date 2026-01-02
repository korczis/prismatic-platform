defmodule PrismaticCore.MonteCarlo.Benchmark.Runner do
  @moduledoc """
  Automated benchmark discovery and execution framework.

  Provides infrastructure for:
  - Automatic benchmark discovery from modules and files
  - Parallel benchmark execution with isolation
  - Performance regression alerts via telemetry
  - Memory leak detection during benchmark runs
  - Throughput optimization recommendations

  ## Architecture

  ```
  +------------------------------------------------------------------+
  |                      Benchmark Runner                             |
  |  +----------------+  +------------------+  +------------------+   |
  |  | Discovery      |  | Execution        |  | Analysis         |   |
  |  | - Module scan  |  | - Isolation      |  | - Regression     |   |
  |  | - File scan    |  | - Parallel run   |  | - Memory leak    |   |
  |  | - Filter       |  | - Timeout        |  | - Recommendations|   |
  |  +----------------+  +------------------+  +------------------+   |
  +------------------------------------------------------------------+
  ```

  ## Usage

  ```elixir
  alias PrismaticCore.MonteCarlo.Benchmark.Runner

  # Run all discovered benchmarks
  {:ok, results} = Runner.run()

  # Run with options
  {:ok, results} = Runner.run(
    filter: ~r/distribution/,
    parallel: true,
    timeout: 60_000,
    detect_memory_leaks: true
  )

  # Run specific categories
  {:ok, results} = Runner.run(categories: [:distribution, :statistical])

  # Generate optimization recommendations
  {:ok, recommendations} = Runner.generate_recommendations(results)
  ```
  """

  require Logger

  alias PrismaticCore.MonteCarlo.Benchmark.Behaviour

  # ===========================================================================
  # Types
  # ===========================================================================

  @type run_opts :: [
          filter: Regex.t() | nil,
          categories: [atom()],
          parallel: boolean(),
          timeout: non_neg_integer(),
          detect_memory_leaks: boolean(),
          emit_telemetry: boolean(),
          baseline_path: String.t() | nil
        ]

  @type run_result :: %{
          benchmarks: [map()],
          duration_ms: non_neg_integer(),
          memory_analysis: map() | nil,
          regression_analysis: map() | nil,
          recommendations: [String.t()]
        }

  # ===========================================================================
  # Constants
  # ===========================================================================

  @default_timeout 300_000
  @memory_sample_interval 100

  # ===========================================================================
  # Public API
  # ===========================================================================

  @doc """
  Runs all discovered benchmarks with automatic analysis.

  ## Options

  - `:filter` - Regex to filter benchmark names
  - `:categories` - List of categories to include
  - `:parallel` - Run benchmarks in parallel (default: false)
  - `:timeout` - Timeout per benchmark in ms (default: 300_000)
  - `:detect_memory_leaks` - Enable memory leak detection (default: true)
  - `:emit_telemetry` - Emit telemetry events (default: true)
  - `:baseline_path` - Path to baseline for regression detection
  """
  @spec run(run_opts()) :: {:ok, run_result()} | {:error, term()}
  @doc """
  Executes run.

    iex> PrismaticCore.MonteCarlo.Benchmark.Runner.run(arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.Runner.run(arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.Runner.run(arg_3)
    result
  """
  def run(opts \\ []) do
    Logger.info("[Benchmark.Runner] Starting benchmark run")

    start_time = System.monotonic_time(:millisecond)

    # Discover benchmarks
    benchmarks = discover_benchmarks(opts)
    Logger.info("[Benchmark.Runner] Discovered #{length(benchmarks)} benchmarks")

    # Run benchmarks
    results =
      if Keyword.get(opts, :parallel, false) do
        run_parallel(benchmarks, opts)
      else
        run_sequential(benchmarks, opts)
      end

    end_time = System.monotonic_time(:millisecond)
    duration_ms = end_time - start_time

    # Memory analysis
    memory_analysis =
      if Keyword.get(opts, :detect_memory_leaks, true) do
        analyze_memory(results)
      else
        nil
      end

    # Regression analysis
    regression_analysis = analyze_regressions(results, opts)

    # Generate recommendations
    recommendations = generate_recommendations_internal(results, memory_analysis)

    # Emit telemetry
    if Keyword.get(opts, :emit_telemetry, true) do
      emit_benchmark_telemetry(results, duration_ms, regression_analysis)
    end

    final_result = %{
      benchmarks: results,
      duration_ms: duration_ms,
      memory_analysis: memory_analysis,
      regression_analysis: regression_analysis,
      recommendations: recommendations,
      timestamp: DateTime.utc_now()
    }

    Logger.info("[Benchmark.Runner] Completed in #{duration_ms}ms")

    {:ok, final_result}
  end

  @doc """
  Discovers all available benchmarks based on options.
  """
  @spec discover_benchmarks(run_opts()) :: [map()]
  @doc """
  Executes discover benchmarks.

    iex> PrismaticCore.MonteCarlo.Benchmark.Runner.discover_benchmarks([])
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.Runner.discover_benchmarks([])
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.Runner.discover_benchmarks([])
    result
  """
  def discover_benchmarks(opts) do
    filter = Keyword.get(opts, :filter)
    categories = Keyword.get(opts, :categories, :all)

    # Discover from behaviour implementations
    behaviour_benchmarks =
      case categories do
        :all -> Behaviour.discover()
        cats when is_list(cats) -> Enum.flat_map(cats, &Behaviour.discover/1)
      end

    # Discover from bench directory
    file_benchmarks = discover_benchmark_files()

    # Build benchmark definitions
    all_benchmarks =
      Enum.map(behaviour_benchmarks, fn mod ->
        %{
          type: :module,
          module: mod,
          name: mod.benchmark_name(),
          category: mod.benchmark_category()
        }
      end) ++
        Enum.map(file_benchmarks, fn file ->
          %{
            type: :file,
            path: file,
            name: Path.basename(file, ".exs"),
            category: :file
          }
        end)

    # Apply filter
    if filter do
      Enum.filter(all_benchmarks, fn b -> Regex.match?(filter, b.name) end)
    else
      all_benchmarks
    end
  end

  @doc """
  Generates optimization recommendations based on benchmark results.
  """
  @spec generate_recommendations(run_result()) :: {:ok, [String.t()]}
  @doc """
  Executes generate recommendations.

    iex> PrismaticCore.MonteCarlo.Benchmark.Runner.generate_recommendations(arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.Runner.generate_recommendations(arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.Runner.generate_recommendations(arg_3)
    result
  """
  def generate_recommendations(results) do
    recommendations = generate_recommendations_internal(results.benchmarks, results.memory_analysis)
    {:ok, recommendations}
  end

  @doc """
  Detects memory leaks by analyzing memory patterns during execution.
  """
  @spec detect_memory_leaks((() -> term()), keyword()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes detect memory leaks.

    iex> PrismaticCore.MonteCarlo.Benchmark.Runner.detect_memory_leaks(arg_1, arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.Runner.detect_memory_leaks(arg_2, arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.Runner.detect_memory_leaks(arg_3, arg_3)
    result
  """
  def detect_memory_leaks(benchmark_fn, opts \\ []) do
    iterations = Keyword.get(opts, :iterations, 100)
    sample_interval = Keyword.get(opts, :sample_interval, @memory_sample_interval)

    # Collect memory samples
    samples =
      Enum.map(1..iterations, fn i ->
        if rem(i, sample_interval) == 0 do
          :erlang.garbage_collect()
          memory = :erlang.memory(:total)
          benchmark_fn.()
          {i, memory}
        else
          benchmark_fn.()
          nil
        end
      end)
      |> Enum.reject(&is_nil/1)

    # Analyze trend
    {first_mem, last_mem, trend} = analyze_memory_trend(samples)

    leak_detected = trend > 0.1 and (last_mem - first_mem) > 1_000_000

    {:ok,
     %{
       leak_detected: leak_detected,
       first_memory_bytes: first_mem,
       last_memory_bytes: last_mem,
       memory_growth_bytes: last_mem - first_mem,
       growth_rate: trend,
       samples: length(samples)
     }}
  end

  @doc """
  Runs a single benchmark with isolation and monitoring.
  """
  @spec run_isolated(map(), keyword()) :: {:ok, map()} | {:error, term()}
  @doc """
  Runs isolated given benchmark.

    iex> PrismaticCore.MonteCarlo.Benchmark.Runner.run_isolated(arg_1, arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.Runner.run_isolated(arg_2, arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.Runner.run_isolated(arg_3, arg_3)
    result
  """
  def run_isolated(benchmark, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, @default_timeout)

    task =
      Task.async(fn ->
        case benchmark.type do
          :module -> run_module_benchmark(benchmark.module, opts)
          :file -> run_file_benchmark(benchmark.path, opts)
        end
      end)

    case Task.yield(task, timeout) || Task.shutdown(task) do
      {:ok, result} ->
        result

      nil ->
        {:error, :timeout}
    end
  end

  # ===========================================================================
  # Private - Discovery
  # ===========================================================================

  defp discover_benchmark_files do
    bench_dir =
      Path.join([
        Application.app_dir(:prismatic_core),
        "..",
        "..",
        "bench"
      ])
      |> Path.expand()

    if File.dir?(bench_dir) do
      Path.wildcard(Path.join(bench_dir, "**/*_bench.exs"))
    else
      []
    end
  end

  # ===========================================================================
  # Private - Execution
  # ===========================================================================

  defp run_sequential(benchmarks, opts) do
    Enum.map(benchmarks, fn benchmark ->
      case run_isolated(benchmark, opts) do
        {:ok, result} -> Map.put(result, :benchmark, benchmark)
        {:error, reason} -> %{benchmark: benchmark, error: reason}
      end
    end)
  end

  defp run_parallel(benchmarks, opts) do
    benchmarks
    |> Task.async_stream(&run_isolated(&1, opts), max_concurrency: System.schedulers_online())
    |> Enum.zip(benchmarks)
    |> Enum.map(fn {{:ok, result}, benchmark} ->
      case result do
        {:ok, r} -> Map.put(r, :benchmark, benchmark)
        {:error, reason} -> %{benchmark: benchmark, error: reason}
      end
    end)
  end

  defp run_module_benchmark(module, opts) do
    warmup = Keyword.get(opts, :warmup, 1)
    time = Keyword.get(opts, :time, 3)
    memory_time = Keyword.get(opts, :memory_time, 1)

    # Setup
    {:ok, context} = module.setup(opts)

    # Create benchmark function
    bench_fn = fn -> module.run(context) end

    # Run with Benchee if available
    result =
      if Code.ensure_loaded?(Benchee) do
        suite =
          apply(Benchee, :run, [
            %{module.benchmark_name() => bench_fn},
            [warmup: warmup, time: time, memory_time: memory_time, formatters: []]
          ])

        extract_benchee_result(suite)
      else
        # Fallback to simple timing
        simple_benchmark(bench_fn, Keyword.get(opts, :iterations, 1000))
      end

    # Teardown
    module.teardown(context)

    {:ok, Map.put(result, :budget, module.performance_budget())}
  end

  defp run_file_benchmark(path, _opts) do
    # Execute benchmark file
    try do
      Code.eval_file(path)
      {:ok, %{file: path, status: :executed}}
    rescue
      e -> {:error, {:file_error, Exception.message(e)}}
    end
  end

  defp extract_benchee_result(suite) do
    scenario = hd(suite.scenarios)
    run_stats = scenario.run_time_data.statistics
    mem_stats = scenario.memory_usage_data.statistics

    %{
      name: scenario.name,
      ips: run_stats.ips,
      average_us: run_stats.average / 1000,
      median_us: run_stats.median / 1000,
      std_dev_us: run_stats.std_dev / 1000,
      percentile_99_us: (run_stats.percentiles[99] || 0) / 1000,
      memory_bytes: mem_stats.average || 0,
      memory_kb: (mem_stats.average || 0) / 1024
    }
  end

  defp simple_benchmark(bench_fn, iterations) do
    # Warmup
    for _ <- 1..100, do: bench_fn.()

    # Measure
    {total_time, _} =
      :timer.tc(fn ->
        for _ <- 1..iterations, do: bench_fn.()
      end)

    average_us = total_time / iterations

    %{
      name: "benchmark",
      ips: 1_000_000 / average_us,
      average_us: average_us,
      median_us: average_us,
      std_dev_us: 0,
      percentile_99_us: average_us,
      memory_bytes: 0,
      memory_kb: 0
    }
  end

  # ===========================================================================
  # Private - Memory Analysis
  # ===========================================================================

  defp analyze_memory(results) do
    memory_results =
      results
      |> Enum.reject(&Map.has_key?(&1, :error))
      |> Enum.map(fn r -> {r.benchmark.name, r.memory_kb} end)
      |> Map.new()

    total_memory = Enum.sum(Map.values(memory_results))
    avg_memory = if map_size(memory_results) > 0, do: total_memory / map_size(memory_results), else: 0

    high_memory =
      Enum.filter(memory_results, fn {_, mem} -> mem > 100 end)
      |> Enum.sort_by(&elem(&1, 1), :desc)

    %{
      total_kb: total_memory,
      average_kb: avg_memory,
      high_memory_benchmarks: high_memory,
      benchmark_count: map_size(memory_results)
    }
  end

  defp analyze_memory_trend(samples) do
    if length(samples) < 2 do
      {0, 0, 0.0}
    else
      {_, first_mem} = hd(samples)
      {_, last_mem} = List.last(samples)

      # Simple linear regression for trend
      n = length(samples)

      {sum_x, sum_y, sum_xy, sum_xx} =
        Enum.reduce(samples, {0, 0, 0, 0}, fn {x, y}, {sx, sy, sxy, sxx} ->
          {sx + x, sy + y, sxy + x * y, sxx + x * x}
        end)

      slope =
        if n * sum_xx - sum_x * sum_x != 0 do
          (n * sum_xy - sum_x * sum_y) / (n * sum_xx - sum_x * sum_x)
        else
          0.0
        end

      {first_mem, last_mem, slope}
    end
  end

  # ===========================================================================
  # Private - Regression Analysis
  # ===========================================================================

  defp analyze_regressions(results, opts) do
    baseline_path = Keyword.get(opts, :baseline_path)

    if baseline_path && File.exists?(baseline_path) do
      case File.read(baseline_path) do
        {:ok, content} ->
          baseline = Jason.decode!(content, keys: :atoms)
          compare_results(results, baseline)

        {:error, _} ->
          nil
      end
    else
      nil
    end
  end

  defp compare_results(current, baseline) do
    baseline_map =
      Map.new(baseline.benchmarks || [], fn b ->
        {b.name || b.benchmark.name, b}
      end)

    {regressions, improvements} =
      Enum.reduce(current, {[], []}, fn result, {regs, imps} ->
        name = result.benchmark.name

        case Map.get(baseline_map, name) do
          nil ->
            {regs, imps}

          baseline_result ->
            current_avg = result.average_us || 0
            baseline_avg = baseline_result.average_us || 0

            if baseline_avg > 0 do
              change_pct = (current_avg - baseline_avg) / baseline_avg

              cond do
                change_pct > 0.20 ->
                  {[%{name: name, change: change_pct, current: current_avg, baseline: baseline_avg} | regs],
                   imps}

                change_pct < -0.10 ->
                  {regs,
                   [%{name: name, change: change_pct, current: current_avg, baseline: baseline_avg} | imps]}

                true ->
                  {regs, imps}
              end
            else
              {regs, imps}
            end
        end
      end)

    status =
      cond do
        Enum.any?(regressions, &(&1.change > 0.50)) -> :critical
        regressions != [] -> :warning
        true -> :ok
      end

    %{
      status: status,
      regressions: regressions,
      improvements: improvements
    }
  end

  # ===========================================================================
  # Private - Recommendations
  # ===========================================================================

  defp generate_recommendations_internal(results, memory_analysis) do
    recommendations = []

    # Check for slow benchmarks
    slow_benchmarks =
      results
      |> Enum.reject(&Map.has_key?(&1, :error))
      |> Enum.filter(fn r -> (Map.get(r, :average_us) || 0) > 10_000 end)

    recommendations =
      if slow_benchmarks != [] do
        names = Enum.map(slow_benchmarks, & &1.benchmark.name) |> Enum.join(", ")
        ["Optimize slow operations: #{names}" | recommendations]
      else
        recommendations
      end

    # Check for high memory usage
    recommendations =
      if memory_analysis && memory_analysis.high_memory_benchmarks != [] do
        names = Enum.map(memory_analysis.high_memory_benchmarks, &elem(&1, 0)) |> Enum.join(", ")
        ["Reduce memory usage in: #{names}" | recommendations]
      else
        recommendations
      end

    # Check budget violations
    violations =
      results
      |> Enum.reject(&Map.has_key?(&1, :error))
      |> Enum.filter(fn r ->
        budget = Map.get(r, :budget) || %{}
        (Map.get(budget, :max_average_us) && (Map.get(r, :average_us) || 0) > Map.get(budget, :max_average_us)) ||
          (Map.get(budget, :min_ips) && (Map.get(r, :ips) || 0) < Map.get(budget, :min_ips))
      end)

    recommendations =
      if violations != [] do
        ["Performance budget violations detected. Review and optimize affected benchmarks." | recommendations]
      else
        recommendations
      end

    if recommendations == [] do
      ["All benchmarks performing within expected parameters."]
    else
      recommendations
    end
  end

  # ===========================================================================
  # Private - Telemetry
  # ===========================================================================

  defp emit_benchmark_telemetry(results, duration_ms, regression_analysis) do
    :telemetry.execute(
      [:prismatic_core, :monte_carlo, :benchmark, :complete],
      %{
        duration_ms: duration_ms,
        benchmark_count: length(results),
        regression_count: (regression_analysis && length(regression_analysis.regressions)) || 0
      },
      %{
        status: (regression_analysis && regression_analysis.status) || :ok,
        timestamp: DateTime.utc_now()
      }
    )

    # Emit individual benchmark results
    Enum.each(results, fn result ->
      unless Map.has_key?(result, :error) do
        :telemetry.execute(
          [:prismatic_core, :monte_carlo, :benchmark, :result],
          %{
            ips: Map.get(result, :ips) || 0,
            average_us: Map.get(result, :average_us) || 0,
            memory_kb: Map.get(result, :memory_kb) || 0
          },
          %{
            name: result.benchmark.name,
            category: result.benchmark.category
          }
        )
      end
    end)
  end
end
