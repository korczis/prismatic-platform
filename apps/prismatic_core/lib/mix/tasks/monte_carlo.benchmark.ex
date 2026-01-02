defmodule Mix.Tasks.MonteCarlo.Benchmark do
  @shortdoc "Run Monte Carlo benchmark suite"

  @moduledoc """
  Comprehensive benchmarking suite for Monte Carlo operations.

  ## Usage

      # Run all benchmarks
      mix monte_carlo.benchmark

      # Run specific category
      mix monte_carlo.benchmark --category distribution
      mix monte_carlo.benchmark --category statistical
      mix monte_carlo.benchmark --category simulation
      mix monte_carlo.benchmark --category memory

      # CI mode with regression detection
      mix monte_carlo.benchmark --ci

      # Save baseline
      mix monte_carlo.benchmark --save-baseline

      # Compare with baseline
      mix monte_carlo.benchmark --compare-baseline

      # Custom configuration
      mix monte_carlo.benchmark --warmup 2 --time 5 --memory-time 2

      # Output formats
      mix monte_carlo.benchmark --format json
      mix monte_carlo.benchmark --format junit
      mix monte_carlo.benchmark --format markdown

      # Memory profiling
      mix monte_carlo.benchmark --memory-profile

      # Quick mode (shorter benchmarks)
      mix monte_carlo.benchmark --quick

  ## Options

  - `--category` - Run specific category (distribution, statistical, simulation, memory, throughput)
  - `--ci` - Run in CI mode with regression detection and exit codes
  - `--save-baseline` - Save results as new baseline
  - `--compare-baseline` - Compare with saved baseline
  - `--baseline-path` - Custom baseline file path
  - `--warmup` - Warmup time in seconds (default: 2)
  - `--time` - Benchmark time in seconds (default: 5)
  - `--memory-time` - Memory profiling time in seconds (default: 2)
  - `--format` - Output format: console, json, junit, markdown (default: console)
  - `--output` - Output directory for files (default: priv/benchmarks)
  - `--memory-profile` - Enable detailed memory profiling
  - `--quick` - Quick mode with shorter benchmark times
  - `--threshold` - Regression threshold percentage (default: 20)
  - `--fail-on-regression` - Exit with error code on regression (CI mode only)
  - `--verbose` - Verbose output

  ## Categories

  - **distribution** - Distribution sampling benchmarks (uniform, normal, beta, etc.)
  - **statistical** - Statistical operations (mean, variance, percentiles, etc.)
  - **simulation** - Simulation modes (sequential, parallel, convergence)
  - **memory** - Memory usage and allocation patterns
  - **throughput** - Throughput benchmarks for different workloads
  - **comparison** - Comparison between simulation approaches

  ## CI/CD Integration

  For CI pipelines, use the `--ci` flag:

      mix monte_carlo.benchmark --ci --threshold 15 --fail-on-regression

  This will:
  1. Run all benchmarks
  2. Compare with baseline (if exists)
  3. Generate JUnit XML report
  4. Exit with code 1 if regressions exceed threshold

  ## Examples

      # Development: Quick iteration
      mix monte_carlo.benchmark --quick --category distribution

      # Pre-commit: Full suite
      mix monte_carlo.benchmark --compare-baseline

      # CI Pipeline: Full validation
      mix monte_carlo.benchmark --ci --format junit --output _build/test

      # After optimization: Update baseline
      mix monte_carlo.benchmark --save-baseline
  """

  use Mix.Task

  alias PrismaticCore.MonteCarlo.Benchmark
  alias PrismaticCore.MonteCarlo.Benchmark.CI
  alias PrismaticCore.MonteCarlo.Benchmark.MemoryProfiler

  @switches [
    category: :string,
    ci: :boolean,
    save_baseline: :boolean,
    compare_baseline: :boolean,
    baseline_path: :string,
    warmup: :integer,
    time: :integer,
    memory_time: :integer,
    format: :string,
    output: :string,
    memory_profile: :boolean,
    quick: :boolean,
    threshold: :float,
    fail_on_regression: :boolean,
    verbose: :boolean,
    help: :boolean
  ]

  @aliases [
    c: :category,
    f: :format,
    o: :output,
    q: :quick,
    v: :verbose,
    h: :help
  ]

  @impl Mix.Task
  @spec run(list()) :: term()
  @doc """
  Executes run.

    iex> Mix.Tasks.MonteCarlo.Benchmark.run(arg_1)
    result

    iex> Mix.Tasks.MonteCarlo.Benchmark.run(arg_2)
    result

    iex> Mix.Tasks.MonteCarlo.Benchmark.run(arg_3)
    result
  """
  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    if opts[:help] do
      Mix.shell().info(@moduledoc)
      :ok
    else
      # Start applications
      Mix.Task.run("app.start")

      # Handle different modes
      cond do
        opts[:ci] ->
          run_ci_mode(opts)

        opts[:save_baseline] ->
          run_save_baseline(opts)

        opts[:memory_profile] ->
          run_memory_profile(opts)

        true ->
          run_benchmarks(opts)
      end
    end
  end

  # ===========================================================================
  # Run Modes
  # ===========================================================================

  defp run_benchmarks(opts) do
    Mix.shell().info("\n" <> banner())

    # Build benchmark options
    benchmark_opts = build_benchmark_opts(opts)

    # Run benchmarks
    case opts[:category] do
      nil ->
        {:ok, results} = Benchmark.run_all(benchmark_opts)
        output_results(results, opts)

      "distribution" ->
        {:ok, results} = Benchmark.run_distribution_benchmarks(:all)
        output_results(%{benchmarks: %{distribution: results}}, opts)

      "statistical" ->
        {:ok, results} = Benchmark.run_statistical_benchmarks()
        output_results(%{benchmarks: %{statistical: results}}, opts)

      "memory" ->
        {:ok, results} = Benchmark.run_memory_benchmarks()
        output_results(%{benchmarks: %{memory: results}}, opts)

      category ->
        Mix.shell().error("Unknown category: #{category}")
        Mix.shell().info("Available: distribution, statistical, simulation, memory, throughput")
    end
  end

  defp run_ci_mode(opts) do
    Mix.shell().info("\n" <> banner())
    Mix.shell().info("Running in CI mode...")

    ci_opts = [
      regression_threshold: opts[:threshold] || 0.20,
      fail_on_regression: opts[:fail_on_regression] || false,
      output_format: parse_format(opts[:format] || "console"),
      output_path: opts[:output] || "priv/benchmarks",
      warmup: opts[:warmup] || 1,
      time: opts[:time] || 3
    ]

    {:ok, result} = CI.run_ci_pipeline(ci_opts)

    case result.status do
      :passed ->
        Mix.shell().info("\nCI Pipeline: PASSED")

      :warning ->
        Mix.shell().info("\nCI Pipeline: WARNING")
        Mix.shell().info("#{length(result.regressions)} regressions detected")

      :failed ->
        Mix.shell().error("\nCI Pipeline: FAILED")
        Mix.shell().error("#{length(result.regressions)} critical regressions")

        if opts[:fail_on_regression] do
          System.halt(1)
        end
    end
  end

  defp run_save_baseline(opts) do
    Mix.shell().info("\n" <> banner())
    Mix.shell().info("Saving baseline...")

    baseline_path = opts[:baseline_path] || "priv/benchmarks/baseline.json"

    case CI.update_baseline(baseline_path: baseline_path) do
      :ok ->
        Mix.shell().info("Baseline saved to: #{baseline_path}")

      {:error, reason} ->
        Mix.shell().error("Failed to save baseline: #{inspect(reason)}")
    end
  end

  defp run_memory_profile(_opts) do
    Mix.shell().info("\n" <> banner())
    Mix.shell().info("Running memory profile...")

    # Profile different operations
    alias PrismaticCore.MonteCarlo

    operations = [
      {"sample_1k", fn -> MonteCarlo.sample_n(:normal, 1_000) end},
      {"sample_10k", fn -> MonteCarlo.sample_n(:normal, 10_000) end},
      {"sample_100k", fn -> MonteCarlo.sample_n(:normal, 100_000) end},
      {"simulate_1k", fn -> MonteCarlo.simulate(fn _, _ -> :rand.uniform() end, %{}, iterations: 1_000) end},
      {"simulate_10k", fn -> MonteCarlo.simulate(fn _, _ -> :rand.uniform() end, %{}, iterations: 10_000) end}
    ]

    {:ok, comparison} = MemoryProfiler.compare(operations)

    Mix.shell().info("\nMemory Profile Results:")
    Mix.shell().info(String.duplicate("-", 60))

    Enum.each(comparison.operations, fn {name, profile} ->
      Mix.shell().info("#{name}:")
      Mix.shell().info("  Peak Memory: #{Float.round(profile.peak_memory_mb, 2)} MB")
      Mix.shell().info("  Growth: #{profile.memory_growth_bytes} bytes")
      Mix.shell().info("  Trend: #{profile.memory_trend}")
      Mix.shell().info("")
    end)

    Mix.shell().info("\nSummary:")
    Mix.shell().info("  Lowest Memory: #{comparison.summary.lowest_memory.name}")
    Mix.shell().info("  Highest Memory: #{comparison.summary.highest_memory.name}")
    Mix.shell().info("\nRecommendation: #{comparison.recommendation}")
  end

  # ===========================================================================
  # Helpers
  # ===========================================================================

  defp build_benchmark_opts(opts) do
    base_opts =
      if opts[:quick] do
        [warmup: 1, time: 2, memory_time: 1]
      else
        [
          warmup: opts[:warmup] || 2,
          time: opts[:time] || 5,
          memory_time: opts[:memory_time] || 2
        ]
      end

    base_opts
    |> Keyword.put(:compare_baseline, opts[:compare_baseline] || false)
    |> Keyword.put(:baseline_path, opts[:baseline_path])
    |> Keyword.put(:save, false)
  end

  defp output_results(results, opts) do
    format = parse_format(opts[:format] || "console")

    case format do
      :console ->
        {:ok, report} = Benchmark.generate_performance_report(results)
        Mix.shell().info(report)

      :json ->
        output_path = opts[:output] || "priv/benchmarks"
        File.mkdir_p!(output_path)
        path = Path.join(output_path, "results.json")
        File.write!(path, Jason.encode!(results, pretty: true))
        Mix.shell().info("Results written to: #{path}")

      :markdown ->
        {:ok, report} = Benchmark.generate_performance_report(results)
        output_path = opts[:output] || "priv/benchmarks"
        File.mkdir_p!(output_path)
        path = Path.join(output_path, "report.md")
        File.write!(path, report)
        Mix.shell().info("Report written to: #{path}")

      :junit ->
        {:ok, _} = CI.run_ci_pipeline(output_format: :junit, output_path: opts[:output] || "priv/benchmarks")
    end

    # Show regression analysis if available
    if Map.get(results, :regression_analysis) do
      analysis = results.regression_analysis

      if analysis && match?([_ | _], Map.get(analysis, :regressions, [])) do
        Mix.shell().info("\nRegressions detected:")

        Enum.each(analysis.regressions, fn r ->
          change = Float.round((r.regression_pct || Map.get(r, :change) || 0) * 100, 1)
          Mix.shell().error("  - #{r.name}: +#{change}%")
        end)
      end
    end
  end

  defp parse_format("console"), do: :console
  defp parse_format("json"), do: :json
  defp parse_format("junit"), do: :junit
  defp parse_format("markdown"), do: :markdown
  defp parse_format(_), do: :console

  defp banner do
    """
    ================================================================
    PRISMATIC MONTE CARLO BENCHMARK SUITE
    ================================================================
    Version: 1.0.0
    Elixir: #{System.version()}
    OTP: #{:erlang.system_info(:otp_release)}
    Schedulers: #{System.schedulers_online()}
    ================================================================
    """
  end
end
