defmodule Mix.Tasks.Hawkeye.Benchmark do
  @moduledoc """
  Run HAWKEYE v2.0 performance benchmarks.

  ## Usage

      # Run all benchmarks
      mix hawkeye.benchmark

      # Run specific module benchmark
      mix hawkeye.benchmark --module feature_extractor
      mix hawkeye.benchmark --module role_inference
      mix hawkeye.benchmark --module candidate_scorer
      mix hawkeye.benchmark --module e2e_pipeline

      # Generate only the HTML report
      mix hawkeye.benchmark --report-only

      # Run with custom time (seconds)
      mix hawkeye.benchmark --time 30

      # Run with parallel execution
      mix hawkeye.benchmark --parallel 8

  ## Options

    * `--module` - Run specific module benchmark
    * `--report-only` - Generate HTML report from existing results
    * `--time` - Benchmark duration in seconds (default: 10)
    * `--warmup` - Warmup duration in seconds (default: 2)
    * `--parallel` - Number of parallel processes (default: 4)
    * `--verbose` - Show detailed output

  ## Examples

      # Quick benchmark (5 seconds)
      mix hawkeye.benchmark --time 5 --warmup 1

      # Thorough benchmark (30 seconds)
      mix hawkeye.benchmark --time 30 --warmup 5

      # Benchmark only FeatureExtractor
      mix hawkeye.benchmark --module feature_extractor --verbose

  """
  use Mix.Task

  @shortdoc "Run HAWKEYE v2.0 performance benchmarks"

  @requirements ["app.start"]

  @impl Mix.Task
  def run(args) do
    {opts, _} = OptionParser.parse!(args,
      strict: [
        module: :string,
        report_only: :boolean,
        time: :integer,
        warmup: :integer,
        parallel: :integer,
        verbose: :boolean
      ],
      aliases: [
        m: :module,
        r: :report_only,
        t: :time,
        w: :warmup,
        p: :parallel,
        v: :verbose
      ]
    )

    # Start necessary applications
    {:ok, _} = Application.ensure_all_started(:benchee)
    {:ok, _} = Application.ensure_all_started(:benchee_html)

    # Configure Benchee defaults
    configure_benchee(opts)

    # Execute benchmarks
    cond do
      opts[:report_only] ->
        generate_report_only()

      opts[:module] ->
        run_specific_module(opts[:module], opts)

      true ->
        run_all_benchmarks(opts)
    end

    Mix.shell().info("\n✅ Benchmarks completed successfully!")
  end

  defp configure_benchee(opts) do
    config = %{
      time: opts[:time] || 10,
      warmup: opts[:warmup] || 2,
      parallel: opts[:parallel] || 4
    }

    Application.put_env(:benchee, :default_config, config)

    if opts[:verbose] do
      Mix.shell().info("Benchmark Configuration:")
      Mix.shell().info("  Time: #{config.time}s")
      Mix.shell().info("  Warmup: #{config.warmup}s")
      Mix.shell().info("  Parallel: #{config.parallel}")
    end
  end

  defp run_all_benchmarks(_opts) do
    Mix.shell().info("\n🚀 Running ALL HAWKEYE v2.0 Benchmarks...")
    Mix.shell().info("=" <> String.duplicate("=", 50))

    # Load and execute the benchmark module
    [{module, _}] = Code.require_file("benchmark/hawkeye_v2_benchmarks.exs", __DIR__ <> "/../../..")

    # Run benchmarks
    apply(module, :run_all, [])

    # Show results location
    show_results_location()
  end

  defp run_specific_module(module_name, _opts) do
    Mix.shell().info("\n🎯 Running #{module_name} benchmark...")

    # Load benchmark module
    [{module, _}] = Code.require_file("benchmark/hawkeye_v2_benchmarks.exs", __DIR__ <> "/../../..")

    # Run specific benchmark
    case module_name do
      "feature_extractor" ->
        apply(module, :benchmark_feature_extractor, [])

      "role_inference" ->
        apply(module, :benchmark_role_inference, [])

      "candidate_scorer" ->
        apply(module, :benchmark_candidate_scorer, [])

      "e2e_pipeline" ->
        apply(module, :benchmark_e2e_pipeline, [])

      _ ->
        Mix.shell().error("Unknown module: #{module_name}")
        Mix.shell().info("Available modules: feature_extractor, role_inference, candidate_scorer, e2e_pipeline")
        exit({:shutdown, 1})
    end

    show_results_location()
  end

  defp generate_report_only do
    Mix.shell().info("\n📊 Generating HTML report from existing results...")

    # Load benchmark module
    [{module, _}] = Code.require_file("benchmark/hawkeye_v2_benchmarks.exs", __DIR__ <> "/../../..")

    # Generate report
    apply(module, :generate_combined_report, [])

    show_results_location()
  end

  defp show_results_location do
    Mix.shell().info("\n📈 Results available at:")
    Mix.shell().info("  • HTML Report: benchmark/results/hawkeye_v2_benchmarks.html")
    Mix.shell().info("  • Individual reports in: benchmark/results/")
    Mix.shell().info("\nOpen in browser:")
    Mix.shell().info("  open benchmark/results/hawkeye_v2_benchmarks.html")
  end
end