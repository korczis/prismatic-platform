# Unified Benchee Benchmark Runner
#
# Automatically discovers and runs all benchmark files across umbrella apps.
# Integrates with AIAD benchmark command and ir-benchmark.
#
# Run with: mix benchmark.unified
# List all: mix benchmark.unified --list
# Run specific app: mix benchmark.unified --app prismatic_core
# Run specific category: mix benchmark.unified --category osint

defmodule Mix.Tasks.Benchmark.Unified do
  @moduledoc """
  Unified Benchee benchmark runner for all umbrella apps.

  ## Usage

      # Run all benchmarks
      mix benchmark.unified

      # List all available benchmark files
      mix benchmark.unified --list

      # Run benchmarks for specific app
      mix benchmark.unified --app prismatic_core

      # Run benchmarks for a category
      mix benchmark.unified --category osint

      # Run with specific options
      mix benchmark.unified --warmup 3 --time 10 --memory

      # Generate reports
      mix benchmark.unified --report html --output benchmarks/results

      # Quick mode (short runs)
      mix benchmark.unified --quick

      # Parallel execution
      mix benchmark.unified --parallel

  ## Categories

  - `core` - Core platform apps (prismatic_core, prismatic_kernel, prismatic_agents)
  - `storage` - Storage layer apps (prismatic_storage_core, prismatic_storage, etc.)
  - `ai` - AI/ML apps (prismatic_3nl, prismatic_nabla, prismatic_monte_carlo)
  - `osint` - OSINT apps (prismatic_osint_core, prismatic_osint_network, etc.)
  - `web` - Web/API apps (prismatic_web, prismatic_ir_pvm_web)
  - `social` - Social apps (social_core, social_agents, social_vault)
  - `infra` - Infrastructure apps (prismatic_telemetry, prismatic_safety, etc.)
  - `all` - Run all benchmarks

  ## Integration

  This task integrates with:
  - `/benchmark` AIAD command
  - `/ir-benchmark` IR/PVM performance command
  - CI/CD quality gates
  """

  use Mix.Task

  @shortdoc "Run unified Benchee benchmarks across all apps"

  @benchmark_categories %{
    "core" => [
      "prismatic_core",
      "prismatic_kernel",
      "prismatic_agents",
      "prismatic_storage_core"
    ],
    "storage" => [
      "prismatic_storage",
      "prismatic_storage_core",
      "prismatic_storage_ets",
      "prismatic_storage_ecto",
      "prismatic_storage_meilisearch",
      "prismatic_storage_kuzudb",
      "prismatic_storage_duckdb"
    ],
    "ai" => [
      "prismatic_3nl",
      "prismatic_nabla",
      "prismatic_monte_carlo",
      "prismatic_visitor_intelligence"
    ],
    "osint" => [
      "prismatic_osint_core",
      "prismatic_osint_network",
      "prismatic_osint_czech_legal",
      "prismatic_osint_social_media",
      "prismatic_osint_sources"
    ],
    "web" => [
      "prismatic_web",
      "prismatic_ir_pvm_web"
    ],
    "social" => [
      "social_core",
      "social_agents",
      "social_vault"
    ],
    "infra" => [
      "prismatic_telemetry",
      "prismatic_safety",
      "prismatic_tracking",
      "prismatic_audit",
      "prismatic_perimeter_core"
    ],
    "logic" => [
      "prismatic_logic_prolog"
    ]
  }

  @impl Mix.Task
  def run(args) do
    {opts, _remaining, _invalid} =
      OptionParser.parse(args,
        strict: [
          list: :boolean,
          app: :string,
          category: :string,
          warmup: :integer,
          time: :integer,
          memory: :boolean,
          report: :string,
          output: :string,
          quick: :boolean,
          parallel: :boolean,
          json: :boolean,
          help: :boolean
        ],
        aliases: [
          l: :list,
          a: :app,
          c: :category,
          w: :warmup,
          t: :time,
          m: :memory,
          r: :report,
          o: :output,
          q: :quick,
          p: :parallel,
          j: :json,
          h: :help
        ]
      )

    cond do
      Map.get(opts, :help) -> print_help()
      Map.get(opts, :list) -> list_benchmarks()
      true -> run_benchmarks(opts)
    end
  end

  defp discover_benchmark_files do
    # Get all bench directories in apps
    Path.wildcard("apps/*/bench/**/*.exs")
    |> Enum.map(fn path ->
      app_name =
        path
        |> Path.split()
        |> Enum.at(1)

      %{
        path: path,
        app: app_name,
        name: Path.basename(path, ".exs"),
        category: categorize_app(app_name)
      }
    end)
    |> Enum.sort_by(& &1.app)
  end

  defp categorize_app(app_name) do
    @benchmark_categories
    |> Enum.find_value("other", fn {category, apps} ->
      if app_name in apps, do: category
    end)
  end

  defp list_benchmarks do
    benchmarks = discover_benchmark_files()

    Mix.shell().info("""

    ╔══════════════════════════════════════════════════════════════════════════════╗
    ║               PRISMATIC UNIFIED BENCHMARK REGISTRY                            ║
    ╚══════════════════════════════════════════════════════════════════════════════╝
    """)

    # Group by category
    grouped =
      benchmarks
      |> Enum.group_by(& &1.category)
      |> Enum.sort_by(fn {cat, _} -> cat end)

    Enum.each(grouped, fn {category, files} ->
      Mix.shell().info("\n=== #{String.upcase(category)} ===\n")

      Enum.each(files, fn file ->
        Mix.shell().info("  #{String.pad_trailing(file.app, 35)} #{file.name}")
      end)
    end)

    total = length(benchmarks)

    Mix.shell().info(
      "\n───────────────────────────────────────────────────────────────────────────────"
    )

    Mix.shell().info("Total Benchmark Files: #{total}")
    Mix.shell().info("Categories: #{map_size(Enum.group_by(benchmarks, & &1.category))}")

    Mix.shell().info(
      "───────────────────────────────────────────────────────────────────────────────\n"
    )
  end

  defp run_benchmarks(opts) do
    benchmarks = discover_benchmark_files()

    # Filter by app if specified
    benchmarks =
      if Map.get(opts, :app) do
        Enum.filter(benchmarks, &(&1.app == Map.get(opts, :app)))
      else
        benchmarks
      end

    # Filter by category if specified
    benchmarks =
      if Map.get(opts, :category) do
        Enum.filter(benchmarks, &(&1.category == Map.get(opts, :category)))
      else
        benchmarks
      end

    if Enum.empty?(benchmarks) do
      Mix.shell().error("No benchmark files found matching criteria.")
      System.halt(1)
    end

    # Create results directory
    timestamp =
      DateTime.utc_now()
      |> DateTime.to_iso8601()
      |> String.slice(0..18)
      |> String.replace(~r/[^0-9]/, "-")

    output_dir = opts[:output] || "benchmarks/results/#{timestamp}"
    File.mkdir_p!(output_dir)

    Mix.shell().info("""

    ╔══════════════════════════════════════════════════════════════════════════════╗
    ║               PRISMATIC UNIFIED BENCHMARK EXECUTION                           ║
    ╠══════════════════════════════════════════════════════════════════════════════╣
    ║  Benchmarks to run: #{String.pad_trailing(Integer.to_string(length(benchmarks)), 55)}║
    ║  Output directory:  #{String.pad_trailing(output_dir, 55)}║
    ║  Mode:              #{String.pad_trailing(if(opts[:quick], do: "QUICK", else: "STANDARD"), 55)}║
    ╚══════════════════════════════════════════════════════════════════════════════╝
    """)

    # Run benchmarks
    results =
      if Map.get(opts, :parallel) do
        run_parallel(benchmarks, opts, output_dir)
      else
        run_sequential(benchmarks, opts, output_dir)
      end

    # Print summary
    print_summary(results, output_dir)

    # Generate JSON report if requested
    if Map.get(opts, :json) do
      generate_json_report(results, output_dir)
    end
  end

  defp run_sequential(benchmarks, opts, output_dir) do
    Enum.map(benchmarks, fn benchmark ->
      run_single_benchmark(benchmark, opts, output_dir)
    end)
  end

  defp run_parallel(benchmarks, opts, output_dir) do
    # Group by category to avoid resource contention
    benchmarks
    |> Enum.group_by(& &1.category)
    |> Enum.flat_map(fn {_category, group_benchmarks} ->
      group_benchmarks
      |> Task.async_stream(
        fn benchmark ->
          run_single_benchmark(benchmark, opts, output_dir)
        end,
        # Use bounded timeout (30 minutes per benchmark) instead of :infinity
        timeout: 1_800_000,
        max_concurrency: System.schedulers_online()
      )
      |> Enum.map(fn {:ok, result} -> result end)
    end)
  end

  defp run_single_benchmark(benchmark, opts, output_dir) do
    Mix.shell().info("\n▶ Running: #{benchmark.app}/#{benchmark.name}")
    start_time = System.monotonic_time(:millisecond)

    # Set environment variables for Benchee configuration
    env = build_env(opts)

    # Run the benchmark file
    result =
      case System.cmd("mix", ["run", benchmark.path], env: env, stderr_to_stdout: true) do
        {output, 0} ->
          duration = System.monotonic_time(:millisecond) - start_time

          # Save output
          app_output_dir = Path.join(output_dir, benchmark.app)
          File.mkdir_p!(app_output_dir)
          File.write!(Path.join(app_output_dir, "#{benchmark.name}.log"), output)

          Mix.shell().info("  ✅ Completed in #{format_duration(duration)}")

          %{
            app: benchmark.app,
            name: benchmark.name,
            path: benchmark.path,
            category: benchmark.category,
            status: :success,
            duration_ms: duration,
            output: output
          }

        {output, exit_code} ->
          duration = System.monotonic_time(:millisecond) - start_time

          # Save error output
          app_output_dir = Path.join(output_dir, benchmark.app)
          File.mkdir_p!(app_output_dir)
          File.write!(Path.join(app_output_dir, "#{benchmark.name}.error.log"), output)

          Mix.shell().error("  ❌ Failed (exit code: #{exit_code})")

          %{
            app: benchmark.app,
            name: benchmark.name,
            path: benchmark.path,
            category: benchmark.category,
            status: :failed,
            exit_code: exit_code,
            duration_ms: duration,
            output: output
          }
      end

    result
  end

  defp build_env(opts) do
    base = [
      {"MIX_ENV", "prod"},
      {"BENCHMARK_UNIFIED", "true"}
    ]

    base =
      if Map.get(opts, :quick) do
        [{"BENCHMARK_QUICK", "true"} | base]
      else
        base
      end

    base =
      if Map.get(opts, :warmup) do
        [{"BENCHMARK_WARMUP", Integer.to_string(Map.get(opts, :warmup))} | base]
      else
        base
      end

    base =
      if Map.get(opts, :time) do
        [{"BENCHMARK_TIME", Integer.to_string(Map.get(opts, :time))} | base]
      else
        base
      end

    base =
      if Map.get(opts, :memory) do
        [{"BENCHMARK_MEMORY", "true"} | base]
      else
        base
      end

    base
  end

  defp format_duration(ms) when ms < 1000, do: "#{ms}ms"
  defp format_duration(ms) when ms < 60_000, do: "#{Float.round(ms / 1000, 1)}s"
  defp format_duration(ms), do: "#{Float.round(ms / 60_000, 1)}m"

  defp print_summary(results, output_dir) do
    successful = Enum.count(results, &(&1.status == :success))
    failed = Enum.count(results, &(&1.status == :failed))
    total_duration = Enum.sum(Enum.map(results, & &1.duration_ms))

    Mix.shell().info("""

    ╔══════════════════════════════════════════════════════════════════════════════╗
    ║               BENCHMARK EXECUTION SUMMARY                                     ║
    ╠══════════════════════════════════════════════════════════════════════════════╣
    ║  Total Benchmarks:  #{String.pad_trailing(Integer.to_string(length(results)), 55)}║
    ║  Successful:        #{String.pad_trailing(Integer.to_string(successful), 55)}║
    ║  Failed:            #{String.pad_trailing(Integer.to_string(failed), 55)}║
    ║  Total Duration:    #{String.pad_trailing(format_duration(total_duration), 55)}║
    ║  Results Directory: #{String.pad_trailing(output_dir, 55)}║
    ╚══════════════════════════════════════════════════════════════════════════════╝
    """)

    # Group results by category
    by_category =
      results
      |> Enum.group_by(& &1.category)
      |> Enum.sort_by(fn {cat, _} -> cat end)

    Mix.shell().info("\n=== Results by Category ===\n")

    Enum.each(by_category, fn {category, cat_results} ->
      success_count = Enum.count(cat_results, &(&1.status == :success))
      total_count = length(cat_results)
      status_icon = if success_count == total_count, do: "✅", else: "⚠️"

      Mix.shell().info(
        "#{status_icon} #{String.upcase(category)}: #{success_count}/#{total_count} passed"
      )
    end)

    if failed > 0 do
      Mix.shell().info("\n=== Failed Benchmarks ===\n")

      results
      |> Enum.filter(&(&1.status == :failed))
      |> Enum.each(fn result ->
        Mix.shell().error("  ❌ #{result.app}/#{result.name}")
      end)
    end

    Mix.shell().info("")

    # Return exit code
    if failed > 0 do
      System.halt(1)
    end
  end

  defp generate_json_report(results, output_dir) do
    report = %{
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      total: length(results),
      successful: Enum.count(results, &(&1.status == :success)),
      failed: Enum.count(results, &(&1.status == :failed)),
      total_duration_ms: Enum.sum(Enum.map(results, & &1.duration_ms)),
      results:
        Enum.map(results, fn r ->
          %{
            app: r.app,
            name: r.name,
            category: r.category,
            status: r.status,
            duration_ms: r.duration_ms
          }
        end),
      by_category:
        results
        |> Enum.group_by(& &1.category)
        |> Enum.map(fn {category, cat_results} ->
          %{
            category: category,
            total: length(cat_results),
            successful: Enum.count(cat_results, &(&1.status == :success)),
            failed: Enum.count(cat_results, &(&1.status == :failed))
          }
        end)
    }

    json_path = Path.join(output_dir, "benchmark-report.json")
    json_content = Jason.encode!(report, pretty: true)
    File.write!(json_path, json_content)
    Mix.shell().info("JSON report saved to: #{json_path}")
  end

  defp print_help do
    Mix.shell().info(@moduledoc)
  end
end

# Alias tasks for convenience
defmodule Mix.Tasks.Benchmark.All do
  @moduledoc "Run all unified benchmarks"
  use Mix.Task
  @shortdoc "Run all unified benchmarks"

  @impl Mix.Task
  def run(args), do: Mix.Tasks.Benchmark.Unified.run(args)
end

defmodule Mix.Tasks.Benchmark.Apps do
  @moduledoc "List all benchmark-enabled apps"
  use Mix.Task
  @shortdoc "List benchmark-enabled apps"

  @impl Mix.Task
  def run(_args), do: Mix.Tasks.Benchmark.Unified.run(["--list"])
end
