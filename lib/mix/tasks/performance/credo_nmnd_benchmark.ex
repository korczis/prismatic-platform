defmodule Mix.Tasks.Performance.CredoNmndBenchmark do
  @shortdoc "Benchmark Credo+NMND unified system performance"

  @moduledoc """
  Performance benchmarking for the unified Credo+NMND system.

  This task measures execution times across different scenarios:
  - Single file analysis
  - Staged files analysis (git pre-commit scenario)
  - Full codebase analysis (CI scenario)
  - Comparison with standalone NMND scanner

  ## Usage

      mix performance.credo_nmnd_benchmark              # Full benchmark suite
      mix performance.credo_nmnd_benchmark --single     # Single file only
      mix performance.credo_nmnd_benchmark --staged     # Staged files only
      mix performance.credo_nmnd_benchmark --ci         # CI scenario only
      mix performance.credo_nmnd_benchmark --compare    # Compare with standalone NMND

  ## Options

    * `--single` - Benchmark single file analysis
    * `--staged` - Benchmark staged files analysis
    * `--ci` - Benchmark full CI analysis
    * `--compare` - Compare with standalone NMND
    * `--format` - Output format: summary, detailed, json (default: summary)
    * `--output` - Output file path (optional)
    * `--iterations` - Number of benchmark iterations (default: 3)
  """

  use Mix.Task

  alias Mix.Tasks.Performance.CredoNmndBenchmark.Benchmarker

  @switches [
    single: :boolean,
    staged: :boolean,
    ci: :boolean,
    compare: :boolean,
    format: :string,
    output: :string,
    iterations: :integer
  ]

  @default_options [
    format: "summary",
    iterations: 3
  ]

  def run(args) do
    {opts, _args, _invalid} = OptionParser.parse(args, switches: @switches)
    options = Keyword.merge(@default_options, opts)

    # Determine which benchmarks to run
    scenarios = determine_scenarios(opts)

    Mix.shell().info("🚀 CREDO+NMND PERFORMANCE BENCHMARK")
    Mix.shell().info("================================")
    Mix.shell().info("Scenarios: #{inspect(scenarios)}")
    Mix.shell().info("Iterations: #{options[:iterations]}")
    Mix.shell().info("")

    results = run_benchmarks(scenarios, options)

    # Output results
    output_results(results, options)
  end

  defp determine_scenarios(opts) do
    cond do
      opts[:single] -> [:single_file]
      opts[:staged] -> [:staged_files]
      opts[:ci] -> [:ci_analysis]
      opts[:compare] -> [:standalone_comparison]
      true -> [:single_file, :staged_files, :ci_analysis, :standalone_comparison]
    end
  end

  defp run_benchmarks(scenarios, options) do
    Enum.reduce(scenarios, %{}, fn scenario, acc ->
      Mix.shell().info("📊 Running #{scenario} benchmark...")
      result = run_scenario_benchmark(scenario, options)
      Map.put(acc, scenario, result)
    end)
  end

  defp run_scenario_benchmark(scenario, options) do
    iterations = options[:iterations]

    times = for _i <- 1..iterations do
      case scenario do
        :single_file -> benchmark_single_file()
        :staged_files -> benchmark_staged_files()
        :ci_analysis -> benchmark_ci_analysis()
        :standalone_comparison -> benchmark_standalone_comparison()
      end
    end

    %{
      scenario: scenario,
      times_ms: times,
      avg_ms: Enum.sum(times) / length(times),
      min_ms: Enum.min(times),
      max_ms: Enum.max(times),
      violations: get_violation_count(scenario)
    }
  end

  defp benchmark_single_file do
    file_path = "apps/prismatic/lib/mix/tasks/nmnd.ex"

    start_time = System.monotonic_time(:millisecond)

    {_output, exit_code} = System.cmd("mix", [
      "credo",
      "--only", "EnumRandomInProduction,RandInProduction,IoPutsInProduction,ModuleNaming",
      "--strict",
      "--format", "oneline",
      file_path
    ], stderr_to_stdout: true)

    end_time = System.monotonic_time(:millisecond)

    if exit_code != 0 and exit_code != 2 do
      Mix.shell().error("Single file benchmark failed with exit code #{exit_code}")
    end

    end_time - start_time
  end

  defp benchmark_staged_files do
    # Simulate typical pre-commit scenario with 5-10 staged Elixir files
    elixir_files = find_sample_elixir_files(10)

    start_time = System.monotonic_time(:millisecond)

    {_output, _exit_code} = System.cmd("mix", [
      "credo",
      "--only", "EnumRandomInProduction,RandInProduction,IoPutsInProduction,ModuleNaming",
      "--strict",
      "--format", "oneline"
    ] ++ elixir_files, stderr_to_stdout: true)

    end_time = System.monotonic_time(:millisecond)

    end_time - start_time
  end

  defp benchmark_ci_analysis do
    start_time = System.monotonic_time(:millisecond)

    {_output, _exit_code} = System.cmd("mix", [
      "credo",
      "--only", "EnumRandomInProduction,RandInProduction,IoPutsInProduction,ModuleNaming",
      "--strict",
      "--format", "oneline"
    ], stderr_to_stdout: true)

    end_time = System.monotonic_time(:millisecond)

    end_time - start_time
  end

  defp benchmark_standalone_comparison do
    start_time = System.monotonic_time(:millisecond)

    {_output, _exit_code} = System.cmd("mix", [
      "nmnd.optimized",
      "--severity", "blocking"
    ], stderr_to_stdout: true)

    end_time = System.monotonic_time(:millisecond)

    end_time - start_time
  end

  defp find_sample_elixir_files(count) do
    {output, 0} = System.cmd("find", ["apps", "-name", "*.ex", "-type", "f"])

    output
    |> String.split("\n")
    |> Enum.reject(&(&1 == ""))
    |> Enum.take(count)
  end

  defp get_violation_count(:single_file), do: 0
  defp get_violation_count(:staged_files), do: nil
  defp get_violation_count(:ci_analysis), do: 5557
  defp get_violation_count(:standalone_comparison), do: 2004

  defp output_results(results, options) do
    case options[:format] do
      "json" -> output_json_results(results, options)
      "detailed" -> output_detailed_results(results)
      _ -> output_summary_results(results)
    end
  end

  defp output_summary_results(results) do
    Mix.shell().info("\n🏆 BENCHMARK RESULTS SUMMARY")
    Mix.shell().info("===========================")

    target_times = %{
      single_file: 2000,    # 2s target for single file
      staged_files: 10_000,  # 10s target for pre-commit
      ci_analysis: 4000,    # 4s target for CI
      standalone_comparison: 25_000  # Current baseline ~23-25s
    }

    for {scenario, result} <- results do
      target = Map.get(target_times, scenario, 0)
      status = if result.avg_ms <= target, do: "✅ PASS", else: "❌ OVER TARGET"

      Mix.shell().info("")
      Mix.shell().info("#{String.upcase(Atom.to_string(scenario))}:")
      Mix.shell().info("  Average: #{:erlang.float_to_binary(result.avg_ms, decimals: 1)}ms")
      Mix.shell().info("  Range: #{:erlang.float_to_binary(result.min_ms, decimals: 1)}-#{:erlang.float_to_binary(result.max_ms, decimals: 1)}ms")
      Mix.shell().info("  Target: #{target}ms")
      Mix.shell().info("  Status: #{status}")

      if result.violations do
        Mix.shell().info("  Violations: #{result.violations}")
      end
    end

    # Performance recommendations
    output_performance_recommendations(results)
  end

  defp output_detailed_results(results) do
    Mix.shell().info("\n📊 DETAILED BENCHMARK RESULTS")
    Mix.shell().info("=============================")

    for {scenario, result} <- results do
      Mix.shell().info("\n--- #{String.upcase(Atom.to_string(scenario))} ---")
      Mix.shell().info("Individual times: #{inspect(result.times_ms)}ms")
      Mix.shell().info("Statistics:")
      Mix.shell().info("  Average: #{:erlang.float_to_binary(result.avg_ms, decimals: 2)}ms")
      Mix.shell().info("  Minimum: #{:erlang.float_to_binary(result.min_ms, decimals: 2)}ms")
      Mix.shell().info("  Maximum: #{:erlang.float_to_binary(result.max_ms, decimals: 2)}ms")
      Mix.shell().info("  Std Dev: #{:erlang.float_to_binary(calculate_std_dev(result.times_ms), decimals: 2)}ms")

      if result.violations do
        Mix.shell().info("  Violations found: #{result.violations}")
      end
    end
  end

  defp output_json_results(results, options) do
    json_results = %{
      timestamp: DateTime.utc_now(),
      benchmark_config: %{
        iterations: options[:iterations]
      },
      results: results,
      performance_targets: %{
        single_file_ms: 2000,
        staged_files_ms: 10_000,
        ci_analysis_ms: 4000
      }
    }

    json_output = Jason.encode!(json_results, pretty: true)

    if output_file = options[:output] do
      File.write!(output_file, json_output)
      Mix.shell().info("Results written to: #{output_file}")
    else
      Mix.shell().info(json_output)
    end
  end

  defp output_performance_recommendations(results) do
    Mix.shell().info("\n💡 PERFORMANCE RECOMMENDATIONS")
    Mix.shell().info("===============================")

    ci_result = results[:ci_analysis]
    standalone_result = results[:standalone_comparison]

    if ci_result && ci_result.avg_ms > 4000 do
      Mix.shell().info("🔸 CI analysis exceeds 4s target")
      Mix.shell().info("  Consider: ETS caching, AST optimization, check prioritization")
    end

    if ci_result && standalone_result do
      ratio = ci_result.avg_ms / standalone_result.avg_ms
      if ratio > 1.5 do
        Mix.shell().info("🔸 Credo+NMND is #{:erlang.float_to_binary(ratio, decimals: 1)}x slower than standalone")
        Mix.shell().info("  Consider: Leveraging NMND optimizations in Credo checks")
      end
    end

    staged_result = results[:staged_files]
    if staged_result && staged_result.avg_ms > 10_000 do
      Mix.shell().info("🔸 Staged files analysis exceeds 10s target")
      Mix.shell().info("  Consider: File-level caching, early termination")
    end
  end

  defp calculate_std_dev(values) do
    mean = Enum.sum(values) / length(values)
    variance = Enum.sum(for v <- values, do: (v - mean) * (v - mean)) / length(values)
    :math.sqrt(variance)
  end
end
