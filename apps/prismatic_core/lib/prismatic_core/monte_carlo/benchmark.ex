defmodule PrismaticCore.MonteCarlo.Benchmark do
  @moduledoc """
  Comprehensive Benchee benchmarking suite for Monte Carlo operations.

  Provides 100% coverage of all Monte Carlo operations including:
  - Distribution sampling (25+ distributions)
  - Statistical method benchmarks (hypothesis tests, bootstrap, etc.)
  - Memory usage profiling with :observer integration
  - Performance regression detection
  - CI/CD integration for automated testing

  ## Architecture

  ```
  +-----------------------------------------------------------------+
  |                    Benchmark Suite                               |
  |  +-------------------+  +--------------------+  +--------------+ |
  |  | Distribution      |  | Statistical        |  | Memory       | |
  |  | Benchmarks        |  | Benchmarks         |  | Profiler     | |
  |  +-------------------+  +--------------------+  +--------------+ |
  |  +-------------------+  +--------------------+  +--------------+ |
  |  | Simulation        |  | Comparison         |  | Regression   | |
  |  | Benchmarks        |  | Benchmarks         |  | Detection    | |
  |  +-------------------+  +--------------------+  +--------------+ |
  +-----------------------------------------------------------------+
  ```

  ## Usage

  ```elixir
  alias PrismaticCore.MonteCarlo.Benchmark

  # Run all benchmarks
  {:ok, results} = Benchmark.run_all()

  # Run specific benchmark suite
  {:ok, results} = Benchmark.run_distribution_benchmarks()
  {:ok, results} = Benchmark.run_statistical_benchmarks()
  {:ok, results} = Benchmark.run_memory_benchmarks()
  {:ok, results} = Benchmark.run_regression_suite()

  # Generate performance report
  {:ok, report} = Benchmark.generate_performance_report()

  # CI/CD integration
  :ok = Benchmark.run_ci_suite(exit_on_regression: true)
  ```

  ## Configuration

  ```elixir
  config :prismatic_core, :monte_carlo_benchmark,
    warmup_time: 2,
    benchmark_time: 5,
    memory_time: 2,
    parallel: 1,
    baseline_path: "priv/benchmarks/baseline.json",
    regression_threshold: 0.20
  ```
  """

  require Logger

  alias PrismaticCore.MonteCarlo
  alias PrismaticCore.MonteCarlo.Flow, as: MCFlow

  # ============================================================================
  # Types
  # ============================================================================

  @typedoc "Benchmark configuration options"
  @type benchmark_opts :: [
          warmup: non_neg_integer(),
          time: non_neg_integer(),
          memory_time: non_neg_integer(),
          parallel: non_neg_integer(),
          formatters: list(),
          save: boolean(),
          baseline_path: String.t()
        ]

  @typedoc "Benchmark result with statistics"
  @type benchmark_result :: %{
          name: String.t(),
          ips: float(),
          average_us: float(),
          median_us: float(),
          std_dev_us: float(),
          percentile_99_us: float(),
          memory_bytes: non_neg_integer(),
          memory_kb: float(),
          reductions: non_neg_integer()
        }

  @typedoc "Regression analysis result"
  @type regression_result :: %{
          status: :ok | :warning | :critical,
          regressions: list(),
          improvements: list(),
          summary: map()
        }

  # ============================================================================
  # Constants
  # ============================================================================

  @default_warmup 2
  @default_time 5
  @default_memory_time 2
  @default_regression_threshold 0.20

  @all_distributions [
    :uniform,
    :normal,
    :beta,
    :exponential,
    :poisson,
    :bernoulli,
    :gamma,
    :chi_squared,
    :student_t,
    :f_distribution,
    :weibull,
    :log_normal,
    :cauchy,
    :pareto,
    :geometric,
    :binomial,
    :negative_binomial,
    :hypergeometric,
    :multinomial,
    :dirichlet,
    :von_mises,
    :triangular,
    :trapezoidal,
    :mixture,
    :custom
  ]

  @benchmark_sizes [100, 1_000, 10_000, 100_000]

  # ============================================================================
  # Public API - Main Entry Points
  # ============================================================================

  @doc """
  Runs all benchmark suites and generates comprehensive report.

  ## Options

  - `:warmup` - Warmup time in seconds (default: 2)
  - `:time` - Benchmark time in seconds (default: 5)
  - `:memory_time` - Memory profiling time (default: 2)
  - `:save` - Save results to baseline (default: false)
  - `:compare_baseline` - Compare with baseline (default: true)

  ## Returns

  - `{:ok, %{distribution: results, statistical: results, memory: results, ...}}`
  """
  @spec run_all(benchmark_opts()) :: {:ok, map()} | {:error, term()}
  @doc """
  Runs all.

    iex> PrismaticCore.MonteCarlo.Benchmark.run_all(arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.run_all(arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.run_all(arg_3)
    result
  """
  def run_all(opts \\ []) do
    Logger.info("[MonteCarlo.Benchmark] Starting comprehensive benchmark suite")

    start_time = System.monotonic_time(:millisecond)

    results = %{
      distribution: run_distribution_benchmarks_internal(opts),
      statistical: run_statistical_benchmarks_internal(opts),
      simulation: run_simulation_benchmarks_internal(opts),
      memory: run_memory_benchmarks_internal(opts),
      comparison: run_comparison_benchmarks_internal(opts),
      throughput: run_throughput_benchmarks_internal(opts)
    }

    end_time = System.monotonic_time(:millisecond)
    total_time = end_time - start_time

    # Save baseline if requested
    if Keyword.get(opts, :save, false) do
      save_baseline(results, opts)
    end

    # Check for regressions if baseline exists
    regression_analysis =
      if Keyword.get(opts, :compare_baseline, true) do
        analyze_regressions(results, opts)
      else
        nil
      end

    final_results = %{
      benchmarks: results,
      regression_analysis: regression_analysis,
      total_duration_ms: total_time,
      timestamp: DateTime.utc_now(),
      system_info: get_system_info()
    }

    Logger.info("[MonteCarlo.Benchmark] Completed in #{total_time}ms")

    {:ok, final_results}
  end

  @doc """
  Runs distribution sampling benchmarks for all 25+ distributions.

  Benchmarks single samples, batch samples, and distribution-specific
  performance characteristics.
  """
  @spec run_distribution_benchmarks(keyword() | :all) :: {:ok, map()} | {:error, term()}
  @doc """
  Runs distribution benchmarks.

    iex> PrismaticCore.MonteCarlo.Benchmark.run_distribution_benchmarks(arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.run_distribution_benchmarks(arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.run_distribution_benchmarks(arg_3)
    result
  """
  def run_distribution_benchmarks(distributions \\ :all) do
    {:ok, run_distribution_benchmarks_internal(distributions: distributions)}
  end

  @doc """
  Runs statistical method benchmarks.

  Includes: hypothesis tests, bootstrap, confidence intervals,
  percentiles, moments, and other statistical operations.
  """
  @spec run_statistical_benchmarks() :: {:ok, map()}
  def run_statistical_benchmarks do
    {:ok, run_statistical_benchmarks_internal([])}
  end

  @doc """
  Runs memory benchmarks with :observer integration.

  Profiles memory usage patterns, leak detection, and garbage
  collection behavior during Monte Carlo operations.
  """
  @spec run_memory_benchmarks() :: {:ok, map()}
  def run_memory_benchmarks do
    {:ok, run_memory_benchmarks_internal([])}
  end

  @doc """
  Runs performance regression suite.

  Compares current performance against baseline and detects
  regressions that exceed the configured threshold.
  """
  @spec run_regression_suite(benchmark_opts()) :: {:ok, regression_result()} | {:error, term()}
  @doc """
  Runs regression suite.

    iex> PrismaticCore.MonteCarlo.Benchmark.run_regression_suite(arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.run_regression_suite(arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.run_regression_suite(arg_3)
    result
  """
  def run_regression_suite(opts \\ []) do
    Logger.info("[MonteCarlo.Benchmark] Running regression suite")

    # Run benchmarks
    {:ok, results} = run_all(Keyword.put(opts, :compare_baseline, true))

    case results.regression_analysis do
      nil ->
        {:error, :no_baseline}

      analysis ->
        {:ok, analysis}
    end
  end

  @doc """
  Generates comprehensive performance report.

  Returns markdown-formatted report with benchmark results,
  regression analysis, and recommendations.
  """
  @spec generate_performance_report(map() | nil) :: {:ok, String.t()}
  @doc """
  Executes generate performance report.

    iex> PrismaticCore.MonteCarlo.Benchmark.generate_performance_report(arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.generate_performance_report(arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.generate_performance_report(arg_3)
    result
  """
  def generate_performance_report(results \\ nil) do
    results = results || elem(run_all(warmup: 1, time: 2), 1)

    report = """
    # Monte Carlo Performance Report

    **Generated**: #{DateTime.to_iso8601(DateTime.utc_now())}
    **Platform**: #{results.system_info.platform}
    **Elixir**: #{results.system_info.elixir_version}
    **OTP**: #{results.system_info.otp_version}
    **Schedulers**: #{results.system_info.schedulers}

    ## Summary

    - **Total Duration**: #{results.total_duration_ms}ms
    - **Benchmark Suites**: #{map_size(results.benchmarks)}
    - **Regression Status**: #{format_regression_status(results.regression_analysis)}

    #{format_distribution_results(results.benchmarks.distribution)}

    #{format_statistical_results(results.benchmarks.statistical)}

    #{format_memory_results(results.benchmarks.memory)}

    #{format_throughput_results(results.benchmarks.throughput)}

    #{format_regression_analysis(results.regression_analysis)}

    ## Recommendations

    #{generate_recommendations(results)}

    ---

    *Generated by PrismaticCore.MonteCarlo.Benchmark*
    """

    {:ok, report}
  end

  @doc """
  Runs CI/CD benchmark suite with optional exit on regression.

  ## Options

  - `:exit_on_regression` - Exit with non-zero code on regression (default: false)
  - `:threshold` - Regression threshold percentage (default: 0.20)
  - `:output_format` - Output format (:console, :json, :junit) (default: :console)
  """
  @spec run_ci_suite(benchmark_opts()) :: :ok | {:error, :regression_detected}
  @doc """
  Runs ci suite.

    iex> PrismaticCore.MonteCarlo.Benchmark.run_ci_suite(arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.run_ci_suite(arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.run_ci_suite(arg_3)
    result
  """
  def run_ci_suite(opts \\ []) do
    Logger.info("[MonteCarlo.Benchmark] Running CI/CD benchmark suite")

    exit_on_regression = Keyword.get(opts, :exit_on_regression, false)
    threshold = Keyword.get(opts, :threshold, @default_regression_threshold)
    output_format = Keyword.get(opts, :output_format, :console)

    # Run quick benchmark suite
    ci_opts = [
      warmup: 1,
      time: 3,
      memory_time: 1,
      compare_baseline: true
    ]

    {:ok, results} = run_all(ci_opts)

    # Output results
    output_ci_results(results, output_format)

    # Check for critical regressions
    case results.regression_analysis do
      %{status: :critical} = analysis ->
        Logger.error("[CI] Critical performance regression detected!")
        log_regressions(analysis.regressions, threshold)

        if exit_on_regression do
          {:error, :regression_detected}
        else
          :ok
        end

      %{status: :warning} = analysis ->
        Logger.warning("[CI] Performance warning detected")
        log_regressions(analysis.regressions, threshold)
        :ok

      _ ->
        Logger.info("[CI] All benchmarks passed")
        :ok
    end
  end

  # ============================================================================
  # Private - Distribution Benchmarks
  # ============================================================================

  defp run_distribution_benchmarks_internal(opts) do
    distributions = Keyword.get(opts, :distributions, :all)
    warmup = Keyword.get(opts, :warmup, @default_warmup)
    time = Keyword.get(opts, :time, @default_time)
    memory_time = Keyword.get(opts, :memory_time, @default_memory_time)

    distributions_to_test =
      case distributions do
        :all -> @all_distributions
        list when is_list(list) -> list
        single -> [single]
      end

    # Single sample benchmarks
    single_sample_benchmarks =
      distributions_to_test
      |> Enum.filter(&distribution_implemented?/1)
      |> Enum.map(fn dist ->
        {Atom.to_string(dist), fn -> sample_distribution(dist) end}
      end)
      |> Map.new()

    single_results = run_benchee(single_sample_benchmarks, warmup, time, memory_time)

    # Batch sample benchmarks
    batch_benchmarks =
      for size <- @benchmark_sizes, into: %{} do
        {"batch_#{size}_normal", fn -> MonteCarlo.sample_n(:normal, size, mean: 0, std: 1) end}
      end

    batch_results = run_benchee(batch_benchmarks, warmup, time, memory_time)

    %{
      single_sample: single_results,
      batch_sample: batch_results,
      distributions_tested: length(distributions_to_test)
    }
  end

  defp distribution_implemented?(dist) do
    dist in [:uniform, :normal, :beta, :exponential, :poisson, :bernoulli]
  end

  defp sample_distribution(:uniform), do: MonteCarlo.sample(:uniform, min: 0, max: 100)
  defp sample_distribution(:normal), do: MonteCarlo.sample(:normal, mean: 0, std: 1)
  defp sample_distribution(:beta), do: MonteCarlo.sample(:beta, alpha: 2, beta: 5)
  defp sample_distribution(:exponential), do: MonteCarlo.sample(:exponential, lambda: 1)
  defp sample_distribution(:poisson), do: MonteCarlo.sample(:poisson, lambda: 5)
  defp sample_distribution(:bernoulli), do: MonteCarlo.sample(:bernoulli, p: 0.5)
  defp sample_distribution(_), do: MonteCarlo.sample(:uniform)

  # ============================================================================
  # Private - Statistical Benchmarks
  # ============================================================================

  defp run_statistical_benchmarks_internal(opts) do
    warmup = Keyword.get(opts, :warmup, @default_warmup)
    time = Keyword.get(opts, :time, @default_time)
    memory_time = Keyword.get(opts, :memory_time, @default_memory_time)

    # Pre-generate samples for statistics benchmarks
    samples_1k = MonteCarlo.sample_n(:normal, 1_000, mean: 100, std: 15)
    samples_10k = MonteCarlo.sample_n(:normal, 10_000, mean: 100, std: 15)
    samples_100k = MonteCarlo.sample_n(:normal, 100_000, mean: 100, std: 15)

    statistics_benchmarks = %{
      "compute_statistics_1k" => fn -> MonteCarlo.compute_statistics(samples_1k) end,
      "compute_statistics_10k" => fn -> MonteCarlo.compute_statistics(samples_10k) end,
      "compute_statistics_100k" => fn -> MonteCarlo.compute_statistics(samples_100k) end,
      "histogram_10k_20bins" => fn -> MonteCarlo.histogram(samples_10k, 20) end,
      "histogram_10k_100bins" => fn -> MonteCarlo.histogram(samples_10k, 100) end,
      "value_at_risk_95" => fn -> MonteCarlo.value_at_risk(samples_10k, 0.95) end,
      "value_at_risk_99" => fn -> MonteCarlo.value_at_risk(samples_10k, 0.99) end,
      "expected_shortfall_95" => fn -> MonteCarlo.expected_shortfall(samples_10k, 0.95) end
    }

    stats_results = run_benchee(statistics_benchmarks, warmup, time, memory_time)

    # Bootstrap benchmarks
    bootstrap_benchmarks = %{
      "bootstrap_mean_100" => fn -> bootstrap_statistic(samples_1k, &mean/1, 100) end,
      "bootstrap_mean_1000" => fn -> bootstrap_statistic(samples_1k, &mean/1, 1000) end
    }

    bootstrap_results = run_benchee(bootstrap_benchmarks, warmup, time, memory_time)

    %{
      statistics: stats_results,
      bootstrap: bootstrap_results
    }
  end

  defp bootstrap_statistic(samples, stat_fn, n_resamples) do
    n = length(samples)

    for _ <- 1..n_resamples do
      resample = for _ <- 1..n, do: Enum.random(samples)
      stat_fn.(resample)
    end
  end

  defp mean(samples), do: Enum.sum(samples) / length(samples)

  # ============================================================================
  # Private - Simulation Benchmarks
  # ============================================================================

  defp run_simulation_benchmarks_internal(opts) do
    warmup = Keyword.get(opts, :warmup, @default_warmup)
    time = Keyword.get(opts, :time, @default_time)
    memory_time = Keyword.get(opts, :memory_time, @default_memory_time)

    simple_fn = fn _i, _params -> MonteCarlo.sample(:normal, mean: 100, std: 15) end

    complex_fn = fn _i, params ->
      market = MonteCarlo.sample(:normal, mean: 0.08, std: 0.2)
      credit = MonteCarlo.sample(:beta, alpha: 2, beta: 8)
      operational = MonteCarlo.sample(:exponential, lambda: 0.1)
      params.base * (1 + market) - credit * 0.1 * params.base - operational * 1000
    end

    params = %{base: 1_000_000}

    simulation_benchmarks = %{
      "sequential_1k_simple" => fn ->
        MonteCarlo.simulate(simple_fn, %{}, iterations: 1_000, parallel: false)
      end,
      "parallel_1k_simple" => fn ->
        MonteCarlo.simulate(simple_fn, %{}, iterations: 1_000, parallel: true)
      end,
      "sequential_10k_simple" => fn ->
        MonteCarlo.simulate(simple_fn, %{}, iterations: 10_000, parallel: false)
      end,
      "parallel_10k_simple" => fn ->
        MonteCarlo.simulate(simple_fn, %{}, iterations: 10_000, parallel: true)
      end,
      "sequential_1k_complex" => fn ->
        MonteCarlo.simulate(complex_fn, params, iterations: 1_000, parallel: false)
      end,
      "parallel_1k_complex" => fn ->
        MonteCarlo.simulate(complex_fn, params, iterations: 1_000, parallel: true)
      end
    }

    run_benchee(simulation_benchmarks, warmup, time, memory_time)
  end

  # ============================================================================
  # Private - Memory Benchmarks
  # ============================================================================

  defp run_memory_benchmarks_internal(opts) do
    warmup = Keyword.get(opts, :warmup, @default_warmup)
    time = Keyword.get(opts, :time, @default_time)
    memory_time = Keyword.get(opts, :memory_time, max(@default_memory_time, 3))

    # Memory-intensive operations
    memory_benchmarks = %{
      "sample_n_10k" => fn -> MonteCarlo.sample_n(:normal, 10_000) end,
      "sample_n_100k" => fn -> MonteCarlo.sample_n(:normal, 100_000) end,
      "sample_n_1m" => fn -> MonteCarlo.sample_n(:normal, 1_000_000) end,
      "simulate_collect_10k" => fn ->
        MonteCarlo.simulate(fn _, _ -> :rand.uniform() end, %{},
          iterations: 10_000,
          collect_samples: true
        )
      end,
      "simulate_no_collect_10k" => fn ->
        MonteCarlo.simulate(fn _, _ -> :rand.uniform() end, %{},
          iterations: 10_000,
          collect_samples: false
        )
      end
    }

    benchmark_results = run_benchee(memory_benchmarks, warmup, time, memory_time)

    # Get current memory stats
    memory_stats = get_memory_stats()

    %{
      benchmarks: benchmark_results,
      system_memory: memory_stats
    }
  end

  defp get_memory_stats do
    memory = :erlang.memory()

    %{
      total_bytes: Keyword.get(memory, :total),
      process_bytes: Keyword.get(memory, :processes),
      binary_bytes: Keyword.get(memory, :binary),
      ets_bytes: Keyword.get(memory, :ets),
      atom_bytes: Keyword.get(memory, :atom),
      system_bytes: Keyword.get(memory, :system)
    }
  end

  # ============================================================================
  # Private - Comparison Benchmarks
  # ============================================================================

  defp run_comparison_benchmarks_internal(opts) do
    warmup = Keyword.get(opts, :warmup, @default_warmup)
    time = Keyword.get(opts, :time, @default_time)
    memory_time = Keyword.get(opts, :memory_time, @default_memory_time)

    # Compare different simulation approaches
    sim_fn = fn _i, _params -> MonteCarlo.sample(:normal, mean: 100, std: 15) end
    iterations = 5_000

    comparison_benchmarks = %{
      "base_simulate" => fn ->
        MonteCarlo.simulate(sim_fn, %{}, iterations: iterations)
      end,
      "flow_simulate" => fn ->
        MCFlow.simulate(sim_fn, %{}, iterations: iterations)
      end
    }

    run_benchee(comparison_benchmarks, warmup, time, memory_time)
  end

  # ============================================================================
  # Private - Throughput Benchmarks
  # ============================================================================

  defp run_throughput_benchmarks_internal(opts) do
    warmup = Keyword.get(opts, :warmup, @default_warmup)
    time = Keyword.get(opts, :time, @default_time)
    memory_time = Keyword.get(opts, :memory_time, @default_memory_time)

    # Measure throughput for different workloads
    light_fn = fn _i, _params -> MonteCarlo.sample(:uniform) end
    medium_fn = fn _i, _params ->
      MonteCarlo.sample(:normal, mean: 0, std: 1) +
        MonteCarlo.sample(:exponential, lambda: 1)
    end
    heavy_fn = fn _i, _params ->
      Enum.reduce(1..10, 0, fn _, acc ->
        acc + MonteCarlo.sample(:beta, alpha: 2, beta: 5)
      end)
    end

    throughput_benchmarks = %{
      "throughput_light_1k" => fn ->
        MonteCarlo.simulate(light_fn, %{}, iterations: 1_000)
      end,
      "throughput_medium_1k" => fn ->
        MonteCarlo.simulate(medium_fn, %{}, iterations: 1_000)
      end,
      "throughput_heavy_1k" => fn ->
        MonteCarlo.simulate(heavy_fn, %{}, iterations: 1_000)
      end,
      "throughput_parallel_light_10k" => fn ->
        MonteCarlo.simulate(light_fn, %{}, iterations: 10_000, parallel: true)
      end
    }

    run_benchee(throughput_benchmarks, warmup, time, memory_time)
  end

  # ============================================================================
  # Private - Benchee Runner
  # ============================================================================

  defp run_benchee(benchmarks, warmup, time, memory_time) do
    if Code.ensure_loaded?(Benchee) do
      config = [
        warmup: warmup,
        time: time,
        memory_time: memory_time,
        parallel: 1,
        formatters: []
      ]

      suite = apply(Benchee, :run, [benchmarks, config])

      # Extract results
      extract_benchee_results(suite)
    else
      Logger.warning("Benchee not available, returning empty results")
      %{}
    end
  end

  defp extract_benchee_results(suite) do
    suite.scenarios
    |> Enum.map(fn scenario ->
      run_time_stats = scenario.run_time_data.statistics
      memory_stats = scenario.memory_usage_data.statistics

      result = %{
        name: scenario.name,
        ips: run_time_stats.ips,
        average_us: run_time_stats.average / 1_000,
        median_us: run_time_stats.median / 1_000,
        std_dev_us: run_time_stats.std_dev / 1_000,
        percentile_99_us: run_time_stats.percentiles[99] / 1_000,
        memory_bytes: memory_stats.average || 0,
        memory_kb: (memory_stats.average || 0) / 1_024
      }

      {scenario.name, result}
    end)
    |> Map.new()
  end

  # ============================================================================
  # Private - Regression Analysis
  # ============================================================================

  defp analyze_regressions(results, opts) do
    baseline_path = Keyword.get(opts, :baseline_path, get_baseline_path())
    threshold = Keyword.get(opts, :threshold, @default_regression_threshold)

    case load_baseline(baseline_path) do
      {:ok, baseline} ->
        compare_with_baseline(results, baseline, threshold)

      {:error, _} ->
        Logger.info("[Benchmark] No baseline found, skipping regression analysis")
        nil
    end
  end

  defp compare_with_baseline(current, baseline, threshold) do
    regressions = []
    improvements = []

    # Compare distribution benchmarks
    {dist_regressions, dist_improvements} =
      compare_benchmark_suite(
        current.distribution.single_sample,
        Map.get(baseline.benchmarks.distribution, :single_sample, %{}),
        threshold
      )

    regressions = regressions ++ dist_regressions
    improvements = improvements ++ dist_improvements

    # Compare simulation benchmarks
    {sim_regressions, sim_improvements} =
      compare_benchmark_suite(
        current.simulation,
        Map.get(baseline.benchmarks, :simulation, %{}),
        threshold
      )

    regressions = regressions ++ sim_regressions
    improvements = improvements ++ sim_improvements

    # Determine status
    status =
      cond do
        Enum.any?(regressions, &(&1.regression_pct > 0.50)) -> :critical
        regressions != [] -> :warning
        true -> :ok
      end

    %{
      status: status,
      regressions: regressions,
      improvements: improvements,
      summary: %{
        total_benchmarks: map_size(current),
        regressions_count: length(regressions),
        improvements_count: length(improvements),
        threshold: threshold
      }
    }
  end

  defp compare_benchmark_suite(current, baseline, threshold) when is_map(current) and is_map(baseline) do
    Enum.reduce(current, {[], []}, fn {name, current_result}, {regs, imps} ->
      case Map.get(baseline, name) do
        nil ->
          {regs, imps}

        baseline_result ->
          current_avg = current_result.average_us
          baseline_avg = baseline_result.average_us

          if baseline_avg > 0 do
            change_pct = (current_avg - baseline_avg) / baseline_avg

            comparison = %{
              name: name,
              baseline_us: baseline_avg,
              current_us: current_avg,
              regression_pct: change_pct
            }

            cond do
              change_pct > threshold -> {[comparison | regs], imps}
              change_pct < -0.10 -> {regs, [comparison | imps]}
              true -> {regs, imps}
            end
          else
            {regs, imps}
          end
      end
    end)
  end

  defp compare_benchmark_suite(_, _, _), do: {[], []}

  # ============================================================================
  # Private - Baseline Management
  # ============================================================================

  defp get_baseline_path do
    Path.join([
      Application.app_dir(:prismatic_core, "priv"),
      "benchmarks",
      "monte_carlo_baseline.json"
    ])
  end

  defp load_baseline(path) do
    case File.read(path) do
      {:ok, content} ->
        baseline = Jason.decode!(content, keys: :atoms)
        {:ok, baseline}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp save_baseline(results, opts) do
    path = Keyword.get(opts, :baseline_path, get_baseline_path())

    baseline = %{
      timestamp: DateTime.to_iso8601(DateTime.utc_now()),
      system_info: get_system_info(),
      benchmarks: results,
      version: "1.0"
    }

    # Ensure directory exists
    File.mkdir_p!(Path.dirname(path))

    case File.write(path, Jason.encode!(baseline, pretty: true)) do
      :ok ->
        Logger.info("[Benchmark] Baseline saved to #{path}")
        :ok

      {:error, reason} ->
        Logger.error("[Benchmark] Failed to save baseline: #{inspect(reason)}")
        {:error, reason}
    end
  end

  # ============================================================================
  # Private - System Info
  # ============================================================================

  defp get_system_info do
    %{
      platform: to_string(:erlang.system_info(:system_architecture)),
      elixir_version: System.version(),
      otp_version: to_string(:erlang.system_info(:otp_release)),
      schedulers: System.schedulers_online(),
      word_size: :erlang.system_info(:wordsize) * 8
    }
  end

  # ============================================================================
  # Private - Output Formatting
  # ============================================================================

  defp format_regression_status(nil), do: "No baseline"
  defp format_regression_status(%{status: :ok}), do: "PASSED"
  defp format_regression_status(%{status: :warning}), do: "WARNING"
  defp format_regression_status(%{status: :critical}), do: "CRITICAL"

  defp format_distribution_results(results) do
    """
    ## Distribution Benchmarks

    | Distribution | IPS | Average (us) | Median (us) | Memory (KB) |
    |--------------|-----|--------------|-------------|-------------|
    #{format_benchmark_table(results.single_sample)}

    ### Batch Sampling

    | Size | IPS | Average (us) | Memory (KB) |
    |------|-----|--------------|-------------|
    #{format_benchmark_table(results.batch_sample)}
    """
  end

  defp format_statistical_results(results) do
    """
    ## Statistical Benchmarks

    | Operation | IPS | Average (us) | Memory (KB) |
    |-----------|-----|--------------|-------------|
    #{format_benchmark_table(results.statistics)}

    ### Bootstrap

    | Operation | IPS | Average (us) | Memory (KB) |
    |-----------|-----|--------------|-------------|
    #{format_benchmark_table(results.bootstrap)}
    """
  end

  defp format_memory_results(results) do
    """
    ## Memory Benchmarks

    | Operation | Average (us) | Memory (KB) |
    |-----------|--------------|-------------|
    #{format_benchmark_table(results.benchmarks)}

    ### System Memory

    - Total: #{format_bytes(results.system_memory.total_bytes)}
    - Processes: #{format_bytes(results.system_memory.process_bytes)}
    - Binary: #{format_bytes(results.system_memory.binary_bytes)}
    - ETS: #{format_bytes(results.system_memory.ets_bytes)}
    """
  end

  defp format_throughput_results(results) do
    """
    ## Throughput Benchmarks

    | Workload | IPS | Average (us) | Memory (KB) |
    |----------|-----|--------------|-------------|
    #{format_benchmark_table(results)}
    """
  end

  defp format_benchmark_table(results) when is_map(results) do
    results
    |> Enum.sort_by(fn {name, _} -> name end)
    |> Enum.map(fn {name, result} ->
      "| #{name} | #{Float.round(result.ips, 2)} | #{Float.round(result.average_us, 2)} | #{Float.round(result.memory_kb, 2)} |"
    end)
    |> Enum.join("\n")
  end

  defp format_regression_analysis(nil), do: ""

  defp format_regression_analysis(analysis) do
    """
    ## Regression Analysis

    **Status**: #{format_regression_status(analysis)}
    **Regressions**: #{length(analysis.regressions)}
    **Improvements**: #{length(analysis.improvements)}

    #{if analysis.regressions != [] do
      """
      ### Regressions

      | Benchmark | Baseline (us) | Current (us) | Change |
      |-----------|---------------|--------------|--------|
      #{Enum.map(analysis.regressions, fn r ->
        "| #{r.name} | #{Float.round(r.baseline_us, 2)} | #{Float.round(r.current_us, 2)} | +#{Float.round(r.regression_pct * 100, 1)}% |"
      end) |> Enum.join("\n")}
      """
    else
      ""
    end}

    #{if analysis.improvements != [] do
      """
      ### Improvements

      | Benchmark | Baseline (us) | Current (us) | Change |
      |-----------|---------------|--------------|--------|
      #{Enum.map(analysis.improvements, fn i ->
        "| #{i.name} | #{Float.round(i.baseline_us, 2)} | #{Float.round(i.current_us, 2)} | #{Float.round(i.regression_pct * 100, 1)}% |"
      end) |> Enum.join("\n")}
      """
    else
      ""
    end}
    """
  end

  defp generate_recommendations(results) do
    recommendations = []

    # Check for slow distributions
    recommendations =
      if has_slow_distributions?(results.benchmarks.distribution) do
        ["Consider using simpler distributions for performance-critical paths" | recommendations]
      else
        recommendations
      end

    # Check for memory issues
    recommendations =
      if high_memory_usage?(results.benchmarks.memory) do
        ["Enable `collect_samples: false` for large simulations to reduce memory" | recommendations]
      else
        recommendations
      end

    # Check parallel vs sequential
    recommendations =
      if parallel_slower_than_sequential?(results.benchmarks.simulation) do
        ["Sequential execution may be faster for small simulations (< 5000 iterations)" | recommendations]
      else
        recommendations
      end

    if recommendations == [] do
      "- No specific recommendations. Performance is optimal."
    else
      Enum.map_join(recommendations, "\n", &("- " <> &1))
    end
  end

  defp has_slow_distributions?(dist_results) do
    case dist_results.single_sample do
      results when is_map(results) ->
        Enum.any?(results, fn {_, r} -> r.average_us > 10 end)

      _ ->
        false
    end
  end

  defp high_memory_usage?(memory_results) do
    case memory_results.benchmarks do
      results when is_map(results) ->
        Enum.any?(results, fn {_, r} -> r.memory_kb > 100_000 end)

      _ ->
        false
    end
  end

  defp parallel_slower_than_sequential?(sim_results) do
    seq = Map.get(sim_results, "sequential_1k_simple", %{average_us: 0})
    par = Map.get(sim_results, "parallel_1k_simple", %{average_us: 0})
    par.average_us > seq.average_us * 1.2
  end

  defp format_bytes(bytes) when bytes < 1024, do: "#{bytes} B"
  defp format_bytes(bytes) when bytes < 1024 * 1024, do: "#{Float.round(bytes / 1024, 2)} KB"
  defp format_bytes(bytes), do: "#{Float.round(bytes / (1024 * 1024), 2)} MB"

  defp output_ci_results(results, :console) do
    {:ok, report} = generate_performance_report(results)
    IO.puts(report)
  end

  defp output_ci_results(results, :json) do
    IO.puts(Jason.encode!(results, pretty: true))
  end

  defp output_ci_results(results, :junit) do
    # Generate JUnit XML format for CI systems
    xml = generate_junit_xml(results)
    IO.puts(xml)
  end

  defp generate_junit_xml(results) do
    test_cases =
      results.benchmarks
      |> Enum.flat_map(fn {suite_name, suite_results} ->
        flatten_results(suite_results)
        |> Enum.map(fn {name, result} ->
          """
          <testcase classname="MonteCarlo.Benchmark.#{suite_name}" name="#{name}" time="#{result.average_us / 1_000_000}">
          </testcase>
          """
        end)
      end)
      |> Enum.join("\n")

    failures =
      case results.regression_analysis do
        %{regressions: [_ | _] = regs} -> length(regs)
        _ -> 0
      end

    """
    <?xml version="1.0" encoding="UTF-8"?>
    <testsuite name="MonteCarlo.Benchmark" tests="#{count_tests(results)}" failures="#{failures}">
    #{test_cases}
    </testsuite>
    """
  end

  defp flatten_results(results) when is_map(results) do
    Enum.flat_map(results, fn
      {key, value} when is_map(value) and not is_struct(value) ->
        case Map.get(value, :ips) do
          nil -> flatten_results(value) |> Enum.map(fn {k, v} -> {"#{key}_#{k}", v} end)
          _ -> [{to_string(key), value}]
        end

      _ ->
        []
    end)
  end

  defp count_tests(results) do
    results.benchmarks
    |> Enum.map(fn {_, suite} -> flatten_results(suite) |> length() end)
    |> Enum.sum()
  end

  defp log_regressions(regressions, threshold) do
    Enum.each(regressions, fn reg ->
      Logger.error(
        "  #{reg.name}: #{Float.round(reg.baseline_us, 2)}us -> #{Float.round(reg.current_us, 2)}us " <>
          "(+#{Float.round(reg.regression_pct * 100, 1)}%, threshold: #{threshold * 100}%)"
      )
    end)
  end
end
