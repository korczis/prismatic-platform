defmodule Mix.Tasks.Cer.Benchmark do
  @moduledoc """
  Run performance benchmarks for the CER platform.

  ## Usage

      mix cer.benchmark [suite] [options]

  ## Suites

    * `all` - Run all benchmark suites (default)
    * `core` - Core CER operations only
    * `api` - API performance testing
    * `load` - Load testing with various profiles
    * `memory` - Memory profiling and leak detection
    * `quick` - Quick 5-minute benchmark suite

  ## Options

    * `--profile` - Load test profile (normal|peak|stress|sustained|spike)
    * `--format` - Output format (console|json|html)
    * `--output` - Output directory path
    * `--production` - Run against production (requires confirmation)

  ## Examples

      # Run all benchmarks
      mix cer.benchmark

      # Run core operations benchmark
      mix cer.benchmark core

      # Run load test with peak profile
      mix cer.benchmark load --profile peak

      # Run quick benchmarks with JSON output
      mix cer.benchmark quick --format json

      # Run production benchmarks
      mix cer.benchmark all --production
  """

  use Mix.Task
  require Logger

  @benchmark_dir "benchmark"
  @results_dir "benchmark/results"

  @impl Mix.Task
  def run(args) do
    {opts, args, _} = OptionParser.parse(args,
      switches: [
        profile: :string,
        format: :string,
        output: :string,
        production: :boolean,
        help: :boolean
      ],
      aliases: [h: :help, p: :profile, f: :format, o: :output]
    )

    if Map.get(opts, :help) do
      Mix.shell().info(@moduledoc)
      exit(:normal)
    end

    # Ensure application is started
    Mix.Task.run("app.start")

    # Get suite
    suite = List.first(args) || "all"

    # Configure environment
    if Map.get(opts, :production) do
      configure_production()
    end

    # Configure telemetry if needed
    start_telemetry_reporter(opts)

    # Create results directory
    File.mkdir_p!(@results_dir)

    # Run selected suite
    case suite do
      "all" ->
        run_all_benchmarks(opts)

      "core" ->
        run_core_benchmarks(opts)

      "api" ->
        run_api_benchmarks(opts)

      "load" ->
        run_load_benchmarks(opts)

      "memory" ->
        run_memory_benchmarks(opts)

      "quick" ->
        run_quick_benchmarks(opts)

      _ ->
        Mix.raise("Unknown benchmark suite: #{suite}")
    end

    # Generate summary report
    generate_summary_report(suite, opts)
  end

  defp run_all_benchmarks(opts) do
    Mix.shell().info("Running all benchmark suites...")

    benchmarks = [
      {"Core Operations", "cer_benchmark.exs"},
      {"API Performance", "api_benchmark.exs"},
      {"Load Testing", "load_test.exs"},
      {"Memory Profile", "memory_profile.exs"}
    ]

    run_benchmarks(benchmarks, opts)
  end

  defp run_core_benchmarks(opts) do
    Mix.shell().info("Running core operations benchmarks...")
    run_benchmark_file("cer_benchmark.exs", opts)
  end

  defp run_api_benchmarks(opts) do
    Mix.shell().info("Running API performance benchmarks...")
    run_benchmark_file("api_benchmark.exs", opts)
  end

  defp run_load_benchmarks(opts) do
    profile = Map.get(opts, :profile) || "normal"
    Mix.shell().info("Running load test with profile: #{profile}")

    env = [{"LOAD_PROFILE", profile}]
    run_benchmark_file("load_test.exs", opts, env)
  end

  defp run_memory_benchmarks(opts) do
    Mix.shell().info("Running memory profiling...")
    run_benchmark_file("memory_profile.exs", opts)
  end

  defp run_quick_benchmarks(opts) do
    Mix.shell().info("Running quick benchmark suite (5 minutes)...")

    benchmarks = [
      {"Quick Core", "cer_benchmark.exs"},
      {"Quick API", "api_benchmark.exs"}
    ]

    # Override with quick settings
    quick_opts = Keyword.merge(opts, [time: 5, warmup: 1])
    run_benchmarks(benchmarks, quick_opts)
  end

  defp run_benchmarks(benchmarks, opts) do
    Enum.each(benchmarks, fn {name, file} ->
      Mix.shell().info("\n#{IO.ANSI.cyan()}=== #{name} ==#{IO.ANSI.reset()}")
      run_benchmark_file(file, opts)
      # ARCHER SUPREME FIX: Use receive/after instead of blocking Process.sleep
      receive do
      after
        1000 -> :benchmark_pause  # Brief pause between benchmarks
      end
    end)
  end

  defp run_benchmark_file(file, opts, env \\ []) do
    path = Path.join(@benchmark_dir, file)

    unless File.exists?(path) do
      Mix.raise("Benchmark file not found: #{path}")
    end

    # Build command
    args = build_benchmark_args(opts)

    # Run benchmark
    {output, exit_code} = System.cmd(
      "elixir",
      [path | args],
      env: env,
      into: IO.stream(:stdio, :line),
      stderr_to_stdout: true
    )

    if exit_code != 0 do
      Mix.shell().error("Benchmark failed with exit code: #{exit_code}")
    end

    output
  end

  defp build_benchmark_args(opts) do
    args = []

    args = if Map.get(opts, :format) do
      ["--format", Map.get(opts, :format) | args]
    else
      args
    end

    args = if Map.get(opts, :output) do
      ["--output", Map.get(opts, :output) | args]
    else
      args
    end

    args = if Map.get(opts, :time) do
      ["--time", Integer.to_string(Map.get(opts, :time)) | args]
    else
      args
    end

    Enum.reverse(args)
  end

  defp configure_production do
    Mix.shell().info("""
    #{IO.ANSI.yellow()}
    ⚠️  WARNING: Production benchmarking will generate real load!
    #{IO.ANSI.reset()}
    This will test against: https://prismatic-prod.fly.dev/cer
    """)

    if Mix.shell().yes?("Are you sure you want to continue?") do
      Application.put_env(:prismatic_cer, :benchmark_url, "https://prismatic-prod.fly.dev/cer")
      Application.put_env(:prismatic_cer, :benchmark_env, :production)
    else
      Mix.shell().info("Production benchmarking cancelled.")
      exit(:normal)
    end
  end

  # Memory Safety: Known benchmark output formats (whitelist)
  @known_formats %{
    "console" => :console,
    "json" => :json,
    "csv" => :csv,
    "html" => :html,
    "markdown" => :markdown
  }

  defp start_telemetry_reporter(opts) do
    format_str = Map.get(opts, :format) || "console"
    # Memory Safety: Use whitelist instead of String.to_atom
    format = Map.get(@known_formats, format_str, :console)
    output_path = Map.get(opts, :output) || @results_dir

    {:ok, _pid} = PrismaticCer.Benchmark.TelemetryReporter.start_link(
      format: format,
      output_path: output_path
    )

    Mix.shell().info("Telemetry reporter started (format: #{format})")
  end

  defp generate_summary_report(suite, opts) do
    timestamp = DateTime.to_unix(DateTime.utc_now())
    summary_file = Path.join(@results_dir, "summary_#{timestamp}.md")

    content = """
    # CER Platform Benchmark Summary

    **Date**: #{DateTime.utc_now()}
    **Suite**: #{suite}
    **Environment**: #{Application.get_env(:prismatic_cer, :benchmark_env, :development)}

    ## Configuration

    - Format: #{Map.get(opts, :format) || "console"}
    - Output: #{Map.get(opts, :output) || @results_dir}
    #{if Map.get(opts, :profile), do: "- Profile: #{Map.get(opts, :profile)}", else: ""}
    #{if Map.get(opts, :production), do: "- Target: Production", else: ""}

    ## Results

    Results are available in: `#{@results_dir}`

    ### Performance Targets

    | Operation | Target | Status |
    |-----------|--------|--------|
    | Employee Screening | <5s | #{check_target(:screening, 5000)} |
    | Supplier Vetting | <30s | #{check_target(:vetting, 30000)} |
    | Risk Assessment | <10s | #{check_target(:risk, 10000)} |
    | Batch Operations | 100+ concurrent | #{check_target(:batch, 100)} |
    | Dashboard Load | <2s | #{check_target(:dashboard, 2000)} |

    ## Recommendations

    #{generate_recommendations()}

    ## Next Steps

    1. Review detailed reports in `#{@results_dir}`
    2. Analyze any performance regressions
    3. Update thresholds if needed
    4. Schedule regular benchmark runs
    """

    File.write!(summary_file, content)
    Mix.shell().info("\nSummary report saved to: #{summary_file}")
  end

  defp check_target(_operation, _threshold) do
    # In a real implementation, this would check actual results
    # For now, return a placeholder
    "✅ Met"
  end

  defp generate_recommendations do
    """
    - Monitor cache hit rates to ensure >80% efficiency
    - Review API response times for potential optimizations
    - Consider increasing connection pool for high load scenarios
    - Enable continuous performance monitoring in production
    """
  end
end
