defmodule Mix.Tasks.Credo.UnifiedNmnd do
  @shortdoc "High-performance unified NMND enforcement using optimized Credo checks"

  @moduledoc """
  High-performance NMND enforcement using unified optimized Credo checks.

  This task provides significant performance improvements over running individual
  NMND Credo checks by using a single AST traversal and optimized pattern matching.

  ## Performance Targets

  - Single file: <500ms
  - Pre-commit (10 files): <5s
  - CI full scan: <15s (vs original ~30s)

  ## Usage

      mix credo.unified_nmnd                         # Scan all files
      mix credo.unified_nmnd --staged               # Scan git staged files
      mix credo.unified_nmnd --files "file1,file2"  # Scan specific files
      mix credo.unified_nmnd --fast                 # Fast mode with early termination
      mix credo.unified_nmnd --benchmark            # Performance benchmark mode

  ## Options

    * `--staged` - Only scan git staged Elixir files
    * `--files` - Comma-separated list of files to scan
    * `--fast` - Enable fast mode with early termination
    * `--max-violations` - Maximum violations per file (default: 100)
    * `--format` - Output format: oneline, detailed, json (default: oneline)
    * `--benchmark` - Run in benchmark mode with timing
    * `--cache` - Enable/disable ETS caching (default: true)
  """

  use Mix.Task

  alias Credo.Check.Performance.UnifiedNmndRunner
  alias Credo.SourceFile

  @switches [
    staged: :boolean,
    files: :string,
    fast: :boolean,
    max_violations: :integer,
    format: :string,
    benchmark: :boolean,
    cache: :boolean
  ]

  @default_options [
    max_violations: 100,
    format: "oneline",
    cache: true
  ]

  def run(args) do
    {opts, _args, _invalid} = OptionParser.parse(args, switches: @switches)
    options = Keyword.merge(@default_options, opts)

    if options[:benchmark] do
      run_benchmark(options)
    else
      run_nmnd_check(options)
    end
  end

  defp run_nmnd_check(options) do
    Mix.shell().info("🏹 UNIFIED NMND ENFORCEMENT (Optimized)")
    start_time = System.monotonic_time(:millisecond)

    # Get files to scan
    files = get_files_to_scan(options)

    if Enum.empty?(files) do
      Mix.shell().info("No files to scan.")
      return()
    end

    Mix.shell().info("Scanning #{length(files)} files...")

    # Load source files
    source_files = Enum.map(files, &load_source_file/1)

    # Run unified NMND checks
    params = build_check_params(options)

    issues = if length(source_files) == 1 do
      # Single file mode
      UnifiedNmndRunner.run(List.first(source_files), params)
    else
      # Batch mode
      UnifiedNmndRunner.run_batch(source_files, params)
    end

    end_time = System.monotonic_time(:millisecond)
    duration_ms = end_time - start_time

    # Output results
    output_results(issues, options, %{
      files_scanned: length(files),
      duration_ms: duration_ms
    })

    # Exit with appropriate code
    if Enum.empty?(issues) do
      Mix.shell().info("\n✅ No NMND violations found")
      System.halt(0)
    else
      Mix.shell().error("\n❌ #{length(issues)} NMND violations found")
      System.halt(2)
    end
  end

  defp run_benchmark(options) do
    Mix.shell().info("🚀 UNIFIED NMND PERFORMANCE BENCHMARK")
    Mix.shell().info("=====================================")

    scenarios = [
      {:single_file, ["apps/prismatic/lib/mix/tasks/nmnd.ex"]},
      {:small_batch, get_sample_files(5)},
      {:medium_batch, get_sample_files(20)},
      {:large_batch, get_sample_files(50)}
    ]

    results = Enum.map(scenarios, fn {scenario, files} ->
      run_scenario_benchmark(scenario, files, options)
    end)

    output_benchmark_results(results)
  end

  defp run_scenario_benchmark(scenario, files, options) do
    Mix.shell().info("\n📊 Benchmarking #{scenario}...")
    Mix.shell().info("Files: #{length(files)}")

    iterations = 3
    times = for _i <- 1..iterations do
      start_time = System.monotonic_time(:millisecond)

      source_files = Enum.map(files, &load_source_file/1)
      params = build_check_params(options)

      _issues = if length(source_files) == 1 do
        UnifiedNmndRunner.run(List.first(source_files), params)
      else
        UnifiedNmndRunner.run_batch(source_files, params)
      end

      end_time = System.monotonic_time(:millisecond)
      end_time - start_time
    end

    avg_time = Enum.sum(times) / length(times)
    min_time = Enum.min(times)
    max_time = Enum.max(times)

    Mix.shell().info("  Average: #{:erlang.float_to_binary(avg_time, decimals: 1)}ms")
    Mix.shell().info("  Range: #{min_time}-#{max_time}ms")

    %{
      scenario: scenario,
      file_count: length(files),
      avg_ms: avg_time,
      min_ms: min_time,
      max_ms: max_time,
      times: times
    }
  end

  defp output_benchmark_results(results) do
    Mix.shell().info("\n🏆 BENCHMARK SUMMARY")
    Mix.shell().info("===================")

    targets = %{
      single_file: 500,
      small_batch: 2000,
      medium_batch: 8000,
      large_batch: 15_000
    }

    for result <- results do
      target = Map.get(targets, result.scenario)
      status = if result.avg_ms <= target, do: "✅ PASS", else: "❌ OVER TARGET"

      Mix.shell().info("")
      Mix.shell().info("#{String.upcase(Atom.to_string(result.scenario))}:")
      Mix.shell().info("  Files: #{result.file_count}")
      Mix.shell().info("  Average: #{:erlang.float_to_binary(result.avg_ms, decimals: 1)}ms")
      Mix.shell().info("  Target: #{target}ms")
      Mix.shell().info("  Status: #{status}")
    end

    # Performance recommendations
    total_performance = Enum.sum(for r <- results, do: r.avg_ms)
    Mix.shell().info("\n💡 RECOMMENDATIONS")

    if total_performance < 20_000 do
      Mix.shell().info("🎉 Performance is excellent - ready for production use")
    else
      Mix.shell().info("⚠️ Consider additional optimizations:")
      Mix.shell().info("  - Increase ETS cache TTL")
      Mix.shell().info("  - Adjust concurrency settings")
      Mix.shell().info("  - Enable early termination in CI mode")
    end
  end

  defp get_files_to_scan(options) do
    cond do
      options[:staged] ->
        get_staged_elixir_files()

      options[:files] ->
        String.split(options[:files], ",") |> Enum.map(&String.trim/1)

      true ->
        get_all_elixir_files()
    end
  end

  defp get_staged_elixir_files do
    {output, 0} = System.cmd("git", ["diff", "--cached", "--name-only", "--diff-filter=ACM"])

    output
    |> String.split("\n")
    |> Enum.filter(&String.ends_with?(&1, ".ex") or String.ends_with?(&1, ".exs"))
    |> Enum.reject(&(&1 == ""))
    |> Enum.filter(&File.exists?/1)
  end

  defp get_all_elixir_files do
    {output, 0} = System.cmd("find", ["apps", "-name", "*.ex", "-type", "f"])

    output
    |> String.split("\n")
    |> Enum.reject(&(&1 == ""))
  end

  defp get_sample_files(count) do
    get_all_elixir_files() |> Enum.take(count)
  end

  defp load_source_file(filename) do
    source = File.read!(filename)
    SourceFile.from_source(source, filename: filename)
  end

  defp build_check_params(options) do
    [
      max_violations: options[:max_violations],
      early_termination: options[:fast] || false,
      cache_enabled: options[:cache],
      patterns: [:enum_random, :rand_functions, :io_puts, :module_naming]
    ]
  end

  defp output_results(issues, options, stats) do
    case options[:format] do
      "json" -> output_json_results(issues, stats)
      "detailed" -> output_detailed_results(issues, stats)
      _ -> output_oneline_results(issues, stats)
    end
  end

  defp output_oneline_results(issues, stats) do
    Mix.shell().info("\n📋 SCAN RESULTS")
    Mix.shell().info("Files: #{stats.files_scanned} | Duration: #{stats.duration_ms}ms | Violations: #{length(issues)}")

    for issue <- issues do
      severity_color = case issue.severity do
        :high -> "\e[31m"  # Red
        :medium -> "\e[33m"  # Yellow
        _ -> "\e[37m"  # White
      end

      Mix.shell().info("#{severity_color}[W] ↗ \e[0m\e[2m#{issue.filename}:#{issue.line_no}\e[0m#{severity_color} #{issue.message}\e[0m")
    end
  end

  defp output_detailed_results(issues, stats) do
    Mix.shell().info("\n📊 DETAILED SCAN RESULTS")
    Mix.shell().info("========================")
    Mix.shell().info("Files scanned: #{stats.files_scanned}")
    Mix.shell().info("Duration: #{stats.duration_ms}ms")
    Mix.shell().info("Violations: #{length(issues)}")
    Mix.shell().info("")

    grouped_issues = Enum.group_by(issues, & &1.trigger)

    for {trigger, trigger_issues} <- grouped_issues do
      Mix.shell().info("#{String.upcase(trigger)} (#{length(trigger_issues)} violations):")
      for issue <- Enum.take(trigger_issues, 10) do
        Mix.shell().info("  #{issue.filename}:#{issue.line_no} - #{issue.message}")
      end

      if length(trigger_issues) > 10 do
        Mix.shell().info("  ... and #{length(trigger_issues) - 10} more")
      end
      Mix.shell().info("")
    end
  end

  defp output_json_results(issues, stats) do
    result = %{
      timestamp: DateTime.utc_now(),
      stats: stats,
      violations: Enum.map(issues, fn issue ->
        %{
          file: issue.filename,
          line: issue.line_no,
          trigger: issue.trigger,
          message: issue.message,
          severity: issue.severity
        }
      end)
    }

    Mix.shell().info(Jason.encode!(result, pretty: true))
  end
end
